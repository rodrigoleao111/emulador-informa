# Manutenção do pacote: liberar espaço em disco e relatório de suporte. Só funções, sem janela (dá para testar sem abrir o painel).
# Carregado com ponto pelo Painel.ps1 (tela Manutenção) e pelo Relatorio.ps1. Precisa de config.ps1 e lib.ps1 já carregados.

$script:CulturaBr = [Globalization.CultureInfo]::GetCultureInfo('pt-BR')

function Get-TamanhoBytes([string]$Caminho) {
    if (-not (Test-Path -LiteralPath $Caminho)) { return [int64]0 }
    $item = Get-Item -LiteralPath $Caminho -Force -ErrorAction SilentlyContinue
    if ($item -and -not $item.PSIsContainer) { return [int64]$item.Length }
    $soma = (Get-ChildItem -LiteralPath $Caminho -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
    if ($soma) { [int64]$soma } else { [int64]0 }
}

function Format-Tamanho([double]$Bytes) {
    if ($Bytes -ge 1GB) { return ($Bytes / 1GB).ToString('N1', $script:CulturaBr) + ' GB' }
    if ($Bytes -ge 1MB) { return ($Bytes / 1MB).ToString('N0', $script:CulturaBr) + ' MB' }
    if ($Bytes -ge 1KB) { return ($Bytes / 1KB).ToString('N0', $script:CulturaBr) + ' KB' }
    if ($Bytes -gt 0) { return 'menos de 1 KB' }
    '0 KB'
}

# ---------------------------------------------------------------- Liberar espaço
# Cada item: Id, Nome, Descricao, Custo (o que a pessoa perde ao apagar), Bytes, Caminhos, ExigeFechado (os arquivos são do emulador
# em uso). Só entram itens que existem e têm algo dentro. Os dados dos aparelhos (apps, login, arquivos: userdata) NUNCA entram:
# para isso existe o "Restaurar aparelho", que pergunta e avisa.
function Get-ItensDeLimpeza($P) {
    $itens = New-Object System.Collections.ArrayList

    foreach ($a in $Cfg.Avds) {
        $dir = Join-Path $P.Avd "$($a.Nome).avd\snapshots"
        $n = Get-TamanhoBytes $dir
        if ($n -gt 0) {
            $nome = $a.Chave.ToLower()
            [void]$itens.Add([pscustomobject]@{
                Id = "snapshot-$($a.Chave)"; Nome = "Boot rápido do $nome"
                Descricao = "Cópia do estado do Android que faz o $nome abrir em cerca de 25 segundos."
                Custo = "a próxima abertura faz o boot completo (69 a 84 s numa máquina forte, mais em PC fraco). O boot rápido se forma de novo ao fechar."
                Bytes = $n; Caminhos = @($dir); ExigeFechado = $true })
        }
    }

    # Registros antigos: as cópias giradas (.1.log, .2.log...) e os de instalações anteriores (fica só o mais recente).
    $logs = @()
    if (Test-Path $P.Logs) {
        $logs += @(Get-ChildItem $P.Logs -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '\.\d\.log$' })
        $logs += @(Get-ChildItem $P.Logs -Filter 'instalacao-*.log' -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -Skip 1)
    }
    $nLogs = ($logs | Measure-Object Length -Sum).Sum
    if ($nLogs -gt 0) {
        [void]$itens.Add([pscustomobject]@{
            Id = 'logs'; Nome = 'Registros antigos'
            Descricao = 'Cópias antigas dos registros do emulador e de instalações anteriores.'
            Custo = 'nenhum. Os registros mais recentes ficam, e são eles que o suporte pede.'
            Bytes = [int64]$nLogs; Caminhos = @($logs.FullName); ExigeFechado = $false })
    }

    # Temporários: sobras de instalação e os instaladores baixados nas atualizações.
    $temp = @()
    if (Test-Path $P.Tmp) { $temp += @(Get-ChildItem $P.Tmp -Force -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName }) }
    $atual = Join-Path $env:TEMP 'InFormaEmulador-atualizacao'
    if (Test-Path $atual) { $temp += @(Get-ChildItem $atual -Force -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName }) }
    $nTemp = [int64]0
    foreach ($t in $temp) { $nTemp += (Get-TamanhoBytes $t) }
    if ($nTemp -gt 0) {
        [void]$itens.Add([pscustomobject]@{
            Id = 'temp'; Nome = 'Arquivos temporários'
            Descricao = 'Sobras de instalações e instaladores já baixados em atualizações.'
            Custo = 'nenhum. Se uma atualização futura precisar de um deles, baixa de novo.'
            Bytes = $nTemp; Caminhos = $temp; ExigeFechado = $false })
    }
    $itens.ToArray()
}

# Só apaga o que está dentro da pasta do pacote ou da pasta de temporários da atualização: uma lista com caminho errado não
# vira apagão. Devolve quantos bytes foram liberados de fato (medido antes e depois).
function Invoke-Limpeza($P, $Itens) {
    $liberado = [int64]0
    $abertoAgora = [bool](Get-EmuladorAtivo $P)
    $permitidos = @($P.Raiz, (Join-Path $env:TEMP 'InFormaEmulador-atualizacao')) | ForEach-Object { $_.TrimEnd('\') + '\' }
    foreach ($it in $Itens) {
        if ($it.ExigeFechado -and $abertoAgora) {
            Write-Log "limpeza: $($it.Id) ignorado, o emulador está aberto" 'AVISO'
            continue
        }
        $antes = [int64]0; $depois = [int64]0
        foreach ($c in $it.Caminhos) {
            $cc = [IO.Path]::GetFullPath($c)
            if (-not ($permitidos | Where-Object { $cc.StartsWith($_, [StringComparison]::OrdinalIgnoreCase) })) {
                Write-Log "limpeza: caminho fora da pasta do pacote, ignorado: $cc" 'ERRO'; continue
            }
            $antes += Get-TamanhoBytes $cc
            try { Remove-Item -LiteralPath $cc -Recurse -Force -ErrorAction Stop }
            catch { Write-Log "limpeza: não consegui apagar $cc : $($_.Exception.Message)" 'AVISO' }
            $depois += Get-TamanhoBytes $cc
        }
        $liberado += ($antes - $depois)
        Write-Log "limpeza: item=$($it.Id) liberado_mb=$([int](($antes - $depois) / 1MB))"
    }
    $liberado
}

# ---------------------------------------------------------------- Relatório de suporte
# Troca o que identifica a pessoa por marcadores: o relatório vai para o suporte, que não precisa saber o nome do usuário do
# Windows nem o da máquina. A ordem importa: as pastas mais fundas primeiro (TEMP e LOCALAPPDATA ficam dentro de USERPROFILE).
function Hide-DadosPessoais([string]$Texto) {
    if (-not $Texto) { return $Texto }
    $t = $Texto
    foreach ($par in @(@($env:TEMP, '%TEMP%'), @($env:LOCALAPPDATA, '%LOCALAPPDATA%'), @($env:APPDATA, '%APPDATA%'), @($env:USERPROFILE, '%USERPROFILE%'))) {
        if ($par[0]) { $t = $t -ireplace [regex]::Escape($par[0]), $par[1] }
    }
    foreach ($par in @(@($env:COMPUTERNAME, '<maquina>'), @($env:USERNAME, '<usuario>'))) {
        if ($par[0] -and $par[0].Length -ge 3) { $t = $t -ireplace ('(?<![\w-])' + [regex]::Escape($par[0]) + '(?![\w-])'), $par[1] }
    }
    $t
}

# Responde com o código HTTP (qualquer um serve: o que importa é a rede e o proxy deixarem passar) e o tempo.
function Test-Url([string]$Url, [int]$MsEspera = 5000) {
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        [Net.WebRequest]::DefaultWebProxy.Credentials = [Net.CredentialCache]::DefaultNetworkCredentials
        $req = [Net.HttpWebRequest]::Create($Url)
        $req.Method = 'HEAD'; $req.AllowAutoRedirect = $false; $req.Timeout = $MsEspera; $req.ReadWriteTimeout = $MsEspera; $req.UserAgent = 'EmuladorInForma'
        $sw = [Diagnostics.Stopwatch]::StartNew()
        $resp = $null
        try { $resp = $req.GetResponse() } catch [Net.WebException] { $resp = $_.Exception.Response; if (-not $resp) { throw } }
        $codigo = [int]$resp.StatusCode; $resp.Close()
        "responde (HTTP $codigo, $([int]$sw.ElapsedMilliseconds) ms)"
    } catch { "SEM RESPOSTA: $($_.Exception.Message)" }
}

# Cada bloco do relatório roda protegido: um item que não dá para ler vira uma linha de aviso, nunca derruba o relatório.
function Add-Secao([System.Text.StringBuilder]$Sb, [string]$Titulo, [scriptblock]$Corpo) {
    [void]$Sb.AppendLine('').AppendLine("== $Titulo ==")
    try { foreach ($l in @(& $Corpo)) { [void]$Sb.AppendLine([string]$l) } }
    catch { [void]$Sb.AppendLine("(não foi possível ler: $($_.Exception.Message))") }
}

# Monta o relatório e devolve o caminho do .zip. $Destino é a pasta onde o .zip é gravado.
function New-RelatorioDeSuporte($P, [string]$Destino) {
    $agora = Get-Date
    $trab = Join-Path $env:TEMP ('InFormaRelatorio-{0:yyyyMMddHHmmss}' -f $agora)
    New-Item -ItemType Directory -Force (Join-Path $trab 'registros'), (Join-Path $trab 'aparelhos') | Out-Null
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine('RELATÓRIO DE SUPORTE - Emulador In Forma').AppendLine("Gerado em: $($agora.ToString('dd/MM/yyyy HH:mm:ss'))")

    Add-Secao $sb 'Pacote' {
        "Versão: $($Cfg.Versao)"
        "Pasta de instalação: $($P.Raiz)"
        "Imagem do Android: $($Cfg.Imagem)"
    }
    Add-Secao $sb 'Computador' {
        $os = Get-CimInstance Win32_OperatingSystem
        $cs = Get-CimInstance Win32_ComputerSystem
        "Windows: $($os.Caption) $($os.OSArchitecture), versão $($os.Version)"
        "Fabricante e modelo: $($cs.Manufacturer) $($cs.Model)"
        foreach ($c in @(Get-CimInstance Win32_Processor)) { "Processador: $($c.Name.Trim()) ($($c.NumberOfCores) núcleos, $($c.NumberOfLogicalProcessors) lógicos)" }
        'Memória: {0:N1} GB no total, {1:N1} GB livres agora' -f ($os.TotalVisibleMemorySize / 1MB), ($os.FreePhysicalMemory / 1MB)
        foreach ($v in @(Get-CimInstance Win32_VideoController)) { "Vídeo: $($v.Name), driver $($v.DriverVersion) de $(if ($v.DriverDate) { $v.DriverDate.ToString('dd/MM/yyyy') } else { '?' })" }
        Add-Type -AssemblyName System.Windows.Forms
        foreach ($t in [Windows.Forms.Screen]::AllScreens) { "Tela: $($t.Bounds.Width)x$($t.Bounds.Height)$(if ($t.Primary) { ' (principal)' })" }
    }
    Add-Secao $sb 'Virtualização e aceleração' {
        $cs = Get-CimInstance Win32_ComputerSystem
        "Hipervisor do Windows presente: $($cs.HypervisorPresent)"
        if (Test-Path $P.Emulator) { (Test-Aceleracao $P).Texto -split "`r?`n" | Where-Object { $_ -and $_ -notmatch '^(accel:?|\d+)$' } | Select-Object -First 4 } else { 'O emulador não está instalado.' }
    }
    Add-Secao $sb 'Disco' {
        $raiz = [IO.Path]::GetPathRoot($P.Raiz)
        $d = New-Object IO.DriveInfo $raiz
        "Unidade $raiz : $(Format-Tamanho $d.AvailableFreeSpace) livres de $(Format-Tamanho $d.TotalSize)"
        foreach ($pasta in 'sdk', 'avd', 'home', 'logs', 'tmp', 'fundos', 'skins') {
            "  $pasta : $(Format-Tamanho (Get-TamanhoBytes (Join-Path $P.Raiz $pasta)))"
        }
        $itens = @(Get-ItensDeLimpeza $P)
        "Dá para liberar até: $(Format-Tamanho (($itens | Measure-Object Bytes -Sum).Sum))"
    }
    Add-Secao $sb 'Rede (com o proxy do Windows)' {
        foreach ($u in 'https://dl.google.com/', 'https://github.com/', 'https://aka.ms/') { "$u : $(Test-Url $u)" }
        $proxy = [Net.WebRequest]::DefaultWebProxy.GetProxy([Uri]'https://dl.google.com/')
        "Usa proxy para o Google: $(if ($proxy -and $proxy.Host -ne 'dl.google.com') { 'sim' } else { 'não' })"
    }
    Add-Secao $sb 'Atualização do pacote' {
        $r = Get-AtualizacaoRemota
        "Última versão publicada: $(if ($r) { $r.Versao } else { 'não consegui consultar' }) (instalada: $($Cfg.Versao))"
    }
    Add-Secao $sb 'Preferências do painel' {
        $arq = Join-Path $P.Home 'painel.json'
        if (Test-Path $arq) { Get-Content $arq -Raw -Encoding UTF8 } else { '(ainda não existe: valem os padrões)' }
    }
    Add-Secao $sb 'Aparelhos' {
        foreach ($a in $Cfg.Avds) {
            $dir = Join-Path $P.Avd "$($a.Nome).avd"
            if (-not (Test-Path $dir)) { "$($a.Chave): NÃO EXISTE ($($a.Nome))"; continue }
            $marcas = @('animacoes', 'fundo', 'widgets', 'idioma', 'teclado', 'animacao-apps') | ForEach-Object { "$_=$(if (Test-Path (Join-Path $P.Home "$_-$($a.Nome).ok")) { 'sim' } else { 'não' })" }
            "$($a.Chave): $(Format-Tamanho (Get-TamanhoBytes $dir)) no total, boot rápido $(Format-Tamanho (Get-TamanhoBytes (Join-Path $dir 'snapshots'))), 1ª abertura: $($marcas -join ', ')"
            $ini = Join-Path $dir 'config.ini'
            if (Test-Path $ini) { Copy-Item $ini (Join-Path $trab "aparelhos\$($a.Nome)-config.ini") }
        }
    }
    Add-Secao $sb 'Estado agora' {
        $aberto = Get-AparelhoAberto $P
        "Emulador aberto: $(if ($aberto) { $aberto } else { 'nenhum' })"
        # O adb só é chamado com o emulador aberto: com ele fechado, a consulta subiria um servidor adb à toa.
        if ($aberto -and (Test-Path $P.Adb)) { "adb devices:"; (& $P.Adb devices 2>&1 | Out-String).Trim() -split "`r?`n" | ForEach-Object { "  $_" } }
    }

    # Registros: as últimas 600 linhas de cada um (o relatório não pode virar um arquivo de dezenas de MB).
    $incluidos = @()
    if (Test-Path $P.Logs) {
        foreach ($f in @(Get-ChildItem $P.Logs -File -ErrorAction SilentlyContinue | Where-Object { $_.Extension -in '.log', '.txt' } | Sort-Object Name)) {
            try {
                $linhas = @(Get-Content -LiteralPath $f.FullName -Tail 600 -ErrorAction Stop)
                $texto = Hide-DadosPessoais ($linhas -join "`r`n")
                [IO.File]::WriteAllText((Join-Path $trab "registros\$($f.Name)"), $texto + "`r`n", $script:Utf8Bom)
                $incluidos += "  registros\$($f.Name) ($(Format-Tamanho $f.Length) no original, $($linhas.Count) linhas incluídas)"
            } catch { $incluidos += "  registros\$($f.Name) (não consegui ler: $($_.Exception.Message))" }
        }
    }
    Add-Secao $sb 'Arquivos incluídos neste relatório' { $incluidos; Get-ChildItem (Join-Path $trab 'aparelhos') -File -ErrorAction SilentlyContinue | ForEach-Object { "  aparelhos\$($_.Name)" } }
    [void]$sb.AppendLine('').AppendLine('Não vão neste relatório: dados dos aparelhos (apps, login, arquivos, capturas de tela), senhas e o nome do usuário ou da máquina (trocados por marcadores).')

    foreach ($ini in @(Get-ChildItem (Join-Path $trab 'aparelhos') -File -ErrorAction SilentlyContinue)) {
        [IO.File]::WriteAllText($ini.FullName, (Hide-DadosPessoais ([IO.File]::ReadAllText($ini.FullName))), $script:Utf8Bom)
    }
    [IO.File]::WriteAllText((Join-Path $trab 'relatorio.txt'), (Hide-DadosPessoais $sb.ToString()), $script:Utf8Bom)

    New-Item -ItemType Directory -Force $Destino | Out-Null
    $zip = Join-Path $Destino ('Relatorio-Emulador-InForma-{0:yyyyMMdd-HHmmss}.zip' -f $agora)
    try { Compress-Archive -Path (Join-Path $trab '*') -DestinationPath $zip -Force }
    finally { Remove-Item $trab -Recurse -Force -ErrorAction SilentlyContinue }
    Write-Log "relatório de suporte gerado: $(Split-Path $zip -Leaf) ($(Format-Tamanho (Get-Item $zip).Length))"
    $zip
}

# Onde gravar o relatório: a Área de Trabalho (que o OneDrive pode ter redirecionado: o .NET devolve o caminho certo), ou Documentos.
function Get-PastaDoRelatorio {
    foreach ($e in 'DesktopDirectory', 'MyDocuments') {
        $d = [Environment]::GetFolderPath($e)
        if ($d -and (Test-Path -LiteralPath $d)) { return $d }
    }
    $env:TEMP
}
