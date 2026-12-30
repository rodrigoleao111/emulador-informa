# Ideias para o Emulador In Forma

Lista viva de melhorias, levantada em 18/12/2026 (depois da 1.1.0) e atualizada em 30/12/2026 (depois da 1.5.0). Primeiro vêm as ideias abertas, por tema; as prontas ficam na seção [Já feitas](#já-feitas), por versão. Ao começar uma ideia, troque o status e registre a decisão. Ao terminar, mova a linha para "Já feitas", leve o aprendizado para o README e, se sobrou um pedaço por fazer, deixe esse pedaço como uma linha própria entre as abertas.

Status das abertas: `ideia` (só levantada), `em andamento`, `pronta (sem release)` (no repositório, ainda não lançada).

## Ordem sugerida

1. Pendente desde a 1.3.0: testar o boot real com `-no-snapshot` no tablet.
2. Instalar e atualizar o APK do EqM Móvel pelo painel e mostrar a versão instalada (maior ganho imediato para o CS). O botão de carga da 1.4.0 já instala o app quando ele falta; atualizar um app que já está no aparelho, ainda não.
3. Medir em PC fraco (valida a premissa do projeto: rodar bem em máquina fraca). Os tempos de boot do registro e o relatório de suporte já servem de medida.
4. Primeiro uso real do servidor MCP no EqM Móvel, que também depende de ter o APK no aparelho.
5. Estado de demonstração, começando pelos pontos salvos (a versão barata). Os dados de exemplo já entram pelo botão de carga.
6. Telemetria, quando existir um destino interno para receber os dados.

Pedidos pequenos que podem entrar junto de qualquer uma: tirar arquivos do aparelho pelo painel, o script de release e o verificador automático do pacote.

## Fazer o CS usar sem pensar

| Ideia | Detalhe | Status |
|---|---|---|
| Instalar o APK do EqM Móvel pelo pacote | Hoje o APK chega por outro caminho interno. Um atalho "Instalar/atualizar o EqM Móvel" (arrastar o `.apk` ou escolher o arquivo, via `adb -P 5039 install`) cobre o passo que mais vai gerar dúvida. Se o APK ficar num lugar fixo (pasta de rede ou link), dá para checar versão nova dele como já se faz com o emulador. **Pergunta aberta:** o APK vem de caminho fixo ou o CS escolhe o arquivo? **Atualização (21/12/2026):** o servidor MCP (para o Claude Code) já tem `instalar_apk`, mas o painel continua sem o botão. **Atualização (22/12/2026):** desde a 1.4.0 o botão de carga oferece instalar um `.apk` quando o aparelho não tem o EqM Móvel. **Falta:** atualizar um EqM Móvel já instalado e instalar sem aplicar uma carga. | ideia |
| Mostrar a versão do EqM Móvel instalada | O cartão do aparelho no painel mostraria o pacote e a versão do EqM Móvel instalada (lida com `adb shell dumpsys package`), para o CS saber se está com a versão certa antes de apresentar. Entra junto do Instalar APK. | ideia |
| Estado de demonstração | Aparelho com o app instalado, login feito e dados de exemplo. Um botão "Voltar para o estado da demo" seria mais útil que o Restaurar de fábrica. **Levantamento de 21/12/2026 (o usuário está pensando; nada decidido):** os dados do EqM Móvel vêm do servidor (Oracle) pela carga inicial e ficam num SQLite no aparelho (`eqmmovel.db`, uns 6 MB); o AppSI precisa do backend REST, com a `baseUrl` compilada a partir do `.env`. O caminho recomendado seria um servidor de demonstração e um snapshot "demo" do aparelho. O APK e os dados não podem ir para o repositório público nem para o site, então precisam de um canal privado. A versão barata é a linha "Pontos salvos do aparelho", logo abaixo. **Atualização (22/12/2026):** o botão de carga da 1.4.0 já põe no EqM Móvel os dados de um backup, sem servidor. **Falta:** o login e o "voltar para o estado da demo". | ideia (em reflexão) |
| Pontos salvos do aparelho | Botões "Salvar este ponto" e "Voltar ao ponto salvo" (por exemplo, depois do login e da carga). O emulador guarda snapshots com nome (comando de console `avd snapshot save` e `load`, pelo `adb emu`). **A validar no pacote:** se funciona com o boot rápido ligado, quanto espaço cada ponto ocupa (a tela Liberar espaço precisaria listá-los) e o tempo de voltar. É a base do Estado de demonstração e permitiria ao Claude Code repetir um teste sempre do mesmo ponto. | ideia (a validar) |
| Resolver o SKIP do Google Maps | Num aparelho novo o Maps abre uma tela de login ("Make it your map") e o CS precisa tocar em SKIP uma vez por aparelho, e de novo depois de Restaurar. Tratar no primeiro boot, ou avisar na tela. | ideia |
| Tirar arquivos do aparelho | Um botão "Abrir pasta de arquivos" no painel, para o caminho inverso do arrastar: copiar do aparelho para o PC (`adb pull`). Sobrou da "Janela única de controle" e do "Enviar arquivo ou foto para o aparelho". | ideia |
| Vírgula do teclado numérico e setas no tablet | A vírgula do numérico chega ao Android como ponto, e as setas chegam giradas no tablet. Já era assim com o mapa de teclas de fábrica do emulador. Sobrou do "Digitar pelo teclado do PC". | ideia |
| Telemetria (uso e falhas) | Pedido do usuário em 21/12/2026, **ainda sem desenho fechado**: depende de decisões dele. (1) **Para onde enviar?** Não há servidor, e um endereço de envio escrito nos scripts fica visível no repositório público (qualquer um poderia mandar dados falsos): precisa ser um destino interno com autenticação. (2) **Desligada até a pessoa aceitar** (recomendado) ou ligada por padrão? Proposta do que medir, sem dado pessoal: identificador de instalação aleatório, versão do pacote, Windows, RAM, aceleração, tempo de boot, falhas por etapa, modo compatibilidade e cancelamentos. Nunca nome de usuário, máquina, IP ou caminhos. O `Write-Log` da 1.3.0 já grava esses eventos com `chave=valor`, então o envio seria só ler o registro. | ideia (decidir destino) |

## Personalizar a cara

| Ideia | Detalhe | Status |
|---|---|---|
| Girar sem moldura no tablet | Achado em 29/12/2026: no tablet com a skin "Sem moldura" o botão de girar não faz nada e ainda mostra o visto. `Set-OrientacaoDoAparelho` conta que 0 é em pé e 90 é deitado, o que só vale com moldura; sem ela o painel do tablet é declarado deitado. Falta escolher o destino pela posição natural do painel. | ideia |
| Marca In Forma | Tema claro ou escuro, nome do aparelho e a tela de abertura do Android. O papel de parede, a moldura azul com a logo e o ícone na barra de tarefas já foram feitos. | ideia |
| Perfis de aparelho extras | Tablet 10", celular pequeno e um perfil "Campo" (tela e DPI de um coletor real), escolhidos no primeiro uso. Os perfis ficam em `Cfg.Avds` no `config.ps1`. | ideia |

## Para o Claude Code e os testes

Contexto: o servidor MCP em `mcp\` deixa o Claude Code operar o emulador. É ferramenta de quem desenvolve e não vai no instalador. As regras do EqM ficam fora do repositório público (skill `eqm-emulador` e `~/.claude/emulador-mcp.json`).

| Ideia | Detalhe | Status |
|---|---|---|
| Primeiro teste real no EqM Móvel | Instalar o APK no emulador do pacote e fazer uma OS pelo MCP, seguindo a skill. É o teste que de fato valida as travas (a lista `confirmar_textos` foi escrita a partir dos runbooks da wiki, não de uso). Registrar o que não bater em `45 Achados/` da wiki. | ideia (pendência) |
| Abrir e fechar o emulador pelo MCP | Hoje o Claude pede que a pessoa abra o aparelho. Uma ferramenta `abrir_emulador(perfil)` chamaria o `Iniciar.ps1 -Perfil ... -SemConfirmar` e esperaria o boot, e `fechar_emulador` faria o inverso. Ficaria em "pedir permissão", e a skill exigiria o OK do usuário antes. | ideia |
| Roteiros de teste repetíveis | Hoje o Claude compõe os passos na hora. Um roteiro (arquivo com passos: tocar, esperar texto, conferir) devolveria passou ou falhou e a captura do ponto da falha, para repetir o mesmo teste a cada versão do EqM. Só vale quando houver um teste que se repita; se crescer, avaliar Maestro ou Appium em vez de reinventar. | ideia |
| Trilha de auditoria das ações do MCP | O servidor gravaria num arquivo cada ação (toque, digitação, `tocar_sensivel`, consulta ao banco) com a hora e o texto do elemento tocado, para reconstruir o que um teste fez num aparelho com dado de cliente. **A decidir:** se o texto digitado entra no registro (útil, mas pode ser dado pessoal). | ideia |

## Apresentações e suporte

| Ideia | Detalhe | Status |
|---|---|---|
| Gravar a tela | Gravar com um clique e salvar numa pasta fixa. Lembrar da regra de apagar o que a sessão gerou quando for teste. | ideia |
| Mais opções para o print | Salvar numa pasta fixa (hoje o print só vai para a área de transferência), atalho de teclado global e copiar com a moldura. Sobrou do "Print da tela com um clique". | ideia |
| Câmera com uma imagem escolhida | O emulador tem câmera virtual e aceita webcam (opções `-camera-back` e `-camera-front`). **A validar:** se dá para apresentar ao app uma imagem escolhida pelo CS. Sobrou do "Enviar arquivo ou foto para o aparelho". | ideia (a validar) |
| Simular GPS e rotas | O EqM usa localização e Maps; o emulador aceita coordenadas. Um seletor "ir para este endereço" ajudaria a demonstrar o app em campo. | ideia |
| Simular rede ruim ou sem sinal | Mostra como o app se comporta offline (o EqM Móvel sincroniza). | ideia |
| Entregar o relatório de suporte | Hoje o `.zip` cai na Área de Trabalho e a pessoa o envia sozinha. Abrir um e-mail com o anexo não dá (o `mailto:` não anexa), e enviar para um endereço escrito nos scripts tem o mesmo problema da telemetria (repositório público). Depende do mesmo destino interno: se ele existir, um botão "Enviar ao suporte" serve aos dois. | ideia (depende do destino da telemetria) |

## Leveza e robustez

| Ideia | Detalhe | Status |
|---|---|---|
| Medir em PC fraco | Maior ponto não verificado do projeto: nenhuma medida de desempenho real foi feita fora da máquina de desenvolvimento (31 GB de RAM). Um assistente de desempenho detectaria RAM e núcleos e sugeriria o perfil ideal. **Atualização (21/12/2026):** desde a 1.3.0 o registro grava o tempo de boot (`segundos=`) e o relatório de suporte junta RAM, aceleração e versão, então uma medida em PC fraco já sai do relatório. | ideia |
| Diagnóstico melhor da virtualização | Quando a aceleração falta, separar Hyper-V, Plataforma de Hipervisor e BIOS e abrir o guia certo, para evitar chamado ao TI. | ideia |
| Migração de imagem | Se uma versão futura trocar `Cfg.Imagem`, os aparelhos existentes continuam apontando para a imagem antiga. Precisa de uma migração própria (limitação conhecida do atualizador). | ideia |
| Verificador automático do pacote | As oito suítes de `testes\` cobrem recursos, não o pacote, e cada versão repete à mão as mesmas conferências: sintaxe de todos os scripts, BOM em todo `.ps1` e `.iss` (sem BOM o PowerShell 5.1 lê UTF-8 como ANSI), nomes reservados do Windows (`aux`, `con`, `nul`, `prn`) e um teste de fumaça numa instalação fictícia (limpeza, rotação de registros, relatório). Um `testes\verificar.ps1` faria isso em segundos, sem tocar na instalação real. | ideia |

## Distribuição e manutenção

| Ideia | Detalhe | Status |
|---|---|---|
| Canal beta | Pré-lançamento no GitHub que só o time interno recebe; o stable continua como está. | ideia |
| Script de release | Hoje o release é manual: subir `Versao` em `config.ps1`, rodar `build.ps1`, conferir o `.sha256` e criar o release com o `gh` num corpo que precisa seguir o formato que o site lê (novidades sob um título, "Como atualizar" sob outro). Um `release.ps1` faria os passos lembraria da apresentação dos recursos novos e das correções, e pararia antes do `gh release create` para conferência. Reduz erro, principalmente o do formato do corpo. | ideia |
| Notas da versão na janela de atualização | Mostrar o que mudou antes de o usuário decidir. As notas já existem no release. | ideia |
| Assinar o instalador | Certificado de código: evita o aviso do SmartScreen e resolve a limitação de confiança (hoje o `.sha256` não protege contra quem controla a conta do GitHub). | ideia |

## Pendências que não são ideias novas

- Confirmar a licença dos dois PNGs de ícone: estão no repositório público e dentro do `.exe` do release.
- Confirmar a licença do Inno Setup para uso corporativo (o compilador avisa "Non-commercial use only").
- Testar atrás de proxy corporativo e numa máquina sem WHPX.
- Testar a instalação e a apresentação num PC limpo, e registrar a aprovação dos textos do `passos.json`, já publicados na 1.3.0 e na 1.4.0.
- Testar no celular o que só foi conferido no tablet: idioma, print, girar, carga, digitação pelo teclado do PC e passeio pelos botões.
- Testar o boot real com `-no-snapshot` (a preferência de desligar o boot rápido), a limpeza de espaço com o emulador aberto e o `adb devices` do relatório de suporte, que a 1.3.0 deixou sem teste.
- Achar o que faz o emulador gravar a medida da tela trocada no boot rápido (hoje o pacote conserta a cada abertura) e, com isso, relatar ao Google.
- Testar o servidor MCP com um APK de verdade, com o emulador do Android Studio e com mais de um emulador ligado.

## Já feitas

Da versão mais nova para a mais antiga. Os detalhes, as decisões e as armadilhas de cada uma estão na seção do recurso no README.

### 1.5.0 (30/12/2026)

| Ideia | Como ficou | O que falta ou não foi testado |
|---|---|---|
| Trocar a resolução sem reiniciar | Um botão na fileira mostra a resolução de agora e abre uma lista com quatro opções por aparelho, todas na proporção da tela dele, para não sobrar borda preta; troca resolução e densidade juntas (em Full HD+, com textos e botões 25% menores, para caber mais) e guarda a escolha. No tablet, o texto fica nítido na resolução nova a partir da abertura seguinte. O "Tamanho da exibição" ajustado à mão no Android é preservado. | Não foi testado com o EqM Móvel aberto. |
| Tela cheia | Um botão ao lado do X faz o aparelho ocupar o monitor, com a moldura e os botões dela, e o resto preto; os botões da fileira voltam com o mouse no topo do monitor. | PC com um monitor só e PC fraco. |
| Furo da câmera na tela do celular | O celular passou a usar um nome de dispositivo genérico, para o emulador não ligar o recorte do Pixel 7 depois do boot. Vale também para quem já instalou, na atualização. | |
| Vídeo dentro da apresentação | Uma página das novidades mostra a imagem do vídeo dos dois botões novos, e o clique o toca ali mesmo, sem internet. O mesmo vídeo está no site. | Tocar num PC fraco e no Windows "N" (lá abre o do site; simulado com arquivo estragado). Os vídeos anteriores do site ainda mostram a fileira sem os dois botões. |

### 1.4.5 (29/12/2026)

| Ideia | Como ficou | O que falta ou não foi testado |
|---|---|---|
| Toque deslocado de novo no tablet com moldura (voltou na 1.4.4) | O emulador às vezes grava no boot rápido a medida da tela trocada. O `Iniciar.ps1` confere e conserta isso antes de abrir, sem perder a abertura rápida. A causa está no README, na seção das molduras. | Achar o que faz o emulador gravar trocado; o celular com o emulador de verdade; PC fraco. |

### 1.4.4 (29/12/2026)

| Ideia | Como ficou | O que falta ou não foi testado |
|---|---|---|
| Animações dos apps paradas (a seta da carga e da sincronização do EqM Móvel) | A escala das animações dentro dos apps volta ao padrão do Android, também em quem já usava o pacote. As de janela e de troca de tela seguem desligadas. | A abertura inteira com o emulador de verdade (só simulada), o celular e o peso num PC fraco. |

### 1.4.3 (29/12/2026)

| Ideia | Como ficou | O que falta ou não foi testado |
|---|---|---|
| Toque deslocado no tablet com moldura, ao abrir pelo boot rápido | A medida da tela no `config.ini` passa a ser a mesma da moldura, e o boot rápido gravado com a medida antiga é descartado uma vez. **Não resolveu:** a causa era outra (resolvido na 1.4.5). | PC fraco e monitor com escala diferente de 100%. |
| Abrir com boot completo ("cold boot") pelo painel | Um link em cada cartão liga o Android do zero só naquela abertura, sem apagar apps nem dados. | Abrir pelo link com o emulador de verdade; os vídeos do site ainda mostram o painel sem o link. |

### 1.4.2 (24/12/2026)

| Ideia | Como ficou | O que falta ou não foi testado |
|---|---|---|
| Vídeos a partir do painel | O botão "Ver apresentação" abre uma tela com três cartões (Emulador, EqM Móvel e EqM Intervenção), e cada um abre os vídeos do site no navegador padrão. Substitui a repetição das boas-vindas e do passeio a pedido. | Outro navegador como padrão (só o Edge foi testado). |

### 1.4.1 (22/12/2026)

| Ideia | Como ficou | O que falta ou não foi testado |
|---|---|---|
| Widgets que às vezes não saíam na primeira abertura | Os apps donos só são reativados depois de o widget sair da tela (teto de 30 s), e não mais 2 s depois. | PC fraco de verdade, fechar o emulador durante a espera e o celular. |

### 1.4.0 (22/12/2026)

| Ideia | Como ficou | O que falta ou não foi testado |
|---|---|---|
| Aplicar uma carga pronta no EqM Móvel | Botão na fileira acima da janela que aplica no app instalado um backup `.zip` (com a senha tirada do nome) ou um `.db` com a pasta `Anexos`, e ajusta o caminho das fotos quando a carga veio do app de outro cliente. Sem o EqM Móvel no aparelho, oferece instalar um `.apk` antes. | Ver a foto aberta na tela do app, o celular, entrar com usuário e senha depois da carga e PC fraco. |
| Digitar pelo teclado do PC | Na primeira abertura somem o tutorial da caneta ("Teste a stylus"), a barra lateral e o teclado na tela, e o teclado do PC passa a escrever acentos, cedilha e pontuação certos (mapa próprio do emulador e layout próprio no Android). | Digitar dentro do EqM Móvel e do AppSI, o celular e outros layouts de teclado do Windows. A vírgula do numérico e as setas viraram ideia própria. |

### 1.3.0 (21/12/2026)

| Ideia | Como ficou | O que falta ou não foi testado |
|---|---|---|
| Aparelho em português | Na primeira abertura de cada aparelho (e depois de Restaurar) o Android passa para português do Brasil, com inglês de reserva, sem root e sem toques na tela. | O celular. |
| Apresentação do emulador (boas-vindas, novidades e passeio pelos botões) | Na primeira instalação, uma janela explica o emulador enquanto o Android liga; a cada versão nova, mostra só as novidades; a última página oferece um passeio com balões apontando para os botões de verdade. Até a 1.4.1, o botão "Ver apresentação" do painel a repetia a pedido (depois dela, abre os vídeos do site). O instalador anota a versão anterior para quem pula uma versão. | Instalação em PC limpo e a aprovação dos textos (ver Pendências). |
| Print da tela com um clique | Botão de câmera junto à janela do emulador que copia a tela do aparelho para a área de transferência, sem gravar arquivo. | Gravar a tela e as outras opções do print viraram ideias próprias. |
| Manutenção: registros melhores, relatório de suporte e liberar espaço | Registro comum com rotação, relatório de suporte em `.zip` (com o nome do usuário e da máquina trocados por marcadores) e a tela Liberar espaço (boot rápido, registros antigos, temporários e a opção de nunca guardar o boot rápido). Atende também às ideias "Relatório de suporte" e "Liberar disco". | O boot real com `-no-snapshot`, a limpeza com o emulador aberto e o `adb devices` do relatório (ver Pendências). |
| Enviar arquivo ou foto para o aparelho | Resolvida sem código: o emulador já aceita arrastar o arquivo para a janela (cai em Downloads, e as imagens entram na galeria). O botão e o painel como alvo foram descartados a pedido do usuário. | Soltar um `.apk` e o celular. O caminho inverso e a câmera viraram ideias próprias. |

### 1.2.0 (18/12/2026)

| Ideia | Como ficou | O que falta ou não foi testado |
|---|---|---|
| Moldura (skin) de tablet e celular | Molduras Preta, Prata, Azul In Forma e Sem moldura, escolhidas na tela Aparência; barra lateral do emulador escondida; botões ◁ ○ □ clicáveis na moldura; skin nova é copiar uma pasta (`docs\criar-skin.md`). Atende também à ideia "Moldura do aparelho" (ligar o `showDeviceFrame`). Rascunho visual da época em `docs\skin-rascunho.html`. | Telas com escala diferente de 100% e PC fraco. A logo usada é um PNG de 666×375 (`docs\img\logo-informa.png`); convém um SVG ou um PNG maior. |
| Papel de parede da In Forma e tela inicial sem widgets | Na primeira abertura de cada aparelho (e depois de Restaurar) entram o papel de parede da In Forma, sem os widgets que o Android traz e com o "At a Glance" desligado. | A data no topo da tela inicial não sai: o Pixel Launcher não tem opção para escondê-la. |
| "x" na tela de carregando | Cancela a abertura e fecha o emulador (antes do fim do boot, à força, para não gravar um snapshot de Android pela metade). | |

### 1.1.1 (18/12/2026)

| Ideia | Como ficou | O que falta ou não foi testado |
|---|---|---|
| Janela única de controle | O `Painel.ps1` substitui os atalhos soltos por uma janela com os cartões Tablet e Celular (Abrir, Fechar, Trocar para este), Restaurar, Verificar atualizações, modo compatibilidade e a faixa de atualização. | Instalar APK e tirar arquivos do aparelho viraram ideias próprias. |
| Perguntar qual emulador abrir ao fim da instalação | A última página do instalador oferece Tablet (marcado), Celular e "Não abrir agora". Só aparece quando o emulador abriria. | A opção "Não abrir agora" e, numa atualização, o aparelho que a pessoa estava abrindo já vir marcado. |
| Tela de "carregando" ao abrir o emulador | Janela com o ícone do aparelho, barra animada e contador de tempo, que aparece no clique e some quando o Android está pronto. Não mostra percentual, porque o Android não informa o andamento do boot. | PC fraco (boot de vários minutos), modo compatibilidade e o limite de 8 minutos. |
| Ícone da In Forma na barra de tarefas | O `Iniciar.ps1` troca o ícone da janela do emulador pelo do tablet ou do celular. | O nome do botão continua "qemu-system-x86_64" (mudar exigiria um `AppUserModelID` próprio). Janela que o emulador recria e fixar o botão na barra. |
| Emuladores na localização da In Forma (Recife Antigo) | A cada abertura o GPS vai para a R. da Guia, no Recife Antigo (`Cfg.Localizacao` no `config.ps1`), em vez da Califórnia. | O ponto é da rua, a algumas dezenas de metros do número 142; para precisão de porta, troque as coordenadas no `config.ps1`. |

### Fora do instalador

| Ideia | Como ficou | O que falta ou não foi testado |
|---|---|---|
| Site de download (18/12/2026) | Página em GitHub Pages (`docs\index.html`) que lê o último release e mostra o botão de baixar, a versão e as novidades; atualiza sozinha a cada release. | Mostra só o primeiro bloco do corpo do release, até o segundo título. |
| Servidor MCP do emulador (21/12/2026) | 16 ferramentas por adb para o Claude Code ler a tela, tocar, digitar, esperar texto, ler o log e consultar o banco, com as travas no código. Detalhes e limites no `mcp\README.md`. | No EqM Móvel, com um APK de verdade, com o Android Studio e com vários emuladores (ver Pendências). |

## Descartadas

- **Telemetria mínima e opcional** ("abriu o emulador" e "falhou por quê"): duplicada da linha "Telemetria (uso e falhas)", que tem o desenho e as perguntas abertas.
