# Instala o Emulador In Forma: JDK temporário, command-line tools, emulador, imagem do Android e os dois AVDs.
#
# Dois modos:
#   -Silencioso  chamado pelo instalador (.exe), sem janela. Escreve logs\progresso.txt e logs\resultado.txt,
#                que o .exe lê para desenhar a barra de progresso do assistente. Nunca pergunta nada.
#   (sem ele)    atalho "Reparar": roda no console, mostra o progresso e pergunta o que precisar.
#
# Pode ser executado de novo sem estragar nada, e é assim que uma ATUALIZAÇÃO funciona (o .exe novo copia os scripts e chama
# este script): se o emulador, o platform-tools e a imagem já estão instalados, nada disso é baixado outra vez; aparelhos que
# já existem NUNCA são recriados (os dados do usuário ficam), só têm o config.ini reaplicado; só aparelho que falta é criado.
#   -Forcar  usado pelo atalho "Reparar": confere/reinstala o SDK mesmo estando completo (continua sem apagar aparelhos).
# Não precisa de administrador, exceto para ligar a virtualização do Windows (pede UAC só nesse passo).
#
# -Simular OK|ERRO|ACEL  não baixa nada: percorre as telas de progresso e termina com o desfecho pedido.
#                        Serve para testar a interface do instalador (rode o .exe com /SIMULAR=OK).

param(
    [Parameter(Mandatory)][string]$Pasta,
    [switch]$AceitouLicencas,
    [switch]$Silencioso,
    [switch]$Forcar,
    [ValidateSet('', 'OK', 'ERRO', 'ACEL')][string]$Simular = ''
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\config.ps1"
. "$PSScriptRoot\lib.ps1"

$P = Get-Pastas $Pasta
New-Item -ItemType Directory -Force $P.Logs, $P.Tmp | Out-Null
Remove-LogsDeInstalacaoAntigos $P 5
Initialize-Log $P 'instalar'
Write-Log "instalação iniciada: pasta=$Pasta silencioso=$($Silencioso.IsPresent) forcar=$($Forcar.IsPresent)"
Start-Transcript -Path (Join-Path $P.Logs ('instalacao-{0:yyyyMMdd-HHmmss}.log' -f (Get-Date))) | Out-Null
Initialize-Progresso $P $Silencioso.IsPresent

function Invoke-Simulacao([string]$Cenario) {
    $etapas = @(
        @(4,  'Conferindo o computador',                           ''),
        @(14, 'Baixando o Java (temporário)',                      'Simulação: 120 de 190 MB'),
        @(20, 'Baixando as ferramentas do Android',                'Simulação: 90 de 150 MB'),
        @(36, 'Instalando o emulador',                             'Simulação: emulator-windows_x64.zip, 300 de 435 MB'),
        @(88, 'Instalando a imagem do Android 15 (arquivo grande)', 'Simulação: x86_64-35_r09.zip, 900 de 1.500 MB'),
        @(96, 'Criando os aparelhos virtuais',                     ''),
        @(99, 'Finalizando',                                       '')
    )
    foreach ($e in $etapas) {
        for ($i = 1; $i -le 4; $i++) {
            Set-Progresso ($e[0] - 4 + $i) $e[1] $e[2]
            Start-Sleep -Milliseconds 350
        }
    }
    if ($Cenario -eq 'ERRO') { throw 'Erro simulado, para testar a tela de falha.' }
    Write-Aviso 'Aviso simulado, para testar a lista de avisos.'
    if ($Cenario -eq 'ACEL') { Write-Resultado 'ACEL' 'A aceleração por hardware não está disponível (simulado).'; return }
    Write-Resultado 'OK'
}

try {
    Write-Host "Emulador In Forma $($Cfg.Versao) - instalação"
    if (-not $AceitouLicencas) { throw 'Os termos de licença não foram aceitos no instalador.' }
    Initialize-Ambiente $P

    if ($Simular) { Invoke-Simulacao $Simular; Set-Progresso 100 'Concluído'; return }

    # Já existe uma instalação completa deste SDK? Então é atualização (ou "reparar" sem -Forcar): não baixa nada que já está aí.
    $dirImagem = Join-Path $P.Sdk ($Cfg.Imagem -replace ';', '\')
    $sdkCompleto = (Test-Path $P.Emulator) -and (Test-Path $P.Adb) -and (Test-Path (Join-Path $dirImagem 'package.xml'))
    $avdsFaltando = @($Cfg.Avds | Where-Object { -not (Test-Path (Join-Path $P.Avd "$($_.Nome).avd\config.ini")) })
    $rodarSdkManager = (-not $sdkCompleto) -or $Forcar
    # O JDK e as command-line tools só servem ao sdkmanager e ao avdmanager (este último, só para criar aparelho que falta).
    $precisaFerramentas = $rodarSdkManager -or ($avdsFaltando.Count -gt 0)
    if ($sdkCompleto -and -not $precisaFerramentas) {
        Write-Ok 'Instalação existente: só vou atualizar os scripts e conferir os aparelhos'
        Set-Progresso 30 'Atualizando o programa'
    }

    # ---------------------------------------------------------------- 1. Requisitos
    Set-Progresso 1 'Conferindo o computador'

    $cs  = Get-CimInstance Win32_ComputerSystem
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
    $ramGB = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
    $threads = ($cpu | Measure-Object NumberOfLogicalProcessors -Sum).Sum

    if ($ramGB -lt $Cfg.RamMinimaGB) { throw "Memória insuficiente: $ramGB GB (mínimo $($Cfg.RamMinimaGB) GB)." }
    if ($ramGB -lt $Cfg.RamRecomendadaGB) { Write-Aviso "Memória: $ramGB GB. O emulador usa 2 GB; feche outros programas pesados antes de abri-lo." } else { Write-Ok "Memória: $ramGB GB" }
    if ($threads -lt 4) { Write-Aviso "Processador com $threads threads: vai funcionar, mas mais devagar." } else { Write-Ok "Processador: $threads threads" }

    $raizDisco = [IO.Path]::GetPathRoot($P.Raiz)
    $livreGB = [math]::Round(([IO.DriveInfo]$raizDisco).AvailableFreeSpace / 1GB, 1)
    # O mínimo cobre baixar e instalar tudo; numa atualização nada grande é baixado.
    if ($rodarSdkManager -and $livreGB -lt $Cfg.EspacoMinimoGB) { throw "Pouco espaço em $raizDisco : $livreGB GB livres (preciso de $($Cfg.EspacoMinimoGB) GB)." }
    Write-Ok "Espaço livre em $raizDisco : $livreGB GB"

    # Com o hipervisor do Windows ligado, VirtualizationFirmwareEnabled aparece como False mesmo estando tudo certo.
    if (-not ($cs.HypervisorPresent -or $cpu.VirtualizationFirmwareEnabled)) {
        Write-Aviso 'A virtualização (VT-x / AMD-V / SVM) parece desligada na BIOS. Se o emulador não abrir, ative-a na BIOS e use "Reparar instalação".'
    } else { Write-Ok 'Virtualização disponível' }

    if ($precisaFerramentas) {
        Set-Progresso 3 'Conferindo a conexão com o Google'
        try {
            Invoke-WebRequest -Uri 'https://dl.google.com/android/repository/repository2-3.xml' -Method Head -UseBasicParsing -TimeoutSec 20 | Out-Null
            Write-Ok 'Acesso a dl.google.com'
        } catch {
            throw "Não consegui acessar dl.google.com ($($_.Exception.Message)). Confira a internet, a VPN ou o proxy."
        }
    }

    # ---------------------------------------------------------------- 2. JDK (só para o sdkmanager)
    if ($precisaFerramentas -and -not (Test-Path $P.Java)) {
        Set-Progresso 4 'Baixando o Java (temporário, só para a instalação)'
        $zip = Join-Path $P.Tmp 'jdk.zip'
        $cb = { param($pct, $lido, $total) Set-Progresso (4 + [int](10 * $pct / 100)) 'Baixando o Java (temporário, só para a instalação)' ('{0:N0} de {1:N0} MB' -f ($lido / 1MB), ($total / 1MB)) }
        Invoke-Baixar $Cfg.JdkUrl $zip $cb
        Set-Progresso 14 'Preparando o Java'
        $ext = Join-Path $P.Tmp 'jdk-ext'
        New-Item -ItemType Directory -Force $ext | Out-Null
        & tar.exe -xf $zip -C $ext
        if ($LASTEXITCODE -ne 0) { throw 'Falha ao extrair o JDK.' }
        $dirJdk = Get-ChildItem $ext -Directory | Select-Object -First 1
        if (Test-Path $P.Jdk) { Remove-Item $P.Jdk -Recurse -Force }
        Move-Item $dirJdk.FullName $P.Jdk
        Remove-Item $zip -Force
    }
    Initialize-Ambiente $P
    if ($precisaFerramentas) { Write-Ok 'JDK pronto' }

    # ---------------------------------------------------------------- 3. Command-line tools
    if ($precisaFerramentas -and -not (Test-Path $P.SdkManager)) {
        Set-Progresso 15 'Baixando as ferramentas do Android'
        $zip = Join-Path $P.Tmp 'cmdline-tools.zip'
        $cb = { param($pct, $lido, $total) Set-Progresso (15 + [int](5 * $pct / 100)) 'Baixando as ferramentas do Android' ('{0:N0} de {1:N0} MB' -f ($lido / 1MB), ($total / 1MB)) }
        Invoke-Baixar $Cfg.CmdlineToolsUrl $zip $cb
        $sha1 = (Get-FileHash $zip -Algorithm SHA1).Hash.ToLower()
        if ($sha1 -ne $Cfg.CmdlineToolsSha1) { throw "O arquivo baixado das ferramentas do Android está corrompido (checksum não confere)." }
        $ext = Join-Path $P.Tmp 'cmdline-ext'
        New-Item -ItemType Directory -Force $ext | Out-Null
        & tar.exe -xf $zip -C $ext
        if ($LASTEXITCODE -ne 0) { throw 'Falha ao extrair as ferramentas do Android.' }
        $destino = Join-Path $P.Sdk 'cmdline-tools'
        New-Item -ItemType Directory -Force $destino | Out-Null
        if (Test-Path (Join-Path $destino 'latest')) { Remove-Item (Join-Path $destino 'latest') -Recurse -Force }
        Move-Item (Join-Path $ext 'cmdline-tools') (Join-Path $destino 'latest')
        Remove-Item $zip -Force
    }
    if ($precisaFerramentas) { Write-Ok 'Ferramentas prontas' }

    # ---------------------------------------------------------------- 4. Emulador e imagem
    if ($rodarSdkManager) {
    Set-Progresso 20 'Preparando a instalação do emulador'
    # Os termos foram aceitos pela pessoa na tela de licença do instalador.
    [void](Invoke-SdkManager $P @('--licenses') (1..40 | ForEach-Object { 'y' }))

    # O sdkmanager baixa três pacotes; cada um ocupa uma faixa da barra. A saída dele traz "NN%" e, às vezes, "(x MB/ y MB)".
    $faixas = @{
        'platform-tools' = @{ De = 21; Ate = 23; Texto = 'Instalando as ferramentas de depuração (adb)' }
        'emulator'       = @{ De = 23; Ate = 36; Texto = 'Instalando o emulador' }
        'imagem'         = @{ De = 36; Ate = 88; Texto = 'Instalando a imagem do Android 15 (arquivo grande, pode demorar)' }
    }
    $atual = @{ Pacote = 'platform-tools' }
    $aoSaida = {
        param([string]$Bloco)
        if     ($Bloco -match 'platform-tools')                        { $atual.Pacote = 'platform-tools' }
        elseif ($Bloco -match 'emulator')                              { $atual.Pacote = 'emulator' }
        elseif ($Bloco -match 'sys-img|system-images|x86_64|google_apis') { $atual.Pacote = 'imagem' }
        $f = $faixas[$atual.Pacote]
        $pct = $null
        $ms = [regex]::Matches($Bloco, '(\d{1,3})%')
        if ($ms.Count -gt 0) { $pct = [int]$ms[$ms.Count - 1].Groups[1].Value }
        $detalhe = $script:UltimoDetalhe
        $mb = [regex]::Match($Bloco, '\(\s*([\d.,]+)\s*MB/\s*([\d.,]+)\s*MB\)')
        $arq = [regex]::Match($Bloco, '([A-Za-z0-9_.\-]+\.zip)')
        if ($mb.Success) {
            $nome = if ($arq.Success) { $arq.Groups[1].Value + ': ' } else { '' }
            $detalhe = '{0}{1} de {2} MB' -f $nome, $mb.Groups[1].Value, $mb.Groups[2].Value
        }
        $base = if ($null -ne $pct) { $f.De + [int](($f.Ate - $f.De) * [math]::Min($pct, 100) / 100) } else { $script:PctAtual }
        Set-Progresso $base $f.Texto $detalhe
    }

    # Entre uma linha e outra o sdkmanager fica mudo (ver Get-BytesRecebidos): a cada segundo a barra anda pelo que chegou da rede.
    $redeInicial = Get-BytesRecebidos
    $aoTempo = {
        # [double] de propósito: acima de 2 GB o [math]::Max com Int64 estoura o Int32 (derrubou uma instalação real).
        $baixadoMB = [double]((Get-BytesRecebidos) - $redeInicial) / 1MB
        if ($baixadoMB -lt 0) { $baixadoMB = 0 }
        $frac = [math]::Min($baixadoMB / $Cfg.DownloadMB, 0.98)      # nunca chega a 100% por estimativa: quem fecha é o sdkmanager
        $f = if ($baixadoMB -lt 10) { $faixas['platform-tools'] } elseif ($baixadoMB -lt 450) { $faixas['emulator'] } else { $faixas['imagem'] }
        $detalhe = '{0:N0} de cerca de {1:N0} MB baixados' -f $baixadoMB, $Cfg.DownloadMB
        if ($frac -ge 0.98) { $detalhe = 'Descompactando (pode levar alguns minutos)' }
        Set-Progresso ($faixas['platform-tools'].De + [int](($faixas['imagem'].Ate - $faixas['platform-tools'].De) * $frac)) $f.Texto $detalhe
    }
    $r = Invoke-SdkManager $P (@('--install') + $Cfg.Pacotes + $Cfg.Imagem) @() $aoSaida $aoTempo
    if ($r.Codigo -ne 0) { Write-Host $r.Final; throw 'O sdkmanager falhou ao instalar o emulador e a imagem do Android.' }
    if (-not (Test-Path $P.Emulator)) { throw 'O emulador não apareceu depois da instalação.' }
    Write-Ok 'Emulador e imagem instalados'
    }

    # ---------------------------------------------------------------- 5. AVDs
    # Aparelho que já existe NÃO é recriado: --force apagaria os dados do usuário. Só ganha o config.ini reaplicado.
    $n = 0
    foreach ($a in $Cfg.Avds) {
        $n++
        $ini = Join-Path $P.Avd "$($a.Nome).avd\config.ini"
        if (Test-Path $ini) {
            Set-Progresso (88 + 4 * ($n - 1)) 'Conferindo os aparelhos virtuais' $a.Nome
        } else {
            Set-Progresso (88 + 4 * ($n - 1)) 'Criando os aparelhos virtuais (leves)' $a.Nome
            'no' | & $P.AvdManager create avd --force --name $a.Nome --package $Cfg.Imagem --device $a.Dispositivo | Out-Null
            if ($LASTEXITCODE -ne 0) { throw "Falha ao criar o aparelho virtual $($a.Nome)." }
        }
        if (-not (Test-Path $ini)) { throw "config.ini do aparelho $($a.Nome) não encontrado em $ini." }
        # A largura e a altura da tela não entram aqui: dependem da moldura, e quem as grava a cada abertura é o Set-MedidaDaTela
        # (skins.ps1). Repô-las aqui faria toda atualização do pacote descartar o boot rápido.
        $ajustes = [ordered]@{
            'hw.device.name'          = $a.Dispositivo        # também nos aparelhos que já existem: até a 1.4.5 o celular era um pixel_7
            'hw.lcd.density'          = $a.Densidade
            'hw.initialOrientation'   = $a.Orientacao
            'hw.ramSize'              = $a.RamMB
            'hw.cpu.ncore'            = $a.Nucleos
            'disk.dataPartition.size' = $a.DiscoDados
            'hw.gpu.enabled'          = 'yes'
            'hw.gpu.mode'             = 'auto'
            # O avdmanager grava hw.keyboard=no para estes dispositivos e, assim, os botões Voltar/Início/Recentes da barra lateral
            # do emulador não fazem nada (as teclas do adb funcionam). O Android Studio grava yes. Também é o que
            # permite digitar pelo teclado do PC com o da tela escondido (Set-DigitacaoPeloPC). Medido em 18/12/2026: só esta linha muda o resultado.
            'hw.keyboard'             = 'yes'
            # Mesma armadilha do hw.keyboard: o avdmanager grava hw.gps=no, e com isso o GPS do aparelho nunca recebe posição
            # (o "geo fix" responde OK, mas o provedor gps fica com "last location=null" e o Maps não acha a pessoa).
            'hw.gps'                  = 'yes'
            'hw.audioInput'           = 'no'
            'hw.audioOutput'          = 'no'
            'showDeviceFrame'         = 'no'
            'skin.name'               = "$($a.Largura)x$($a.Altura)"
            'skin.dynamic'            = 'yes'
        }
        foreach ($k in $ajustes.Keys) { Set-IniValor $ini $k $ajustes[$k] }
        Write-Ok "$($a.Nome): $($a.Largura)x$($a.Altura) a $($a.Densidade) dpi, $($a.RamMB) MB de RAM, $($a.Nucleos) núcleos"
    }

    # ---------------------------------------------------------------- 6. Aceleração
    Set-Progresso 96 'Conferindo a aceleração por hardware'
    $acel = Test-Aceleracao $P
    $codigo = 'OK'; $mensagem = ''
    if ($acel.Ok) {
        Write-Ok 'Aceleração disponível (WHPX)'
    } elseif ($Silencioso) {
        # No modo silencioso quem pergunta é o instalador (.exe); aqui só se informa.
        $codigo = 'ACEL'
        $mensagem = 'A aceleração por hardware (Plataforma de Hipervisor do Windows) não está ativa.'
    } else {
        Write-Aviso 'A aceleração por hardware não está disponível:'
        Write-Host $acel.Texto
        $resp = Read-Host 'Ativar agora a "Plataforma de Hipervisor do Windows"? Vai pedir permissão de administrador (S/N)'
        if ($resp -match '^[sSyY]') {
            $proc = Start-Process powershell.exe -Verb RunAs -Wait -PassThru -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $PSScriptRoot 'AtivarVirtualizacao.ps1')
            if ($proc.ExitCode -eq 0) { Write-Ok 'Recurso ativado. REINICIE o computador antes de abrir o emulador.' }
            else { Write-Aviso 'Não consegui ativar. Peça ao TI para habilitar "Plataforma de Hipervisor do Windows" e a virtualização na BIOS.' }
        } else {
            Write-Aviso 'Sem a aceleração o emulador não abre. Ative "Plataforma de Hipervisor do Windows" e reinicie.'
        }
    }

    # ---------------------------------------------------------------- Limpeza
    # O JDK só serve ao sdkmanager/avdmanager; sai para poupar ~300 MB. Um novo "reparar" baixa de novo.
    Set-Progresso 99 'Finalizando'
    Get-Process java -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path.StartsWith($P.Jdk, [StringComparison]::OrdinalIgnoreCase) } | Stop-Process -Force
    Remove-Item $P.Jdk, $P.Tmp -Recurse -Force -ErrorAction SilentlyContinue
    # O sdkmanager novo baixa o "Android CLI" (~260 MB) para dentro do home; depois da instalação nada usa isso.
    Remove-Item (Join-Path $P.Home 'cli'), (Join-Path $P.Home 'bin') -Recurse -Force -ErrorAction SilentlyContinue

    Set-Progresso 100 'Concluído'
    Write-Resultado $codigo $mensagem
    if (-not $Silencioso) {
        Write-Host ''
        Write-Host 'Instalação concluída. Abra "Emulador In Forma - Tablet" ou "- Celular" no menu Iniciar.' -ForegroundColor Green
        Start-Sleep -Seconds 4
    }
}
catch {
    Write-Host "ERRO: $($_.Exception.Message)" -ForegroundColor Red
    Write-Resultado 'ERRO' $_.Exception.Message
    if (-not $Silencioso) {
        Write-Host "O registro completo está em $($P.Logs)"
        Read-Host 'Pressione Enter para fechar'
    }
    exit 1
}
finally {
    Stop-Transcript | Out-Null
}
