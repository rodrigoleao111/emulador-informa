#!/usr/bin/env python3
"""Servidor MCP para operar um emulador Android pelo adb: ler a tela, tocar, digitar, esperar, ver o log e consultar o banco do app.

Feito para o Claude Code testar apps no emulador (o do pacote "Emulador In Forma" ou o do Android Studio). Não depende do pacote:
precisa só do adb e das bibliotecas `mcp` e `pillow` (pillow é opcional: sem ela a captura não é reduzida).

As travas ficam AQUI, no código, e não só num texto de instruções:
  - nunca digita em campo de senha (sem exceção);
  - não toca em elemento cujo texto está na lista `confirmar_textos` do arquivo de configuração: quem quiser tocar mesmo assim usa
    `tocar_sensivel`, que deve ficar em "pedir permissão" nas configurações do Claude Code (assim é a pessoa quem confirma);
  - o banco do aparelho só é lido (cópia aberta em modo somente leitura, só SELECT).

Configuração (variáveis de ambiente, todas opcionais):
  EMU_ADB      caminho do adb.exe (padrão: o do pacote em %LOCALAPPDATA%\\InForma\\Emulador, depois o do Android Studio)
  EMU_ADB_PORT porta do servidor adb (padrão: 5039 para o adb do pacote, 5037 para o do Android Studio)
  EMU_SERIAL   serial do aparelho (padrão: o primeiro emulador que estiver ligado)
  EMU_CONFIG   arquivo JSON com as travas (padrão: ~/.claude/emulador-mcp.json; ver emulador-mcp.exemplo.json)
"""
import atexit
import io
import json
import os
import re
import shutil
import sqlite3
import subprocess
import sys
import tempfile
import time
import xml.etree.ElementTree as ET
from pathlib import Path

from mcp.server.fastmcp import FastMCP, Image
from mcp.server.fastmcp.exceptions import ToolError

VERSAO = "0.1.0"
SEM_JANELA = getattr(subprocess, "CREATE_NO_WINDOW", 0)

INSTRUCOES = """Controle de um emulador Android (adb). Regras de uso:
- Chame `tela` ANTES de tocar e confira o resultado depois: uma tela que mudou de posição (teclado, lista rolada, aviso por cima) faz o toque cair em outro botão.
- Prefira tocar por `elemento` (número da última `tela`) ou por `texto`; coordenada só como plano B.
- Use `esperar_texto` em vez de pausas fixas.
- Poucos toques por vez, conferindo a tela. Nada de sequências às cegas.
- `digitar` só aceita ASCII (limite do `adb shell input text`) e se recusa a digitar em campo de senha: se o app pedir senha, pare e peça à pessoa.
- Se um toque for recusado por estar na lista de confirmação, NÃO tente contornar: pergunte à pessoa e só então use `tocar_sensivel`.
- O banco do app é só leitura (`banco_consultar`)."""

mcp = FastMCP("emulador", instructions=INSTRUCOES)


# ----------------------------------------------------------------------------- configuração e adb
def log(*a):
    print("[emulador-mcp]", *a, file=sys.stderr, flush=True)


def carregar_config():
    cfg = {"confirmar_textos": [], "linhas_banco": 200}
    caminho = os.environ.get("EMU_CONFIG") or str(Path.home() / ".claude" / "emulador-mcp.json")
    try:
        cfg.update(json.loads(Path(caminho).read_text(encoding="utf-8-sig")))
    except FileNotFoundError:
        pass
    except Exception as e:  # arquivo quebrado: segue com o padrão, mas avisa
        log(f"configuração ignorada ({caminho}): {e}")
    cfg["confirmar_textos"] = [str(t).lower() for t in cfg.get("confirmar_textos", []) if str(t).strip()]
    return cfg


CFG = carregar_config()


def _candidatos_adb():
    if os.environ.get("EMU_ADB"):
        yield os.environ["EMU_ADB"], os.environ.get("EMU_ADB_PORT", "5037")
    local = os.environ.get("LOCALAPPDATA", "")
    if local:
        yield str(Path(local) / "InForma" / "Emulador" / "sdk" / "platform-tools" / "adb.exe"), "5039"
        yield str(Path(local) / "Android" / "Sdk" / "platform-tools" / "adb.exe"), "5037"
    yield shutil.which("adb") or "", "5037"


class ErroAdb(ToolError):
    pass


def _rodar(cmd, porta, timeout, binario=False):
    env = dict(os.environ, ANDROID_ADB_SERVER_PORT=str(porta), MSYS_NO_PATHCONV="1")
    try:
        r = subprocess.run(cmd, capture_output=True, timeout=timeout, env=env, creationflags=SEM_JANELA)
    except subprocess.TimeoutExpired:
        raise ErroAdb(f"O adb não respondeu em {timeout} s: {' '.join(cmd[-3:])}")
    saida = r.stdout if binario else r.stdout.decode("utf-8", "replace")
    return r.returncode, saida, r.stderr.decode("utf-8", "replace")


_alvo = None


def _emuladores(adb, porta):
    try:
        _, out, _ = _rodar([adb, "-P", str(porta), "devices"], porta, 20)
    except ErroAdb:
        return []
    return [l.split()[0] for l in out.splitlines()[1:] if l.strip().endswith("device") and l.startswith("emulator-")]


def alvo(refrescar=False):
    """Descobre qual adb, porta e aparelho usar. Guarda o resultado; refrescar=True procura de novo."""
    global _alvo, _lados
    if _alvo and not refrescar:
        return _alvo
    _lados = None
    visto = []
    for adb, porta in _candidatos_adb():
        if not adb or not Path(adb).exists():
            continue
        visto.append((adb, porta))
        lista = _emuladores(adb, porta)
        serial = os.environ.get("EMU_SERIAL") or (lista[0] if lista else "")
        if serial:
            _alvo = {"adb": adb, "porta": porta, "serial": serial}
            return _alvo
    if not visto:
        raise ErroAdb("Não achei o adb. Instale o pacote Emulador In Forma ou o Android Studio, ou aponte EMU_ADB para o adb.exe.")
    raise ErroAdb("Nenhum emulador está ligado. Abra o tablet ou o celular pelo painel do Emulador In Forma (ou pelo Android Studio) e tente de novo.")


def adb(*args, binario=False, timeout=30):
    a = alvo()
    cmd = [a["adb"], "-P", str(a["porta"]), "-s", a["serial"], *args]
    codigo, saida, erro = _rodar(cmd, a["porta"], timeout, binario)
    if codigo != 0 and ("device" in erro and ("not found" in erro or "offline" in erro)):
        a = alvo(refrescar=True)      # o emulador foi fechado e aberto de novo: o serial pode ter mudado
        cmd = [a["adb"], "-P", str(a["porta"]), "-s", a["serial"], *args]
        codigo, saida, erro = _rodar(cmd, a["porta"], timeout, binario)
    if codigo != 0:
        raise ErroAdb((erro or "").strip() or f"O adb falhou (código {codigo}).")
    return saida


def sh(comando, timeout=30):
    return adb("shell", comando, timeout=timeout)


# ----------------------------------------------------------------------------- pasta temporária
PASTA = Path(tempfile.mkdtemp(prefix="emulador-mcp-"))


def _limpar():
    shutil.rmtree(PASTA, ignore_errors=True)


atexit.register(_limpar)


def _apagar(p, tentativas=5):
    """Apaga uma cópia temporária sem nunca derrubar a ferramenta: se o Windows ainda segurar o arquivo, tenta de novo e, no pior caso,
    deixa para a limpeza da pasta ao encerrar."""
    for _ in range(tentativas):
        try:
            p.unlink(missing_ok=True)
            return
        except OSError:
            time.sleep(0.2)


def _limpar_antigas():
    limite = time.time() - 86400
    for p in Path(tempfile.gettempdir()).glob("emulador-mcp-*"):
        try:
            if p != PASTA and p.stat().st_mtime < limite:
                shutil.rmtree(p, ignore_errors=True)
        except OSError:
            pass


_limpar_antigas()


# ----------------------------------------------------------------------------- leitura da tela
BOUNDS = re.compile(r"\[(-?\d+),(-?\d+)\]\[(-?\d+),(-?\d+)\]")
RE_SENHA = re.compile(r"senha|password|passwd|\bpwd\b", re.I)


class No:
    __slots__ = ("i", "pai", "texto", "desc", "rid", "cls", "clicavel", "habilitado", "foco", "senha", "marcado", "rolavel", "editavel", "l", "t", "r", "b")

    @property
    def cx(self):
        return (self.l + self.r) // 2

    @property
    def cy(self):
        return (self.t + self.b) // 2

    @property
    def area(self):
        return max(0, self.r - self.l) * max(0, self.b - self.t)

    def contem(self, x, y):
        return self.l <= x < self.r and self.t <= y < self.b

    def rotulo(self):
        return self.texto or self.desc or ""


_lados = None


def dim_tela(raiz_l, raiz_a):
    """Largura e altura reais da tela. A raiz da árvore pode ser só um popup (menor que a tela), então usa o `wm size` e a orientação da raiz."""
    global _lados
    if _lados is None:
        achados = re.findall(r"(\d+)x(\d+)", sh("wm size"))
        _lados = (int(achados[-1][0]), int(achados[-1][1])) if achados else ()
    if not _lados:
        return raiz_l, raiz_a
    maior, menor = max(_lados), min(_lados)
    return (maior, menor) if raiz_l >= raiz_a else (menor, maior)


def dump_ui():
    """Lê a árvore de elementos da tela (uiautomator) e devolve (lista de Nó, largura, altura)."""
    ultimo = ""
    for tentativa in range(3):
        txt = adb("exec-out", "uiautomator", "dump", "/dev/tty", timeout=45)
        i, j = txt.find("<?xml"), txt.rfind("</hierarchy>")
        if i >= 0 and j >= 0:
            raiz = ET.fromstring(txt[i:j + len("</hierarchy>")])
            break
        ultimo = txt.strip()[:200]
        time.sleep(1.0)        # "could not get idle state": a tela está animando; espera e tenta de novo
    else:
        raise ToolError(f"Não consegui ler a tela (uiautomator): {ultimo or 'sem resposta'}")
    nos = []

    def visitar(el, pai):
        if el.tag == "node":
            m = BOUNDS.match(el.get("bounds", ""))
            if m:
                n = No()
                n.i = len(nos)
                n.pai = pai
                n.l, n.t, n.r, n.b = (int(v) for v in m.groups())
                n.texto = el.get("text", "")
                n.desc = el.get("content-desc", "")
                n.rid = (el.get("resource-id") or "").split("/")[-1]
                n.cls = (el.get("class") or "").split(".")[-1]
                n.clicavel = el.get("clickable") == "true"
                n.habilitado = el.get("enabled") != "false"
                n.foco = el.get("focused") == "true"
                n.senha = el.get("password") == "true"
                n.marcado = el.get("checked") == "true"
                n.rolavel = el.get("scrollable") == "true"
                n.editavel = n.cls in ("EditText", "AutoCompleteTextView", "TextInputEditText")
                nos.append(n)
                pai = n.i
        for f in el:
            visitar(f, pai)

    visitar(raiz, -1)
    larg, alt = dim_tela(nos[0].r, nos[0].b) if nos else (0, 0)
    return nos, larg, alt


def visiveis(nos, larg, alt):
    """Os elementos que interessam a quem lê a tela: com texto, descrição, ou que dá para tocar/digitar. Cada um ganha um número."""
    out = []
    for n in nos:
        if n.area <= 0 or n.r <= 0 or n.b <= 0 or n.l >= larg or n.t >= alt:
            continue
        if n.texto or n.desc or n.clicavel or n.editavel or n.marcado:
            out.append(n)
    return out


def linha(num, n):
    flags = [nome for nome, v in (("clicavel", n.clicavel), ("campo", n.editavel), ("senha", n.senha), ("marcado", n.marcado),
                                 ("foco", n.foco), ("desabilitado", not n.habilitado), ("rolavel", n.rolavel)) if v]
    rot = (n.texto or "").replace("\n", " ")
    s = f"[{num}] ({n.cx},{n.cy}) {n.cls}"
    if rot:
        s += f" '{rot[:80]}'"
    if n.desc and n.desc != n.texto:
        s += f" desc='{n.desc[:60]}'"
    if n.rid:
        s += f" #{n.rid}"
    if flags:
        s += " [" + " ".join(flags) + "]"
    return s


_ultima = {"chaves": {}}     # número do elemento (da última `tela`) -> assinatura, para reconhecer o mesmo elemento depois


def assinatura(n):
    return (n.texto, n.desc, n.rid, n.l, n.t, n.r, n.b)


def app_em_foco():
    try:
        saida = sh("dumpsys window | grep mCurrentFocus", timeout=20)
        m = re.search(r"mCurrentFocus=.*?\{[^ ]+ [^ ]+ ([^ }]+)", saida)
        return m.group(1) if m else (saida.strip() or "?")
    except ToolError:
        return "?"


# ----------------------------------------------------------------------------- travas
def _subarvore(nos, i):
    """O nó i e tudo que ele contém. Os pais vêm antes dos filhos na lista, então uma passada basta."""
    dentro = {i}
    for n in nos:
        if n.pai in dentro:
            dentro.add(n.i)
    return [nos[k] for k in dentro]


def conferir_confirmacao(nos, alvo_no, x, y):
    """Recusa se o toque cai num elemento da lista `confirmar_textos` (olha o próprio, os que cobrem o ponto e o conteúdo do botão)."""
    if not CFG["confirmar_textos"]:
        return
    cand = {alvo_no.i} if alvo_no else set()
    cand |= {n.i for n in nos if n.contem(x, y)}
    # o botão clicável mais próximo e tudo que ele contém (o rótulo costuma ser um filho)
    for i in list(cand):
        p = i
        while p != -1 and not nos[p].clicavel:
            p = nos[p].pai
        if p != -1:
            cand |= {n.i for n in _subarvore(nos, p)}
    for i in cand:
        n = nos[i]
        for campo in (n.texto, n.desc, n.rid):
            for proibido in CFG["confirmar_textos"]:
                if campo and proibido in campo.lower():
                    raise ToolError(
                        f"BLOQUEADO: o toque cairia em '{campo}', que está na lista de confirmação. NÃO contorne: pergunte à pessoa e, "
                        f"se ela confirmar, use a ferramenta `tocar_sensivel`.")


def menor_no_em(nos, x, y):
    dentro = [n for n in nos if n.contem(x, y) and n.area > 0]
    return min(dentro, key=lambda n: n.area) if dentro else None


# ----------------------------------------------------------------------------- ferramentas: estado e tela
@mcp.tool()
def estado() -> str:
    """Estado do emulador: qual adb e aparelho estão em uso, se o Android terminou de iniciar, o tamanho da tela e o app em foco."""
    a = alvo(refrescar=True)
    boot = sh("getprop sys.boot_completed").strip()
    modelo = sh("getprop ro.product.model").strip()
    tamanho = sh("wm size").strip().replace("Physical size: ", "")
    return (f"aparelho: {a['serial']} ({modelo})\nadb: {a['adb']} (porta {a['porta']})\nAndroid iniciado: {'sim' if boot == '1' else 'NÃO ainda'}\n"
            f"tela: {tamanho}\napp em foco: {app_em_foco()}")


def _comprimir(png: bytes, lado_max: int):
    """Devolve (bytes, formato) da captura para enviar ao modelo: reduzida e em JPEG (uns 10x menor que o PNG, e o texto continua legível).
    Sem a biblioteca pillow, manda o PNG como veio."""
    try:
        from PIL import Image as PImg
    except ImportError:
        return png, "png"
    im = PImg.open(io.BytesIO(png)).convert("RGB")
    if max(im.size) > lado_max:
        im.thumbnail((lado_max, lado_max))
    buf = io.BytesIO()
    im.save(buf, format="JPEG", quality=80, optimize=True)
    return buf.getvalue(), "jpeg"


@mcp.tool()
def tela(imagem: bool = True, salvar_em: str = "") -> list:
    """Lê a tela: lista numerada dos elementos (texto, posição do centro, id e se dá para tocar ou digitar) e, por padrão, a captura.

    Use os números com `tocar(elemento=N)`. As coordenadas da lista são as da tela real do aparelho (as mesmas de `tocar(x, y)`).
    `imagem=False` devolve só o texto (bem mais barato). `salvar_em` grava a captura em tamanho real nesse caminho (não é apagada depois).
    """
    nos, larg, alt = dump_ui()
    vis = visiveis(nos, larg, alt)
    _ultima["chaves"] = {k + 1: assinatura(n) for k, n in enumerate(vis)}
    cab = f"app em foco: {app_em_foco()} | tela {larg}x{alt} | {len(vis)} elementos"
    linhas = [linha(k + 1, n) for k, n in enumerate(vis[:150])]
    if len(vis) > 150:
        linhas.append(f"... e mais {len(vis) - 150} elementos (role a tela ou use `esperar_texto`).")
    saida = [cab + "\n" + "\n".join(linhas)]
    if imagem or salvar_em:
        png = adb("exec-out", "screencap", "-p", binario=True, timeout=40)
        if salvar_em:
            Path(salvar_em).write_bytes(png)
            saida[0] += f"\n(captura em tamanho real salva em {salvar_em})"
        if imagem:
            dados, formato = _comprimir(png, 1280)
            saida.append(Image(data=dados, format=formato))
    return saida


# ----------------------------------------------------------------------------- ferramentas: toque
def _resolver(nos, larg, alt, elemento, texto, indice, x, y):
    """Devolve (nó ou None, x, y) do que a pessoa pediu para tocar. Sempre usa uma leitura nova da tela."""
    vis = visiveis(nos, larg, alt)
    if elemento:
        assin = _ultima["chaves"].get(elemento)
        if not assin:
            raise ToolError("Esse número não existe: chame `tela` de novo e use um número da lista nova.")
        achados = [n for n in vis if assinatura(n) == assin]
        if not achados:
            raise ToolError(f"A tela mudou desde a última leitura: o elemento [{elemento}] '{assin[0] or assin[1]}' não está mais lá. Chame `tela`.")
        n = achados[0]
        return n, n.cx, n.cy
    if texto:
        t = texto.lower()
        exatos = [n for n in vis if t in (n.texto.lower(), n.desc.lower())]
        parciais = [n for n in vis if t in n.texto.lower() or t in n.desc.lower()]
        cand = exatos or parciais
        # o botão e o rótulo dele cobrem o mesmo ponto: conta como um só (fica o de fora)
        unicos = {}
        for n in cand:
            unicos.setdefault((n.cx, n.cy), n)
        cand = list(unicos.values())
        if not cand:
            raise ToolError(f"Não achei nenhum elemento com o texto '{texto}'. Chame `tela` para ver o que há.")
        if len(cand) > 1 and not indice:
            lista = "\n".join(f"  {k + 1}) {linha(0, n)[4:]}" for k, n in enumerate(cand[:8]))
            raise ToolError(f"Há {len(cand)} elementos com '{texto}'. Repita com `indice` (1 a {len(cand)}) ou use `elemento`:\n{lista}")
        n = cand[(indice or 1) - 1]
        return n, n.cx, n.cy
    if x is None or y is None:
        raise ToolError("Informe `elemento`, `texto` ou as coordenadas `x` e `y`.")
    if not (0 <= x < larg and 0 <= y < alt):
        raise ToolError(f"Ponto ({x},{y}) fora da tela ({larg}x{alt}).")
    return menor_no_em(nos, x, y), x, y


def _tocar(elemento, texto, indice, x, y, esperar_ms, sensivel):
    nos, larg, alt = dump_ui()
    alvo_no, px, py = _resolver(nos, larg, alt, elemento, texto, indice, x, y)
    if not sensivel:
        conferir_confirmacao(nos, alvo_no, px, py)
    sh(f"input tap {px} {py}")
    time.sleep(max(0, min(esperar_ms, 10000)) / 1000)
    quem = f"[{elemento}] " if elemento else ""
    rot = (alvo_no.rotulo() if alvo_no else "") or (alvo_no.rid if alvo_no else "")
    return f"Toquei em {quem}({px},{py}){f' {chr(39)}{rot}{chr(39)}' if rot else ''}. Chame `tela` para ver o resultado."


@mcp.tool()
def tocar(elemento: int = 0, texto: str = "", indice: int = 0, x: int | None = None, y: int | None = None, esperar_ms: int = 700) -> str:
    """Toca num elemento da tela: por `elemento` (número da última `tela`), por `texto` (trecho do texto ou da descrição) ou por `x`,`y`.

    Lê a tela de novo antes de tocar e recusa se o elemento mudou de lugar. Se o texto aparecer em vários elementos, devolve a lista
    e pede `indice`. Recusa também toques em elementos da lista de confirmação (use `tocar_sensivel`, só depois de a pessoa autorizar).
    """
    return _tocar(elemento, texto, indice, x, y, esperar_ms, sensivel=False)


@mcp.tool()
def tocar_sensivel(elemento: int = 0, texto: str = "", indice: int = 0, x: int | None = None, y: int | None = None, esperar_ms: int = 700) -> str:
    """Igual a `tocar`, mas sem a trava da lista de confirmação (por exemplo, Sincronizar). SÓ use depois de a pessoa autorizar aquele toque
    no chat. Esta ferramenta deve ficar em "pedir permissão" nas configurações do Claude Code, para que a confirmação seja da pessoa.
    """
    return _tocar(elemento, texto, indice, x, y, esperar_ms, sensivel=True)


@mcp.tool()
def pressionar_longo(elemento: int = 0, texto: str = "", x: int | None = None, y: int | None = None, duracao_ms: int = 1200) -> str:
    """Pressão longa (segurar o dedo) num elemento ou ponto. Mesmas travas do `tocar`."""
    nos, larg, alt = dump_ui()
    alvo_no, px, py = _resolver(nos, larg, alt, elemento, texto, 0, x, y)
    conferir_confirmacao(nos, alvo_no, px, py)
    d = max(300, min(duracao_ms, 8000))
    sh(f"input swipe {px} {py} {px} {py} {d}", timeout=20 + d // 1000)
    return f"Segurei em ({px},{py}) por {d} ms."


@mcp.tool()
def deslizar(direcao: str = "", x1: int | None = None, y1: int | None = None, x2: int | None = None, y2: int | None = None, duracao_ms: int = 350) -> str:
    """Desliza o dedo. Ou `direcao` ('cima', 'baixo', 'esquerda', 'direita': para onde o DEDO vai, então 'cima' rola o conteúdo para baixo),
    a partir do centro da tela, ou as quatro coordenadas. `duracao_ms` maior vira arrastar (mais lento).
    """
    if direcao:
        _, larg, alt = dump_ui()
        cx, cy = larg // 2, alt // 2
        dy, dx = alt * 2 // 5, larg * 2 // 5
        pontos = {"cima": (cx, cy + dy // 2, cx, cy - dy // 2), "baixo": (cx, cy - dy // 2, cx, cy + dy // 2),
                  "esquerda": (cx + dx // 2, cy, cx - dx // 2, cy), "direita": (cx - dx // 2, cy, cx + dx // 2, cy)}
        if direcao.lower() not in pontos:
            raise ToolError("`direcao` deve ser cima, baixo, esquerda ou direita.")
        x1, y1, x2, y2 = pontos[direcao.lower()]
    if None in (x1, y1, x2, y2):
        raise ToolError("Informe `direcao` ou as coordenadas x1, y1, x2, y2.")
    sh(f"input swipe {x1} {y1} {x2} {y2} {max(50, min(duracao_ms, 8000))}")
    return f"Deslizei de ({x1},{y1}) para ({x2},{y2})."


TECLAS = {"HOME": 3, "BACK": 4, "VOLTAR": 4, "ENTER": 66, "DEL": 67, "APAGAR": 67, "TAB": 61, "ESCAPE": 111, "MENU": 82,
          "APP_SWITCH": 187, "RECENTES": 187, "DPAD_UP": 19, "DPAD_DOWN": 20, "DPAD_LEFT": 21, "DPAD_RIGHT": 22, "DPAD_CENTER": 23,
          "MOVE_END": 123, "WAKEUP": 224}


@mcp.tool()
def tecla(nome: str, vezes: int = 1) -> str:
    """Aperta uma tecla do Android: HOME, BACK (VOLTAR), ENTER, DEL (APAGAR), TAB, ESCAPE, MENU, APP_SWITCH (RECENTES), DPAD_UP/DOWN/LEFT/RIGHT/CENTER,
    MOVE_END, WAKEUP, ou um código numérico (1 a 300). `vezes` repete (até 50)."""
    n = nome.strip().upper()
    codigo = TECLAS.get(n)
    if codigo is None and n.isdigit() and 1 <= int(n) <= 300:
        codigo = int(n)
    if codigo is None:
        raise ToolError(f"Tecla desconhecida '{nome}'. Opções: {', '.join(sorted(TECLAS))} ou um número de 1 a 300.")
    vezes = max(1, min(vezes, 50))
    sh("; ".join([f"input keyevent {codigo}"] * vezes), timeout=20)
    return f"Apertei {n} x{vezes}."


@mcp.tool()
def digitar(texto: str, limpar: bool = False, enter: bool = False) -> str:
    """Digita no campo que está com foco (toque nele antes). Só ASCII, sem aspas simples nem %. `limpar` apaga o que já estava no campo.
    SE O CAMPO FOR DE SENHA, A FERRAMENTA SE RECUSA: nunca digite senha; peça à pessoa.
    """
    if not texto:
        raise ToolError("Texto vazio.")
    ruins = sorted({c for c in texto if not (32 <= ord(c) < 127) or c in "'%"})
    if ruins:
        raise ToolError(f"O `adb shell input text` só aceita ASCII, sem aspas simples nem %. Caracteres que não posso digitar: {''.join(ruins)}")
    nos, _, _ = dump_ui()
    foco = next((n for n in nos if n.foco and (n.editavel or n.senha)), None) or next((n for n in nos if n.foco), None)
    if foco is None:
        raise ToolError("Nenhum campo está com foco. Toque no campo antes de digitar.")
    if foco.senha or RE_SENHA.search(" ".join((foco.rid, foco.desc, foco.texto))):
        raise ToolError("RECUSADO: o campo em foco parece ser de senha. Eu não digito senha. Peça à pessoa para digitar.")
    if limpar:
        apagar = min(len(foco.texto) + 5, 200)
        sh("input keyevent 123; " + "; ".join(["input keyevent 67"] * apagar), timeout=60)
    sh("input text '" + texto.replace(" ", "%s") + "'")
    if enter:
        sh("input keyevent 66")
    return f"Digitei {len(texto)} caractere(s) em '{foco.rid or foco.cls}'."


@mcp.tool()
def esperar_texto(texto: str, timeout_s: int = 15, sumir: bool = False) -> str:
    """Espera um texto aparecer na tela (ou, com `sumir=True`, desaparecer). Confere a cada ~1 s. Prefira isto a pausas fixas."""
    t = texto.lower()
    fim = time.time() + max(1, min(timeout_s, 120))
    vis = []
    while True:
        nos, larg, alt = dump_ui()
        vis = visiveis(nos, larg, alt)
        achados = [n for n in vis if t in n.texto.lower() or t in n.desc.lower()]
        if achados and not sumir:
            return f"Apareceu: {linha(0, achados[0])[4:]}"
        if not achados and sumir:
            return f"'{texto}' não está mais na tela."
        if time.time() >= fim:
            break
        time.sleep(1.0)
    vistos = ", ".join(f"'{n.rotulo()[:30]}'" for n in vis if n.rotulo())[:600]
    raise ToolError(f"Tempo esgotado ({timeout_s} s) esperando '{texto}' {'sumir' if sumir else 'aparecer'}. Na tela agora: {vistos or '(nada legível)'}")


# ----------------------------------------------------------------------------- ferramentas: apps e sistema
PACOTE = re.compile(r"^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z0-9_]+)+$")


def _pacote(p):
    if not PACOTE.match(p or ""):
        raise ToolError(f"Nome de pacote inválido: '{p}'.")
    return p


@mcp.tool()
def apps(filtro: str = "") -> str:
    """Lista os pacotes instalados pelo usuário (não os do sistema), opcionalmente filtrando por um trecho do nome."""
    saida = sh("pm list packages -3")
    nomes = sorted(l.replace("package:", "").strip() for l in saida.splitlines() if l.strip())
    if filtro:
        nomes = [n for n in nomes if filtro.lower() in n.lower()]
    return "\n".join(nomes) or "(nenhum)"


@mcp.tool()
def abrir_app(pacote: str) -> str:
    """Abre um app pelo nome do pacote (a tela inicial dele)."""
    if f"package:{_pacote(pacote)}" not in sh(f"pm list packages {pacote}").split():
        raise ToolError(f"O app {pacote} não está instalado neste aparelho. `apps` lista os instalados pelo usuário.")
    saida = sh(f"monkey -p {pacote} -c android.intent.category.LAUNCHER 1", timeout=40)
    if "Events injected: 1" not in saida:
        raise ToolError(f"Não consegui abrir {pacote} (sem tela inicial?): {saida.strip()[-200:]}")
    return f"Abri {pacote}. Chame `tela`."


@mcp.tool()
def parar_app(pacote: str) -> str:
    """Força o fechamento de um app (não apaga dados)."""
    sh(f"am force-stop {_pacote(pacote)}")
    return f"{pacote} encerrado."


@mcp.tool()
def instalar_apk(caminho: str, permitir_versao_menor: bool = False) -> str:
    """Instala (ou atualiza, mantendo os dados) um .apk que está neste computador."""
    p = Path(caminho)
    if p.suffix.lower() != ".apk" or not p.is_file():
        raise ToolError(f"Não achei o arquivo .apk: {caminho}")
    args = ["install", "-r"] + (["-d"] if permitir_versao_menor else []) + [str(p)]
    saida = adb(*args, timeout=300)
    if "Success" not in saida:
        raise ToolError(f"A instalação não terminou bem: {saida.strip()[:400]}")
    return f"Instalado: {p.name}."


@mcp.tool()
def limpar_dados_app(pacote: str) -> str:
    """APAGA todos os dados do app no aparelho (login, banco, preferências), como se tivesse acabado de instalar. Irreversível: só com a
    pessoa pedindo. Esta ferramenta deve ficar em "pedir permissão" nas configurações do Claude Code."""
    saida = sh(f"pm clear {_pacote(pacote)}")
    if "Success" not in saida:
        raise ToolError(f"Não consegui limpar: {saida.strip()[:300]}")
    return f"Dados de {pacote} apagados."


@mcp.tool()
def logcat(linhas: int = 150, nivel: str = "", pacote: str = "", texto: str = "", buffer: str = "main", apagar_antes: bool = False) -> str:
    """Lê o log do Android (já gravado). `nivel`: V, D, I, W, E ou F (esse e os mais graves). `pacote` filtra pelo processo atual do app.
    `texto` filtra por trecho. `buffer`: main, crash ou all. `apagar_antes=True` limpa o log ANTES de ler (útil para isolar um teste: chame,
    faça a ação, chame de novo)."""
    if apagar_antes:
        adb("logcat", "-c")
        return "Log apagado. Faça a ação e leia de novo."
    if buffer not in ("main", "crash", "all"):
        raise ToolError("`buffer` deve ser main, crash ou all.")
    args = ["logcat", "-d", "-v", "time", "-b", buffer, "-t", str(max(10, min(linhas, 2000)))]
    if pacote:
        pid = sh(f"pidof -s {_pacote(pacote)}").strip()
        if not pid:
            raise ToolError(f"{pacote} não está rodando (sem processo).")
        args += [f"--pid={pid}"]
    if nivel:
        if nivel.upper() not in list("VDIWEF"):
            raise ToolError("`nivel` deve ser V, D, I, W, E ou F.")
        args += [f"*:{nivel.upper()}"]
    saida = adb(*args, timeout=40)
    ls = [l for l in saida.splitlines() if not texto or texto.lower() in l.lower()]
    ls = [l if len(l) <= 400 else l[:400] + f" ...[+{len(l) - 400} caracteres]" for l in ls[-linhas:]]
    return "\n".join(ls)[-14000:] or "(sem linhas)"


# ----------------------------------------------------------------------------- ferramenta: banco (somente leitura)
def _autorizador(acao, a1, a2, banco, origem):
    permitidas = {sqlite3.SQLITE_SELECT, sqlite3.SQLITE_READ, sqlite3.SQLITE_FUNCTION}
    if hasattr(sqlite3, "SQLITE_RECURSIVE"):
        permitidas.add(sqlite3.SQLITE_RECURSIVE)
    return sqlite3.SQLITE_OK if acao in permitidas else sqlite3.SQLITE_DENY


@mcp.tool()
def banco_consultar(sql: str, pacote: str, arquivo: str = "eqmmovel.db") -> str:
    """Consulta (SOMENTE SELECT) o banco SQLite de um app, em /sdcard/Android/data/<pacote>/files/<arquivo>. O banco é copiado para uma pasta
    temporária e aberto em modo somente leitura, então nada no aparelho muda. Passe `sql` vazio para listar as tabelas.
    Devolve no máximo o número de linhas configurado (200 por padrão)."""
    _pacote(pacote)
    if not re.fullmatch(r"[\w.\-]+", arquivo or ""):
        raise ToolError("Nome de arquivo inválido.")
    origem = f"/sdcard/Android/data/{pacote}/files/{arquivo}"
    destino = PASTA / f"{pacote}-{arquivo}"
    for ext in ("", "-wal", "-shm"):        # o -wal guarda o que ainda não entrou no arquivo principal
        try:
            adb("pull", origem + ext, str(destino) + ext, timeout=120)
        except ToolError:
            if ext == "":
                raise ToolError(f"Não achei {origem} no aparelho. O app já fez a carga? O nome do arquivo está certo?")
    con = sqlite3.connect(f"file:{destino.as_posix()}?mode=ro", uri=True)
    try:
        con.execute("PRAGMA query_only=ON")
        con.set_authorizer(_autorizador)
        consulta = sql.strip().rstrip(";") or "SELECT name, type FROM sqlite_master WHERE type IN ('table','view') ORDER BY name"
        if ";" in consulta:
            raise ToolError("Uma consulta por vez (sem ';' no meio).")
        try:
            cur = con.execute(consulta)
        except sqlite3.DatabaseError as e:
            raise ToolError(f"Consulta recusada ou inválida (só SELECT é permitido): {e}")
        limite = int(CFG.get("linhas_banco", 200))
        cols = [d[0] for d in cur.description or []]
        linhas = cur.fetchmany(limite + 1)

        def cel(v):
            if v is None:
                return "NULL"
            if isinstance(v, bytes):
                return f"<blob {len(v)} bytes>"
            return str(v).replace("\n", " ")[:200]

        cur.close()      # sem isto, um SELECT cortado no limite deixa o arquivo preso no Windows
        corpo = ["\t".join(cols)] + ["\t".join(cel(v) for v in r) for r in linhas[:limite]]
        if len(linhas) > limite:
            corpo.append(f"... (cortado em {limite} linhas; use LIMIT/WHERE)")
        return "\n".join(corpo)
    finally:
        con.close()
        for ext in ("", "-wal", "-shm"):
            _apagar(Path(str(destino) + ext))


if __name__ == "__main__":
    if "--autoteste" in sys.argv:
        print(estado())
        print(tela(imagem=False)[0])
    else:
        mcp.run()
