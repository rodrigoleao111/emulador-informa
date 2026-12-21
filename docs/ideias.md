# Ideias para o Emulador In Forma

Lista viva de melhorias levantadas em 18/12/2026, depois da versão 1.1.0 (atualização automática). Nada aqui está implementado. Ao começar uma, troque o status e registre a decisão; ao terminar, mova o aprendizado para o README.

Status: `ideia` (só levantada), `em andamento`, `feita`, `descartada` (com o motivo).

## Ordem sugerida

1. Instalar o APK do EqM Móvel pelo pacote (maior ganho imediato).
2. Tela de carregando no primeiro boot (hoje o usuário vê uma tela preta e pode achar que travou; pedido direto do usuário).
3. Medir em PC fraco (valida a premissa do projeto: rodar bem em máquina fraca).
4. Janela única de controle (organiza tudo o que vier depois).
5. Estado de demonstração (maior valor nas apresentações).

Pedidos pequenos que podem entrar junto de qualquer uma: perguntar qual emulador abrir ao fim da instalação e a localização da In Forma (Recife Antigo).

## Fazer o CS usar sem pensar

| Ideia | Detalhe | Status |
|---|---|---|
| Instalar o APK do EqM Móvel pelo pacote | Hoje o APK chega por outro caminho interno. Um atalho "Instalar/atualizar o EqM Móvel" (arrastar o `.apk` ou escolher o arquivo, via `adb -P 5039 install`) cobre o passo que mais vai gerar dúvida. Se o APK ficar num lugar fixo (pasta de rede ou link), dá para checar versão nova dele como já se faz com o emulador. **Pergunta aberta:** o APK vem de caminho fixo ou o CS escolhe o arquivo? | ideia |
| Janela única de controle | **Feita em 18/12/2026, sai na 1.1.1** (sem Instalar APK, que o usuário deixou para depois): o `Painel.ps1` substitui os atalhos soltos por uma janela com os cartões Tablet e Celular (Abrir, Fechar, Trocar para este), Restaurar, Verificar atualizações, modo compatibilidade e a faixa de atualização. Ficam pendentes dentro dela: **Instalar APK** e **Abrir pasta de arquivos**. Detalhes e armadilhas no README. | feita (parcial) |
| Moldura (skin) de tablet e celular | Vestir o emulador com uma moldura, inclusive com a marca da In Forma, para apresentar ao cliente. **É possível:** o emulador aceita uma pasta de skin (imagem + arquivo `layout`) apontada por `skin.path` no `config.ini`; hoje o aparelho usa a skin vazia `1280x800` com `showDeviceFrame = no`, e o SDK não traz molduras prontas. Rascunho visual interativo em `docs\skin-rascunho.html`. Riscos a validar num protótipo: transparência nos cantos, botões da barra lateral e rotação; janela maior que a tela (o emulador a reduz). Sugestão: opção **desligada por padrão** no painel, por causa do PC fraco. Pedido do usuário em 18/12/2026. **Atualização (18/12/2026):** na moldura azul, a faixa de baixo leva os três botões do Android (voltar, início e recentes) no lugar do nome, e a logo da In Forma entra num selo branco no canto (embaixo à esquerda no tablet, em cima à esquerda no celular, onde a faixa de baixo é estreita). A logo foi baixada de `informa.com.br` (PNG de 666×375, margem aparada) para `docs\img\logo-informa.png`; para a versão final convém um SVG ou PNG maior. **Barra lateral do emulador (18/12/2026):** continua como janela separada colada ao lado da janela com a moldura (a skin não a controla) e soma uns 60 px de largura; com a moldura azul, voltar, início e recentes aparecem duas vezes. O rascunho mostra a barra e o aviso. Saídas: tornar os botões da moldura clicáveis no `layout` da skin (a testar) ou deixá-los decorativos; o emulador não tem opção para escondê-la, mas **dá para esconder por fora**: ela é uma janela Qt separada (classe `ToolSaveBits`, título "Emulator") e um `ShowWindow` a esconde e devolve (testado por 6 s com a janela parada, sem o emulador trazê-la de volta). Proposta no rascunho: barra escondida por padrão e um botão flutuante discreto no canto da janela (só um ícone pequeno; o rótulo "Mostrar barra" ou "Ocultar barra" aparece ao passar o mouse), mantido pelo `Iniciar.ps1` que ficaria rodando enquanto o emulador estiver aberto (uns 60 MB de memória a mais). **A testar:** mover a janela, girar o aparelho e minimizar/restaurar com a barra escondida. Alternativa: atalho de teclado global. Falta a decisão de estilos. **Implementado em 18/12/2026 (aguardando release, previsto 1.2.0):** skins `sem-moldura`, `preta`, `prata` e `azul-informa`, tela Aparência no painel, barra lateral escondida com botão discreto, e skins novas criadas só copiando uma pasta (`docs\criar-skin.md`). Validado no emulador: moldura nas duas orientações, cantos transparentes, giro do aparelho, esconder/mostrar a barra (~70 MB e ~0,6% de CPU). Os botões ◁ ○ □ da moldura azul são clicáveis (botões `back`, `home` e `app-switch` do `layout`; testado com clique real). O botão que mostra a barra lateral fica acima da janela do emulador. | feita, sai na 1.2.0 |
| Papel de parede da In Forma e tela inicial sem widgets | Pedido do usuário em 18/12/2026. **Feita, sai na 1.2.0:** na primeira abertura de cada aparelho (e depois de Restaurar) entram o papel de parede da In Forma (tablet e celular), sem os widgets que o Android traz e com o "At a Glance" desligado. **Limite:** a data no topo da tela inicial não sai (parte mínima do "At a Glance" no Pixel Launcher, sem opção para esconder). Detalhes e armadilhas no README. | feita |
| "x" na tela de carregando | Pedido do usuário em 18/12/2026. **Feita, sai na 1.2.0:** cancela a abertura e fecha o emulador (antes do boot terminar, à força, para não gravar um snapshot de Android pela metade). | feita |
| Manutenção: registros melhores, relatório de suporte e liberar espaço | Pedido do usuário em 21/12/2026. **Feita, sai na 1.3.0:** registro comum com rotação, relatório de suporte em `.zip` (com troca do nome do usuário e da máquina) e a tela Liberar espaço (boot rápido, registros antigos, temporários, e a opção de nunca guardar o boot rápido). Detalhes, testes feitos e o que ficou sem testar no README. **Falta testar:** o boot real com `-no-snapshot` (se nada é gravado em `snapshots`), a limpeza com o emulador aberto e o `adb devices` do relatório. | feita (sem release) |
| Telemetria (uso e falhas) | Pedido do usuário em 21/12/2026, **ainda sem desenho fechado**: depende de decisões dele. (1) **Para onde enviar?** Não há servidor, e um endereço de envio escrito nos scripts fica visível no repositório público (qualquer um poderia mandar dados falsos): precisa ser um destino interno com autenticação. (2) **Desligada até a pessoa aceitar** (recomendado) ou ligada por padrão? Proposta do que medir, sem dado pessoal: identificador de instalação aleatório, versão do pacote, Windows, RAM, aceleração, tempo de boot, falhas por etapa, modo compatibilidade e cancelamentos. Nunca nome de usuário, máquina, IP ou caminhos. O `Write-Log` da 1.3.0 já grava esses eventos com `chave=valor`, então o envio seria só ler o registro. | ideia (decidir destino) |
| Perguntar qual emulador abrir ao fim da instalação | **Feita em 18/12/2026, sai na 1.1.1.** A última página do instalador mostra "Qual emulador você quer abrir agora?" com Tablet (marcado), Celular e "Não abrir agora". A escolha só aparece quando o emulador abriria: some em instalação silenciosa, com falha, sem aceleração e em `/SIMULAR`. Numa atualização, o aparelho que a pessoa estava abrindo (`/ABRIR`) já vem marcado. Testada numa instalação real (Celular escolhido, Celular abriu). Não testada: o caso de atualização pela nova tela (o `/ABRIR` marcado) e o de "Não abrir agora". | feita |
| Tela de "carregando" ao abrir o emulador | **Feita em 18/12/2026, sai na 1.1.1.** Janela com o ícone do aparelho, "Abrindo o tablet/celular...", barra animada e contador de tempo, que aparece no clique e some quando o Android está pronto. Na primeira abertura de um aparelho (e depois de Restaurar) o texto explica que pode levar alguns minutos e que a janela preta é normal; nas seguintes diz que costuma levar menos de um minuto. Testada numa instalação real: primeira abertura do tablet e do celular, segunda abertura do celular (29 s) e aviso quando o emulador fecha logo ao abrir. Não testada: PC fraco (boot de vários minutos), modo compatibilidade e o limite de 8 minutos. A barra não mostra percentual, porque o Android não informa o andamento do boot. **Ajuste pedido pelo usuário em 18/12/2026:** a tela não tem botão na barra de tarefas, para não aparecer o ícone do PowerShell enquanto ela está aberta (testado com a barra real, com um teste de controle que mostra o botão quando ele existe). | feita |
| Resolver o SKIP do Google Maps | Num aparelho novo o Maps abre uma tela de login ("Make it your map") e o CS precisa tocar em SKIP uma vez por aparelho, e de novo depois de Restaurar. Tratar no primeiro boot, ou avisar na tela. | ideia |
| Estado de demonstração | Aparelho com o app instalado, login feito e dados de exemplo. Um botão "Voltar para o estado da demo" seria mais útil que o Restaurar de fábrica. | ideia |

## Personalizar a cara

| Ideia | Detalhe | Status |
|---|---|---|
| Ícone da In Forma na barra de tarefas | A janela do emulador aparece na barra de tarefas com o ícone padrão do Android Emulator (um celular azul e verde), e não com o ícone do tablet ou do celular que escolhemos. Quem abre pelo atalho vê o nosso ícone no menu Iniciar, mas depois o Windows mostra o da janela. **Feita em 18/12/2026, sai na 1.1.1.** A janela pertence ao `qemu-system-x86_64.exe` do Google, então o `Iniciar.ps1` acha a janela do aparelho enquanto espera o boot e manda `WM_SETICON` (grande e pequeno) com o `.ico` do perfil (`Set-IconeDaJanela`, no `lib.ps1`). Testada numa instalação real: o botão da barra mostra a ilustração do tablet e a do celular, o ícone continua depois que o launcher termina e depois de girar a tela. **O que a barra ainda mostra:** o nome do botão continua "qemu-system-x86_64" (é o nome do executável; mudar exigiria um `AppUserModelID` próprio, não feito) e o agrupamento continua sendo do `qemu`. Não testado: janela que o Qt recria (por exemplo, trocar o tema do emulador) e fixar o botão na barra. Pedido do usuário em 18/12/2026. | feita |
| Marca In Forma | Papel de parede, tema claro ou escuro, nome do aparelho e tela de abertura personalizada. | ideia |
| Perfis de aparelho extras | Tablet 10", celular pequeno e um perfil "Campo" (tela e DPI de um coletor real), escolhidos no primeiro uso. Os perfis ficam em `Cfg.Avds` no `config.ps1`. | ideia |
| Moldura do aparelho | Ligar `showDeviceFrame` por atalho, para gravar tela ou tirar print para cliente. | ideia |

## Apresentações e suporte

| Ideia | Detalhe | Status |
|---|---|---|
| Gravar a tela e tirar print com um clique | Salva numa pasta fixa. Lembrar da regra de apagar prints que a sessão gerou quando for teste. | ideia |
| Simular GPS e rotas | O EqM usa localização e Maps; o emulador aceita coordenadas. Um seletor "ir para este endereço" ajudaria a demonstrar o app em campo. | ideia |
| Emuladores na localização da In Forma (Recife Antigo) | Os aparelhos começarem com o GPS nas coordenadas da In Forma, no bairro do Recife Antigo, em vez do padrão do emulador (Califórnia). **Feita em 18/12/2026, sai na 1.1.1.** A cada abertura, depois do boot, o `Iniciar.ps1` roda `adb emu geo fix <longitude> <latitude>` (longitude primeiro) com as coordenadas de `Cfg.Localizacao` no `config.ps1`: -8.0618788, -34.8720034, R. da Guia (CEP 50030-210, a mesma do endereço R. da Guia, 142), obtidas no OpenStreetMap. **O mapa não localiza o número 142**: o ponto é da rua, a algumas dezenas de metros do prédio; para precisão de porta, troque os dois valores no `config.ps1` pelas coordenadas copiadas do Google Maps. **Causa escondida:** o `avdmanager` grava `hw.gps=no`, e com isso o `geo fix` responde OK mas o Android nunca recebe a posição; o instalador agora grava `hw.gps=yes`. Testada numa instalação real: o Maps abre "Latest in Recife" com o ponto azul no Recife Antigo, e depois de fechar o aparelho na Califórnia e reabrir pelo `Iniciar.ps1` ele volta ao Recife sozinho. Fuso: o aparelho usa `America/Sao_Paulo` (o mesmo horário do Recife) e o idioma segue em inglês; não mexi nesses dois. Pedido do usuário em 18/12/2026. | feita |
| Simular rede ruim ou sem sinal | Mostra como o app se comporta offline (o EqM Móvel sincroniza). | ideia |
| Relatório de suporte | Botão que junta logs, versão, RAM, WHPX e resultado do último boot num `.zip` para o CS mandar ao suporte. | ideia |

## Leveza e robustez

| Ideia | Detalhe | Status |
|---|---|---|
| Medir em PC fraco | Maior ponto não verificado do projeto: nenhuma medida de desempenho real foi feita fora da máquina de desenvolvimento (31 GB de RAM). Um assistente de desempenho detectaria RAM e núcleos e sugeriria o perfil ideal. | ideia |
| Liberar disco | Depois de usar os dois aparelhos a pasta chegou a 10,8 GB (SDK 3,4 GB; o resto provavelmente é snapshot de quick boot, não medido por arquivo). Botão para apagar o snapshot quando o espaço estiver curto. | ideia |
| Diagnóstico melhor da virtualização | Quando a aceleração falta, separar Hyper-V, Plataforma de Hipervisor e BIOS e abrir o guia certo, para evitar chamado ao TI. | ideia |
| Migração de imagem | Se uma versão futura trocar `Cfg.Imagem`, os aparelhos existentes continuam apontando para a imagem antiga. Precisa de uma migração própria (limitação conhecida do atualizador). | ideia |

## Distribuição e manutenção

| Ideia | Detalhe | Status |
|---|---|---|
| Canal beta | Pré-lançamento no GitHub que só o time interno recebe; o stable continua como está. | ideia |
| Notas da versão na janela de atualização | Mostrar o que mudou antes de o usuário decidir. As notas já existem no release. | ideia |
| Assinar o instalador | Certificado de código: evita o aviso do SmartScreen e resolve a limitação de confiança (hoje o `.sha256` não protege contra quem controla a conta do GitHub). | ideia |
| Telemetria mínima e opcional | Só "abriu o emulador" e "falhou por quê", com ciência do usuário. | ideia |

## Pendências que não são ideias novas

- Confirmar a licença dos dois PNGs de ícone: estão no repositório público e dentro do `.exe` do release.
- Confirmar a licença do Inno Setup para uso corporativo (o compilador avisa "Non-commercial use only").
- Testar atrás de proxy corporativo e numa máquina sem WHPX.
- Testar a atualização contra o GitHub de verdade quando existir uma versão posterior à 1.1.0.
