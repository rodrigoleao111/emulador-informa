# Funções comuns ao instalador e ao launcher. Compatível com Windows PowerShell 5.1.

function Get-Pastas([string]$Raiz) {
    $sdk = Join-Path $Raiz 'sdk'
    @{
        Raiz       = $Raiz
        Sdk        = $sdk
        Avd        = Join-Path $Raiz 'avd'
        Home       = Join-Path $Raiz 'home'
        Tmp        = Join-Path $Raiz 'tmp'
        Logs       = Join-Path $Raiz 'logs'
        Jdk        = Join-Path $Raiz 'jdk'
        Java       = Join-Path $Raiz 'jdk\bin\java.exe'
        Emulator   = Join-Path $sdk 'emulator\emulator.exe'
        Adb        = Join-Path $sdk 'platform-tools\adb.exe'
        SdkManager = Join-Path $sdk 'cmdline-tools\latest\bin\sdkmanager.bat'
        AvdManager = Join-Path $sdk 'cmdline-tools\latest\bin\avdmanager.bat'
    }
}

# Tudo do emulador fica dentro da pasta de instalação: não mistura com Android Studio nem deixa lixo no perfil.
function Initialize-Ambiente($P) {
    $env:ANDROID_SDK_ROOT = $P.Sdk
    $env:ANDROID_HOME     = $P.Sdk
    $env:ANDROID_AVD_HOME = $P.Avd
    $env:ANDROID_USER_HOME = $P.Home
    # Porta própria para o servidor adb: um Android Studio aberto na mesma máquina (porta 5037) não é derrubado pelo nosso adb.
    $env:ANDROID_ADB_SERVER_PORT = '5039'
    if (Test-Path $P.Java) { $env:JAVA_HOME = $P.Jdk }
    # sdkmanager (Java) passa a respeitar o proxy configurado no Windows.
    $env:JAVA_TOOL_OPTIONS = '-Djava.net.useSystemProxies=true'
    New-Item -ItemType Directory -Force $P.Avd, $P.Home | Out-Null
}

# ---------------------------------------------------------------- Progresso e resultado
# No modo silencioso (chamado pelo instalador .exe) o progresso vai para logs\progresso.txt e o fim para logs\resultado.txt;
# o .exe lê esses arquivos e desenha a barra no próprio assistente. Fora dele (atalho "Reparar"), imprime no console.
# Formato do progresso:  linha 1 = "<0-100>|<texto principal>",  linha 2 = detalhe.
# Formato do resultado:  linha 1 = OK | ACEL | ERRO,  linha 2 = mensagem,  demais linhas = avisos.
#
# Cuidado com os nomes: este arquivo é carregado com ponto no escopo do script chamador, e o PowerShell não distingue
# maiúsculas de minúsculas. Uma variável de estado chamada $script:Silencioso sobrescrevia o parâmetro -Silencioso do
# Instalar.ps1 (por isso é ModoSilencioso). Não dê a estas variáveis o nome de nenhum parâmetro.

$script:ArquivoStatus    = $null
$script:ArquivoResultado = $null
$script:ModoSilencioso       = $false
$script:PctAtual         = 0
$script:UltimoTexto      = ''
$script:UltimoDetalhe    = ''
$script:Avisos           = New-Object System.Collections.ArrayList
$script:Utf8Bom          = New-Object Text.UTF8Encoding $true

function Initialize-Progresso($P, [bool]$Silencioso) {
    $script:ModoSilencioso = $Silencioso
    if ($Silencioso) {
        $script:ArquivoStatus    = Join-Path $P.Logs 'progresso.txt'
        $script:ArquivoResultado = Join-Path $P.Logs 'resultado.txt'
        Remove-Item $script:ArquivoStatus, $script:ArquivoResultado -ErrorAction SilentlyContinue
    }
}

# Troca o conteúdo de um arquivo de uma vez só (escreve ao lado e renomeia), para o leitor nunca ver o arquivo pela metade.
function Write-ArquivoAtomico([string]$Caminho, [string]$Conteudo) {
    $tmp = "$Caminho.tmp"
    [IO.File]::WriteAllText($tmp, $Conteudo, $script:Utf8Bom)
    Move-Item -LiteralPath $tmp -Destination $Caminho -Force
}

function Set-Progresso([int]$Pct, [string]$Texto, [string]$Detalhe = '') {
    if ($Pct -lt $script:PctAtual) { $Pct = $script:PctAtual }     # a barra nunca anda para trás
    if ($Pct -gt 100) { $Pct = 100 }
    if ($Pct -eq $script:PctAtual -and $Texto -eq $script:UltimoTexto -and $Detalhe -eq $script:UltimoDetalhe) { return }
    $script:PctAtual = $Pct
    if ($Texto -ne $script:UltimoTexto) {
        if (-not $script:ModoSilencioso) { Write-Host ''; Write-Host "== $Texto" -ForegroundColor Cyan }
        $script:UltimoTexto = $Texto
    }
    $script:UltimoDetalhe = $Detalhe
    if ($script:ModoSilencioso) {
        try { Write-ArquivoAtomico $script:ArquivoStatus ("$Pct|$Texto`r`n$Detalhe`r`n") } catch { }   # leitor com o arquivo aberto: o próximo ciclo regrava
    } elseif ($Detalhe) {
        Write-Host ("`r   {0,3}%  {1}" -f $Pct, $Detalhe).PadRight(100) -NoNewline
    }
}

function Write-Ok([string]$Texto) { if (-not $script:ModoSilencioso) { Write-Host "   OK  $Texto" -ForegroundColor Green } }
function Write-Aviso([string]$Texto) {
    [void]$script:Avisos.Add($Texto)
    if (-not $script:ModoSilencioso) { Write-Host "   !!  $Texto" -ForegroundColor Yellow }
}

function Write-Resultado([string]$Codigo, [string]$Mensagem = '') {
    if (-not $script:ModoSilencioso) { return }
    $linhas = @($Codigo, ($Mensagem -replace '[\r\n]+', ' ')) + @($script:Avisos)
    Write-ArquivoAtomico $script:ArquivoResultado (($linhas -join "`r`n") + "`r`n")
}

# ---------------------------------------------------------------- Download e sdkmanager
# $Progresso (opcional) recebe: percentual 0-100, bytes lidos, bytes totais.
function Invoke-Baixar([string]$Url, [string]$Destino, [scriptblock]$Progresso = $null) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    # Proxy corporativo com autenticação do Windows.
    [Net.WebRequest]::DefaultWebProxy.Credentials = [Net.CredentialCache]::DefaultNetworkCredentials
    for ($t = 1; $t -le 3; $t++) {
        $resp = $null; $entrada = $null; $saida = $null
        try {
            $req = [Net.HttpWebRequest]::Create($Url)
            $req.UserAgent = 'EmuladorInForma'
            $resp = $req.GetResponse()
            $total = $resp.ContentLength
            $entrada = $resp.GetResponseStream()
            $saida = [IO.File]::Create($Destino)
            $buf = New-Object byte[] 262144
            $lido = 0; $ultimo = -1
            while (($n = $entrada.Read($buf, 0, $buf.Length)) -gt 0) {
                $saida.Write($buf, 0, $n)
                $lido += $n
                if ($Progresso -and $total -gt 0) {
                    $pct = [int](100 * $lido / $total)
                    if ($pct -ne $ultimo) { $ultimo = $pct; & $Progresso $pct $lido $total }
                }
            }
            return
        } catch {
            if ($t -eq 3) { throw "Falha ao baixar $Url : $($_.Exception.Message)" }
            Write-Aviso "Tentativa $t de baixar falhou, tentando de novo..."
            Start-Sleep -Seconds 3
        } finally {
            if ($saida) { $saida.Dispose() }
            if ($entrada) { $entrada.Dispose() }
            if ($resp) { $resp.Close() }
        }
    }
}

# ---------------------------------------------------------------- Atualização do próprio pacote
function Get-UrlRepositorio {
    if ($env:INFORMA_EMU_REPO_URL) { $env:INFORMA_EMU_REPO_URL.TrimEnd('/') } else { $Cfg.RepoUrl }
}

# Descobre o último release publicado. Devolve @{ Versao; Tag; Nome; UrlInstalador; UrlHash } ou $null quando não há release,
# não há internet ou qualquer coisa falha: quem chama trata $null como "nada a atualizar", sem barulho.
function Get-AtualizacaoRemota {
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        [Net.WebRequest]::DefaultWebProxy.Credentials = [Net.CredentialCache]::DefaultNetworkCredentials
        $base = Get-UrlRepositorio
        $req = [Net.HttpWebRequest]::Create("$base/releases/latest")
        $req.Method = 'HEAD'
        $req.AllowAutoRedirect = $false
        $req.Timeout = $Cfg.AtualizacaoTimeoutMs
        $req.ReadWriteTimeout = $Cfg.AtualizacaoTimeoutMs
        $req.UserAgent = 'EmuladorInForma'
        $resp = $null
        try { $resp = $req.GetResponse() }
        catch [Net.WebException] { $resp = $_.Exception.Response }     # 404 (ainda não há release) também cai aqui
        if (-not $resp) { return $null }
        try { $destino = [string]$resp.Headers['Location'] } finally { $resp.Close() }
        if ($destino -match '/releases/tag/(v?(\d+(?:\.\d+){1,3}))$') {
            $tag = $Matches[1]; $ver = [version]$Matches[2]
            $nome = "Instalar-Emulador-InForma-$ver.exe"
            return @{ Versao = $ver; Tag = $tag; Nome = $nome
                      UrlInstalador = "$base/releases/download/$tag/$nome"; UrlHash = "$base/releases/download/$tag/$nome.sha256" }
        }
        $null
    } catch { $null }
}

# $null se não há versão mais nova que a instalada.
function Test-AtualizacaoDisponivel {
    $r = Get-AtualizacaoRemota
    if ($r -and $r.Versao -gt [version]$Cfg.Versao) { $r }
}

# Caixa de mensagem que aparece na frente das outras (o launcher roda sem janela, e uma caixa comum pode nascer escondida).
function Show-CaixaTopo([string]$Texto, [string]$Icone = 'Information', [string]$Botoes = 'OK') {
    Add-Type -AssemblyName System.Windows.Forms
    $dono = New-Object System.Windows.Forms.Form
    $dono.TopMost = $true; $dono.ShowInTaskbar = $false; $dono.Opacity = 0; $dono.Width = 1; $dono.Height = 1
    $dono.StartPosition = 'CenterScreen'
    $dono.Show()
    try { [string][System.Windows.Forms.MessageBox]::Show($dono, $Texto, 'Emulador In Forma', $Botoes, $Icone) }
    finally { $dono.Close(); $dono.Dispose() }
}

# Baixa o instalador novo, confere o SHA-256 publicado ao lado dele e o executa. O instalador atualiza os scripts e confere o
# que falta, sem apagar os aparelhos (ver Instalar.ps1). $Abrir = 'Tablet'|'Celular' faz a última página oferecer abrir o emulador.
function Start-Atualizacao($P, $Info, [string]$Abrir = '') {
    $dir = Join-Path $env:TEMP 'InFormaEmulador-atualizacao'     # fora da pasta do pacote: o Instalar.ps1 apaga o tmp dela no fim
    New-Item -ItemType Directory -Force $dir | Out-Null
    Get-ChildItem $dir -File -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
    $exe = Join-Path $dir $Info.Nome
    $arqHash = "$exe.sha256"
    Invoke-Baixar $Info.UrlHash $arqHash
    Invoke-Baixar $Info.UrlInstalador $exe
    $esperado = (((Get-Content $arqHash -Raw) -split '\s+') | Where-Object { $_ } | Select-Object -First 1)
    if (-not $esperado -or $esperado.ToLower() -notmatch '^[0-9a-f]{64}$') { Remove-Item $exe -Force; throw 'O checksum publicado junto do instalador não é válido.' }
    $obtido = (Get-FileHash $exe -Algorithm SHA256).Hash.ToLower()
    if ($obtido -ne $esperado.ToLower()) { Remove-Item $exe -Force; throw 'O instalador baixado não confere com o checksum publicado; não vou executá-lo.' }
    $opcoes = @('/SP-', '/ATUALIZACAO=1', "/DIR=`"$($P.Raiz)`"")
    if ($Abrir -in 'Tablet', 'Celular') { $opcoes += "/ABRIR=$Abrir" }
    Start-Process -FilePath $exe -ArgumentList $opcoes
}

# Mostra a pergunta e, se o usuário aceitar, dispara a atualização. Devolve $true quando o instalador foi disparado
# (quem chamou deve encerrar, sem abrir o emulador). Erro ao atualizar vira um aviso e devolve $false.
function Invoke-PerguntaAtualizacao($P, $Info, [string]$Abrir = '') {
    $texto = "Há uma versão nova do Emulador In Forma: $($Info.Versao) (você está na $($Cfg.Versao)).`n`n" +
             "Atualizar agora? É rápido, não apaga os seus aparelhos virtuais, e no fim o instalador oferece abrir o emulador.`n`n" +
             "Se escolher Não, o emulador abre normalmente e esta pergunta volta na próxima vez."
    if ((Show-CaixaTopo $texto 'Question' 'YesNo') -ne 'Yes') { return $false }
    try { Start-Atualizacao $P $Info $Abrir; return $true }
    catch {
        [void](Show-CaixaTopo "Não consegui atualizar agora:`n$($_.Exception.Message)`n`nSeguindo com a versão atual." 'Warning')
        return $false
    }
}

# Roda o sdkmanager capturando a saída em blocos (ela usa retorno de carro para redesenhar a barra, então não vem em linhas).
# $AoSaida recebe cada bloco de texto, já sem códigos ANSI. Devolve @{ Codigo; Final } (Final = últimos ~4 KB, para diagnóstico).
# Bytes recebidos pela rede (placas físicas). Serve de medidor de progresso do sdkmanager: com a saída redirecionada ele
# só imprime uma linha quando CADA download termina (a imagem de 1,6 GB passa ~2 minutos sem dizer nada), e o arquivo
# parcial não aparece em disco. Medido numa instalação real: a diferença deste contador acompanha o download (~10 MB/s).
function Get-BytesRecebidos {
    try {
        $placas = @(Get-NetAdapter -Physical -ErrorAction Stop | Get-NetAdapterStatistics -ErrorAction Stop)
        if ($placas.Count -eq 0) { $placas = @(Get-NetAdapterStatistics -ErrorAction Stop) }
        [int64]($placas | Measure-Object ReceivedBytes -Sum).Sum
    } catch { [int64]0 }
}

# $AoSaida recebe cada bloco de texto; $AoTempo roda a cada ~1 s enquanto o sdkmanager não escreve nada.
function Invoke-SdkManager($P, [string[]]$Argumentos, [string[]]$Entrada = @(), [scriptblock]$AoSaida = $null, [scriptblock]$AoTempo = $null) {
    $lista = ($Argumentos | ForEach-Object { '"' + $_ + '"' }) -join ' '
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $env:ComSpec
    $psi.Arguments = '/c ""' + $P.SdkManager + '" "--sdk_root=' + $P.Sdk + '" ' + $lista + ' 2>&1"'
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardInput = $true
    $psi.RedirectStandardOutput = $true
    $proc = [Diagnostics.Process]::Start($psi)
    foreach ($linha in $Entrada) { $proc.StandardInput.WriteLine($linha) }
    $proc.StandardInput.Close()
    $buf = New-Object char[] 4096
    $final = ''
    try {
        $leitura = $proc.StandardOutput.ReadAsync($buf, 0, $buf.Length)
        while ($true) {
            if (-not $leitura.Wait(1000)) { if ($AoTempo) { & $AoTempo }; continue }
            $n = $leitura.Result
            if ($n -le 0) { break }
            $bloco = [string]::new($buf, 0, $n) -replace '\x1b\[[0-9;?]*[A-Za-z]', ''
            $leitura = $proc.StandardOutput.ReadAsync($buf, 0, $buf.Length)
            $final = ($final + $bloco); if ($final.Length -gt 4096) { $final = $final.Substring($final.Length - 4096) }
            if ($AoSaida) { & $AoSaida $bloco }
        }
        $proc.WaitForExit()
    }
    finally {
        # Se algo aqui dentro falhar, o sdkmanager (e o Android CLI que ele abre) não pode ficar baixando órfão.
        if (-not $proc.HasExited) { & taskkill.exe /PID $proc.Id /T /F 2>&1 | Out-Null }
    }
    @{ Codigo = $proc.ExitCode; Final = $final }
}

# ---------------------------------------------------------------- Configuração do AVD e aceleração
# Troca (ou acrescenta) uma chave no config.ini do AVD.
function Set-IniValor([string]$Arquivo, [string]$Chave, [string]$Valor) {
    $linhas = [System.Collections.Generic.List[string]](Get-Content -LiteralPath $Arquivo)
    $achou = $false
    for ($i = 0; $i -lt $linhas.Count; $i++) {
        if ($linhas[$i] -match ('^' + [regex]::Escape($Chave) + '\s*=')) { $linhas[$i] = "$Chave=$Valor"; $achou = $true }
    }
    if (-not $achou) { $linhas.Add("$Chave=$Valor") }
    [IO.File]::WriteAllLines($Arquivo, $linhas, (New-Object Text.UTF8Encoding $false))
}

# O -accel-check imprime o veredito em texto; o código de saída não é confiável, então decide-se pelo texto.
function Test-Aceleracao($P) {
    $saida = (& $P.Emulator -accel-check 2>&1 | Out-String)
    @{ Ok = ($saida -match 'is installed and usable'); Texto = $saida.Trim() }
}

function Get-EmuladorAtivo($P) {
    Get-Process -Name 'qemu-system-x86_64*', 'emulator*' -ErrorAction SilentlyContinue |
        Where-Object { $_.Path -and $_.Path.StartsWith($P.Raiz, [StringComparison]::OrdinalIgnoreCase) }
}
