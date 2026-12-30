# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## O que é

Pacote Windows que instala o emulador oficial do Android (AVD do Google) sem Android Studio, para o time de CS da In Forma apresentar os apps em **PCs fracos**. Tudo é Windows PowerShell 5.1 + WinForms, com C# embutido via `Add-Type`, empacotado com Inno Setup 6. Código, comentários, mensagens, documentação e commits são em português.

O repositório é **público**: nada de regra interna do EqM, credencial ou dado de cliente aqui.

O `README.md` é a documentação de referência: uma seção por recurso, com o porquê das decisões, o que foi testado, o que **não** foi, e "Armadilhas que já custaram tempo". Leia a seção do recurso antes de mexer nele e atualize-a junto com a mudança. `docs/ideias.md` é a lista viva de melhorias: as abertas por tema e, no fim, as já feitas por versão.

## Comandos

```powershell
.\build.ps1                        # gera dist\Instalar-Emulador-InForma-<versão>.exe e o .sha256 (precisa do Inno Setup 6)
.\build.ps1 -Teste C:\Temp\emu     # instalador de teste: outro AppId e outro grupo do menu, não toca na instalação real
C:\Temp\emu\Instalar-TESTE.exe /SIMULAR=OK /DIR="C:\Temp\emu-sim"    # ou ERRO, ACEL: percorre as telas sem baixar nada
```

Testes: scripts autônomos, sem Pester. Cada suíte sai com 0 se tudo passou. Não há filtro por caso, a menor unidade que se roda é o arquivo:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -STA -File testes\apresentacao.testes.ps1
```

| Suíte (`testes\*.testes.ps1`) | O que faz na tela |
|---|---|
| `apresentacao`, `passeio`, `widgets`, `carga`, `teclado`, `medida`, `animacoes`, `resolucao`, `telacheia` | só lógica, nada |
| `passeio.janelas`, `resolucao.janela` | desenha em bitmap, nada aparece |
| `videos` | abre a tela "Ver apresentação" por um instante (o navegador não abre) |
| `apresentacao.janela` | abre janelas e **move o mouse** por um instante |
| `apresentacao.processo` | abre o `Apresentacao.ps1` de verdade por alguns segundos, em pasta temporária |
| `toque` | precisa do emulador aberto e de `-Raiz <pasta da instalação>`; **move o mouse** por um minuto ou mais. Com `-TelaCheia`, faz o mesmo em tela cheia |

Para conferir o visual sem emulador: `testes\ver-apresentacao.ps1` (`-Modo Completa|Novidades`, `-Escala`, `-CapturarEm`) e `testes\ver-passeio.ps1 -Saida <pasta>`.

Os `.jar` de `recursos\fundos` são versionados; recompile com `recursos\fundos\compilar.ps1 [-Fontes AplicarIdioma]` só se o `.java` mudar (precisa de JDK e Android SDK). Já os `.ico` são gerados pelo build a partir dos PNGs.

## Arquitetura

**O layout do repositório não é o da instalação.** O Inno copia `scripts\` para `{app}\scripts`, mas `recursos\skins`, `recursos\fundos`, `recursos\teclado`, `recursos\apresentacao` e `recursos\icones` vão para a raiz de `{app}` (`skins\`, `fundos\`...). Os scripts acham tudo com `Get-Pastas (Split-Path $PSScriptRoot -Parent)`, então rodar `Painel.ps1` ou `Iniciar.ps1` direto do repositório não funciona e ainda cria `avd\` e `home\` nele. Para testar de verdade, use um instalador `-Teste` ou uma instalação "espelho" (seção da apresentação no README; atenção ao aviso sobre apagar as junções antes da pasta, senão o SDK real vai junto). A instalação real fica em `%LOCALAPPDATA%\InForma\Emulador`. O que vai no instalador é a seção `[Files]` do `instalador\instalador.iss`: script `.ps1`, skin e PNG de fundo novos entram sozinhos (curinga), mas `.jar` novo ou pasta nova em `recursos\` precisa de uma linha lá.

**São vários processos ocultos que conversam por arquivos**, não um programa só:

- `Painel.ps1` é a porta de entrada (atalho do menu Iniciar). Não tem lógica de boot: chama o `Iniciar.ps1` e se fecha quando o emulador abre, para não gastar RAM.
- `Iniciar.ps1` é o centro: checa atualização e aceleração, aplica a moldura no `config.ini`, abre o emulador, mostra a tela de carregando e prepara o Android por adb depois do boot. Dispara à parte o `Barra.ps1` e o `Apresentacao.ps1` e termina; quem o chamou espera por ele.
- `Barra.ps1` vive enquanto o emulador estiver aberto: esconde a barra lateral, desenha a fileira de botões e conduz o passeio. O laço dele não pode esperar: ação demorada de um botão vai para um processo próprio, como o `Carga.ps1` (aplica um backup ou banco pronto no EqM Móvel).
- `instalador.iss` ↔ `Instalar.ps1`: o assistente roda o script sem janela (via `Instalar-Oculto.cmd`) e lê `logs\progresso.txt` e `logs\resultado.txt`. O formato está no comentário do `lib.ps1`; mudar um lado exige mudar o outro.

Estado em `home\`: `<passo>-<AVD>.ok` marca um passo de primeira abertura (animações, fundo, widgets, idioma, teclado, animações dos apps) e só é gravada se o Android confirmou, para que a próxima abertura tente de novo o que falhou; "Restaurar" apaga as marcas. `iniciando.flag` existe enquanto a tela de carregando existe, `passeio.sinal` é o recado do `Apresentacao.ps1` para o `Barra.ps1`, `apresentacao.json` é o que a pessoa já viu, `telas.json` é a resolução escolhida em cada aparelho e `painel.json` são as preferências.

**Camadas dos scripts:** `config.ps1` (`$Cfg`: versão, URLs, imagem, AVDs, idioma, GPS) e `lib.ps1` (funções comuns) são carregados com ponto pelos demais. Onde há interface, a lógica fica separada da janela e é ela que tem teste: `apresentacao-logica` / `apresentacao-janela`, `passeio-logica` / `passeio-janelas`, `carga-logica` / `Carga`, `resolucao-logica` / `resolucao-janela`, `telacheia-logica` / `Barra`, `manutencao` / `tela-manutencao`. `ui.ps1` tem a paleta e os controles redondos.

`mcp\` é um servidor MCP em Python para o Claude Code operar o emulador. É ferramenta de desenvolvimento e não vai no instalador (`mcp\README.md`).

## Regras que atravessam o código

- **Conforto nunca impede o emulador de abrir.** Moldura, papel de parede, apresentação, checagem de atualização e log falham em silêncio, com `Write-Log`. O `Iniciar.ps1` roda com `ErrorActionPreference = 'Stop'`, e o `adb` escreve no stderr o tempo todo: o preparo por adb roda com `'Continue'` e confere o valor lido de volta em vez de confiar na saída do comando.
- **Atualizar é rodar o `Instalar.ps1` de novo**, então ele é idempotente e nunca recria um AVD existente (apagaria os dados da pessoa), só reaplica o `config.ini`. Ajuste novo de `config.ini` posto ali chega também a quem já instalou.
- **UTF-8 com BOM** em `.ps1` e `.iss`: sem ele o PowerShell 5.1 estraga os acentos. O build regrava com BOM `scripts\*.ps1`, `instalador.iss` e `licenca.txt`, mas **não** `testes\` nem `recursos\fundos\`: arquivo novo nesses lugares precisa ser salvo com BOM, e qualquer script novo também, para ser testado antes do build. `Instalar-Oculto.cmd` é o contrário: ASCII puro, sem BOM.
- **PowerShell não diferencia maiúsculas em variáveis**, e os arquivos carregados com ponto compartilham o escopo do script: variável de estado no `lib.ps1` não pode ter o nome de um parâmetro de quem o carrega.
- **Tudo roda no Windows PowerShell 5.1**: sem ternário, `??` ou `&&`.
- O adb do pacote usa a porta **5039** (`Initialize-Ambiente`), para não derrubar o do Android Studio. À mão: `adb -P 5039 devices`.
- A imagem é a do Google Play, **sem root** no adb. O que o adb não faz é feito por um `.jar` rodado com `app_process` como usuário `shell` (papel de parede, idioma).
- Consumo importa: processo residente e trabalho repetido no `Barra.ps1` custam caro nos PCs do CS.
- Teste de interface por mensagem do Windows (`SendMessage`) não prova que o clique real do mouse funciona; já enganou aqui.

## Apresentação e novidades

**Todo release leva a apresentação dos recursos novos e das correções, para quem atualiza e para quem instala do zero.** Ao preparar uma versão, faça isso sem esperar o usuário pedir, antes de gerar o instalador final:

1. Levante o que mudou desde a última tag (`git fetch --tags`, porque o `gh` cria a tag só no GitHub, e `git log v<anterior>..HEAD`) e separe o que a pessoa vê ou faz diferente, recursos **e** correções.
2. Para cada item, crie em `recursos\apresentacao\passos.json` um passo `janela` com `desde` igual à versão nova e, se há botão ou área nova na tela, também um passo `balao` que aponte para ele.
3. Escreva um texto só que sirva aos dois públicos. Quem atualiza vê só os passos novos (resumo, páginas e balões); quem instala do zero vê o arquivo inteiro, na ordem dele. Diga como o recurso funciona hoje, sem "corrigimos" nem "agora", e corrija os passos antigos que a versão deixou desatualizados.
4. Confira as duas visões com `testes\ver-apresentacao.ps1`: `-Modo Novidades -Base <versão anterior>` e `-Modo Completa`. Com balão novo, também `testes\ver-passeio.ps1 -Saida <pasta>`.
5. Mostre os textos ao usuário e espere a aprovação antes de publicar.

Correção que ninguém percebe na tela vai só para as notas do release. Se a versão inteira for assim, avise o usuário de que ela sai sem apresentação, em vez de pular em silêncio.

O formato e os limites do `passos.json` estão na seção da apresentação no README. O build falha se o arquivo tiver erro, inclusive `desde` maior que `$Cfg.Versao`, e só avisa quando nenhum passo é da versão nova: não ignore esse aviso. Alvo novo de balão precisa entrar em `$script:AlvosDaApresentacao` (`apresentacao-logica.ps1`) e em `Get-AlvoDoPasseio` (`Barra.ps1`).

## Publicar versão

A versão existe só em `$Cfg.Versao` (`scripts\config.ps1`). O passo a passo está no README, em "Como publicar uma versão nova"; a apresentação (seção acima) faz parte dele e não é opcional. O release precisa da tag `v<versão>` com o `.exe` **e** o `.sha256` de `dist\`: as instalações descobrem a versão pelo redirecionamento de `/releases/latest` e só executam o instalador se o hash conferir. A página de download (`docs\index.html`, GitHub Pages) lê do mesmo release a versão, o link e as notas (só a primeira seção com título do corpo). Publicar um release faz todas as instalações oferecerem a atualização na próxima abertura.
