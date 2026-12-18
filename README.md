# Emulador In Forma

Pacote que instala o emulador oficial do Android (AVD do Google, sem anúncios) numa máquina Windows sem precisar do Android Studio. Feito para o time de CS apresentar e testar os apps em PCs fracos.

## Estado (18/12/2026)

Versão atual: **1.1.0**, a primeira com atualização automática (ver a seção própria abaixo). Instalações 1.0.x não têm o atualizador: precisam rodar o instalador novo uma vez à mão.

> [!success] Teste completo feito em 17/12/2026, na máquina de desenvolvimento (31 GB de RAM, WHPX ativo, rede cabeada)
> Versão 1.0.4, instalador de teste (`-Teste`, outro AppId), pasta isolada. Resultado: **instalação real com download concluída (289 s, `OK`), tablet e celular abrem pelos atalhos e funcionam, restaurar e desinstalar funcionam.** O que foi observado:
> - **Instalação:** JDK, command-line tools, emulador, platform-tools e a imagem `google_apis_playstore` baixados dos servidores do Google; os dois AVDs criados; barra contínua de 0 a 100%.
> - **Tablet e celular:** boot em 69 a 80 s no primeiro uso (25 s ou menos nos seguintes, com quick boot); 1280x800 a 213 dpi e 720x1600 a 320 dpi; animações em 0; 5 a 7 apps do Google desligados; RAM livre no convidado ~1,1 GB de 2,47 GB; ~1,6 GB de memória privada do `qemu` no host.
> - **Google Maps:** abre pelo mesmo intent do EqM Móvel e traça a rota nos dois aparelhos. **Num aparelho novo o Maps abre antes uma tela de login: é preciso tocar em SKIP uma vez.** A Play Store abre (tela sem login).
> - **Porta do adb:** o emulador respeitou `ANDROID_ADB_SERVER_PORT=5039`; o adb do usuário (5037) continuou intacto o tempo todo.
> - **Restaurar celular:** apaga os dados, o aparelho volta em ~65 s e o primeiro boot é refeito. **Um aparelho por vez:** abrir o celular com o tablet aberto mostra o aviso; fechar a janela encerra o tablet em ~4 s.
> - **Desinstalar:** remove a pasta (10,8 GB depois de usar os dois aparelhos), a chave de registro e o menu. O processo do desinstalador devolve exit=-1 na primeira fase, mas o log termina em "Uninstallation process succeeded".
>
> O que **não** foi verificado: máquina fraca (nenhuma medida de desempenho real), o desfecho da aceleração numa máquina **sem** WHPX (só simulado), atrás de proxy corporativo, o instalador com a interface gráfica numa instalação real (a real foi silenciosa; a gráfica só foi dirigida em simulação, antes das mudanças de progresso), o app EqM Móvel em si (o APK vem de outro caminho) e o mapa embutido dele, que depende de uma chave de API do Maps.

Ideias de melhoria e pendências: [docs/ideias.md](docs/ideias.md).

## Como gerar o instalador

```powershell
.\build.ps1
```

Gera `dist\Instalar-Emulador-InForma-<versão>.exe` (cerca de 2 MB). Precisa do Inno Setup 6. O compilador avisa "Non-commercial use only": confirme a licença do Inno Setup para uso corporativo antes de distribuir.

Para testar sem tocar numa instalação real, gere um instalador de teste, que usa outro AppId e outro grupo no menu Iniciar:

```powershell
.\build.ps1 -Teste C:\Temp\emu-teste
```

## Como testar a tela sem baixar nada

Rode o instalador com `/SIMULAR=OK` (ou `ERRO`, ou `ACEL`). O `Instalar.ps1` percorre as etapas de mentira, em cerca de 12 segundos, e termina com o desfecho pedido, mostrando a tela de progresso, a lista de avisos ou a mensagem de falha. Nada é baixado.

```powershell
.\dist\Instalar-Emulador-InForma-1.0.4.exe /SIMULAR=OK /DIR="C:\Temp\emu-sim"
```

Passe `/LOG=arquivo` para ver no log do Inno cada linha de progresso que o assistente leu.

## O que o instalador faz na máquina do usuário

1. Mostra os termos do Google e da Microsoft e exige o aceite (os componentes do Google não vão dentro do `.exe`: são baixados dos servidores oficiais).
2. Instala em `%LOCALAPPDATA%\InForma\Emulador`, sem administrador.
3. Roda o `Instalar.ps1` **sem janela**. A barra e os textos aparecem no próprio assistente.
4. O script confere RAM, espaço, virtualização e acesso a `dl.google.com`; baixa um JDK 17 temporário, as command-line tools (com checagem de SHA-1), o emulador, o platform-tools e a imagem `google_apis_playstore` do Android 35; cria os dois AVDs leves; confere a aceleração (WHPX).
5. Se a aceleração faltar, o assistente pergunta se pode ativar a "Plataforma de Hipervisor do Windows" (pede UAC; exige reiniciar o PC). Em instalação silenciosa a resposta padrão é "Não".
6. Apaga o JDK e os temporários. Cria atalhos no menu Iniciar.

## Painel de controle (a partir da 1.1.1)

O menu Iniciar tem um atalho só, **Emulador In Forma** (mais "Reparar instalação"), que abre o `Painel.ps1`: uma janela com dois cartões, Tablet e Celular, cada um com o estado (Aberto ou Fechado) e um botão (**Abrir**, **Fechar** ou **Trocar para este**, que fecha o aparelho aberto e abre o outro). Embaixo ficam **Restaurar aparelho...** (pergunta qual e confirma antes de apagar), **Verificar atualizações** e a opção **Modo compatibilidade**, que o painel lembra em `home\painel.json`. Quando há versão nova, uma faixa azul no topo oferece **Atualizar**; a checagem roda em segundo plano, então a janela abre na hora mesmo sem internet.

**O painel não tem lógica de boot:** chama o `Iniciar.ps1` (com `-SemAtualizacao`, porque o próprio painel já cuidou disso, e `-SemConfirmar` no restaurar, porque o painel já perguntou). Assim a tela de carregando, o ícone da barra, o GPS e o resto continuam num lugar só. Depois que o emulador abre, o painel **se fecha sozinho**: um PowerShell residente custaria ~70 MB de RAM num PC que já é fraco. Reabrir o atalho mostra o estado na hora (`Get-AparelhoAberto` lê o `-avd` da linha de comando do qemu). Só pode haver um painel aberto (mutex `Local\InFormaEmuladorPainel`).

Os atalhos antigos (Tablet, Celular, Modo compatibilidade, Restaurar, Verificar atualizações) são apagados na atualização pela seção `[InstallDelete]` do instalador.

**Visual:** controles desenhados à mão em C# (`RoundButton`, `Card`, `StatusPill`, compilados com `Add-Type` na abertura) para ter cantos arredondados com suavização, que o WinForms não faz; fonte Segoe UI 10,5 (títulos 13 e 18 em Semibold); o processo se declara "DPI aware" e a janela usa `AutoScaleMode = Dpi`, para não ficar borrada em telas com escala de 125% ou mais (**não testado** em escala diferente de 100%).

**Armadilhas deste painel:**
- **Janela invisível:** o atalho abre o PowerShell oculto, e o Windows aplica esse estado à **primeira janela do processo**: o painel existia (`Visible = True`, aparecia no `EnumWindows`) mas sem `WS_VISIBLE`. Só aparece com o console visível. O `Add_Shown` do painel chama `ShowWindow` e `SetForegroundWindow` para forçar. Sintoma enganoso: captura por tela inteira mostra o que estiver por cima, e `PrintWindow` e `BM_CLICK` funcionam mesmo com a janela invisível.
- **Nome e ícone na barra de tarefas:** o Windows agrupa por executável, então sem identificador o botão vira "Windows PowerShell". O processo chama `SetCurrentProcessExplicitAppUserModelID('InForma.Emulador.Painel')` e o atalho carrega o mesmo `AppUserModelID`; com os dois, a barra mostra "Emulador In Forma" com o ícone do tablet. Abrir o `Painel.ps1` direto (sem o atalho) continua mostrando "Windows PowerShell".
- **Variáveis do PowerShell não diferenciam maiúsculas:** um parâmetro `$L` colidiu com a variável `$l` (Label) e a janela nem abria.

## Atualização automática (a partir da 1.1.0)

**Como o usuário vê:** toda vez que abre um emulador (direto pelo `Iniciar.ps1`) ou o painel, ele pergunta ao GitHub qual é o último release. Se for mais novo que o instalado, aparece uma janela "Há uma versão nova... Atualizar agora?". **Sim:** baixa o instalador e o `.sha256`, confere o SHA-256, roda o instalador novo (que mostra só a barra de progresso, ~10 s) e, no fim, oferece abrir o emulador. **Não:** o emulador abre normalmente e a pergunta volta na próxima vez. Sem internet, sem release publicado ou qualquer falha na checagem: abre em silêncio (a checagem tem teto de 4 s). Falha ao baixar ou checksum que não confere: mensagem de erro e o emulador abre na versão atual. O atalho "Verificar atualizacoes" faz a mesma checagem sob demanda e responde também quando já está na última.

**Como a checagem funciona:** `Get-AtualizacaoRemota` (`lib.ps1`) faz um `HEAD` em `<RepoUrl>/releases/latest` sem seguir o redirecionamento e lê a tag em `Location` (`.../releases/tag/v1.2.0`). Não usa a API do GitHub, então não há limite de consultas por IP. O release precisa ter como anexos `Instalar-Emulador-InForma-<versão>.exe` e `Instalar-Emulador-InForma-<versão>.exe.sha256` (o `build.ps1` gera os dois em `dist\`). A tag é `v<versão>`.

**O que a atualização preserva:** os aparelhos virtuais e os dados deles. O `Instalar.ps1` agora é idempotente: se o emulador, o platform-tools e a imagem já estão instalados, não baixa nada; aparelho que já existe só tem o `config.ini` reaplicado (nunca é recriado, porque o `--force` do `avdmanager` apagaria os dados). O atalho "Reparar" usa `-Forcar` para reconferir o SDK (também sem apagar aparelhos). **Limitação conhecida:** se uma versão futura trocar `Imagem` no `config.ps1`, os aparelhos existentes continuam apontando para a imagem antiga; isso pede uma migração própria.

**Como publicar uma versão nova:**

1. Suba `Versao` em `scripts\config.ps1` e rode `.\build.ps1`.
2. Crie o release com a tag `v<versão>` anexando o `.exe` e o `.sha256` de `dist\`. Pelo `gh`: `gh release create v1.2.0 dist\Instalar-Emulador-InForma-1.2.0.exe dist\Instalar-Emulador-InForma-1.2.0.exe.sha256 --title "1.2.0" --notes "..."`.
3. Quem abrir o emulador depois disso recebe a pergunta.

**Segurança:** o `.sha256` vem do mesmo release que o `.exe`, então protege contra download corrompido ou interceptado no caminho, mas **não** contra quem controlar a conta do GitHub: a confiança do mecanismo é a conta dona do repositório (use autenticação em dois fatores). O instalador não tem assinatura de código.

**Como foi testado (18/12/2026):** servidor HTTP local que imita o redirecionamento do GitHub, apontado pela variável de ambiente `INFORMA_EMU_REPO_URL` (só existe para teste). Verificado: sem release, abre direto; com release novo, a janela aparece; **Não** abre o emulador; **Sim** baixa, confere o hash, atualiza em ~8 s, preserva o aparelho (arquivo marcador dentro do AVD sobreviveu) e oferece abrir; hash falso mostra erro, não executa o instalador e abre o emulador; o atalho de verificação responde nos três casos (emulador aberto, última versão, sem release). **Não foi testado contra o GitHub de verdade** (isso só acontece depois do primeiro release) nem atrás de proxy.

Detalhe do instalador: o Inno não deixa pular a página "Pronto pra instalar" por `ShouldSkipPage`; numa atualização (`/ATUALIZACAO=1`) um relógio dá o clique em "Instalar" meio segundo depois de a página aparecer. Clicar direto dentro do `CurPageChanged` não faz nada.

## Última página do instalador: qual emulador abrir

Na última página o assistente pergunta "Qual emulador você quer abrir agora?" (Tablet marcado por padrão, Celular, ou "Não abrir agora"). Os botões de opção são criados no `[Code]` do `instalador.iss` (`CriarEscolhaDeAbertura`) dentro da página final do Inno, e o emulador é aberto em `CurStepChanged(ssDone)`, depois do clique em Concluir (`AbrirEscolhido`, que roda o `Iniciar.ps1 -Perfil <Tablet|Celular>`; o perfil vem de valores fixos no código, nunca de texto digitado). O instalador não tem mais seção `[Run]`. A escolha não aparece em instalação silenciosa, com falha, sem aceleração (o emulador não abriria) nem em `/SIMULAR`. Numa atualização o aparelho que estava sendo aberto (`/ABRIR`) já vem marcado.

## Tela de carregando ao abrir o emulador

O `Iniciar.ps1` cria uma janela de carregando (`New-TelaCarregando`, no `lib.ps1`) **antes** de abrir o emulador e a fecha quando o Android terminou de iniciar (`sys.boot_completed=1`) e, na primeira abertura de cada aparelho, depois do ajuste de animações e apps do Google. Ela não tem laço próprio: o `Iniciar.ps1` espera em passos de 3 s com `Wait-ComTela`, que deixa o Windows desenhar a janela (um `Start-Sleep` comum a congelaria). A janela não tem botão de fechar (só o script a fecha), fica sempre na frente e **não tem botão na barra de tarefas** (`ShowInTaskbar = $false`): como ela pertence ao `powershell.exe` oculto, o Windows mostrava ali um ícone azul do PowerShell ao lado do botão do emulador. Verificado pela árvore de acessibilidade da barra: com `ShowInTaskbar = $true` aparece "Windows PowerShell - 1 janela em execução"; com `$false` não aparece nada do PowerShell. Se o emulador some nos primeiros 60 s, ela fecha e aparece "O emulador fechou logo depois de abrir" com o caminho dos registros; se a pessoa fecha o emulador depois disso, nada é mostrado. O limite total de espera é de 8 minutos, para PC fraco.

Armadilhas encontradas: o `System.Drawing.Icon` mostra ruído para `.ico` com PNG dentro (usa-se `Get-ImagemDoIcone`, que lê o PNG direto do arquivo); e sem `Application.EnableVisualStyles()` a barra "marquee" fica parada como uma linha.

## Ícone da In Forma na janela do emulador

A janela do emulador é do `qemu-system-x86_64.exe` do Google e abre com o ícone padrão do Android Emulator. O `Set-IconeDaJanela` (`lib.ps1`) acha a janela pelo título (`Android Emulator - <AVD>:<porta>`) com um pequeno código C# compilado na hora (`Add-Type`) e manda `WM_SETICON` grande e pequeno com o `.ico` do perfil, carregado por `LoadImage` (que lê `.ico` com PNG dentro). O `Iniciar.ps1` reaplica a cada volta da espera do boot, porque a janela só existe depois de alguns segundos, e uma última vez ao terminar. O ícone continua depois que o launcher sai e depois de girar a tela. O botão na barra ainda se chama "qemu-system-x86_64" (nome do executável).

## Como a barra de progresso funciona

O PowerShell escreve em `logs\progresso.txt` (linha 1 = `<0-100>|<texto>`, linha 2 = detalhe) e, ao terminar, em `logs\resultado.txt` (linha 1 = `OK`, `ACEL` ou `ERRO`; linha 2 = mensagem; demais linhas = avisos). O `.exe` roda o script com `Exec` esperando o término e, em paralelo, um relógio do Windows (`SetTimer`, no padrão do exemplo `CodeDll.iss` do Inno) lê o progresso a cada 250 ms e move a barra do assistente. O `Instalar-Oculto.cmd` garante que o `resultado.txt` exista mesmo se o PowerShell morrer antes de escrevê-lo.

**Progresso do `sdkmanager` (a parte que mais enganou):** com a saída redirecionada (como o instalador faz), o `sdkmanager` atual, que virou um invólucro do "Android CLI", **só imprime uma linha por pacote, quando o download termina**, e não grava o arquivo parcial em um lugar observável. A imagem de 1,6 GB passava ~2 minutos sem uma linha. A barra de verdade usa os **bytes recebidos pela rede** (`Get-BytesRecebidos`, placas físicas) desde o início da etapa, contra `DownloadMB` do `config.ps1` (~2100 MB), a cada segundo; as linhas de fim de download só fecham cada faixa. A estimativa não passa de 98% da faixa e o texto muda para "Descompactando" no fim. Se a imagem mudar de tamanho, ajuste `DownloadMB`. A barra nunca anda para trás.

O atalho "Reparar instalação" roda o mesmo script **no console**, sem `-Silencioso`, para quem já está com problema e precisa ver o que acontece.

## Por que é leve

| Decisão | Efeito |
|---|---|
| Resolução menor com o mesmo tamanho em dp (tablet 1280x800 a 213 dpi = 962x601 dp; celular 720x1600 a 320 dpi = 360x800 dp) | Layout igual ao validado em 1920x1200, com menos da metade dos pixels |
| 2 GB de RAM e 2 núcleos por aparelho | Cabe em PC de 8 GB; o instalador avisa abaixo disso e bloqueia abaixo de 4 GB |
| Um aparelho por vez | Não duplica o consumo |
| Animações desligadas no primeiro boot | Muito mais fluido em PC fraco |
| Sem moldura de aparelho, sem áudio, sem métricas | Menos coisa para renderizar |
| Disco de dados de 4 GB, JDK e Android CLI removidos no fim | Menos espaço |
| Opção "Modo compatibilidade" no painel (renderização por software) | Saída para PC com driver de vídeo problemático |

A imagem é `google_apis_playstore` (com serviços do Google e Play Store) porque o EqM Móvel usa o Google Maps de duas formas: o mapa embutido (`play-services-maps`, precisa dos Play Services) e o **app Google Maps**, que `GoogleNavigatorUtil` e `FragmentEquipmentDetail` abrem por intent para traçar rota (componente `com.google.android.apps.maps/com.google.android.maps.MapsActivity`). O app Maps foi conferido numa imagem android-35 com Play Store; a variante `google_apis` (sem Play Store), que o pacote usava até a 1.0.2, não foi conferida e por isso foi abandonada. A imagem AOSP pura não tem nenhum dos dois.

Como a imagem com Play Store traz apps que o CS não usa (YouTube, Fotos, Docs, Gmail, Google Home), o primeiro boot de cada aparelho desliga esses sete (`AppsDesligar` em `config.ps1`) com `pm disable-user`. Eles continuam no disco; a lista pode ser editada.

Tudo isso está em `scripts\config.ps1`.

## Ícones

As fontes são `recursos\icones\tablet.png` e `celular.png` (512x512, fundo transparente). O `build.ps1` gera os `.ico` ao lado delas (16, 24, 32, 48, 64, 128 e 256 px) sempre que o PNG é mais novo que o `.ico`, então **para trocar um ícone basta substituir o PNG e recompilar**.

| Onde | Ícone |
|---|---|
| Atalho "Emulador In Forma" (menu Iniciar e Área de Trabalho) | `tablet.ico` |
| Cartões Tablet e Celular dentro do painel | `tablet.ico` e `celular.ico` |
| O `.exe` do instalador e a entrada em "Aplicativos instalados" | `tablet.ico` (escolha arbitrária: um ícone só para o produto) |
| Atalho "Reparar instalação" | nenhum próprio: fica o do PowerShell |

Os `.ico` são instalados em `{app}\icones`, então existem desde o momento em que os atalhos são criados (antes eles apontavam para o `emulator.exe`, que só aparece depois do download).

> [!warning] Licença das ilustrações
> Os dois PNGs foram fornecidos pelo usuário; a origem e a licença deles não foram conferidas. O estilo lembra bancos de ícones que costumam exigir atribuição ou assinatura para uso comercial. Confirme antes de distribuir para clientes.

## Estrutura

| Arquivo | Papel |
|---|---|
| `scripts\config.ps1` | Versões, URLs, imagem, RAM, resolução dos AVDs |
| `scripts\lib.ps1` | Pastas, ambiente, progresso/resultado, download, leitor do `sdkmanager`, `config.ini`, aceleração, checagem e execução da atualização |
| `scripts\Instalar.ps1` | A instalação e a atualização (idempotente; silenciosa pelo `.exe`; no console pelo "Reparar" com `-Forcar`; `-Simular` para testar a tela) |
| `scripts\Instalar-Oculto.cmd` | Roda o `Instalar.ps1` sem janela e garante o `resultado.txt`. Só ASCII, sem BOM |
| `scripts\AtivarVirtualizacao.ps1` | Liga a Plataforma de Hipervisor (precisa de administrador; chamado com UAC) |
| `scripts\Painel.ps1` | A janela de controle (atalho "Emulador In Forma"): abre, fecha, troca, restaura e atualiza |
| `scripts\Iniciar.ps1` | Abre o emulador (`-Perfil`, `-Restaurar`, `-Compatibilidade`, `-SemAtualizacao`, `-SemConfirmar`) |
| `scripts\Atualizar.ps1` | Botão "Verificar atualizações" do painel (mesma checagem do `Iniciar.ps1`, sob demanda) |
| `scripts\Desinstalar.ps1` | Encerra os processos antes de apagar a pasta |
| `instalador\instalador.iss` | Definição do `.exe` do Inno Setup, com o código da barra de progresso |
| `recursos\licenca.txt` | Texto da tela de aceite |
| `recursos\icones\` | PNGs de origem e os `.ico` gerados |

## Armadilhas que já custaram tempo

- **Acentos:** os `.ps1`, o `.iss` e a licença são gravados em UTF-8 com BOM pelo `build.ps1`. Sem o BOM, o PowerShell 5.1 e o Inno estragam os acentos. O `.cmd` é a exceção: tem de ficar sem BOM.
- **Nome de variável igual ao de parâmetro:** o PowerShell não distingue maiúsculas de minúsculas, e o `lib.ps1` é carregado com ponto no escopo do script. Uma variável de estado `$script:Silencioso` sobrescrevia o parâmetro `-Silencioso` e fazia o script parar num `Read-Host` oculto. Hoje se chama `$script:ModoSilencioso`. Pela mesma família de erro, não use `$args` como variável própria.
- **`MsgBox` do Inno não obedece `/SUPPRESSMSGBOXES`.** Use `SuppressibleMsgBox` com um valor padrão, senão uma instalação silenciosa trava numa caixa invisível.
- **O Inno 6.7.3 não expõe `Application` nem `TTimer` ao `[Code]`.** O relógio é feito com `SetTimer` da `user32.dll` e `CreateCallback`.
- **Ajuste de conforto nunca pode abrir caixa de erro.** O `Iniciar.ps1` roda com `$ErrorActionPreference='Stop'` e mostra o `catch` numa caixa de mensagem; como o `adb` escreve erros no stderr o tempo todo ("device offline" logo depois do boot, pacote que não existe na imagem), cada erro virava exceção, a caixa abria e o script ficava parado esperando um clique que ninguém via. Aconteceu duas vezes na instalação real. O bloco de primeiro boot hoje roda com `'Continue'`, confere o valor lido de volta e só cria a marca (`home\animacoes-<AVD>.ok`) se funcionou.
- **`[math]::Max` com `Int64` estoura o `Int32` acima de 2 GB** (derrubou uma instalação real aos 2.159.378.431 bytes). Em simulação isso nunca apareceria: use `[double]`.
- **Se o script falhar no meio, o `sdkmanager` filho continuava baixando órfão.** O `Invoke-SdkManager` agora mata a árvore de processos em um `finally`.
- **Logo depois de fechar a janela, o `emulator.exe` ainda leva alguns segundos para sair.** O `Iniciar.ps1` espera até 25 s se só ele sobrou, em vez de avisar que "já está aberto".
- **Argumentos do `sdkmanager` com `;` precisam de aspas** (o `.bat` os quebra): `system-images;android-35;...` virava quatro pacotes inexistentes. O `Invoke-SdkManager` já aspeia.
- **Botões Voltar/Início/Recentes da barra lateral do emulador não funcionavam** (achado em 18/12/2026 na 1.1.0). Causa: o `avdmanager` grava `hw.keyboard=no` no `config.ini` dos dois aparelhos (`pixel_tablet` e `pixel_7`); o Android Studio grava `yes`. Com `no`, os cliques da barra não chegam ao Android, embora `adb shell input keyevent` funcione (por isso a falha engana). Reproduzido com o aparelho real e confirmado com uma cópia do `config.ini` só com essa linha em `yes`: HOME e BACK passam a funcionar. O teclado na tela continua aparecendo (`show_ime_with_hard_keyboard=1`). Corrigido no `Instalar.ps1` (`hw.keyboard = yes`); como a atualização reaplica o `config.ini` dos aparelhos existentes, a próxima versão conserta quem já instalou. **Ainda não publicado:** falta subir a versão e fazer o release.
- **GPS do aparelho nunca recebia posição** (achado em 18/12/2026, ao implementar a localização na In Forma). O `avdmanager` grava `hw.gps=no` no `config.ini`; com isso o `adb emu geo fix` responde `OK`, mas `dumpsys location` mostra `last location=null` e o Maps não acha a pessoa. O instalador grava `hw.gps=yes` (a atualização reaplica nos aparelhos existentes). A posição inicial vem de `Cfg.Localizacao` no `config.ps1` (R. da Guia, Recife Antigo; ponto da rua, não do número) e é aplicada pelo `Iniciar.ps1` em toda abertura, porque o emulador volta à Califórnia a cada abertura.
- **Dois instalador com o mesmo AppId se sobrescrevem** no registro de desinstalação e nos atalhos. Por isso o `build.ps1 -Teste` usa outro AppId e outro grupo do menu.

## Pontos de atenção

- O servidor adb do pacote usa a porta 5039, para não derrubar o de um Android Studio aberto (porta 5037). Se o emulador abrir mas o `adb` do usuário não o enxergar, use `adb -P 5039 devices`. Verificado: o emulador respeita `ANDROID_ADB_SERVER_PORT` e o adb do usuário não foi tocado.
- **Coleta de dados do Google:** o `sdkmanager` atual baixa o "Android CLI" (~260 MB, removido no fim) e avisa que ele coleta dados de uso; a opção `--no-metrics` que o aviso cita **não é aceita** pelo `sdkmanager` ("Unknown option"). Isso só acontece durante a instalação. O emulador em si já abre com `-no-metrics`.
- **Disco:** SDK 3,4 GB logo após instalar; 10,8 GB depois de abrir os dois aparelhos uma vez. O detalhamento por arquivo não foi medido nos AVDs do pacote; nos AVDs do Android Studio o snapshot de quick boot (`snapshots\default_boot\ram.img`) ocupa 2,5 a 4 GB cada, o que provavelmente explica a diferença. Por isso o instalador exige 15 GB livres.
- **Primeiro uso do Maps:** abre uma tela "Make it your map" pedindo login; o CS precisa tocar em SKIP uma vez por aparelho (e de novo depois de "Restaurar").
- Proxy corporativo: o download usa o proxy do Windows; o `sdkmanager` recebe `-Djava.net.useSystemProxies=true`. Não foi testado atrás de proxy.
- Se a política do TI impõe `ExecutionPolicy` por GPO, o `-ExecutionPolicy Bypass` dos atalhos e do instalador pode ser ignorado.
- O caminho de instalação não deve ter acentos nem espaços.
- O APK do app fica fora do pacote: é instalado pelo caminho interno que a equipe já usa.
- As medidas de boot, RAM e disco acima são de uma máquina forte (31 GB de RAM). Medir numa máquina fraca antes de prometer desempenho ao CS.
- Os AVDs saem com `PlayStore.enabled=no` no `config.ini` (o `avdmanager` com o dispositivo escolhido), mas a Play Store abre normalmente. Não foi investigado se isso muda algo além do botão do emulador.
