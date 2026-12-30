# Emulador In Forma

Pacote que instala o emulador oficial do Android (AVD do Google, sem anúncios) numa máquina Windows sem precisar do Android Studio. Feito para o time de CS apresentar e testar os apps em PCs fracos.

**Baixar a versão mais recente:** https://rodrigoleao111.github.io/emulador-informa (a página lê o último release do GitHub, então se atualiza sozinha a cada versão nova; o código dela está em `docs\index.html`, e a fonte dos quatro vídeos que ela mostra, em `videos\`, com um [README próprio](videos/README.md)).

## Estado (29/12/2026)

Última versão publicada: **1.5.0**, em 30/12/2026 (botão de resolução, botão de tela cheia, celular sem o furo da câmera e vídeo dentro da apresentação; seções próprias abaixo). A 1.4.5 passou a conferir, antes de cada abertura rápida, a medida da tela que o emulador guardou, e com isso o toque cai onde se clica; a 1.4.3 tinha tentado resolver isso pela causa errada. A 1.4.4 ligou as animações dentro dos apps, como a seta da carga e da sincronização do EqM Móvel. A 1.4.3 trouxe ao painel a abertura com boot completo, o "cold boot". A 1.4.2 fez o botão "Ver apresentação" do painel abrir os vídeos do site: emulador, EqM Móvel e EqM Intervenção. A 1.4.1 fez os widgets do Android saírem da tela inicial já na primeira abertura, também em PC lento. A 1.4.0 trouxe o botão de carga do EqM Móvel, digitação pelo teclado do PC com acentos, sem o teclado na tela e sem o tutorial da caneta, balão explicativo em cada botão e primeira abertura mais rápida (seções próprias abaixo). A 1.3.0 trouxe o aparelho em português, a fileira de botões, print, girar, manutenção e a apresentação. A 1.2.0 trouxe molduras e barra lateral escondida, papel de parede da In Forma, tela inicial sem widgets e "x" para cancelar a abertura. A atualização automática existe desde a 1.1.0; instalações 1.0.x não têm o atualizador e precisam rodar o instalador novo uma vez à mão.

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

Ideias abertas, pendências e o que já foi feito em cada versão: [docs/ideias.md](docs/ideias.md).

## Como gerar o instalador

```powershell
.\build.ps1
```

Gera `dist\Instalar-Emulador-InForma-<versão>.exe` (cerca de 4 MB). Precisa do Inno Setup 6. O compilador avisa "Non-commercial use only": confirme a licença do Inno Setup para uso corporativo antes de distribuir.

Para testar sem tocar numa instalação real, gere um instalador de teste, que usa outro AppId e outro grupo no menu Iniciar:

```powershell
.\build.ps1 -Teste C:\Temp\emu-teste
```

## Como testar a tela sem baixar nada

Rode o instalador de teste (o do `-Teste`, acima; o de verdade mexeria no registro da instalação real) com `/SIMULAR=OK` (ou `ERRO`, ou `ACEL`). O `Instalar.ps1` percorre as etapas de mentira, em cerca de 12 segundos, e termina com o desfecho pedido, mostrando a tela de progresso, a lista de avisos ou a mensagem de falha. Nada é baixado.

```powershell
C:\Temp\emu-teste\Instalar-TESTE.exe /SIMULAR=OK /DIR="C:\Temp\emu-sim"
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

O menu Iniciar tem um atalho só, **Emulador In Forma** (mais "Reparar instalação"), que abre o `Painel.ps1`: uma janela com dois cartões, Tablet e Celular, cada um com o estado (Aberto ou Fechado) e um botão (**Abrir**, **Fechar** ou **Trocar para este**, que fecha o aparelho aberto e abre o outro), mais o link **Abrir com boot completo (cold boot)** (ver abaixo). Embaixo ficam **Ver apresentação** (os vídeos do site; ver abaixo), **Aparência** (as molduras), **Manutenção**, **Restaurar aparelho** (pergunta qual e confirma antes de apagar), **Verificar atualizações** e a opção **Modo compatibilidade**, que o painel lembra em `home\painel.json`. Quando há versão nova, uma faixa azul no topo oferece **Atualizar**; a checagem roda em segundo plano, então a janela abre na hora mesmo sem internet.

**O painel não tem lógica de boot:** chama o `Iniciar.ps1` (com `-SemAtualizacao`, porque o próprio painel já cuidou disso, e `-SemConfirmar` no restaurar, porque o painel já perguntou). Assim a tela de carregando, o ícone da barra, o GPS e o resto continuam num lugar só. Depois que o emulador abre, o painel **se fecha sozinho**: um PowerShell residente custaria ~70 MB de RAM num PC que já é fraco. Reabrir o atalho mostra o estado na hora (`Get-AparelhoAberto` lê o `-avd` da linha de comando do qemu). Só pode haver um painel aberto (mutex `Local\InFormaEmuladorPainel`).

**Abrir com boot completo (cold boot)** (a partir da 1.4.3) liga o Android do zero só naquela abertura, para quando ele trava ou se comporta mal. O painel chama o `Iniciar.ps1` com `-BootCompleto`, que passa `-no-snapshot-load` ao emulador: o boot rápido guardado não é lido, e ao fechar um novo é gravado no lugar. Apps e dados ficam. Fica desativado no aparelho que já está aberto; com o outro aberto, fecha-o antes, como o "Trocar para este". Quem desligou o boot rápido em Manutenção já tem o boot completo sempre (`-no-snapshot`), e o link não muda nada. **Testado em 29/12/2026** com cliques reais no painel, numa cópia com emulador e adb falsos que só anotam como foram chamados; o `-no-snapshot-load` foi testado à parte, num tablet descartável de verdade (boot completo, e o snapshot gravado ao fechar abriu na vez seguinte). **Não testado:** as duas pontas juntas, com o emulador de verdade aberto pelo link.

**Ver apresentação** (a partir da 1.4.2) abre a tela `tela-videos.ps1`, com três cartões: **Emulador**, **EqM Móvel** e **EqM Intervenção**. O clique em qualquer parte do cartão abre, no navegador padrão, a página do site com os vídeos daquele assunto (`/#videos`, `/eqm-movel/` e `/eqm-intervencao/`, a partir de `$Cfg.SiteUrl`). A tela continua aberta, para a pessoa escolher outro. Se o Windows não conseguir abrir o navegador, um aviso mostra o endereço. Até a 1.4.1, o botão repetia as boas-vindas e oferecia o passeio pelos botões; hoje os dois só aparecem na primeira abertura e a cada versão com novidade. **Se uma página de vídeos mudar de endereço**, as instalações antigas continuam apontando para o anterior: deixe um redirecionamento no lugar. **Testado em 24/12/2026** com o painel numa cópia temporária: clique real do mouse no cartão EqM Intervenção e no botão do cartão Emulador, com o Edge abrindo a página certa (e já na seção dos vídeos); o desenho foi conferido em 100%, 125% e 150%. **Não testado:** outro navegador como padrão.

Os atalhos antigos (Tablet, Celular, Modo compatibilidade, Restaurar, Verificar atualizações) são apagados na atualização pela seção `[InstallDelete]` do instalador.

**Visual:** controles desenhados à mão em C# (`RoundButton`, `Card`, `StatusPill`, compilados com `Add-Type` na abertura) para ter cantos arredondados com suavização, que o WinForms não faz; fonte Segoe UI 10,5 (títulos 13 e 18 em Semibold); o processo se declara "DPI aware" e a janela usa `AutoScaleMode = Dpi`, para não ficar borrada em telas com escala de 125% ou mais (**não testado** em escala diferente de 100%).

**Armadilhas deste painel:**
- **Janela invisível:** o atalho abre o PowerShell oculto, e o Windows aplica esse estado à **primeira janela do processo**: o painel existia (`Visible = True`, aparecia no `EnumWindows`) mas sem `WS_VISIBLE`. Só aparece com o console visível. O `Add_Shown` do painel chama `ShowWindow` e `SetForegroundWindow` para forçar. Sintoma enganoso: captura por tela inteira mostra o que estiver por cima, e `PrintWindow` e `BM_CLICK` funcionam mesmo com a janela invisível.
- **Nome e ícone na barra de tarefas:** o Windows agrupa por executável, então sem identificador o botão vira "Windows PowerShell". O processo chama `SetCurrentProcessExplicitAppUserModelID('InForma.Emulador.Painel')` e o atalho carrega o mesmo `AppUserModelID`; com os dois, a barra mostra "Emulador In Forma" com o ícone do tablet. Abrir o `Painel.ps1` direto (sem o atalho) continua mostrando "Windows PowerShell".
- **Variáveis do PowerShell não diferenciam maiúsculas:** um parâmetro `$L` colidiu com a variável `$l` (Label) e a janela nem abria.

## Aparência: molduras (skins) e barra lateral escondida (a partir da 1.2.0)

O botão **Aparência** do painel abre uma tela para escolher a moldura dos aparelhos: **Preta** (padrão desde a 1.3.0, porque o passeio pelos botões da apresentação aponta para a moldura), **Sem moldura** (a mais leve), **Prata** e **Azul In Forma** (com a logo da In Forma num selo branco no canto). A escolha vale na próxima abertura do aparelho e fica em `home\painel.json` (`Skin`). **Criar uma skin nova é copiar uma pasta e editar o `skin.json`**, sem mexer em código: ver `docs\criar-skin.md`.

Como funciona: o emulador só lê skins em formato próprio (imagem + arquivo `layout`), então o `skins.ps1` gera essa pasta a partir do `skin.json` (desenho com System.Drawing) em `home\skins\<id>-<aparelho>\` e o `Iniciar.ps1` aponta o `config.ini` do aparelho para ela antes de abrir. A pasta é refeita só quando algo na skin muda (hash dos arquivos). Se a skin der erro, o aparelho abre sem moldura e o motivo vai para `logs\skin.log`.

**Barra lateral do emulador:** fica sempre escondida (a opção de mostrá-la foi retirada na 1.3.0, junto com o botão que a mostrava; o que ela tinha de útil virou botão, ver "Fileira de botões" abaixo). O emulador não tem opção para escondê-la, mas a barra é uma janela Qt separada (classe `...ToolSaveBits`, título "Emulator"); o `Barra.ps1` roda oculto, junto com o emulador, e esconde essa janela com `ShowWindow` a cada ~120 ms (o emulador a mostra de novo ao abrir e ao girar o aparelho). Ele fica logo acima do emulador na ordem de empilhamento (some ao minimizar, não fica na frente de outros programas), não rouba o foco e termina sozinho quando o emulador fecha. **Custo medido:** uns 70 MB de memória e cerca de 0,6% de um núcleo.

**Armadilhas deste recurso:**
- **O emulador gira a moldura inteira se o `layout` não segue a convenção oficial.** A tela precisa ser declarada em **retrato** (800x1280 no tablet, mesmo sendo paisagem), com layout `portrait` sem rotação e `landscape` com `rotation 3`; declarar `1280x800` com layout único fazia a moldura e o Android aparecerem de lado. As skins oficiais do Google (em `Android\Sdk\skins`, se houver Android Studio) são o modelo.
- **De vez em quando o emulador grava no boot rápido a medida da tela com largura e altura trocadas, e todo toque cai deslocado** (29/12/2026, com o emulador 37.3.10, no tablet com moldura; consertado na 1.4.5): ao abrir por esse boot rápido, o ponto recebido é, na horizontal, 1,6 vez o clicado e, na vertical, 0,625 vez mais 300 px, e girar não corrige. O Android está certo; quem erra é o registro da tela que o emulador guarda no estado da máquina, dentro do `cache.img.qcow2` (`800x1280` com x e y em -1 quando está bom, `1280x800` com x e y em 0 quando está trocado). No boot completo o toque sempre funciona, mesmo quando o boot rápido gravado ao fechar sai trocado, e um boot rápido trocado continua trocado a cada regravação. **Conserto:** antes de abrir pelo boot rápido, com moldura, o `Iniciar.ps1` chama `Repair-MedidaDoBootRapido` (em `skins.ps1`), que procura o registro trocado e grava o certo no lugar (0,3 s num PC forte), sem perder a abertura rápida. **Para diagnosticar:** `adb -P 5039 emu screenrecord screenshot <pasta>` com o aparelho deitado sai 1280x800 se está bom e 800x1280 se está trocado (o `screencap` do Android sai certo nos dois); o conserto deixa uma linha `boot rápido: medida da tela` no `emulador-informa.log`. **Testado em 29/12/2026** num tablet descartável que abria errado sempre: deslocado antes, certo nas 3 aberturas seguintes, e certo também pelo `Iniciar.ps1` de verdade numa instalação espelho (duas aberturas, em pé e deitado, e com cliques reais do mouse). Também na atualização da 1.4.4 para a 1.4.5, com o instalador de teste: um tablet que abria deslocado passou a abrir certo, ainda pelo boot rápido (4 s) e com os dados no lugar. **Não se sabe** o que faz o emulador gravar trocado: aconteceu em 3 de uns 17 boots completos, e girar, print, apagar a tela, abrir apps, a `-charmap` e a primeira abertura não provocam. **Não testado:** o celular (o conserto vale para ele, mas só rodou em arquivo fictício) e PC fraco.
- **A medida da tela no `config.ini` não é a causa do toque deslocado** (a 1.4.3 achou que fosse): com moldura quem manda é o `layout`, e um aparelho com 1280x800 no arquivo também grava boot rápido bom. O que tirou o defeito naquele teste foi apagar o snapshot. `Set-MedidaDaTela` (em `skins.ps1`) segue gravando 800x1280 com moldura e 1280x800 sem (ou a resolução escolhida no botão, também em pé e deitada, com a densidade dela), para o arquivo ficar coerente, e apaga o snapshot quando a medida ou a densidade muda. O `Instalar.ps1` não grava essas três linhas.
- **Os cantos da moldura são transparentes de verdade** (o clique passa para a janela de trás), então o PNG tem de ter alfa. `PrintWindow` mostra esses cantos pretos: para conferir, teste com `WindowFromPoint`.
- **Serrilhado claro nas quinas** (investigado em 18/12/2026): o emulador redimensiona a moldura para caber na tela (nesta máquina, 1408 → 1321 px, escala 0,938, definida por `window.scale = -1` no `emulator-user.ini`) e mistura os pixels de borda com um fundo claro, de modo que qualquer pixel de **alfa parcial** na borda do PNG virava um ponto claro. O gerador agora desenha a borda externa **sem antialiasing** (só alfa 0 ou 255) e grava a cor do contorno nos pixels transparentes (`InForma.PngUtil`): os pontos caíram de dezenas de linhas para poucos pixels isolados, mas **não zeraram**, porque o redimensionamento do próprio emulador ainda cria pixels parciais. Fixar `window.scale = 1.0` não resolve: a janela sobe para 1729x1140 (o fator de DPI do emulador não é 1:1). Não adianta escurecer ou clarear a borda: o ponto claro sai da mistura com o fundo, não da cor da moldura.
- **Botões de ação na moldura (◁ ○ □):** a skin `azul-informa` os desenha na faixa de baixo e o `layout` os declara como botões do aparelho (`back`, `home`, `app-switch`), então funcionam de verdade, mesmo com a barra lateral escondida. Testado com clique real do mouse: "início" tira o Configurações da frente, "voltar" fecha a tela e "recentes" abre a visão de apps recentes. **Toda skin gerada (preta, prata, azul) os tem por padrão**; o campo `botoes` do `skin.json` só ajusta tamanho e cor (ver `docs\criar-skin.md`). A "sem moldura" não tem onde desenhá-los, e a barra lateral fica escondida: ali se navega pelos gestos do Android.
- **Botão da barra que não recebia clique (corrigido):** a primeira versão tornava o botão "dono" (owned window) da janela do emulador, que é de outro processo. Com isso o Windows entregava mensagens sintéticas (`SendMessage`) mas **não** o mouse de verdade: o teste automático passava e o clique do usuário não fazia nada. Só apareceu repetindo o teste com clique real (`mouse_event`) e bissectando o script. Hoje o botão não tem dono e a ordem de empilhamento é refeita a cada volta (`SetWindowPos` logo acima do emulador). Moral: teste de interface com mensagem não prova que o clique real funciona.
- **Botão do tamanho fixo:** a versão anterior virava uma pílula com o rótulo ao passar o mouse (a janela mudava de tamanho e posição); hoje o tamanho é fixo e o rótulo é um balão que aparece quando o mouse para no botão.
- **O balão automático do `ToolTip` (`SetToolTip`) nunca aparecia nestes botões**, nem com `ShowAlways` (conferido com o mouse parado sobre eles): as janelas não são ativadas. A classe `Dica` do `Barra.ps1` conta o tempo e chama o `Show` do `ToolTip`.
- **Com dois emuladores abertos o `adb` sem `-s` fica ambíguo.** Em testes, abra o segundo em outra porta (`-ports`) e use `adb -s`.
- **Janela sem barra de título (com moldura):** `DwmGetWindowAttribute(CAPTION_BUTTON_BOUNDS)` falha, e o `Barra.ps1` põe o botão sobre a moldura, afastado do canto arredondado.
- **Não testado:** moldura em tela com escala de Windows diferente de 100%, mover a janela com a barra escondida em monitor com escala diferente, e PC fraco real.

## Papel de parede e tela inicial limpa (a partir da 1.2.0)

Na primeira abertura de cada aparelho (e de novo depois de "Restaurar aparelho") o `Iniciar.ps1` aplica o papel de parede da In Forma e limpa a tela inicial do Android. Cada passo tem a sua marca em `home\` (`fundo-<AVD>.ok` e `widgets-<AVD>.ok`), gravada só se o passo deu certo, então um passo que falhou é tentado de novo na abertura seguinte e a pessoa pode trocar o fundo depois sem que ele volte. Sem as imagens em `fundos\` nada é feito e a marca não é gravada.

**Papel de parede** (`Set-FundoDeTela`, em `lib.ps1`): as imagens são `recursos\fundos\tablet.png` (1280x800) e `celular.png` (720x1600), geradas por `recursos\fundos\gerar-fundos.ps1` a partir das artes originais da In Forma. O Google Play não deixa o adb ter root e o seletor de papel de parede do Android exige toques na tela (e o "My photos" nem abre), então a imagem é aplicada por um programa Java minúsculo (`aplicar-fundo.jar`, fonte em `AplicarFundo.java`, recompilar com `compilar.ps1`) que roda como usuário `shell` com `app_process` e chama o `WallpaperManager` (o shell tem `SET_WALLPAPER`). Dois detalhes que custaram tempo: o serviço confere se o pacote do contexto pertence ao uid de quem chama, e o contexto do sistema diz ser `android`, então o `mAttributionSource` do contexto é trocado por `com.android.shell` (senão: "Invalid package or package does not belong to uid:2000"); e o recorte visível tem de ser passado explicitamente. **A tela inicial do Android amplia o papel de parede em ~10%, centrado**, mesmo com a imagem do tamanho exato da tela e mesmo com as animações ligadas (medido: a linha verde do celular, em y=159 na arte, aparecia em y=95). Por isso o gerador reduz a arte em 1/1,10 no centro (`-ZoomTablet`/`-ZoomCelular`): o que o Android corta é só a margem. No celular a arte começa 230 px abaixo do topo (`-TopoCelular`), porque a data do launcher cairia em cima do slogan.

**Widgets** (`Set-TelaInicialLimpa`, em `lib.ps1`): o Pixel Launcher traz o relógio e o Calendar no tablet e não há comando do adb que apague um widget (o `appwidget` só concede e revoga a permissão de criar, e o banco do launcher pede root, que a imagem do Google Play não dá). O que funciona é desativar e reativar os apps donos (`pm disable-user` e `pm enable`): o launcher descarta os widgets de um app desativado e não os traz de volta. Os donos são lidos de `dumpsys appwidget` (só a seção `Widgets:`, os colocados na tela), sem depender de qual widget a imagem traz; o próprio launcher fica de fora. Os comandos vão numa única chamada de `adb shell`, com `trap '' HUP`, para que os apps sejam reativados mesmo se o adb cair no meio (sem o `trap` o Android mata o comando e eles ficam desativados; testado matando o cliente do adb). Entre desativar e reativar, o comando espera o widget sair do `dumpsys appwidget`, com teto de 30 s. Antes de ler, `Wait-LauncherPronto` espera a área de trabalho carregar, senão "não há widget" seria um falso negativo logo após o boot. Testado do zero em aparelhos descartáveis: no tablet, 2 widgets viraram 0 em 12 a 14 s (o gesto de arrastar, usado até a 1.3.0, levava 67 s); no celular, que não traz widget, nada é desativado. **Por que esperar, e não um tempo fixo:** até a 1.4.0 eram 2 s, e em 22/12/2026 a remoção falhou na primeira abertura de tablets novos (`widgets NÃO removidos` no registro). O launcher só descarta o widget quando recebe o aviso de que o app foi desativado e confere, nessa hora, se ele continua desativado. No primeiro boot a fila de avisos do Android está cheia: num tablet deixado lento de propósito o aviso chegou mais de 15 s depois, com o app já reativado, e nada era removido (2 falhas em 2). Com a espera, os widgets saíram nas 4 primeiras aberturas testadas, em cerca de 4 s no tablet normal e 9 e 28 s nos mais lentos. **Não testado:** PC fraco de verdade e fechar o emulador durante a espera. Testes da lógica em `testes\widgets.testes.ps1`.

**"At a Glance"** (clima e eventos): `settings put secure smartspace 0`, a mesma chave que o interruptor das Home settings grava (o launcher relê ao reiniciar). **A data no topo ("Fri, Dec 18") não sai**: é a parte mínima do "At a Glance", continua com a opção desligada, e a chave que mostraria um interruptor para removê-la (`com.android.launcher3.enable_smartspace_removal_toggle`, namespace `launcher` do `device_config`) é somente leitura nesta imagem (o `put` é aceito e o valor continua `false`). Só há o Pixel Launcher instalado. Para refazer o teste dos widgets: `pm clear com.google.android.apps.nexuslauncher` devolve os de fábrica.

## Aparelho em português (a partir da 1.3.0)

Na primeira abertura de cada aparelho (e de novo depois de "Restaurar aparelho") o `Iniciar.ps1` coloca o Android em português do Brasil, com inglês de reserva para o que não estiver traduzido. A lista fica em `$Cfg.Idioma` no `config.ps1` (`pt-BR,en-US`; o primeiro é o idioma do sistema). A marca é `home\idioma-<AVD>.ok`, gravada só se o Android confirmou: sem ela a abertura seguinte tenta de novo, e quem trocar o idioma depois, nas Configurações, não o vê desfeito, porque a marca já existe. Num aparelho que já existia, a troca acontece uma vez, na primeira abertura depois da atualização.

**Como** (`Set-IdiomaDoAparelho`, em `lib.ps1`): o Google Play não deixa o adb ter root e a tela de idiomas das Configurações exige toques, então roda-se um pequeno programa Java (`recursos\fundos\AplicarIdioma.java`, jar `aplicar-idioma.jar`, o mesmo esquema do papel de parede) com `app_process`, como o usuário `shell`, que tem a permissão `CHANGE_CONFIGURATION`. Ele chama `IActivityManager.updatePersistentConfiguration` com a lista de idiomas e `userSetLocale = true`, que é o que Configurações > Sistema > Idiomas faz: grava `persist.sys.locale` e o Android recria sozinho os apps abertos, sem reiniciar o aparelho. Para recompilar: `recursos\fundos\compilar.ps1 -Fontes AplicarIdioma`.

**A ordem importa.** O idioma vem depois do papel de parede e dos widgets, porque a troca de idioma recria o launcher.

**Testado em 21/12/2026** no tablet real: com o aparelho em inglês, a abertura seguinte trocou para `pt-BR` (registro `idioma do aparelho: pedido=pt-BR,en-US resposta='ok idioma=pt-BR,en-US'`, `persist.sys.locale=pt-BR`, tela inicial com "Seg., 21 de dez.", Configurações em português). Também funcionou na primeira abertura de aparelhos novos (22/12/2026). **Não testado:** o celular, depois de "Restaurar aparelho" e o que muda nos textos do EqM Móvel (o app já é em português).

## Digitar pelo teclado do PC (a partir da 1.4.0)

Na primeira abertura de cada aparelho (e de novo depois de "Restaurar aparelho") o `Iniciar.ps1` prepara a digitação pelo teclado do PC (`Set-DigitacaoPeloPC`, em `lib.ps1`). A marca é `home\teclado-<AVD>.ok`, gravada só se o Android confirmou tudo; quem mudar isso depois, no Android, não o vê desfeito. Num aparelho que já existia, acontece uma vez, na primeira abertura depois da atualização. São três coisas:

- **Sem a caneta** (`settings put secure stylus_handwriting_enabled 0`): a tela sensível do emulador se declara também como caneta. O Gboard baixa um modelo de escrita à mão e, na primeira digitação depois disso, abre o tutorial "Teste a stylus" e troca o teclado por uma barra de botões na lateral. Para reproduzir é preciso esperar esse download (uns 2 minutos); `pm clear` no Gboard o apaga e esconde o problema.
- **Sem o teclado na tela** (`settings put secure show_ime_with_hard_keyboard 0`). Para trazê-lo de volta: num campo de texto, o ícone de teclado no canto de baixo e "Usar teclado na tela".
- **Acentos, cedilha e pontuação**, explicados a seguir.

**Por que os acentos se perdiam.** O emulador recebe do Windows a letra já pronta ("ã") e procura no mapa de teclas dele com qual tecla do aparelho enviá-la. O mapa de fábrica não tem as letras acentuadas do português e as descarta. Além disso, com o Android em português, o layout escolhido sozinho para o teclado físico é o ABNT2, mas o emulador envia as teclas nas posições do teclado americano: `;` virava `ç`, `/` virava `;`, `?` virava `:`.

**Como ficou** (`recursos\teclado`, instalado em `{app}\teclado`): dois mapas que se completam. `emulador.kcm` vai na opção `-charmap` do emulador e envia cada letra acentuada como Alt + uma tecla; `teclado.apk` instala no Android um layout físico (`apk\res\raw\informa.kcm`) que transforma Alt + tecla de volta na letra e usa as posições americanas para o resto. O `aplicar-teclado.jar` (`AplicarTeclado.java`, rodado com `app_process` como o do idioma) escolhe esse layout. O `.apk` só tem dados, sem código, sem tela e sem permissões. Nada fica rodando no PC nem captura o teclado do Windows. Os dois mapas têm de combinar tecla a tecla: `testes\teclado.testes.ps1` confere. Para recompilar o `.apk` e o `.jar`: `recursos\teclado\compilar.ps1`.

**Armadilhas:**

- **O layout vem depois do idioma.** O Android guarda a escolha por teclado físico e por idioma do teclado na tela: aplicada antes da troca para o português, ela não valia para o português.
- **Com `-charmap` apontando para um arquivo que não existe ou inválido, o emulador não abre.** Por isso `Get-MapaDeTeclas` só passa a opção se o arquivo existir, e entre aspas (pasta de usuário com espaço).
- **Mudar as opções do emulador invalida o boot rápido:** a primeira abertura depois da atualização para a 1.4.0 é completa (25 s aqui); da segunda em diante volta ao normal (4 s).
- **`QtRawKeyboardInput` não serve:** com essa opção do emulador, `ç` e as teclas de acento nem chegam ao Android.
- **Fechar o emulador logo depois de instalar um app pode perdê-lo,** se o boot rápido não carregar na volta: o Android ainda não tinha gravado no disco. O preparo termina com `sync` por isso.
- **Teste de digitação lido pelo `uiautomator`:** quando o texto tem aspas, o atributo vem entre apóstrofos (`text='...'`).

**Testado em 22/12/2026** no tablet, em aparelho criado do zero e em reaberturas (completa e rápida), com teclas reais do Windows em layout ABNT2, num campo de texto das Configurações, e na atualização de uma instalação real da 1.3.0 para a 1.4.0 (o registro mostra o layout aplicado): `açãõéáâêôàü`, `ÇÃÉ ABab 10`, `.,;/?:@!"()-_=+` e `[]{}\|'*&%$#<>`. Depois do preparo, o traço de caneta que abria a barra lateral num aparelho sem o ajuste não a abre mais. Setas, Home, End, Delete, Esc e teclado numérico chegam iguais ao mapa de fábrica, inclusive nos defeitos dele: a vírgula do numérico chega como ponto, e as setas chegam giradas no tablet. **Não testado:** o celular, digitar dentro do EqM Móvel e do AppSI, outros layouts de teclado do Windows (US-Internacional), letras com AltGr (`ª`, `º`, `§`) e PC fraco.

## Animações: as dos apps ligadas, as de janela desligadas (a partir da 1.4.4)

O Android tem três escalas de animação (`settings get global <nome>`; 1 é o padrão e 0 desliga), e o pacote trata duas delas de um jeito e a terceira de outro:

| Escala | Valor | O que controla |
|---|---|---|
| `window_animation_scale` | 0 | Abrir e fechar janelas |
| `transition_animation_scale` | 0 | Trocar de tela |
| `animator_duration_scale` | 1 | As animações dentro dos apps |

**Por que mudou.** Até a 1.4.3 as três iam a 0 na primeira abertura, com a ideia de que isso não mudava nada nos apps. Mudava: a biblioteca Lottie, que o EqM Móvel usa na seta da carga e da sincronização, lê `animator_duration_scale` e, com 0, não toca as animações em repetição e mostra só o último quadro. A seta aparecia parada, e parecia defeito do app. Num aparelho real acontece o mesmo se a pessoa desligar as animações do Android, e ali é o certo.

**Como** (`Set-AnimacaoDosApps`, em `lib.ps1`): um passo próprio, com a marca `home\animacao-apps-<AVD>.ok`, gravada só se o Android confirmou. É separado do ajuste das janelas (marca `animacoes-<AVD>.ok`) para chegar também a quem já usava o pacote: num aparelho que já existia, acontece uma vez, na primeira abertura depois da atualização. Quem desligar as animações depois, no Android, não vê isso desfeito.

**Testado em 29/12/2026** no tablet real: com a escala em 1, posta à mão pelo adb, a seta do EqM Móvel 2025.4.22.747 voltou a se mexer (visto pelo usuário), e a função respondeu certo no mesmo aparelho. A abertura inteira foi simulada com o `Iniciar.ps1` de verdade e um emulador e um adb de mentira: o aparelho que já existia e o novo terminam com as escalas em 0, 0 e 1; quem desligou as animações depois não vê a mudança desfeita; e a 1.4.3, no mesmo teste, termina em 0, 0 e 0. **Não testado:** essa abertura com o emulador de verdade, o celular e quanto as animações dos apps pesam num PC fraco. Testes da lógica em `testes\animacoes.testes.ps1`.

## Fileira de botões acima da janela (a partir da 1.3.0)

O `Barra.ps1` põe sete botões pequenos acima da janela do emulador, alinhados à direita. Da direita para a esquerda: **X** (fecha o emulador), **tela cheia** (seção própria), **engrenagem** (configurações do emulador), **resolução** (seção própria), **câmera** (print, seção própria), **girar** (seção própria) e **carga** (seção própria). A barra lateral do emulador (imagem com ligar, volume, câmera, rotação, voltar, início e "...") fica sempre escondida; o botão que a mostrava e a opção da tela Aparência foram retirados, e a preferência `EsconderBarra` do `home\painel.json` é ignorada.

**Visual.** Cada botão é uma janela com transparência por pixel (borda arredondada suave). O fundo é da cor da moldura da janela, lida ao vivo (a cada ~1 s, por `PrintWindow` só da janela do emulador, no topo dela, na coluna de cada botão; acompanha o degradê e a troca de skin), e o ícone é branco ou preto, o que contrastar mais (luminância 0,179, o ponto em que os dois contrastam igual). Com o mouse em cima o fundo clareia 16% (ou escurece, em moldura clara), e o X fica vermelho como o de qualquer janela. Os ícones ficam um pouco apagados em repouso.

**Engrenagem.** Abre as "Extended Controls", que é o botão "..." no pé da barra lateral. O emulador não tem comando para isso (`adb emu` não cobre), então o clique é mandado por mensagem (`WM_LBUTTONDOWN` e `WM_LBUTTONUP`) à janela da barra, que continua escondida, no meio dela e a 26 px do fim (na escala da tela). Uma janela escondida recebe a mensagem do mesmo jeito. Se a barra mudar de layout numa versão futura do emulador, esse ponto é o que precisa ser reconferido (`Open-ConfiguracoesDoEmulador`).

**X.** Fecha pelo console (`adb emu kill`), que guarda o estado do aparelho para o boot rápido, como o fechar da janela; leva uns 20 s. Não pede confirmação. O `Barra.ps1` termina sozinho quando os processos saem.

**Sem botão de mudo.** Houve um na primeira versão desta fileira e foi retirado: o emulador abre com `-no-audio` (para economizar processamento), então nada sai pelas caixas do PC de qualquer jeito e o botão só silenciava o que o Android enxerga, sem mudar o que a pessoa ouve. Se a abertura um dia passar a ter som, o jeito que funcionou foi mandar a tecla `KEYCODE_VOLUME_MUTE` (164) por `adb shell input keyevent` e ler o estado no volume de mídia (`cmd media_session volume --stream 3 --get`, que vale 0 no mudo); `cmd media_session volume --set` não teve efeito.

**Testado em 21/12/2026** no tablet real, disparando o clique de cada botão pelo próprio código dele (o app do Claude cobria os botões na tela): engrenagem abre as Extended Controls com o aparelho deitado e em pé (barra escondida), girar vai e volta, X fecha o emulador em 21 s e o `Barra.ps1` termina sozinho, e a reabertura completa trouxe os botões. **Não testado:** o clique do mouse de verdade em cada um, o celular, e a engrenagem em outra escala de tela (o ponto do "..." usa 26 px vezes a escala).

## Botão de print: copiar a tela para a área de transferência (a partir da 1.3.0)

Um botão de câmera fica na fileira de botões acima da janela do emulador (ver "Fileira de botões"). Um clique copia a tela do aparelho para a área de transferência (Ctrl+V cola em e-mail, Teams, Word). O botão fica com um visto verde por 1,6 s quando deu certo e com um X vermelho quando não deu, e o motivo aparece ao passar o mouse. O painel não tem o botão porque ele se fecha sozinho quando o emulador abre. **Cada print sobrescreve o que estava na área de transferência.**

**Como:** `Copy-PrintDoAparelho` (em `lib.ps1`) roda `adb exec-out screencap -p`, lê o PNG da saída padrão por `Process` (o PowerShell não lê binário de um comando), confere o cabeçalho PNG e usa `Clipboard.SetDataObject(bitmap, copy = $true)` para a imagem continuar lá depois que o processo terminar. A imagem é só a tela do Android, no tamanho real do aparelho (1280x800 no tablet, 720x1600 no celular, ou a resolução escolhida no botão), sem moldura nem barra lateral, e não deixa arquivo. O `Barra.ps1`, que já cuidava da barra lateral e do botão do painel na moldura, passou a rodar em toda abertura (antes só com a barra escondida ou com moldura). Cada print vai para o registro: `print da tela: ok=True 1280x800`.

**Testado em 21/12/2026** no tablet real: clique de verdade no botão (mensagem direta à janela dele), imagem de 1280x800 na área de transferência com a tela certa, visto verde depois do clique, só o botão de print com a barra lateral visível, e as falhas (emulador fechado: "O emulador não está aberto ou ainda está iniciando."; fora de thread STA). **Não testado:** o celular, mover, girar ou minimizar a janela com o botão, vários monitores com escalas diferentes e o botão com o emulador recém-aberto (antes do fim do boot). Não há atalho de teclado.

## Botão de resolução: trocar o tamanho da tela sem reiniciar (a partir da 1.5.0)

O botão entre a câmera e a engrenagem mostra a resolução de agora (por exemplo `1280x800`). O clique abre uma lista com as opções do aparelho; escolher uma troca a resolução e a densidade juntas, com o emulador aberto, em pouco mais de um segundo. A escolha fica guardada por aparelho e volta na próxima abertura; no tablet, é a partir dela que o texto fica nítido na resolução nova (abaixo). "Restaurar aparelho" volta ao padrão.

| Aparelho | Resolução e densidade | Tela em dp | Textos e botões |
|---|---|---|---|
| Tablet | 960x600 a 160 | 960x600 | 100% |
| Tablet | **1280x800 a 213 (padrão)** | 962x601 | 100% |
| Tablet | 1600x1000 a 240 | 1067x667 | 90% |
| Tablet | 1920x1200 a 240 | 1280x800 | 75% |
| Celular | 540x1200 a 240 | 360x800 | 100% |
| Celular | **720x1600 a 320 (padrão)** | 360x800 | 100% |
| Celular | 900x2000 a 360 | 400x889 | 90% |
| Celular | 1080x2400 a 360 | 480x1067 | 75% |

**As opções ficam em `Telas`, dentro de cada aparelho em `$Cfg.Avds`** (`config.ps1`); o padrão entra na lista sozinho. **Toda opção tem a proporção exata do aparelho** (16:10 no tablet, 9:20 no celular) e por isso preenche a tela; com outra proporção o Android deixa bordas pretas, como as de 900x600 e 1920x1080 no tablet, que estavam na primeira versão. A densidade, que é o "Tamanho da exibição" das configurações do Android, vai junto porque é ela que decide quanto cabe na tela: Full HD com os textos no tamanho de sempre não mostraria nada a mais (foi assim na primeira versão, com 280, 320 e 420). Ela também decide o layout: no tablet o lado menor precisa ter 600 dp ou mais, senão os apps passam ao layout de celular; no celular, menos de 600 dp. Por isso 960x600 não pode ter textos maiores que o padrão. O teste `resolucao` confere essas regras em toda opção.

**Quem ajusta o "Tamanho da exibição" à mão** fica com o ajuste, também depois de fechar, abrir e trocar de moldura, até escolher outra resolução no botão. Para isso a abertura decide só pela medida se há o que corrigir. O Android leva alguns segundos para gravar o ajuste no disco: quem o muda, fecha na hora e troca de moldura (o que faz um boot completo) o perde, e volta a densidade da lista.

**Como:** `wm size` e `wm density`, por adb. Na hora da troca o painel do emulador e a janela não mudam: o Android desenha na resolução nova e a encaixa no painel, o que muda o que o app enxerga e o tamanho do print, mas embaça o texto quando a resolução é maior que a do painel. O `Barra.ps1` manda o comando sem esperar por ele (o botão mostra "..." e depois o visto ou o X) e só guarda a escolha, em `home\telas.json`, se o Android confirmou. Na abertura o `Iniciar.ps1` confere e reaplica (`Set-TelaDoAparelho`). A lógica está em `resolucao-logica.ps1` e a lista em `resolucao-janela.ps1`, compilada só no primeiro clique.

**Texto nítido ao reabrir (só no tablet).** O tablet abre já com o painel na resolução escolhida: `Get-AvdNaTela` troca a medida e a densidade do aparelho, e com elas o `config.ini` e o `layout` da moldura, que é desenhada nas mesmas proporções. Preço: a primeira abertura depois de cada troca é um boot completo (26 a 33 s nesta máquina; as seguintes voltam ao boot rápido, 7 s). A lista avisa no rodapé: "Texto nítido ao reabrir o emulador." A janela mantém o tamanho de sempre, só crescendo o que for preciso para não ficar abaixo de 62,5% do painel (`Get-LadoDaJanela`): em 1920x1200 num monitor a 100% ela abre com 1320x870, contra 1057x697 em 1280x800. Medido na tela de Configurações em 1920x1200, com a nitidez do próprio Android como 100%: num monitor a 125% a janela passou de 68% para 97%.

**O celular fica de fora** (`Test-PainelAcompanhaTela`), porque ficou pior: o emulador reduz o painel para a janela sem filtro, e abaixo de uns 50% ele pula pixels e os traços saem falhados. O tablet nunca cai tanto; a janela do celular é estreita, e um painel de 1080x2400 cairia a uns 45%. Medido em 1080x2400: nitidez de 75% com o painel na resolução escolhida contra 87% com o de fábrica, e o dobro de erro em relação à imagem ideal.

**Armadilhas deste recurso:**
- **O `wm size` quer a medida na posição natural do painel, e ela muda com a moldura:** com moldura o tablet é declarado em pé (800x1280), sem moldura, deitado (1280x800). Quem decide a ordem é o próprio aparelho, no comando. A medida guardada pelo Android sobrevive à troca de moldura e fica virada, com a tela pequena no meio da janela; por isso `Test-TelaAplicada` compara também a posição, e a abertura corrige.
- **A barrinha "Tamanho da exibição" engana em todas as resoluções fora da padrão:** ela só conhece os passos calculados sobre a densidade de fábrica do aparelho (213 no tablet), e qualquer outro valor aparece como um passo a mais, na ponta direita ("maior"), mesmo quando os textos estão menores.
- **O app aberto pode recarregar a tela**, porque a densidade muda (a lista avisa no rodapé). Não foi testado com o EqM Móvel no meio de um preenchimento.

**Testes.** `testes\resolucao.testes.ps1` (49 casos, só lógica), `testes\medida.testes.ps1` (o `config.ini` e a moldura em cada resolução), `testes\resolucao.janela.testes.ps1` (20 casos, desenha a lista; `-Saida <pasta>` grava as imagens) e o de toque, que precisa do emulador aberto e **move o mouse** por um minuto a um minuto e meio:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -STA -File testes\toque.testes.ps1 -Raiz <pasta da instalação>
```

Ele troca cada resolução clicando no botão, confere que o Android trocou e que a escolha foi guardada, e então aperta o botão do mouse em cinco pontos, com o aparelho deitado e em pé. Com a "localização do ponteiro" do Android ligada, a cruz que o Android desenha tem de passar por baixo do ponteiro (na foto da janela) e a posição recebida tem de ser a do ponto clicado (no print). `-Telas 1600x1000` roda só algumas, útil para conferir depois de fechar e abrir de novo. **Resultado em 29/12/2026:** tablet e celular, com moldura, passaram nas quatro resoluções, deitado e em pé (desvio de até 3,3 px da janela), sem borda preta em nenhuma (medido na imagem do próprio emulador); 1600x1000 no tablet e 900x2000 no celular passaram também depois de fechar e abrir pelo boot rápido. Com o tablet aberto na resolução escolhida, passaram de novo as quatro, em monitor a 100% e a 125%, e sem moldura 1920x1200 e 960x600. "Restaurar aparelho" foi conferido num tablet descartável aberto em outra resolução: voltou a 1280x800 a 213 e esqueceu a escolha.

**Não testado:** com o EqM Móvel aberto, em PC fraco e em monitor pequeno (1366x768).

## Botão de tela cheia (a partir da 1.5.0)

O botão ao lado do X faz o aparelho ocupar o monitor inteiro em que a janela está, por cima da barra de tarefas. **A moldura aparece inteira**, porque os botões de ação (voltar, início, recentes e painel) estão nela, e todos funcionam. O resto do monitor fica preto: 141 px de cada lado com o tablet deitado num de 1920x1080, e bem mais com o celular em pé. A tela do Android fica com 1491x932 nesse caso; a primeira versão escondia a moldura e chegava a 1728x1080, mas sem os botões. Sem moldura (opção da tela Aparência) não há botões na borda, e quem ocupa o monitor é a tela do Android, sem a barra de título. Os botões da fileira ficam à vista por 4 segundos e somem; **voltam quando o mouse encosta no topo do monitor**, e o mesmo botão sai da tela cheia, com a janela de volta para onde estava. Girar e trocar a resolução funcionam lá dentro. O X não aparece em tela cheia, para ninguém fechar o emulador querendo só voltar. Se a pessoa abre ou usa outro programa no mesmo monitor, ele passa à frente; um clique no emulador volta a cobrir tudo. Em outro monitor, nada muda.

**Como:** o emulador não tem esse modo. O `Barra.ps1` amplia a janela até ela encostar nas bordas do monitor e põe uma janela preta do tamanho dele por trás; a área clicável do botão do painel acompanha. Sem moldura, quem encosta é a tela do Android: a barra de título e as bordas ficam para fora e são recortadas (`SetWindowRgn`, refeito a cada volta do laço, porque o emulador desfaz). As contas estão em `telacheia-logica.ps1`, sem janela. A imagem é ampliada pelo emulador a partir do painel; no tablet, com 1920x1200 escolhido e o emulador reaberto, o painel tem mais pontos que a tela cheia num monitor Full HD.

**Armadilhas deste recurso:**
- **Com monitores de escalas diferentes, a conta tem de ser em pixels de verdade.** O `Barra.ps1` recebe do Windows coordenadas convertidas, e a conversão é canto a canto: a janela ampliada passa da borda, o canto que cai no monitor vizinho é convertido na escala dele, e ela saía 15 px mais larga e até 250 px mais alta. Por isso as funções `...Real` da `InForma.Janelas`. O recorte também é sempre em pixels de verdade.
- **Uma janela nossa que já nasce num monitor com outra escala não o cobre inteiro:** o Windows não converte a medida dela. A janela preta é criada no monitor principal e depois levada para o lugar.
- **Se o emulador abre com o aparelho já girado, ele ignora o primeiro pedido de tamanho** e deixa o conteúdo pequeno no canto de uma janela grande; só atende o segundo, e se for de outro tamanho. `Get-PassoDaTelaCheia` compara a janela com a filha `subWin`, em que ele desenha o Android, e pede de novo.
- **Uma janela que foi para trás de outro programa pode não voltar para a frente**, e o `SetWindowPos` com `HWND_TOPMOST` ainda responde que deu certo. Acontece quando ela tem outra janela sua (a dica de um botão, as auxiliares ocultas do emulador) que continua marcada como "sempre na frente": o Windows entende que não há o que mudar. Por isso o emulador não voltava a cobrir a barra de tarefas, que ficava sobre os botões da moldura, e o botão de sair, depois de mostrar a dica, ficava preso atrás do fundo preto e o clique se perdia. Com `SWP_NOOWNERZORDER` muda (`ColocarAcima` e `Empilhar`).
- **O fundo preto também foi visto passando à frente do próprio emulador** por uma fração de segundo, logo depois de abrir. Pode ter a mesma causa, mas isso não foi provado; ficaram as duas defesas: a `FundoPreto` recusa em `WM_WINDOWPOSCHANGING` toda mudança de ordem que não venha do `Empilhar`, e o laço confere a ordem a cada volta e a refaz.
- **As configurações do emulador (engrenagem) são uma janela independente do mesmo processo.** Tratadas como parte do aparelho, abriam escondidas atrás dele em PC de um monitor só; com dois, o emulador as abre no outro e o defeito não aparece. O `OutroPrograma` agora as conta como outro programa.

**Testes.** `testes\telacheia.testes.ps1` (13 casos, só lógica) e o de toque com `-TelaCheia`, que entra e sai pelo botão, confere que a moldura ocupa o monitor, repete os cinco pontos em cada resolução, clica nos botões da moldura (a tecla de cada um tem de chegar ao Android), abre as configurações do emulador e põe outro programa na frente, para ver o emulador voltar a cobrir a barra de tarefas com o botão de sair à vista. **Resultado em 30/12/2026:** tablet e celular com moldura, nas quatro resoluções, deitado e em pé, em monitor de 1920x1080 a 100% e de 1920x1200 a 125% (o Android recebe o toque a até 3 px do ponto clicado), e o tablet sem moldura em 1920x1200. É preciso não mexer no mouse enquanto ele roda: dois cliques se perderam assim numa rodada. Conferidos também: minimizar e restaurar, e fechar o emulador em tela cheia.

**Não testado:** PC com um monitor só, PC fraco e começar o passeio pelos botões a partir dela.

## Botão de girar o aparelho (a partir da 1.3.0)

Um botão da fileira, à esquerda do de câmera, põe o aparelho em pé (vertical) ou deitado (horizontal). O ícone mostra o destino: um aparelho em pé com uma seta de giro quando ele está deitado, e um aparelho deitado quando ele está em pé; a dica ao passar o mouse diz o mesmo em palavras. A janela gira junto com o aparelho. Se não der, o botão mostra o X e o motivo vira dica.

**Como:** `Set-OrientacaoDoAparelho` (em `lib.ps1`) lê a posição do Android (`dumpsys window displays`, `mDisplayRotation`) e manda `adb emu rotate` só as vezes que faltam. O console do emulador só tem esse passo, numa ordem fixa (90 → 0 → 270 → 180 → 90): de deitado para em pé é um passo, de em pé para deitado são três (a tela do tablet e a do celular são declaradas em retrato, então 0 é em pé e 90 é deitado). A função espera o Android confirmar a posição (até 6 s) e não faz nada se já estiver nela.

**A janela não passa do monitor.** Em pé o tablet fica bem mais alto (cerca de 1030 px contra 700), e num monitor de 1080p ele passaria da borda de baixo e deixaria os botões, que ficam acima da janela, fora da tela. Sempre que a orientação da janela muda (pelo meu botão ou pelo de girar da barra lateral do emulador) o `Barra.ps1` espera o emulador terminar de redimensionar e chama `Set-JanelaNaTela`: se a janela, mais o espaço dos botões em cima (40 px), não couber na área útil do monitor onde ela está (sem a barra de tarefas), reduz na mesma proporção (o emulador exige a proporção da tela) e depois a puxa para dentro dos quatro lados. Só reduz, nunca amplia, e não mexe em janela que já cabe. Cada ajuste vai para o registro (`janela ajustada ao monitor: ...`). O emulador perde uns 2 px de tamanho a cada giro (arredondamento dele, visto em quatro giros seguidos); não corrigi.

**Testado em 21/12/2026** no tablet real: giro nos dois sentidos pelo script (0 ↔ 90, e o pedido repetido não faz nada), quatro giros seguidos com a janela sempre dentro da área útil (monitor de 1920x1032), e o ajuste com um monitor simulado de 1000x900 (a janela em pé reduziu de 673x1022 para 563x854 e subiu para dar espaço aos botões), ícones nos dois estados conferidos no bitmap. **Não testado:** o clique no botão de verdade (o app do Claude cobria a região na hora do teste), o celular, um segundo monitor com escala diferente e girar com a janela minimizada.

## Botão de carga: aplicar um backup ou banco pronto no EqM Móvel (a partir da 1.4.0)

O último botão da fileira (uma pasta com folhas e uma seta para baixo, à esquerda do de girar) coloca no EqM Móvel do aparelho uma carga que já existe, sem servidor e sem Carga Inicial. O caminho para a pessoa:

1. **Qual app.** Procura os pacotes `com.informa.eqmmovel` e `com.informa.eqmmovel.<cliente>`. Nenhum: abre uma janela com o botão **Escolher o .apk**, instala o arquivo escolhido (`adb install -t`, que aceita também o `.apk` de depuração) e segue para o passo 2. Mais de um: pergunta qual, mostrando o nome e a versão.
2. **Qual arquivo**, no seletor do Windows: o **`.zip`** de backup que o próprio app gera, ou o **`.db`** solto. Com o `.db`, a pasta `Anexos` ao lado dele vai junto; se não houver, pergunta se a pessoa quer apontar uma ou aplicar só o banco.
3. **Substituir?** Só pergunta se o app já tem banco ou anexos.
4. Copia, fecha o app se estiver aberto, troca e abre o app escolhido.

**Como.** O clique abre o `Carga.ps1` num processo à parte (o laço do `Barra.ps1` não pode esperar uma cópia); a lógica sem janela está no `carga-logica.ps1`. O destino é `/sdcard/Android/data/<app>/files`, que o adb alcança sem root. A carga nova sobe inteira para `.carga-nova`, na mesma pasta, e é conferida (tamanho do banco e número de anexos). Só então o app é fechado e a troca é feita, apagando e renomeando: uma falha na cópia não toca no que está no aparelho. Junto com o banco antigo saem o `-wal`, o `-shm` e o `-journal` dele. **Se a carga nova não tem anexos, os do aparelho ficam.**

**O caminho dos anexos é ajustado para o app escolhido.** O banco guarda o caminho completo de cada foto, com o nome do app em que ela foi tirada (`/storage/emulated/0/Android/data/com.informa.eqmmovel.<cliente>/files/Anexos/...`). Numa carga de outro cliente, o app procuraria as fotos na pasta errada. Antes do envio, o `carga-logica.ps1` troca na tabela `ANEXO` a parte do caminho que aponta para outro app; o que já aponta para o app de destino, ou está fora de `files/Anexos`, fica igual. Isso é feito **numa cópia temporária: o arquivo escolhido nunca é alterado**. O SQLite usado é o do próprio Windows 10 e 11 (`winsqlite3.dll`). Se o ajuste falhar, a carga é aplicada assim mesmo e uma mensagem avisa que as fotos podem não abrir. O registro mostra `caminhos_ajustados=N`.

**A senha do `.zip`** é o último bloco do nome (`eqmmovel_backup_<data>_<hora>_<origem>_<id do aparelho>.zip`); o ` (1)` que o navegador acrescenta é ignorado. Arquivo renomeado não abre, e a mensagem explica. O registro não leva o nome do arquivo, porque ele contém a senha.

**Armadilhas deste recurso:**
- **O zip é AES-256 (formato WinZip), que nem o Windows nem o .NET Framework abrem.** O `carga-logica.ps1` lê o formato em C#, em vez de embutir um 7-Zip no pacote. O HMAC de cada arquivo é conferido, então backup cortado ou danificado é recusado em vez de virar um banco corrompido.
- **O app recém-instalado não tem a pasta `files`, e abri-lo não basta para criá-la** (esperei 40 s na tela de Carga Inicial). O adb a cria; na abertura seguinte o Android passa a pasta para o app.
- **Para abrir o app o script usa `am start`** com a tela que o `cmd package resolve-activity` devolve, e não o `monkey`, que tem fama de mexer na rotação automática (não conferido aqui).
- **`run-as` não serve para conferir a permissão de escrita:** o Android nega a ele o armazenamento externo mesmo quando o app consegue.

**Limitações conhecidas:**
- A versão do banco não é conferida: quem trata disso é o app, que migra um banco mais antigo ao abrir.

**Testado em 22/12/2026** num tablet descartável, com o EqM Móvel 2025.4 (o APK Android 16) e um segundo app, de outro cliente, disparando o botão com clique real do mouse: nenhum app instalado (cancelar, desistir no seletor, arquivo que não é `.apk`, e instalar um `.apk` numa pasta com acento e seguir até a carga aplicada); `.db` com `Anexos` em app nunca aberto; escolha entre os dois apps; `.zip` com senha, inclusive com ` (1)` no nome; responder Não e Sim à substituição; só o banco, com outro nome e em pasta com acento; `.zip` de 128 MB com 85 anexos (menos de 20 s); `.zip` renomeado; e arquivo que não é banco. O app de produção abriu com a equipe de cada carga e gravou no banco (migrou o schema). O leitor de zip abriu 11 backups reais. **Ajuste do caminho**, testado no mesmo dia: um `.db` com 8 fotos e um `.zip` com 5, cada um do app de um cliente, aplicados no EqM Móvel padrão; depois da carga, todos os caminhos do banco do aparelho apontavam para arquivos que existem lá, e o `.db` original ficou idêntico. **Não testado:** ver a foto aberta na tela do app, o celular, entrar no app com usuário e senha, tirar uma foto depois da carga, escolher a pasta `Anexos` à mão e PC fraco.

## Enviar arquivos para o aparelho: arrastar para a janela (já funciona, sem código nosso)

O emulador do Google aceita arquivo arrastado do Windows para a janela dele: o arquivo cai em `/sdcard/Download` e aparece no app Arquivos (Downloads). Imagens entram também no índice de mídia (galeria). Não existe pasta compartilhada com o Windows; o disco do aparelho é uma imagem à parte. Para script, o equivalente é `adb push <arquivo> /sdcard/Download/`.

**Testado em 21/12/2026** no tablet real, com a barra lateral escondida: um `.txt`, e um `.png` com espaço e acento no nome (soltos no meio da tela), e o mesmo `.png` solto na moldura (borda esquerda). Os três chegaram em menos de 1 s, com o mesmo hash do PC, e apareceram no app Arquivos. Como não dá para arrastar com o mouse daqui, o teste foi um script que faz um arrastar e soltar do Windows (`DoDragDrop`, janelinha de origem com o botão do mouse apertado, cursor levado até a janela do emulador e solto), validado antes soltando numa janela de teste própria. **O Windows mostra "soltura não aceita" mesmo com o arquivo copiado** (o emulador responde com efeito nenhum e copia assim mesmo), e o emulador não mostra confirmação na tela do PC. **Não testado:** soltar um `.apk` (a documentação do emulador diz que instala o app), o celular e o arrastar feito com o mouse de verdade. Duas tentativas do teste falharam por a janela do Claude estar na frente do emulador na hora da soltura (a segunda, por suspeita; o ponto onde se solta tem de ser da janela do emulador).

## Apresentação: boas-vindas, novidades e passeio pelos botões (a partir da 1.3.0)

Na primeira instalação, uma janela de boas-vindas explica o emulador enquanto o Android liga (a pessoa lê em vez de esperar). A cada versão nova, a mesma janela mostra só as novidades. Nos dois casos, a última página oferece um **passeio pelos botões**: balões que apontam, um por vez, para os botões de verdade acima da janela do emulador, com um anel que pulsa em volta do botão. Não há como repeti-la a pedido: o botão **Ver apresentação** do painel, que fazia isso até a 1.4.1, hoje abre os vídeos do site (ver "Painel de controle").

**Quem vê o quê** (`Get-PlanoDaApresentacao`, em `apresentacao-logica.ps1`). O estado fica em `home\apresentacao.json` (`UltimaVersaoVista` e `BaloesPendentes`).

- **Instalação nova** (sem estado, sem marca de aparelho): modo *Completa*, tudo até a versão instalada, na ordem do arquivo.
- **Atualização:** modo *Novidades*, só os passos com `desde` maior que a última versão vista, com um resumo na primeira página. A última versão vista vem, nesta ordem, do estado, de `home\versao-anterior.txt` (o instalador anota a versão que estava instalada antes de copiar os arquivos novos) ou, para quem já usava o pacote antes da apresentação existir (marca `animacoes-*.ok`), da 1.2.0.
- **Versão nova sem novidade visível:** nada aparece e a versão é gravada em silêncio.
- **Passeio pendente** (o emulador fechou no meio dele): modo *Passeio*, recomeça direto, sem janela, até a pessoa concluir ou pular. Não há limite de tentativas.

**Quando o estado é gravado.** Ao ABRIR a apresentação, não ao terminar: fechar a janela no meio não a faz voltar toda vez. A exceção é cancelar a abertura do aparelho pelo "x" da tela de carregando antes de a pessoa ler: o `Iniciar.ps1` fecha a janela e desfaz a gravação (`Stop-Apresentacao`), e na próxima vez a pessoa vê tudo.

**Como as peças conversam.**

1. O `Iniciar.ps1` abre o `Apresentacao.ps1` (oculto, sem esperar por ele) logo depois de iniciar o emulador. A tela de carregando vai para o canto da tela quando há janela de apresentação.
2. Se a pessoa aceita o passeio, o `Apresentacao.ps1` grava `home\passeio.sinal` (os ids dos balões; vale 30 minutos) e sai.
3. O `Barra.ps1`, que já roda em toda abertura, olha o recado a cada segundo. Ele só começa o passeio depois que `home\iniciando.flag` some (o `Iniciar.ps1` a deixa enquanto a tela de carregando existe; marca com mais de 10 minutos é de uma abertura que morreu e não vale). Concluir ou pular dispensa o passeio para sempre; fechar o emulador no meio o deixa pendente.
4. Um passo cujo alvo não existe na hora é descartado e o passeio segue. Os dois balões da moldura (`moldura-navegacao` e `moldura-painel`) só existem com moldura: na skin "sem moldura" não há botão do painel nem faixa de navegação desenhada, e o passeio os pula.

**Como editar o conteúdo:** `recursos\apresentacao\passos.json`, `{ "esquema": 1, "passos": [ ... ] }`. Cada passo tem `id` (minúsculas e hífens, único), `desde` (a versão do pacote em que entrou), `tipo` (`janela` ou `balao`), `alvo` (só balão: `btn-carga`, `btn-girar`, `btn-print`, `btn-tela` (resolução), `btn-config`, `btn-cheia` (tela cheia), `btn-fechar`, `moldura-navegacao`, `moldura-painel` (o botão ▦ da moldura, que abre o painel), `canto-da-janela` (a quina de baixo à direita, onde se segura para redimensionar) ou `janela-emulador`), `titulo` (até 48 caracteres), `texto` (até 260, numa linha só: a janela quebra sozinha) e, se a página mostra um vídeo, `video` (só janela; abaixo). A ordem do arquivo é a ordem das páginas e dos balões; os balões andam pela tela, então a ordem dos balões vale sempre, e a das novidades é por versão. Para uma versão com novidade visível, acrescente passos com `desde` igual à versão nova. Quando a atualização traz um balão só, a página final fala em "o botão novo", no singular. **Os textos já saíram na 1.3.0 e na 1.4.0, mas a aprovação deles não está registrada;** o da 1.4.1 (`tela-inicial-limpa`) foi aprovado pelo usuário em 22/12/2026, e os da 1.4.2 (`videos-de-apresentacao` e o novo final do balão `abrir-o-painel`), em 24/12/2026, os da 1.4.3 (`boot-completo` e `toque-com-o-mouse`), em 29/12/2026, e o da 1.4.4 (`animacoes-dos-apps`), também em 29/12/2026. Os da 1.5.0 e o vídeo foram aprovados em 30/12/2026. O mesmo passo serve a quem instala e a quem atualiza, então escreva como o recurso funciona, e não o que mudou (ver "Como publicar uma versão nova").

**Vídeo numa página (a partir da 1.5.0).** `"video": "botoes"` põe ao lado do texto a imagem `recursos\apresentacao\botoes.jpg` com um botão de tocar. O clique abre o `botoes.mp4`, da mesma pasta, numa janela à parte, por cima da apresentação: vai no instalador e não precisa de internet. Clique ou Espaço pausa, Esc ou o X fecha, e ela se fecha sozinha no fim, na mesma página. Quem toca é o `MediaElement` do WPF (`apresentacao-video.ps1`), carregado só no clique, para quem não vê o vídeo não pagar a memória dele. Ele depende do Windows Media Player: se não tocar em 10 s (Windows "N", arquivo estragado), abre o vídeo de mesmo nome do site no navegador, então **o arquivo tem de existir também em `docs\videos`**. A versão do app é menor que a do site (720p, 1,9 MB; o comando está em `videos\README.md`). A imagem tem 224x126 a 96 DPI: com 240x135 a janela ficava 8 px mais alta do que cabe num notebook de 1280x720 a 150%.

**Conferência no build.** O `build.ps1` confere o arquivo antes de compilar (`Test-ConteudoDaApresentacao`). É **erro** (o build para): id vazio, repetido ou fora do padrão, `desde` ilegível ou MAIOR que a versão do pacote (o passo nunca apareceria), tipo inválido, balão sem alvo ou com alvo desconhecido, janela com alvo, balão com vídeo, vídeo sem o `.mp4` ou o `.jpg` na pasta, título ou texto vazio ou acima do limite, quebra de linha no texto. É **aviso**: nenhum passo com `desde` igual à versão do pacote (quem atualizar não verá novidade; certo se a versão não tem novidade visível).

**Testes** (em `testes\`, não vão no instalador). Cada um sai com código 0 se tudo passou:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File testes\apresentacao.testes.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File testes\passeio.testes.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File testes\widgets.testes.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File testes\carga.testes.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File testes\teclado.testes.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File testes\medida.testes.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File testes\animacoes.testes.ps1
powershell -NoProfile -ExecutionPolicy Bypass -STA -File testes\apresentacao.janela.testes.ps1
powershell -NoProfile -ExecutionPolicy Bypass -STA -File testes\passeio.janelas.testes.ps1
powershell -NoProfile -ExecutionPolicy Bypass -STA -File testes\apresentacao.processo.testes.ps1
powershell -NoProfile -ExecutionPolicy Bypass -STA -File testes\videos.testes.ps1
```

As sete primeiras são só lógica (52, 32, 9, 18, 11, 18 e 7 casos; a `widgets`, a `carga`, a `teclado`, a `medida` e a `animacoes` são de outras seções); as duas seguintes desenham as janelas e testam as áreas de clique em várias escalas (43 e 20; a primeira também toca os dois últimos segundos do vídeo, sem som, e confere o que acontece quando ele falta ou está estragado); a `apresentacao.processo` abre o `Apresentacao.ps1` de verdade em pasta temporária, guiado por mensagens do Windows, e mostra janelas na tela por alguns segundos (19 casos); a `videos` é da tela "Ver apresentação" do painel: confere que cada cartão aponta para uma página que existe em `docs\` e que o clique pede o endereço certo, sem abrir o navegador (7 casos). Para ver como ficou: `testes\ver-apresentacao.ps1` (`-Modo Completa|Novidades`, `-Escala`, `-CapturarEm`) e `testes\ver-passeio.ps1 -Saida <pasta>` (um PNG por balão).

**Testado de ponta a ponta em 21/12/2026**, com o emulador real do tablet e uma instalação "espelho" no scratchpad (scripts copiados, `config.ps1` com a versão 1.3.0, junções para o `sdk` e o `avd` reais; apague as junções com `[IO.Directory]::Delete` ANTES de apagar o espelho, senão o `Remove-Item -Recurse` apaga o SDK de verdade): boas-vindas na primeira abertura, aceitar o passeio, o passeio inteiro com cliques reais (Próximo, Voltar, Concluir; eram seis balões na época do teste, hoje são onze; os dois da 1.5.0 e o vídeo da página rodaram em 30/12/2026 no emulador do tablet, com cliques reais, até o Concluir: os da moldura, da quina e do botão de carga rodaram em 22/12/2026 numa instalação real, até o Concluir, segundo o registro, mas a posição de cada um não foi conferida), Pular, fechar o emulador no meio e retomar, cancelar a abertura pelo "x" e o mutex (uma apresentação por vez). O painel foi aberto no espelho e o **Ver apresentação** (que na época repetia as boas-vindas) clicado de verdade; o instalador foi testado com duas versões de teste (`/DAppGuid` próprio, `/SIMULAR=OK`, instaladas numa pasta temporária), conferindo a anotação da versão anterior.

**Não testado:** instalação real em PC limpo ou fraco (todos os testes são nesta máquina, de dois monitores), o celular, escala de tela acima de 150% no passeio com o emulador de verdade (a janela do balão foi testada de 100% a 200% só em desenho e em área de clique) e o `Barra.ps1` sob testes de mutação. Captura de tela no monitor da direita (125%) sai ampliada em cerca de 1,27 vez e não bate com as coordenadas das janelas: confira o passeio a olho, não por foto de tela cheia.

## Manutenção: registros, relatório de suporte e liberar espaço (a partir da 1.3.0)

O botão **Manutenção** do painel abre uma tela com três cartões: Liberar espaço em disco, Relatório de suporte e Registros (abre a pasta `logs`).

**Registro comum (`logs\emulador-informa.log`).** O `Iniciar`, o painel, o atualizador, o instalador e o gerador de relatório escrevem nele com `Write-Log` (no `lib.ps1`), uma linha por evento: `2026-12-21T11:55:54 ERRO  iniciar v1.2.0 o emulador fechou sozinho: segundos=10`. Os eventos que valem somar depois levam `chave=valor` (`boot completo: aparelho=Tablet segundos=84 primeira=True boot_rapido=True`). Passou de 1 MB, o arquivo gira para `.1.log` até `.4.log`. O `emulador.log` e o `emulador-erro.log` (a saída do próprio emulador) giram a cada abertura e guardam as 3 últimas: antes o `Start-Process` os sobrescrevia e a evidência de uma falha sumia na abertura seguinte. Os registros de instalação guardam só os 5 últimos. Escrever o log nunca pode atrapalhar quem o escreve: qualquer falha dentro de `Write-Log` é engolida. O arquivo é aberto com `FileShare.ReadWrite`, porque o painel, o `Iniciar` e o `Barra` podem escrever ao mesmo tempo.

**Relatório de suporte.** O botão confirma o que vai dentro e roda o `Relatorio.ps1` oculto (uns 4 a 20 s: teste de aceleração e de rede; por isso não roda dentro do painel, que congelaria). O resultado é um `.zip` na Área de Trabalho (o caminho vem de `GetFolderPath`, que acerta quando o OneDrive a redirecionou; se falhar, Documentos) com `relatorio.txt` (versão, Windows, processador, memória, vídeo, telas, hipervisor e aceleração, disco, acesso a `dl.google.com`, `github.com` e `aka.ms` pelo proxy do Windows, última versão publicada, preferências, estado dos aparelhos), o `config.ini` de cada aparelho e as últimas 600 linhas de cada registro. **Não leva** dados dos aparelhos, capturas de tela nem senhas, e `Hide-DadosPessoais` troca o nome do usuário e da máquina por `<usuario>` e `<maquina>` e as pastas do perfil por `%USERPROFILE%`, `%LOCALAPPDATA%`, `%APPDATA%` e `%TEMP%`. O domínio do Windows **não** é trocado de propósito: aqui ele se chama INFORMA e escondia a pasta `InForma\Emulador`. O `adb devices` só é chamado com o emulador aberto, para a consulta não subir um servidor adb à toa.

**Liberar espaço.** Cada item mostra o tamanho e o que custa apagá-lo, e só começa marcado o que não custa nada. Itens: o **boot rápido** de cada aparelho (`avd\<nome>.avd\snapshots`, cerca de 2,5 GB no tablet; o próximo boot é o completo, 69 a 84 s numa máquina forte, e o snapshot volta a se formar ao fechar; fica bloqueado com o emulador aberto), **registros antigos** (cópias giradas e instalações anteriores, menos a mais recente) e **temporários** (`tmp` e os instaladores baixados em `%TEMP%\InFormaEmulador-atualizacao`). Os dados dos aparelhos (`userdata`: apps, login, arquivos) **nunca** entram: para isso existe o Restaurar aparelho. `Invoke-Limpeza` só apaga caminhos dentro da pasta do pacote ou da pasta de temporários da atualização (um caminho de fora é recusado e registrado) e mede o espaço antes e depois para dizer quanto liberou de fato. A mesma tela tem **"Não guardar o boot rápido daqui para frente"**: grava `BootRapido=false` em `home\painel.json` e o `Iniciar.ps1` passa `-no-snapshot` ao emulador (boot completo sempre, nenhum snapshot gravado, uns 2,5 GB a menos por aparelho). Só vale a pena com o disco muito cheio.

**Testado em 21/12/2026** numa instalação fictícia no scratchpad (a real não foi tocada): rotação do log (4 cópias, e a do `emulador.log`), limpeza pela tela com cliques reais (snapshot e registros apagados, `userdata` intacto, `BootRapido=false` gravado), recusa de caminho fora da pasta, relatório pela interface (confirmação, `.zip` na Área de Trabalho redirecionada para o OneDrive, troca do nome do usuário conferida), e o caminho de falha do `Iniciar.ps1` com o emulador de verdade (aparelho inexistente: registrou `fechou sozinho: segundos=10`, girou o log e passou `-no-snapshot`). **Não testado:** o boot real sem snapshot (que o `-no-snapshot` realmente não grava nada na pasta `snapshots`), o botão com o emulador aberto, o `adb devices` do relatório e PC fraco.

## Atualização automática (a partir da 1.1.0)

**Como o usuário vê:** toda vez que abre um emulador (direto pelo `Iniciar.ps1`) ou o painel, ele pergunta ao GitHub qual é o último release. Se for mais novo que o instalado, aparece uma janela "Há uma versão nova... Atualizar agora?". **Sim:** baixa o instalador e o `.sha256`, confere o SHA-256, roda o instalador novo (que mostra só a barra de progresso, ~10 s) e, no fim, oferece abrir o emulador. **Não:** o emulador abre normalmente e a pergunta volta na próxima vez. Sem internet, sem release publicado ou qualquer falha na checagem: abre em silêncio (a checagem tem teto de 4 s). Falha ao baixar ou checksum que não confere: mensagem de erro e o emulador abre na versão atual. O atalho "Verificar atualizacoes" faz a mesma checagem sob demanda e responde também quando já está na última.

**Como a checagem funciona:** `Get-AtualizacaoRemota` (`lib.ps1`) faz um `HEAD` em `<RepoUrl>/releases/latest` sem seguir o redirecionamento e lê a tag em `Location` (`.../releases/tag/v1.2.0`). Não usa a API do GitHub, então não há limite de consultas por IP. O release precisa ter como anexos `Instalar-Emulador-InForma-<versão>.exe` e `Instalar-Emulador-InForma-<versão>.exe.sha256` (o `build.ps1` gera os dois em `dist\`). A tag é `v<versão>`.

**O que a atualização preserva:** os aparelhos virtuais e os dados deles. O `Instalar.ps1` agora é idempotente: se o emulador, o platform-tools e a imagem já estão instalados, não baixa nada; aparelho que já existe só tem o `config.ini` reaplicado (nunca é recriado, porque o `--force` do `avdmanager` apagaria os dados). O atalho "Reparar" usa `-Forcar` para reconferir o SDK (também sem apagar aparelhos). **Limitação conhecida:** se uma versão futura trocar `Imagem` no `config.ps1`, os aparelhos existentes continuam apontando para a imagem antiga; isso pede uma migração própria.

**Como publicar uma versão nova:**

1. Suba `Versao` em `scripts\config.ps1`.
2. **Apresentação dos recursos novos e das correções, para os dois públicos** (faz parte de todo release):
   - Levante o que mudou desde a última tag (`git fetch --tags`, porque o `gh` cria a tag só no GitHub, e `git log v<anterior>..HEAD`) e separe o que a pessoa vê ou faz diferente, recursos **e** correções.
   - Para cada item, um passo `janela` em `recursos\apresentacao\passos.json` com `desde` igual à versão nova. Se há botão ou área nova na tela, também um passo `balao` que aponte para ele.
   - **Quem atualiza** vê o resumo com os títulos novos, as páginas novas e só os balões novos. **Quem instala do zero** vê o arquivo inteiro, na ordem dele. O texto é o mesmo para os dois: diga como funciona hoje, sem "corrigimos" nem "agora", e ponha o passo no lugar em que ele faz sentido para quem nunca usou o emulador.
   - Se a versão muda algo que um passo antigo descreve, corrija o texto antigo também, porque quem instala do zero o lê.
   - Confira as duas visões: `testes\ver-apresentacao.ps1 -Modo Novidades -Base <versão anterior>` e `-Modo Completa` (com `-CapturarEm <pasta>` ele acusa texto que não cabe) e, se há balão novo, `testes\ver-passeio.ps1 -Saida <pasta>`. Aprove os textos antes de publicar.
   - Correção que ninguém percebe na tela vai só para as notas do release. Se a versão inteira é assim, nenhum passo é criado: quem atualizar não vê nada e a versão é gravada em silêncio.
3. Rode as quatorze suítes de `testes\` (comandos na seção da apresentação, mais `resolucao`, `resolucao.janela` e `telacheia`) e, com o emulador aberto, a `toque`. Todas devem sair com código 0.
4. Rode `.\build.ps1`. Ele confere o `passos.json` (erro para o build, aviso só avisa) e gera `dist\Instalar-Emulador-InForma-<versão>.exe` e o `.sha256`. Anote o hash que ele imprime.
5. Crie o release com a tag `v<versão>` anexando o `.exe` e o `.sha256` de `dist\`. O corpo começa com a lista de novidades e correções sob um título e traz "Como atualizar" sob outro (é o que o site lê). Pelo `gh`: `gh release create v1.4.0 dist\Instalar-Emulador-InForma-1.4.0.exe dist\Instalar-Emulador-InForma-1.4.0.exe.sha256 --title "1.4.0" --notes-file dist\notas-1.4.0.md` (a pasta `dist` não vai para o repositório).
6. Confira a página de download (se a versão mudou algo que aparece nos vídeos, gere-os de novo: `videos\README.md`) e, numa instalação anterior, a pergunta "Atualizar agora?". Quem abrir o emulador depois disso recebe a pergunta.
7. Atualize a seção "Estado" deste README e mova as ideias lançadas para "Já feitas" em `docs\ideias.md`.

**Segurança:** o `.sha256` vem do mesmo release que o `.exe`, então protege contra download corrompido ou interceptado no caminho, mas **não** contra quem controlar a conta do GitHub: a confiança do mecanismo é a conta dona do repositório (use autenticação em dois fatores). O instalador não tem assinatura de código.

**Como foi testado (18/12/2026):** servidor HTTP local que imita o redirecionamento do GitHub, apontado pela variável de ambiente `INFORMA_EMU_REPO_URL` (só existe para teste). Verificado: sem release, abre direto; com release novo, a janela aparece; **Não** abre o emulador; **Sim** baixa, confere o hash, atualiza em ~8 s, preserva o aparelho (arquivo marcador dentro do AVD sobreviveu) e oferece abrir; hash falso mostra erro, não executa o instalador e abre o emulador; o atalho de verificação responde nos três casos (emulador aberto, última versão, sem release). **Contra o GitHub de verdade, em 22/12/2026**, numa instalação real da 1.3.0 para a 1.4.0, pela faixa azul do painel: baixou e instalou em 6 s, abriu o tablet, mostrou só as novidades, preparou o teclado e fez o passeio do botão novo. **Não testado:** atrás de proxy, e com o release de verdade a pergunta de quem abre direto pelo `Iniciar.ps1`.

Detalhe do instalador: o Inno não deixa pular a página "Pronto pra instalar" por `ShouldSkipPage`; numa atualização (`/ATUALIZACAO=1`) um relógio dá o clique em "Instalar" meio segundo depois de a página aparecer. Clicar direto dentro do `CurPageChanged` não faz nada. E, num teste com instalação espelho, a pasta do aparelho não pode ser uma junção: o que o instalador chama não a enxerga, conclui que o aparelho falta e tenta criá-lo de novo (visto em 29/12/2026).

## Última página do instalador: qual emulador abrir

Na última página o assistente pergunta "Qual emulador você quer abrir agora?" (Tablet marcado por padrão, Celular, ou "Não abrir agora"). Os botões de opção são criados no `[Code]` do `instalador.iss` (`CriarEscolhaDeAbertura`) dentro da página final do Inno, e o emulador é aberto em `CurStepChanged(ssDone)`, depois do clique em Concluir (`AbrirEscolhido`, que roda o `Iniciar.ps1 -Perfil <Tablet|Celular>`; o perfil vem de valores fixos no código, nunca de texto digitado). O instalador não tem mais seção `[Run]`. A escolha não aparece em instalação silenciosa, com falha, sem aceleração (o emulador não abriria) nem em `/SIMULAR`. Numa atualização o aparelho que estava sendo aberto (`/ABRIR`) já vem marcado.

## Tela de carregando ao abrir o emulador

O `Iniciar.ps1` cria uma janela de carregando (`New-TelaCarregando`, no `lib.ps1`) **antes** de abrir o emulador e a fecha quando o Android terminou de iniciar (`sys.boot_completed=1`) e, na primeira abertura de cada aparelho, depois do ajuste de animações e apps do Google. Ela não tem laço próprio: o `Iniciar.ps1` espera em passos de 3 s com `Wait-ComTela`, que deixa o Windows desenhar a janela (um `Start-Sleep` comum a congelaria). A janela tem um "x" no canto (`-Cancelavel`): ele só marca `Cancelado`, e o `Update-TelaCarregando` roda o `AoCancelar` que o `Iniciar.ps1` definiu, que fecha o emulador e encerra a abertura (o botão nativo não existe porque a barra de título é a do `FixedDialog` sem `ControlBox`; só o script fecha a janela por outros meios). Fica sempre na frente e **não tem botão na barra de tarefas** (`ShowInTaskbar = $false`): como ela pertence ao `powershell.exe` oculto, o Windows mostrava ali um ícone azul do PowerShell ao lado do botão do emulador. Verificado pela árvore de acessibilidade da barra: com `ShowInTaskbar = $true` aparece "Windows PowerShell - 1 janela em execução"; com `$false` não aparece nada do PowerShell. Se o emulador some nos primeiros 60 s, ela fecha e aparece "O emulador fechou logo depois de abrir" com o caminho dos registros; se a pessoa fecha o emulador depois disso, nada é mostrado. O limite total de espera é de 8 minutos, para PC fraco.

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
| Animações de janela e de troca de tela desligadas no primeiro boot (as dos apps ficam ligadas desde a 1.4.4) | Muito mais fluido em PC fraco |
| Sem a moldura do Google, sem áudio, sem métricas | Menos coisa para renderizar |
| Disco de dados de 4 GB, JDK e Android CLI removidos no fim | Menos espaço |
| Opção "Modo compatibilidade" no painel (renderização por software) | Saída para PC com driver de vídeo problemático |

A imagem é `google_apis_playstore` (com serviços do Google e Play Store) porque o EqM Móvel usa o Google Maps de duas formas: o mapa embutido (`play-services-maps`, precisa dos Play Services) e o **app Google Maps**, que `GoogleNavigatorUtil` e `FragmentEquipmentDetail` abrem por intent para traçar rota (componente `com.google.android.apps.maps/com.google.android.maps.MapsActivity`). O app Maps foi conferido numa imagem android-35 com Play Store; a variante `google_apis` (sem Play Store), que o pacote usava até a 1.0.2, não foi conferida e por isso foi abandonada. A imagem AOSP pura não tem nenhum dos dois.

Como a imagem com Play Store traz apps que o CS não usa (YouTube, Fotos, Docs, Gmail, Google Home), o primeiro boot de cada aparelho desliga esses sete (`AppsDesligar` em `config.ps1`) com `pm disable-user`. Eles continuam no disco; a lista pode ser editada.

Tudo isso está em `scripts\config.ps1`.

## Ícones

As fontes são `recursos\icones\tablet.png` e `celular.png` (512x512, fundo transparente) e `eqm-movel.png` e `eqm-intervencao.png` (os ícones dos próprios apps, com uma folga transparente em volta; o maior disponível tem 192 px). O `build.ps1` gera os `.ico` ao lado delas (16, 24, 32, 48, 64, 128 e 256 px) sempre que o PNG é mais novo que o `.ico`, então **para trocar um ícone basta substituir o PNG e recompilar**.

| Onde | Ícone |
|---|---|
| Atalho "Emulador In Forma" (menu Iniciar e Área de Trabalho) | `tablet.ico` |
| Cartões Tablet e Celular dentro do painel | `tablet.ico` e `celular.ico` |
| Cartões da tela "Ver apresentação" | `tablet.ico`, `eqm-movel.ico` e `eqm-intervencao.ico` |
| O `.exe` do instalador e a entrada em "Aplicativos instalados" | `tablet.ico` (escolha arbitrária: um ícone só para o produto) |
| Atalho "Reparar instalação" | nenhum próprio: fica o do PowerShell |

Os `.ico` são instalados em `{app}\icones`, então existem desde o momento em que os atalhos são criados (antes eles apontavam para o `emulator.exe`, que só aparece depois do download).

> [!warning] Licença das ilustrações
> Os PNGs do tablet e do celular foram fornecidos pelo usuário; a origem e a licença deles não foram conferidas. O estilo lembra bancos de ícones que costumam exigir atribuição ou assinatura para uso comercial. Confirme antes de distribuir para clientes.

## Estrutura

| Arquivo | Papel |
|---|---|
| `scripts\config.ps1` | Versões, URLs, imagem, RAM, resolução dos AVDs |
| `scripts\lib.ps1` | Pastas, ambiente, progresso/resultado, registro (`Write-Log`), download, leitor do `sdkmanager`, `config.ini`, aceleração, checagem e execução da atualização |
| `scripts\Instalar.ps1` | A instalação e a atualização (idempotente; silenciosa pelo `.exe`; no console pelo "Reparar" com `-Forcar`; `-Simular` para testar a tela) |
| `scripts\Instalar-Oculto.cmd` | Roda o `Instalar.ps1` sem janela e garante o `resultado.txt`. Só ASCII, sem BOM |
| `scripts\AtivarVirtualizacao.ps1` | Liga a Plataforma de Hipervisor (precisa de administrador; chamado com UAC) |
| `scripts\Painel.ps1` | A janela de controle (atalho "Emulador In Forma"): abre, fecha, troca, restaura e atualiza |
| `scripts\Iniciar.ps1` | Abre o emulador (`-Perfil`, `-Restaurar`, `-Compatibilidade`, `-SemAtualizacao`, `-SemConfirmar`, `-Skin`) |
| `scripts\skins.ps1` | Descobre as skins, desenha a moldura e gera a pasta que o emulador lê; preferências do painel |
| `scripts\aparencia.ps1` | A tela "Aparência" (escolha da skin) |
| `scripts\manutencao.ps1` | Lógica da manutenção, sem janela: itens de limpeza, `Invoke-Limpeza`, relatório de suporte, troca de dados pessoais |
| `scripts\tela-manutencao.ps1` | As telas "Manutenção" e "Liberar espaço" |
| `scripts\tela-videos.ps1` | A tela "Ver apresentação": três cartões que abrem os vídeos do site no navegador |
| `scripts\Relatorio.ps1` | Gera o `.zip` do relatório de suporte (roda oculto, chamado pela tela Manutenção) |
| `scripts\Barra.ps1` | Roda em toda abertura, oculto: mantém a barra lateral do emulador escondida, põe a área clicável do painel na moldura e a fileira de botões acima da janela (fechar, tela cheia, configurações, resolução, print, girar e carga); também conduz o passeio pelos botões |
| `scripts\Carga.ps1` | Aplica um backup ou banco pronto no EqM Móvel do aparelho (aberto pelo botão de carga): perguntas, cópia e troca |
| `scripts\carga-logica.ps1` | Sem janela: a senha no nome, o leitor do `.zip` com AES, a lista de apps e os comandos do aparelho |
| `scripts\resolucao-logica.ps1` | Sem janela: as resoluções de cada aparelho, a escolha guardada, a troca por adb e a conferência |
| `scripts\resolucao-janela.ps1` | A lista que o botão de resolução abre |
| `scripts\telacheia-logica.ps1` | Sem janela: onde a tela do Android fica na janela, o tamanho e o recorte em tela cheia, quando os botões aparecem |
| `scripts\Apresentacao.ps1` | A janela de boas-vindas e novidades (aberta pelo `Iniciar.ps1`) |
| `scripts\apresentacao-logica.ps1` | Sem janela: quem vê o quê, estado, páginas, recado do passeio, conferência do conteúdo |
| `scripts\apresentacao-janela.ps1` | A janela das páginas |
| `scripts\apresentacao-video.ps1` | O player do vídeo de uma página; o WPF só é carregado no clique |
| `scripts\passeio-logica.ps1` | Sem janela: os passos do passeio, o recado, a posição do balão em relação ao alvo |
| `scripts\passeio-janelas.ps1` | O balão e o anel (janelas em camadas, com transparência por pixel); só compila quando há passeio |
| `scripts\ui.ps1` | Paleta, fontes e controles redondos compartilhados (painel, aparência, manutenção, apresentação) |
| `scripts\Atualizar.ps1` | Botão "Verificar atualizações" do painel (mesma checagem do `Iniciar.ps1`, sob demanda) |
| `scripts\Desinstalar.ps1` | Encerra os processos antes de apagar a pasta |
| `mcp\` | Servidor MCP para o Claude Code operar o emulador (ler a tela, tocar, digitar, log, banco). É ferramenta de quem desenvolve, não vai no instalador. Ver `mcp\README.md` |
| `instalador\instalador.iss` | Definição do `.exe` do Inno Setup, com o código da barra de progresso |
| `recursos\skins\` | Uma pasta por skin, com `skin.json` (ver `docs\criar-skin.md`) |
| `videos\` | Fonte dos vídeos da página de download (HyperFrames). Não vai no instalador |
| `recursos\fundos\` | Papéis de parede (`tablet.png`, `celular.png`), o aplicador (`aplicar-fundo.jar`, `AplicarFundo.java`), o do idioma (`aplicar-idioma.jar`, `AplicarIdioma.java`) e os scripts que os geram e compilam |
| `recursos\teclado\` | A digitação pelo teclado do PC: o mapa do emulador (`emulador.kcm`), o layout do Android (`apk\`, `teclado.apk`), quem o escolhe (`aplicar-teclado.jar`, `AplicarTeclado.java`) e o `compilar.ps1` |
| `recursos\apresentacao\` | O conteúdo da apresentação (`passos.json`: janelas e balões) e os vídeos dela, com a capa |
| `recursos\licenca.txt` | Texto da tela de aceite |
| `testes\` | Testes da apresentação, do passeio, dos widgets, da carga, do teclado, da medida da tela, das animações, da resolução, da tela cheia, do toque e da tela de vídeos, e scripts para ver o resultado. Não vão no instalador |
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
- **Botões Voltar/Início/Recentes da barra lateral do emulador não funcionavam** (achado em 18/12/2026 na 1.1.0). Causa: o `avdmanager` grava `hw.keyboard=no` no `config.ini` dos dois aparelhos (`pixel_tablet` e `pixel_7`); o Android Studio grava `yes`. Com `no`, os cliques da barra não chegam ao Android, embora `adb shell input keyevent` funcione (por isso a falha engana). Reproduzido com o aparelho real e confirmado com uma cópia do `config.ini` só com essa linha em `yes`: HOME e BACK passam a funcionar. O teclado na tela continuava aparecendo (`show_ime_with_hard_keyboard=1`) até a 1.4.0, que o esconde. Corrigido no `Instalar.ps1` (`hw.keyboard = yes`); como a atualização reaplica o `config.ini` dos aparelhos existentes, a 1.1.1, que trouxe a correção, conserta também quem já tinha instalado.
- **O Android desenhava um furo de câmera e cantos arredondados pretos na tela do celular** (18/12/2026; os cantos eram a "quina preta" entre a moldura e a tela): vêm de dois overlays que o emulador liga para imitar o Pixel 7, `com.android.internal.emulation.pixel_7` (recorte e cantos nas informações da tela) e `com.android.systemui.emulation.pixel_7` (o SystemUI **desenha** os cantos em preto por cima da tela). `Set-TelaSemRecorte` (em `lib.ps1`, chamada pelo `Iniciar.ps1` a cada abertura, depois do boot) desliga os dois (`cmd overlay disable`, são mutáveis). O SystemUI só relê isso quando a configuração muda, então, se algo foi desligado, a função muda a densidade em 1 dpi e a restaura. **Não use `am crash` nem `am force-stop` no SystemUI para isso**: o crash deixa a caixa "System UI keeps stopping" na tela (e o snapshot do emulador a guarda). Conferência: `dumpsys display` sem `DisplayCutout` nem `roundedCorners`. O tablet (Pixel Tablet) não tem esses overlays.
- **O furo da câmera voltava mesmo desligado a cada abertura** (achado em 29/12/2026): era uma corrida. O emulador liga os dois overlays por causa de `hw.device.name = pixel_7` no `config.ini`, e faz isso uns 6 s depois do boot, quando o `Set-TelaSemRecorte` já tinha rodado e visto tudo desligado. O celular agora é criado como `medium_phone`, que é igual em tudo (o `avdmanager` só muda o fabricante e o nome) e não tem overlay; o `Instalar.ps1` grava o nome novo também nos aparelhos existentes, e o que já estava ligado é desligado na abertura. Preço: o boot rápido guardado é recusado uma vez, então a primeira abertura depois de atualizar é completa. **O `screencap` não mostra o furo nem os cantos** (o Android tira essa camada das capturas): para conferir, use a imagem do próprio emulador, `adb -P 5039 emu screenrecord screenshot <arquivo.png>`.
- **A janela do emulador abria fora do centro, às vezes com a barra de título acima da tela**: o emulador reabre na posição salva em `avd\<nome>.avd\emulator-user.ini` (`window.x`/`window.y`). `Set-JanelaCentralizada` (`lib.ps1`) centraliza a janela na área útil do monitor onde está o mouse, duas vezes durante a abertura (o tamanho ainda pode mudar logo após a janela aparecer). Testado com a posição salva em y = -300: ficou com 17 px de folga em cima e embaixo.
- **GPS do aparelho nunca recebia posição** (achado em 18/12/2026, ao implementar a localização na In Forma). O `avdmanager` grava `hw.gps=no` no `config.ini`; com isso o `adb emu geo fix` responde `OK`, mas `dumpsys location` mostra `last location=null` e o Maps não acha a pessoa. O instalador grava `hw.gps=yes` (a atualização reaplica nos aparelhos existentes). A posição inicial vem de `Cfg.Localizacao` no `config.ps1` (R. da Guia, Recife Antigo; ponto da rua, não do número) e é aplicada pelo `Iniciar.ps1` em toda abertura, porque o emulador volta à Califórnia a cada abertura.
- **Cancelar no meio do boot não pode gravar snapshot** (achado em 18/12/2026, ao testar o "x" da tela de carregando). Fechar o emulador pelo console (`adb emu kill`) grava o snapshot de inicialização rápida; se o Android ainda estava iniciando, a abertura seguinte carregava esse estado pela metade e o adb ficava `offline` por minutos. O "x" só usa o console depois do boot (`$estado.Boot` no `Iniciar.ps1`); antes disso mata o processo, o que não grava snapshot. Para recuperar um aparelho assim: fechar tudo e apagar `avd\<nome>.avd\snapshots`.
- **Dois instalador com o mesmo AppId se sobrescrevem** no registro de desinstalação e nos atalhos. Por isso o `build.ps1 -Teste` usa outro AppId e outro grupo do menu.
- **Arquivo `.ps1` novo sem BOM = título e textos com `Ã§`.** O Windows PowerShell 5.1 lê UTF-8 sem BOM como ANSI. O `build.ps1` regrava os scripts com BOM, mas para testar uma cópia solta é preciso salvar com BOM (aconteceu com o `tela-manutencao.ps1`).
- **Função que devolve lista não pode usar `, $lista`.** `Get-ItensDeLimpeza` devolve `$itens.ToArray()` e quem chama usa `@(...)`: com o operador vírgula, uma lista vazia chegaria como um elemento (uma lista vazia dentro de outra).
- **A troca de idioma recria o launcher.** Por isso ela vem depois do papel de parede e dos widgets.
- **Ler a saída binária de um comando no PowerShell estraga os bytes** (ele converte quebras de linha): o print usa `Process` e lê o `BaseStream`. Além disso, o `adb` que sobe o servidor dentro de um `Process` com a saída redirecionada deixa o servidor herdar o canal, e quem espera o fim da saída fica preso (a leitura tem teto de 15 s); apareceu ao testar com o servidor do adb parado.
- **Botão redondo de `Form` com `Region` sai serrilhado**, em qualquer raio (o recorte não tem suavização). Os botões do `Barra.ps1` são janelas `WS_EX_LAYERED` desenhadas num bitmap ARGB e entregues com `UpdateLayeredWindow`, então a borda tem transparência gradual. Efeitos: `PrintWindow` devolve preto para elas (para conferir o desenho, grave o bitmap; na tela, só `BitBlt` com `CAPTUREBLT`), e o WinForms só dispara o `Click` se a janela estiver de fato sob o ponteiro (`WindowFromPoint`), então um teste que posta o clique por mensagem não funciona com outra janela em cima do botão.
- **`aux`, `con`, `nul`, `prn` são nomes reservados do Windows**: um `aux.ps1` não existe de verdade (perdi tempo com isso num auxiliar de teste).

## Pontos de atenção

- O servidor adb do pacote usa a porta 5039, para não derrubar o de um Android Studio aberto (porta 5037). Se o emulador abrir mas o `adb` do usuário não o enxergar, use `adb -P 5039 devices`. Verificado: o emulador respeita `ANDROID_ADB_SERVER_PORT` e o adb do usuário não foi tocado.
- **Coleta de dados do Google:** o `sdkmanager` atual baixa o "Android CLI" (~260 MB, removido no fim) e avisa que ele coleta dados de uso; a opção `--no-metrics` que o aviso cita **não é aceita** pelo `sdkmanager` ("Unknown option"). Isso só acontece durante a instalação. O emulador em si já abre com `-no-metrics`.
- **Disco:** SDK 3,4 GB logo após instalar; 10,8 GB depois de abrir os dois aparelhos uma vez. O detalhamento por arquivo não foi medido nos AVDs do pacote; nos AVDs do Android Studio o snapshot de quick boot (`snapshots\default_boot\ram.img`) ocupa 2,5 a 4 GB cada, o que provavelmente explica a diferença. Por isso o instalador exige 15 GB livres.
- **Primeiro uso do Maps:** abre uma tela "Make it your map" pedindo login; o CS precisa tocar em SKIP uma vez por aparelho (e de novo depois de "Restaurar").
- Proxy corporativo: o download usa o proxy do Windows; o `sdkmanager` recebe `-Djava.net.useSystemProxies=true`. Não foi testado atrás de proxy.
- Se a política do TI impõe `ExecutionPolicy` por GPO, o `-ExecutionPolicy Bypass` dos atalhos e do instalador pode ser ignorado.
- O caminho de instalação não deve ter acentos nem espaços.
- O APK do app fica fora do pacote: vem pelo caminho interno que a equipe já usa. Desde a 1.4.0 o botão de carga instala o `.apk` que a pessoa escolher, se o aparelho não tiver o EqM Móvel.
- As medidas de boot, RAM e disco acima são de uma máquina forte (31 GB de RAM). Medir numa máquina fraca antes de prometer desempenho ao CS.
- Os AVDs saem com `PlayStore.enabled=no` no `config.ini` (o `avdmanager` com o dispositivo escolhido), mas a Play Store abre normalmente. Não foi investigado se isso muda algo além do botão do emulador.
