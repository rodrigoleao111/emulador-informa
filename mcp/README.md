# Servidor MCP do emulador (para o Claude Code operar o emulador)

Um servidor [MCP](https://modelcontextprotocol.io) pequeno, em Python, que deixa o Claude Code ler a tela de um emulador Android, tocar, digitar, esperar, ver o log e consultar o banco de um app, tudo pelo `adb`. Serve para a máquina de quem desenvolve e testa; **não vai no instalador** e o CS não precisa dele.

Funciona com o emulador do pacote (tablet ou celular) e com o do Android Studio. Não depende do pacote: precisa só do `adb`.

## O que ele faz

| Ferramenta | Para quê |
|---|---|
| `estado` | Qual aparelho e `adb` estão em uso, se o Android terminou de iniciar, tamanho da tela e app em foco |
| `tela` | Lista numerada dos elementos da tela (texto, centro, id, se dá para tocar ou digitar) e a captura de tela. `imagem=false` devolve só o texto, que é bem mais barato |
| `tocar` | Toca por número do elemento (da última `tela`), por trecho do texto ou por `x`,`y`. Lê a tela de novo antes e recusa se o elemento mudou de lugar |
| `tocar_sensivel` | Igual ao `tocar`, mas sem a trava da lista de confirmação |
| `pressionar_longo`, `deslizar`, `tecla` | Gestos e teclas (`HOME`, `BACK`, `ENTER`...) |
| `digitar` | Digita no campo em foco (só ASCII). Recusa campo de senha |
| `esperar_texto` | Espera um texto aparecer (ou sumir) em vez de pausa fixa |
| `apps`, `abrir_app`, `parar_app`, `instalar_apk`, `limpar_dados_app` | Gestão de apps |
| `logcat` | Lê o log já gravado, com filtro por nível, app e texto. `apagar_antes=true` isola um teste |
| `banco_consultar` | Consulta (só `SELECT`) o SQLite de um app, numa cópia aberta em modo somente leitura |

## O que ele trava (no código, não só no texto)

- **Senha:** `digitar` se recusa quando o campo em foco é de senha (o Android marca `password`), sem exceção.
- **Lista de confirmação:** `tocar` recusa qualquer toque cujo alvo (ou o botão que o contém) tenha um texto da lista `confirmar_textos`. O toque só passa por `tocar_sensivel`, que deve ficar em "pedir permissão" nas configurações do Claude Code, para que a confirmação seja da pessoa e não do modelo.
- **Banco:** a cópia é aberta com `mode=ro`, `query_only` e um autorizador que só deixa `SELECT`. Tentativas de `DELETE`, `UPDATE`, `DROP`, `ATTACH`, `PRAGMA` e várias instruções saem como erro, e o banco no aparelho nunca é tocado. A cópia é apagada na hora.
- **Pacote:** o nome do pacote é validado antes de ir para o `adb shell`; nada que a pessoa ou o modelo escreve vira comando solto.
- **Limpeza:** as capturas e cópias de banco ficam numa pasta temporária própria, que é apagada ao encerrar (e as de execuções antigas, com mais de um dia, também).

## Instalar e registrar

Precisa de Python 3.10 ou mais novo, com as bibliotecas `mcp` e, de preferência, `pillow` (reduz a captura antes de enviar):

```powershell
python -m pip install -r requirements.txt
```

Registrar no Claude Code (vale para todos os projetos do usuário), ajustando os dois caminhos:

```powershell
claude mcp add emulador --scope user -- "C:\caminho\do\python.exe" -I "C:\caminho\do\emulador_mcp.py"
```

Depois, em `permissions.ask` do `settings.json` do Claude Code, deixe as ferramentas que mudam estado pedindo permissão: `mcp__emulador__tocar_sensivel`, `mcp__emulador__limpar_dados_app` e `mcp__emulador__instalar_apk`.

## Configuração (opcional)

Variáveis de ambiente:

| Variável | Padrão |
|---|---|
| `EMU_ADB` | o `adb` do pacote (`%LOCALAPPDATA%\InForma\Emulador\sdk\platform-tools`), depois o do Android Studio, depois o do `PATH` |
| `EMU_ADB_PORT` | `5039` para o `adb` do pacote (servidor isolado), `5037` para os demais |
| `EMU_SERIAL` | o primeiro emulador ligado |
| `EMU_CONFIG` | `~/.claude/emulador-mcp.json` |

O arquivo de configuração tem as travas que dependem do app que se está testando. Veja `emulador-mcp.exemplo.json`: `confirmar_textos` (trechos de texto que exigem confirmação, sem diferenciar maiúsculas) e `linhas_banco` (limite de linhas do `banco_consultar`, 200 por padrão).

## Como o Claude deve usar

O servidor já manda as instruções de uso ao cliente. Em resumo: ler a `tela` antes de tocar e conferir depois; preferir `elemento` ou `texto` a coordenada; usar `esperar_texto` em vez de pausa; poucos toques por vez; se um toque for recusado pela lista de confirmação, perguntar à pessoa em vez de contornar.

As regras de um app específico (por exemplo, o que nunca tocar no EqM Móvel) ficam numa skill ou na documentação privada de quem usa, **não neste repositório**.

## O que foi testado

Contra o tablet do pacote, com um cliente MCP escrito com o SDK oficial: estado, leitura da tela, toque por texto, número e coordenada, recusa de elemento que saiu do lugar, texto ambíguo, esperar texto, digitar (inclusive a recusa em campo de senha, com o diálogo "Adicionar rede" do Wi-Fi, sem salvar nada), lista de confirmação (por texto, por coordenada no contêiner e pelo texto do filho), `tocar_sensivel`, abrir e parar app, `logcat` (nível, app, buffer de falhas, limpar), validações de entrada e o `banco_consultar` contra um SQLite de teste, com tentativas de escrita (o arquivo no aparelho ficou igual).

**Não foi testado:** `instalar_apk` com um APK de verdade, `limpar_dados_app` num app real (só a validação), o emulador do Android Studio, mais de um emulador ligado ao mesmo tempo, e o uso pelo próprio Claude Code (os testes usaram o cliente do SDK).

## Limites conhecidos

- A árvore de elementos vem do `uiautomator`: telas feitas em jogo, mapa ou WebView sem acessibilidade aparecem vazias. Nesses casos só a captura e a coordenada ajudam.
- `digitar` só aceita ASCII sem aspas simples nem `%` (limite do `adb shell input text`).
- Com vários emuladores ligados, escolhe o primeiro; use `EMU_SERIAL` para fixar um.
