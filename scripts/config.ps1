# Configuração única do pacote "Emulador In Forma".
# Para trocar a versão do Android, o tamanho da RAM ou a resolução, mexa só aqui.
#
# Por que resolução menor: o app foi validado em 1920x1200 a 320 dpi (960x600 dp). Em 1280x800 a 213 dpi
# a tela tem as mesmas dimensões em dp (o layout não muda), com menos da metade dos pixels para renderizar.
# O mesmo vale para o celular: 720x1600 a 320 dpi = 360x800 dp.

$Cfg = @{
    Versao           = '1.4.5'

    # Atualização: a cada abertura do emulador, pergunta ao GitHub qual é o último release (página /releases/latest, que
    # responde com um redirecionamento para a tag; não usa a API, então não tem limite de consultas por IP). Os releases
    # trazem o instalador e o .sha256 dele. Em teste, a variável de ambiente INFORMA_EMU_REPO_URL aponta para um servidor local.
    # Posição inicial do GPS dos aparelhos: R. da Guia, 142, Bairro do Recife (CEP 50030-210). Coordenadas do OpenStreetMap para a
    # rua nesse CEP (o mapa não localiza o número 142: o ponto é da rua, a algumas dezenas de metros). Texto, e não número, para
    # o ponto decimal nunca virar vírgula na linha de comando. O padrão do emulador é a Califórnia.
    Localizacao = @{ Latitude = '-8.0618788'; Longitude = '-34.8720034'; Descricao = 'In Forma, R. da Guia, 142, Recife' }

    # Idioma do Android, em ordem de preferência: o primeiro é o do sistema e os seguintes cobrem o que não estiver traduzido.
    # Aplicado uma vez por aparelho, na primeira abertura (e depois de Restaurar). Quem quiser voltar ao inglês troca em
    # Configurações > Sistema > Idiomas: como a marca da primeira abertura já existe, o pacote não troca de novo.
    Idioma = 'pt-BR,en-US'

    RepoUrl              = 'https://github.com/rodrigoleao111/emulador-informa'
    AtualizacaoTimeoutMs = 4000

    # O site (GitHub Pages, pasta docs\): a tela "Ver apresentação" do painel abre as páginas de vídeos dele no navegador.
    SiteUrl              = 'https://rodrigoleao111.github.io/emulador-informa'

    # Baixados na instalação (não vão dentro do instalador: os termos do SDK do Google restringem redistribuição).
    JdkUrl           = 'https://aka.ms/download-jdk/microsoft-jdk-17-windows-x64.zip'
    CmdlineToolsUrl  = 'https://dl.google.com/android/repository/commandlinetools-win-17093898_latest.zip'
    CmdlineToolsSha1 = '967ec3b35648fec8bb5720e2745b04073767a1ce'

    # google_apis_playstore = traz o app Google Maps (com.google.android.apps.maps), que o EqM Móvel abre para traçar rota.
    # Conferido numa imagem android-35 google_apis_playstore; a variante google_apis (sem Play Store) NÃO foi conferida.
    Imagem           = 'system-images;android-35;google_apis_playstore;x86_64'

    # Apps do Google que vêm na imagem e o CS não usa; são desligados no primeiro boot de cada aparelho (consomem RAM).
    # Maps, Chrome, Play Store, Play Services, busca, agenda e contatos ficam.
    AppsDesligar     = @(
        'com.google.android.youtube', 'com.google.android.apps.youtube.music', 'com.google.android.apps.youtube.kids',
        'com.google.android.apps.photos', 'com.google.android.apps.docs', 'com.google.android.gm',
        'com.google.android.apps.chromecast.app'
    )
    Pacotes          = @('platform-tools', 'emulator')
    # Soma aproximada do que o sdkmanager baixa (platform-tools 8 MB + emulador 436 MB + imagem 1,6 GB, medido em 17/12/2026).
    # Só calibra a barra de progresso; se a imagem mudar, ajuste aqui.
    DownloadMB       = 2100

    # Requisitos da máquina
    # Medido: depois de abrir os dois aparelhos uma vez a pasta chegou a 10,8 GB (SDK 3,4 GB + o resto nos AVDs, provavelmente
    # o snapshot do quick boot, ~2 GB por aparelho com 2 GB de RAM), mais ~2,5 GB de downloads temporários durante a instalação.
    EspacoMinimoGB   = 15
    RamMinimaGB      = 4
    RamRecomendadaGB = 8

    # O Dispositivo do celular é o genérico de propósito: com o nome de um Pixel que tem furo de câmera, o emulador liga o furo no Android uns
    # segundos depois do boot. O resto do aparelho sai igual.
    #
    # Telas: as outras resoluções que o botão da barra oferece (a do próprio aparelho entra sozinha, como "padrão"). Todas têm a
    # proporção exata do aparelho (16:10 no tablet, 9:20 no celular): com outra, sobram bordas pretas na tela. A densidade vai junto (é o
    # "Tamanho da exibição" do Android) e decide o tamanho de textos e botões: em Full HD+ eles ficam com 75% do tamanho padrão, para caber
    # mais na tela. No tablet o lado menor tem de dar 600 dp ou mais (altura x 160 / densidade), senão os apps passam a
    # usar o layout de celular; no celular, menos de 600.
    Avds = @(
        @{ Chave = 'Tablet';  Nome = 'InForma_Tablet';  Dispositivo = 'pixel_tablet'; Largura = 1280; Altura = 800;  Densidade = 213; Orientacao = 'landscape'; RamMB = 2048; Nucleos = 2; DiscoDados = '4G'
           Telas = @(
               @{ Largura = 960;  Altura = 600;  Densidade = 160; Rotulo = 'menor' },
               @{ Largura = 1600; Altura = 1000; Densidade = 240; Rotulo = 'maior' },
               @{ Largura = 1920; Altura = 1200; Densidade = 240; Rotulo = 'Full HD+' }
           ) },
        @{ Chave = 'Celular'; Nome = 'InForma_Celular'; Dispositivo = 'medium_phone'; Largura = 720;  Altura = 1600; Densidade = 320; Orientacao = 'portrait';  RamMB = 2048; Nucleos = 2; DiscoDados = '4G'
           Telas = @(
               @{ Largura = 540;  Altura = 1200; Densidade = 240; Rotulo = 'menor' },
               @{ Largura = 900;  Altura = 2000; Densidade = 360; Rotulo = 'maior' },
               @{ Largura = 1080; Altura = 2400; Densidade = 360; Rotulo = 'Full HD+' }
           ) }
    )
}

