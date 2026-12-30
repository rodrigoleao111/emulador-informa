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

# Escala um formulário WinForms pela DPI do sistema (125% = 1,25). O AutoScaleMode = Dpi do WinForms não agia no PowerShell: com a tela a
# 125% o texto crescia (as fontes são em pontos) mas a janela e os controles ficavam no tamanho de 96 DPI, e os textos saíam cortados.
# Chamar com o formulário já montado, logo antes de mostrá-lo; o processo precisa ser "DPI aware" (SetProcessDPIAware) antes de criar janelas.
function Set-EscalaDoFormulario($Form) {
    Add-Type -AssemblyName System.Drawing
    $g = [Drawing.Graphics]::FromHwnd([IntPtr]::Zero); $k = $g.DpiX / 96.0; $g.Dispose()
    if ($k -gt 1.01) { $Form.Scale((New-Object Drawing.SizeF ([single]$k), ([single]$k))) }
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
    Write-Log "resultado=$Codigo $Mensagem" $(if ($Codigo -eq 'OK') { 'INFO' } else { 'ERRO' })
    if (-not $script:ModoSilencioso) { return }
    $linhas = @($Codigo, ($Mensagem -replace '[\r\n]+', ' ')) + @($script:Avisos)
    Write-ArquivoAtomico $script:ArquivoResultado (($linhas -join "`r`n") + "`r`n")
}

# ---------------------------------------------------------------- Registro (log) comum
# Um arquivo só, logs\emulador-informa.log, onde o Iniciar, o painel, o atualizador e o instalador contam o que fizeram, uma linha por
# evento: "2026-12-21T10:15:02 INFO  iniciar v1.3.0 boot completo: aparelho=Tablet segundos=84". Os eventos que valem contar
# depois (tempo de boot, falhas) levam chave=valor no texto, para dar para filtrar e somar. Passa de 1 MB: vira .1.log, .2.log... (4 cópias).
# Escrever o log NUNCA pode atrapalhar quem o escreve: qualquer falha aqui é engolida.
$script:LogCaminho = $null
$script:LogOrigem  = 'pacote'
$script:Utf8SemBom = New-Object Text.UTF8Encoding $false

function Initialize-Log($P, [string]$Origem) {
    try {
        New-Item -ItemType Directory -Force $P.Logs | Out-Null
        $script:LogCaminho = Join-Path $P.Logs 'emulador-informa.log'
        $script:LogOrigem = $Origem
    } catch { }
}

# arquivo.log -> arquivo.1.log -> ... -> arquivo.<Manter>.log (a mais antiga sai).
function Move-LogRotativo([string]$Caminho, [int]$Manter = 4) {
    try {
        if (-not (Test-Path -LiteralPath $Caminho)) { return }
        $dir = Split-Path $Caminho; $base = [IO.Path]::GetFileNameWithoutExtension($Caminho); $ext = [IO.Path]::GetExtension($Caminho)
        $ultimo = Join-Path $dir "$base.$Manter$ext"
        if (Test-Path -LiteralPath $ultimo) { Remove-Item -LiteralPath $ultimo -Force }
        for ($i = $Manter - 1; $i -ge 1; $i--) {
            $de = Join-Path $dir "$base.$i$ext"
            if (Test-Path -LiteralPath $de) { Move-Item -LiteralPath $de (Join-Path $dir "$base.$($i + 1)$ext") -Force }
        }
        Move-Item -LiteralPath $Caminho (Join-Path $dir "$base.1$ext") -Force
    } catch { }
}

function Write-Log([string]$Mensagem, [string]$Nivel = 'INFO') {
    if (-not $script:LogCaminho) { return }
    try {
        $arq = Get-Item -LiteralPath $script:LogCaminho -ErrorAction SilentlyContinue
        if ($arq -and $arq.Length -gt 1MB) { Move-LogRotativo $script:LogCaminho 4 }
        $versao = $(if ($Cfg) { [string]$Cfg.Versao } else { '?' })
        $linha = ('{0:yyyy-MM-ddTHH:mm:ss} {1,-5} {2} v{3} {4}' -f (Get-Date), $Nivel, $script:LogOrigem, $versao, ($Mensagem -replace '\s*[\r\n]+\s*', ' | ')) + "`r`n"
        $bytes = $script:Utf8SemBom.GetBytes($linha)
        # FileShare.ReadWrite: o painel, o Iniciar e o Barra podem escrever ao mesmo tempo sem um bloquear o outro.
        $fs = New-Object IO.FileStream($script:LogCaminho, [IO.FileMode]::Append, [IO.FileAccess]::Write, [IO.FileShare]::ReadWrite)
        try {
            # Arquivo novo começa com BOM: assim o Bloco de Notas e o Get-Content do PowerShell 5.1 leem os acentos certo.
            if ($fs.Length -eq 0) { $bom = $script:Utf8Bom.GetPreamble(); $fs.Write($bom, 0, $bom.Length) }
            $fs.Write($bytes, 0, $bytes.Length)
        } finally { $fs.Dispose() }
    } catch { }
}

# Para o catch dos scripts: a mensagem e o ponto do código onde estourou.
function Write-LogErro([string]$Contexto, $Erro) {
    $onde = $(if ($Erro.InvocationInfo) { "$([IO.Path]::GetFileName($Erro.InvocationInfo.ScriptName)):$($Erro.InvocationInfo.ScriptLineNumber)" } else { '' })
    Write-Log "$Contexto : $($Erro.Exception.Message) ($onde)" 'ERRO'
}

# Os registros de instalação (um por vez que o instalador roda) se acumulavam para sempre: guarda só os últimos.
function Remove-LogsDeInstalacaoAntigos($P, [int]$Manter = 5) {
    try {
        Get-ChildItem $P.Logs -Filter 'instalacao-*.log' -File -ErrorAction SilentlyContinue |
            Sort-Object LastWriteTime -Descending | Select-Object -Skip $Manter | Remove-Item -Force -ErrorAction SilentlyContinue
    } catch { }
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

# ---------------------------------------------------------------- Tela de "carregando" ao abrir o emulador
# A janela do emulador fica preta até o Android terminar de iniciar (69 a 80 s medidos no primeiro boot, mais em PC fraco).
# Esta tela mostra que algo está acontecendo. Quem a usa precisa chamar Update-TelaCarregando com frequência (ela não tem
# laço próprio: o Iniciar.ps1 espera o boot em pequenos passos e, entre eles, deixa o Windows desenhar a janela).
# Lê do .ico a imagem PNG de tamanho mais próximo de $Lado. O System.Drawing.Icon estraga ícones com PNG dentro (vira ruído).
function Get-ImagemDoIcone([string]$Caminho, [int]$Lado) {
    Add-Type -AssemblyName System.Drawing
    $b = [IO.File]::ReadAllBytes($Caminho)
    $n = [BitConverter]::ToUInt16($b, 4)
    $melhor = $null
    for ($i = 0; $i -lt $n; $i++) {
        $o = 6 + 16 * $i
        $w = if ($b[$o] -eq 0) { 256 } else { [int]$b[$o] }
        $tam = [BitConverter]::ToUInt32($b, $o + 8); $pos = [BitConverter]::ToUInt32($b, $o + 12)
        if (-not $melhor -or [math]::Abs($w - $Lado) -lt [math]::Abs($melhor.W - $Lado)) { $melhor = @{ W = $w; Tam = $tam; Pos = $pos } }
    }
    $ms = New-Object IO.MemoryStream (, $b[$melhor.Pos..($melhor.Pos + $melhor.Tam - 1)])
    New-Object Drawing.Bitmap $ms
}

# Com -Canto, a tela abre no canto inferior direito da tela em que está o mouse (e não no centro): é o que a apresentação usa, para não
# ficar uma por cima da outra.
# Com -Cancelavel, a tela ganha um "x" no canto. O clique só marca $T.Cancelado; quem chamou define $T.AoCancelar (um scriptblock) e
# ele roda de dentro de Update-TelaCarregando, na próxima vez que a tela for atualizada (a tela não tem laço próprio).
function New-TelaCarregando([string]$Titulo, [string]$Detalhe, [string]$Icone, [switch]$Cancelavel, [switch]$Canto) {
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    # Sem isto a barra "marquee" aparece como uma linha parada (o PowerShell não liga os estilos visuais do Windows sozinho).
    [System.Windows.Forms.Application]::EnableVisualStyles()
    $t = @{ Inicio = Get-Date; Fechar = $false; Cancelado = $false; Cancelando = $false; AoCancelar = $null }
    $f = New-Object System.Windows.Forms.Form
    $f.Text = 'Emulador In Forma'
    $f.FormBorderStyle = 'FixedDialog'; $f.ControlBox = $false; $f.MinimizeBox = $false; $f.MaximizeBox = $false
    $f.StartPosition = 'CenterScreen'; $f.TopMost = $true
    # Sem botão na barra de tarefas: como a janela é do powershell.exe (que roda oculto), o Windows mostraria ali o ícone azul do
    # PowerShell, e o único botão que a pessoa deve ver é o do emulador.
    $f.ShowInTaskbar = $false
    $f.ClientSize = New-Object Drawing.Size 460, 200
    if ($Canto) {
        $area = [System.Windows.Forms.Screen]::FromPoint([System.Windows.Forms.Cursor]::Position).WorkingArea
        $f.StartPosition = 'Manual'
        $f.Location = New-Object Drawing.Point ($area.Right - $f.Width - 16), ($area.Bottom - $f.Height - 16)
    }
    $f.BackColor = [Drawing.Color]::White
    $f.Font = New-Object Drawing.Font 'Segoe UI', 9
    # Fechar a tela não pode deixar o script sem ela no meio da espera: só o próprio script fecha.
    $f.Add_FormClosing({ param($s, $e) if (-not $t.Fechar) { $e.Cancel = $true } }.GetNewClosure())

    if ($Icone -and (Test-Path $Icone)) {
        try {
            $pb = New-Object System.Windows.Forms.PictureBox
            $pb.Image = Get-ImagemDoIcone $Icone 64
            $pb.SizeMode = 'Zoom'; $pb.SetBounds(20, 24, 64, 64); $f.Controls.Add($pb)
            $f.Icon = New-Object Drawing.Icon $Icone
        } catch { }
    }
    $lt = New-Object System.Windows.Forms.Label
    $lt.Text = $Titulo; $lt.Font = New-Object Drawing.Font 'Segoe UI Semibold', 13
    $lt.SetBounds(100, 22, 320, 30); $f.Controls.Add($lt)
    $ld = New-Object System.Windows.Forms.Label
    $ld.Text = $Detalhe; $ld.ForeColor = [Drawing.Color]::FromArgb(70, 70, 70)
    $ld.SetBounds(100, 56, 345, 76); $f.Controls.Add($ld)
    $bar = New-Object System.Windows.Forms.ProgressBar
    $bar.Style = 'Marquee'; $bar.MarqueeAnimationSpeed = 30
    $bar.SetBounds(20, 140, 420, 14); $f.Controls.Add($bar)
    $lm = New-Object System.Windows.Forms.Label
    $lm.ForeColor = [Drawing.Color]::Gray; $lm.Text = 'Tempo: 0:00'
    $lm.SetBounds(20, 164, 420, 22); $f.Controls.Add($lm)

    if ($Cancelavel) {
        $bx = New-Object System.Windows.Forms.Button
        $bx.Text = [string][char]0x2715; $bx.Font = New-Object Drawing.Font 'Segoe UI Symbol', 10
        $bx.FlatStyle = 'Flat'; $bx.FlatAppearance.BorderSize = 0; $bx.TabStop = $false; $bx.Cursor = 'Hand'
        $bx.ForeColor = [Drawing.Color]::FromArgb(90, 90, 90); $bx.BackColor = [Drawing.Color]::White
        $bx.SetBounds(424, 0, 36, 30)
        $bx.Add_MouseEnter({ param($s, $e) $s.BackColor = [Drawing.Color]::FromArgb(232, 17, 35); $s.ForeColor = [Drawing.Color]::White })
        $bx.Add_MouseLeave({ param($s, $e) $s.BackColor = [Drawing.Color]::White; $s.ForeColor = [Drawing.Color]::FromArgb(90, 90, 90) })
        $bx.Add_Click({ $t.Cancelado = $true }.GetNewClosure())
        (New-Object System.Windows.Forms.ToolTip).SetToolTip($bx, 'Cancelar e fechar o emulador')
        $f.Controls.Add($bx)
    }
    $t.Form = $f; $t.Titulo = $lt; $t.Detalhe = $ld; $t.Tempo = $lm
    $f.Show()
    $f.Activate()
    $t
}

# Deixa o Windows desenhar e atualiza o relógio. Barato: pode ser chamado a cada ~100 ms.
function Update-TelaCarregando($T) {
    if (-not $T -or $T.Form.IsDisposed) { return }
    $s = [int]((Get-Date) - $T.Inicio).TotalSeconds
    $T.Tempo.Text = 'Tempo: {0}:{1:00}' -f [math]::Floor($s / 60), ($s % 60)
    [System.Windows.Forms.Application]::DoEvents()
    if ($T.Cancelado -and $T.AoCancelar -and -not $T.Cancelando) { $T.Cancelando = $true; & $T.AoCancelar }
}

function Set-TelaCarregando($T, [string]$Titulo, [string]$Detalhe) {
    if (-not $T -or $T.Form.IsDisposed) { return }
    if ($Titulo)  { $T.Titulo.Text = $Titulo }
    if ($Detalhe) { $T.Detalhe.Text = $Detalhe }
    Update-TelaCarregando $T
}

function Close-TelaCarregando($T) {
    if (-not $T -or $T.Form.IsDisposed) { return }
    $T.Fechar = $true
    $T.Form.Close(); $T.Form.Dispose()
}

# Põe o GPS do aparelho na posição de $Cfg.Localizacao (o emulador recomeça na Califórnia a cada abertura). Nota: o console do
# emulador pede a ordem longitude, latitude. Devolve $true se o comando foi aceito.
function Set-LocalizacaoDoAparelho($P) {
    $l = $Cfg.Localizacao
    if (-not $l) { return $false }
    $saida = (& $P.Adb emu geo fix $l.Longitude $l.Latitude 2>&1 | Out-String)
    ($saida -match 'OK')
}

# Tira do Android o que imita o aparelho real (Pixel 7): o furo da câmera, os cantos arredondados da tela e o recuo da barra de
# status. Vem de dois overlays que o emulador liga: "com.android.internal.emulation.<perfil>" (o recorte e os cantos nas informações
# da tela) e "com.android.systemui.emulation.<perfil>" (o SystemUI, que DESENHA os cantos arredondados em preto por cima da tela:
# era a "quina preta" entre a moldura e a tela). São mutáveis: `cmd overlay disable` tira os dois e a tela vira um retângulo comum.
# O estado fica gravado no aparelho; confere a cada abertura (uma chamada de adb) e só age se ainda houver overlay ligado. O SystemUI
# só relê os cantos quando a configuração muda, então, quando algo foi desligado, a densidade é mudada em 1 dpi e restaurada.
# Isso só acontece na primeira abertura de cada aparelho. Devolve $true se não sobrou nenhum overlay desses ligado.
function Set-TelaSemRecorte($P) {
    $padrao = '^\[x\]\s+(com\.android\.(internal|systemui)\.emulation\.\S+)$'
    $ligados = @(& $P.Adb shell cmd overlay list --user 0 2>$null | ForEach-Object {
        if ("$_".Trim() -match $padrao) { $Matches[1] } })
    foreach ($o in $ligados) { & $P.Adb shell cmd overlay disable --user 0 $o 2>&1 | Out-Null }
    if ($ligados.Count -gt 0) {
        # Muda a densidade em 1 dpi e volta: uma mudança de configuração faz o SystemUI reler os cantos e o recorte. (Não use
        # `am crash` nem `force-stop` no SystemUI: o crash deixa a caixa "System UI keeps stopping" na tela, que ainda iria para o snapshot.)
        $dens = 0; $volta = 'reset'; $lida = (& $P.Adb shell wm density 2>$null | Out-String)
        if ($lida -match 'Physical density:\s*(\d+)') { $dens = [int]$Matches[1] }
        if ($lida -match 'Override density:\s*(\d+)') { $dens = [int]$Matches[1]; $volta = $dens }      # a da resolução escolhida ou a que a pessoa ajustou
        if ($dens -gt 0) {
            & $P.Adb shell wm density ($dens + 1) 2>&1 | Out-Null
            Start-Sleep -Seconds 3
            & $P.Adb shell wm density $volta 2>&1 | Out-Null
        }
    }
    $restou = @(& $P.Adb shell cmd overlay list --user 0 2>$null | Where-Object { "$_".Trim() -match $padrao })
    ($restou.Count -eq 0)
}

# Papel de parede da In Forma (tela inicial e de bloqueio), a partir de fundos\<perfil>.png. O Google Play não deixa o adb ter root e
# o seletor do Android exige toques na tela, então roda-se um pequeno programa Java (fundos\aplicar-fundo.jar, fonte e como
# recompilar em recursos\fundos) com `app_process`, como o usuário "shell" do adb, que tem a permissão SET_WALLPAPER.
# A imagem já vem no tamanho da tela e com o zoom do Android descontado (ver recursos\fundos\gerar-fundos.ps1).
# Devolve $true se o Android confirmou. Sem as imagens (ou o .jar) devolve $false sem fazer nada: quem chama não grava a marca
# e tenta de novo numa abertura futura.
function Set-FundoDeTela($P, [string]$Perfil) {
    $pasta = Join-Path $P.Raiz 'fundos'
    $imagem = Join-Path $pasta "$($Perfil.ToLower()).png"
    $jar = Join-Path $pasta 'aplicar-fundo.jar'
    if (-not (Test-Path $imagem) -or -not (Test-Path $jar)) { return $false }
    $antes = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'     # o adb escreve avisos no stderr; o que vale é a resposta do aplicador
    try {
        & $P.Adb push $jar '/data/local/tmp/aplicar-fundo.jar' 2>&1 | Out-Null
        & $P.Adb push $imagem '/data/local/tmp/fundo-informa.png' 2>&1 | Out-Null
        $saida = (& $P.Adb shell 'CLASSPATH=/data/local/tmp/aplicar-fundo.jar app_process / AplicarFundo /data/local/tmp/fundo-informa.png' 2>&1 | Out-String)
        & $P.Adb shell 'rm -f /data/local/tmp/aplicar-fundo.jar /data/local/tmp/fundo-informa.png' 2>&1 | Out-Null
        try { "$(Get-Date -Format 's') $Perfil : $($saida.Trim())" | Add-Content -Path (Join-Path $P.Logs 'fundo.log') -Encoding UTF8 } catch { }
        return ($saida -match 'ok id=')
    }
    finally { $ErrorActionPreference = $antes }
}

# Árvore de interface da tela do aparelho (uiautomator) como XML, ou $null se não deu para ler.
function Get-ArvoreDaTela($P) {
    & $P.Adb shell uiautomator dump /sdcard/ui-informa.xml 2>&1 | Out-Null
    $txt = (& $P.Adb exec-out cat /sdcard/ui-informa.xml 2>$null) -join "`n"
    $i = $txt.IndexOf('<?xml')
    if ($i -lt 0) { return $null }
    try { $d = New-Object Xml.XmlDocument; $d.LoadXml($txt.Substring($i)); $d } catch { $null }
}

# Espera o launcher carregar a tela inicial (a área de trabalho e os ícones da base na árvore da tela). Logo depois do boot ela ainda
# está vazia, e "não achei widget" seria um falso negativo. Devolve $true se carregou dentro do prazo.
function Wait-LauncherPronto($P, [int]$Segundos = 60) {
    $ate = (Get-Date).AddSeconds($Segundos)
    while ((Get-Date) -lt $ate) {
        $d = Get-ArvoreDaTela $P
        if ($d -and $d.SelectSingleNode("//node[contains(@resource-id,':id/workspace')]") -and $d.SelectSingleNode("//node[contains(@resource-id,':id/hotseat')]")) { return $true }
        & $P.Adb shell input keyevent KEYCODE_HOME 2>&1 | Out-Null
        Start-Sleep -Seconds 3
    }
    $false
}

# Pacotes donos dos widgets que estão na tela, a partir do texto de `dumpsys appwidget`. Só a seção "Widgets:" (os colocados); a
# "Providers:" lista todos os que existem. O launcher fica de fora: desativá-lo deixaria o aparelho sem tela inicial.
function Get-DonosDosWidgets([string]$Dumpsys) {
    $secao = [regex]::Match($Dumpsys, '(?ms)^Widgets:(.*?)(?=^Hosts:|\z)').Groups[1].Value
    @([regex]::Matches($secao, 'provider=ProviderId\{[^\r\n]*?cmp:ComponentInfo\{([^/}]+)/') |
        ForEach-Object { $_.Groups[1].Value } | Where-Object { $_ -notmatch 'launcher' } | Sort-Object -Unique)
}

# Os mesmos donos, lidos do aparelho. $null = não deu para ler (diferente de lista vazia, que é "não há widget").
function Read-DonosDosWidgets($P) {
    $texto = (& $P.Adb shell dumpsys appwidget 2>$null) -join "`n"
    if ($texto -notmatch '(?m)^Widgets:') { return $null }
    $donos = @(Get-DonosDosWidgets $texto)
    , $donos
}

# Deixa a tela inicial do Android limpa: sem os widgets que o launcher traz (relógio, Calendar) e com o "At a Glance" (clima e
# eventos) desligado. O "At a Glance" é a configuração secure/smartspace=0, a mesma que o interruptor das Home settings grava
# (o launcher relê ao reiniciar). A data que fica no topo é a parte mínima dele, que o Pixel Launcher não deixa esconder.
# Não há comando do adb que apague um widget, mas o launcher descarta os de um app desativado e não os traz de volta quando ele é
# reativado. Por isso os apps donos são desativados e reativados num comando só, que roda inteiro dentro do aparelho.
# Devolve $true se o launcher carregou e não sobrou widget; senão $false e quem chamou tenta de novo na próxima abertura.
function Set-TelaInicialLimpa($P) {
    $antes = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try {
        & $P.Adb shell settings put secure smartspace 0 2>&1 | Out-Null
        if (-not (Wait-LauncherPronto $P 60)) { return $false }
        Start-Sleep -Seconds 4          # os widgets são ligados à tela um instante depois do resto
        $donos = Read-DonosDosWidgets $P
        $apps = @($donos) -join ', '
        if ($donos) {
            # O launcher só descarta o widget quando recebe o aviso de que o app foi desativado, e se o app já voltou ele não descarta. No
            # primeiro boot de um PC lento esse aviso atrasa mais de 15 s: espera o widget sair em vez de um tempo fixo, com teto. O trap
            # deixa o comando terminar (e reativar os apps) mesmo se o adb cair no meio.
            $naTela = "dumpsys appwidget | sed -n '/^Widgets:/,/^Hosts:/p' | grep -qF $(@($donos | ForEach-Object { "-e '{$_/'" }) -join ' ')"
            $espera = "fim=`$((SECONDS+30)); while [ `$SECONDS -lt `$fim ] && $naTela; do sleep 1; done"
            $comando = @("trap '' HUP") + @($donos | ForEach-Object { "pm disable-user --user 0 $_" }) + $espera + @($donos | ForEach-Object { "pm enable $_" })
            & $P.Adb shell ($comando -join '; ') 2>&1 | Out-Null
            Start-Sleep -Seconds 2
            $donos = Read-DonosDosWidgets $P
        }
        $ok = ($null -ne $donos -and @($donos).Count -eq 0)
        try { "$(Get-Date -Format 's') widgets : $ok ($apps)" | Add-Content -Path (Join-Path $P.Logs 'fundo.log') -Encoding UTF8 } catch { }
        return $ok
    }
    finally { $ErrorActionPreference = $antes }
}

# Digitação pelo teclado do PC, sem nada por cima da tela do aparelho. São dois ajustes do Android:
# - stylus_handwriting_enabled=0: a tela sensível do emulador se declara também como caneta, e o Gboard, assim que baixa o modelo de
#   escrita à mão, abre o tutorial "Teste a stylus" e troca o teclado por uma barra de botões na lateral;
# - show_ime_with_hard_keyboard=0: com o teclado do PC ligado ao aparelho (hw.keyboard=yes), o teclado na tela não aparece.
# E, para os acentos e a pontuação do teclado do PC chegarem certos, o layout próprio (Set-LayoutDoTeclado).
# Devolve $true se o Android confirmou tudo; senão $false e quem chama tenta de novo na próxima abertura.
function Set-DigitacaoPeloPC($P) {
    $antes = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try {
        $ok = Set-LayoutDoTeclado $P
        foreach ($s in 'stylus_handwriting_enabled', 'show_ime_with_hard_keyboard') {
            & $P.Adb shell settings put secure $s 0 2>&1 | Out-Null
            if ((& $P.Adb shell settings get secure $s 2>$null | Out-String).Trim() -ne '0') { $ok = $false }
        }
        # Sem o sync, fechar o emulador logo depois perde o .apk recém-instalado, e a marca diria que está tudo feito.
        & $P.Adb shell sync 2>&1 | Out-Null
        return $ok
    }
    finally { $ErrorActionPreference = $antes }
}

# Animações DENTRO dos apps ligadas (animator_duration_scale=1, o padrão do Android). Até a 1.4.3 o pacote zerava também esta escala, e
# com ela em 0 a Lottie não anima: a seta da carga e da sincronização do EqM Móvel ficava parada no último quadro. As outras duas escalas
# (abrir janela e trocar de tela) continuam em 0, e quem as zera é o Iniciar.ps1, na primeira abertura.
# Devolve $true se o Android confirmou; senão $false e quem chama tenta de novo na próxima abertura.
function Set-AnimacaoDosApps($P) {
    $antes = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try {
        & $P.Adb shell settings put global animator_duration_scale 1 2>&1 | Out-Null
        ((& $P.Adb shell settings get global animator_duration_scale 2>$null | Out-String).Trim() -in '1', '1.0')
    }
    finally { $ErrorActionPreference = $antes }
}

# Mapa de teclas do emulador (opção -charmap), já entre aspas para a linha de comando; '' se o arquivo faltar, porque com um caminho que
# não existe o emulador nem abre. O mapa de fábrica não tem as letras acentuadas e as perde: neste, cada uma vai ao Android como Alt + tecla.
function Get-MapaDeTeclas($P) {
    $arq = Join-Path $P.Raiz 'teclado\emulador.kcm'
    if (Test-Path -LiteralPath $arq) { '"' + $arq + '"' } else { '' }
}

# A outra metade: instala no aparelho o layout que transforma Alt + tecla de volta na letra (teclado\teclado.apk, só dados, sem código) e o
# escolhe para o teclado físico, com um programa Java rodado pelo app_process, como o do idioma. Sem isto o Android em português adota o
# layout ABNT2, mas o emulador manda as teclas nas posições do teclado americano, e a pontuação sai trocada (";" vira "ç", "/" vira ";").
function Set-LayoutDoTeclado($P) {
    $apk = Join-Path $P.Raiz 'teclado\teclado.apk'; $jar = Join-Path $P.Raiz 'teclado\aplicar-teclado.jar'
    if (-not (Test-Path $apk) -or -not (Test-Path $jar)) { return $false }
    $antes = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try {
        & $P.Adb install -r $apk 2>&1 | Out-Null
        & $P.Adb push $jar '/data/local/tmp/aplicar-teclado.jar' 2>&1 | Out-Null
        $saida = (& $P.Adb shell 'CLASSPATH=/data/local/tmp/aplicar-teclado.jar app_process / AplicarTeclado br.com.informa.teclado' 2>&1 | Out-String).Trim()
        & $P.Adb shell 'rm -f /data/local/tmp/aplicar-teclado.jar' 2>&1 | Out-Null
        $ok = ($saida -match '^ok teclado=')
        Write-Log "layout do teclado: resposta='$(($saida -replace '\s+', ' '))'" $(if ($ok) { 'INFO' } else { 'AVISO' })
        return $ok
    }
    finally { $ErrorActionPreference = $antes }
}

# Idioma do Android: português (Brasil), com inglês de reserva ($Cfg.Idioma). Mesma técnica do papel de parede: o Google Play não
# deixa o adb ter root, então roda-se um pequeno programa Java (fundos\aplicar-idioma.jar; fonte e como recompilar em recursos\fundos)
# com `app_process`, como o usuário "shell", que tem a permissão CHANGE_CONFIGURATION. É a mesma troca de Configurações > Sistema >
# Idiomas: fica gravada no aparelho (persist.sys.locale) e o Android recria sozinho os apps que estiverem abertos.
# Devolve $true se o Android confirmou o idioma pedido; senão $false e quem chama tenta de novo numa abertura futura. Sem o .jar ou
# sem $Cfg.Idioma devolve $false sem fazer nada.
function Set-IdiomaDoAparelho($P) {
    $idioma = $Cfg.Idioma
    $jar = Join-Path (Join-Path $P.Raiz 'fundos') 'aplicar-idioma.jar'
    if (-not $idioma -or -not (Test-Path $jar)) { return $false }
    $antes = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'     # o adb escreve avisos no stderr; o que vale é a resposta do programa
    try {
        & $P.Adb push $jar '/data/local/tmp/aplicar-idioma.jar' 2>&1 | Out-Null
        $saida = (& $P.Adb shell "CLASSPATH=/data/local/tmp/aplicar-idioma.jar app_process / AplicarIdioma $idioma" 2>&1 | Out-String).Trim()
        & $P.Adb shell 'rm -f /data/local/tmp/aplicar-idioma.jar' 2>&1 | Out-Null
        $primeiro = ($idioma -split ',')[0].Trim()
        $ok = ($saida -match ('ok idioma=' + [regex]::Escape($primeiro)))
        Write-Log "idioma do aparelho: pedido=$idioma resposta='$(($saida -replace '\s+', ' '))'" $(if ($ok) { 'INFO' } else { 'AVISO' })
        return $ok
    }
    finally { $ErrorActionPreference = $antes }
}

# Print da tela do aparelho aberto, direto para a área de transferência (Ctrl+V cola em e-mail, Teams, Word...). A imagem é só a tela
# do Android (sem moldura nem barra lateral), no tamanho real do aparelho, e não deixa arquivo nenhum. O `adb exec-out` entrega o PNG
# pela saída padrão sem mexer nos bytes; o PowerShell não serve para ler binário de um comando (converte linhas), então a leitura é por
# Process. A área de transferência só funciona em thread STA (o powershell.exe do Windows já roda assim). Devolve @{ Ok; Mensagem }:
# Mensagem é o tamanho da imagem quando deu certo e o motivo, em português, quando não deu.
function Copy-PrintDoAparelho($P) {
    $bytes = $null; $bmp = $null; $proc = $null
    try {
        Add-Type -AssemblyName System.Windows.Forms, System.Drawing
        if ([Threading.Thread]::CurrentThread.GetApartmentState() -ne 'STA') { return @{ Ok = $false; Mensagem = 'A área de transferência exige uma thread STA.' } }
        $psi = New-Object Diagnostics.ProcessStartInfo
        $psi.FileName = $P.Adb; $psi.Arguments = 'exec-out screencap -p'
        $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
        $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
        $proc = [Diagnostics.Process]::Start($psi)
        $erro = $proc.StandardError.ReadToEndAsync()
        $bytes = New-Object IO.MemoryStream
        $copia = $proc.StandardOutput.BaseStream.CopyToAsync($bytes)
        if (-not $copia.Wait(15000)) {
            try { $proc.Kill() } catch { }
            return @{ Ok = $false; Mensagem = 'O aparelho não respondeu a tempo.' }
        }
        $dados = $bytes.ToArray()
        # Todo PNG começa com 0x89 'P' 'N' 'G'. Qualquer outra coisa é uma mensagem de erro do adb.
        if ($dados.Length -lt 100 -or $dados[0] -ne 0x89 -or $dados[1] -ne 0x50 -or $dados[2] -ne 0x4E -or $dados[3] -ne 0x47) {
            $e = if ($erro.Wait(2000)) { $erro.Result } else { '' }
            if ($e -match 'no devices|device not found|offline|unauthorized') { return @{ Ok = $false; Mensagem = 'O emulador não está aberto ou ainda está iniciando.' } }
            return @{ Ok = $false; Mensagem = 'Não consegui ler a tela do aparelho.' }
        }
        $bytes.Position = 0
        $img = [Drawing.Image]::FromStream($bytes)
        $bmp = New-Object Drawing.Bitmap $img      # cópia independente do fluxo
        $img.Dispose()
        # copy = $true deixa a imagem na área de transferência mesmo depois que este processo terminar; tenta de novo se outro programa a estiver usando.
        [Windows.Forms.Clipboard]::SetDataObject($bmp, $true, 10, 100)
        return @{ Ok = $true; Mensagem = "$($bmp.Width)x$($bmp.Height)" }
    }
    catch { return @{ Ok = $false; Mensagem = "Não consegui copiar: $($_.Exception.Message)" } }
    finally {
        if ($bmp) { $bmp.Dispose() }
        if ($bytes) { $bytes.Dispose() }
        if ($proc) { $proc.Dispose() }
    }
}

# Em que posição o Android está: 0, 90, 180 ou 270 (a tela do tablet e do celular é declarada em retrato, então 0 = em pé). -1 se não respondeu.
function Get-RotacaoDoAparelho($P) {
    try { if ((& $P.Adb shell dumpsys window displays 2>$null | Out-String) -match 'mDisplayRotation=ROTATION_(\d+)') { return [int]$Matches[1] } } catch { }
    return -1
}

# Gira o aparelho para 'Vertical' (em pé) ou 'Horizontal' (deitado), como o botão de girar da barra lateral do emulador (que gira a janela
# junto). O console do emulador só sabe "rotate", que dá um passo por vez numa ordem fixa (90 -> 0 -> 270 -> 180 -> 90): de deitado para em
# pé é um passo, mas de em pé para deitado são três. Por isso se lê a posição de agora e se dão só os passos que faltam. Devolve @{ Ok; Mensagem }.
function Set-OrientacaoDoAparelho($P, [string]$Alvo) {
    $epAntes = $ErrorActionPreference; $ErrorActionPreference = 'Continue'     # o Barra.ps1 roda com 'Stop', e o stderr do adb viraria exceção
    try {
        $anel = @(90, 0, 270, 180)
        $destino = $(if ($Alvo -eq 'Vertical') { 0 } else { 90 })
        $atual = Get-RotacaoDoAparelho $P
        if ($atual -lt 0) { return @{ Ok = $false; Mensagem = 'O emulador não está aberto ou ainda está iniciando.' } }
        $passos = (([array]::IndexOf($anel, $destino) - [array]::IndexOf($anel, $atual)) + 4) % 4
        for ($i = 0; $i -lt $passos; $i++) {
            $r = (& $P.Adb emu rotate 2>&1 | Out-String)
            if ($r -notmatch 'OK') { return @{ Ok = $false; Mensagem = 'O emulador não aceitou girar.' } }
            Start-Sleep -Milliseconds 600
        }
        $ate = (Get-Date).AddSeconds(6)
        while ((Get-Date) -lt $ate -and (Get-RotacaoDoAparelho $P) -ne $destino) { Start-Sleep -Milliseconds 300 }
        $agora = Get-RotacaoDoAparelho $P
        Write-Log "girar aparelho: alvo=$Alvo de=$atual passos=$passos agora=$agora"
        if ($agora -ne $destino) { return @{ Ok = $false; Mensagem = 'O aparelho não terminou de girar.' } }
        return @{ Ok = $true; Mensagem = "$atual -> $agora" }
    }
    catch { return @{ Ok = $false; Mensagem = "Não consegui girar: $($_.Exception.Message)" } }
    finally { $ErrorActionPreference = $epAntes }
}

# Ícone da In Forma na janela do emulador (barra de tarefas e Alt+Tab). A janela é do qemu do Google e sempre abre com o ícone
# padrão do Android Emulator; de fora, só se troca mandando WM_SETICON. Devolve $true se achou a janela do aparelho.
function Set-IconeDaJanela([string]$Avd, [string]$Icone) {
    if (-not ('InFormaJanela' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Text;
public static class InFormaJanela {
    delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc p, IntPtr l);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern IntPtr SendMessage(IntPtr h, int m, IntPtr w, IntPtr l);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr LoadImage(IntPtr inst, string nome, uint tipo, int cx, int cy, uint flags);
    [DllImport("user32.dll")] static extern int GetSystemMetrics(int i);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr a, int x, int y, int cx, int cy, uint f);
    [DllImport("user32.dll")] static extern bool GetCursorPos(out POINT p);
    [DllImport("user32.dll")] static extern IntPtr MonitorFromPoint(POINT p, uint flags);
    [DllImport("user32.dll")] static extern uint GetDpiForWindow(IntPtr h);
    [DllImport("user32.dll")] static extern bool GetMonitorInfo(IntPtr m, ref MONITORINFO mi);
    [DllImport("user32.dll")] static extern IntPtr SetThreadDpiAwarenessContext(IntPtr c);
    [StructLayout(LayoutKind.Sequential)] struct RECT { public int L, T, R, B; }
    [StructLayout(LayoutKind.Sequential)] struct POINT { public int X, Y; }
    [StructLayout(LayoutKind.Sequential)] struct MONITORINFO { public int Size; public RECT Monitor, Work; public int Flags; }
    static IntPtr grande = IntPtr.Zero, pequeno = IntPtr.Zero;
    static string carregado = null;
    public static bool DefinirPorHandle(IntPtr h, string ico) {
        Carregar(ico);
        if (grande == IntPtr.Zero && pequeno == IntPtr.Zero) return false;
        if (grande != IntPtr.Zero) SendMessage(h, 0x80, (IntPtr)1, grande);
        if (pequeno != IntPtr.Zero) SendMessage(h, 0x80, (IntPtr)0, pequeno);
        return true;
    }
    static void Carregar(string ico) {
        if (carregado != ico) {
            grande = LoadImage(IntPtr.Zero, ico, 1, GetSystemMetrics(11), GetSystemMetrics(12), 0x10);
            pequeno = LoadImage(IntPtr.Zero, ico, 1, GetSystemMetrics(49), GetSystemMetrics(50), 0x10);
            carregado = ico;
        }
    }
    public static bool Definir(string avd, string ico) {
        Carregar(ico);   // IMAGE_ICON, SM_CXICON/SM_CXSMICON, LR_LOADFROMFILE
        if (grande == IntPtr.Zero && pequeno == IntPtr.Zero) return false;
        bool achou = false;
        string prefixo = "Android Emulator - " + avd + ":";
        EnumWindows(delegate(IntPtr h, IntPtr l) {
            StringBuilder sb = new StringBuilder(256);
            GetWindowText(h, sb, 256);
            if (IsWindowVisible(h) && sb.ToString().StartsWith(prefixo)) {
                if (grande != IntPtr.Zero) SendMessage(h, 0x80, (IntPtr)1, grande);     // WM_SETICON, ICON_BIG
                if (pequeno != IntPtr.Zero) SendMessage(h, 0x80, (IntPtr)0, pequeno);   // ICON_SMALL
                achou = true;
            }
            return true;
        }, IntPtr.Zero);
        return achou;
    }
    // Centraliza a janela do aparelho na área útil do monitor onde está o mouse (a pessoa acabou de clicar no painel, que está
    // no monitor que ela usa). Não rouba o foco. Lado e minimo = de que tamanho deixar o lado maior da janela, o maior dos dois: em pixels
    // a 100% de escala e em pixels do monitor (0 = como o emulador a abriu). Se ela não couber na área, com o espaço da fileira de botões em cima, é reduzida. A proporção não muda, porque
    // o emulador a exige. Devolve true se achou a janela.
    public static bool Centralizar(string avd, int lado, int minimo) {
        string prefixo = "Android Emulator - " + avd + ":";
        IntPtr alvo = IntPtr.Zero;
        EnumWindows(delegate(IntPtr h, IntPtr l) {
            StringBuilder sb = new StringBuilder(256);
            GetWindowText(h, sb, 256);
            if (IsWindowVisible(h) && sb.ToString().StartsWith(prefixo)) alvo = h;
            return true;
        }, IntPtr.Zero);
        if (alvo == IntPtr.Zero) return false;
        IntPtr antes = IntPtr.Zero;
        try { antes = SetThreadDpiAwarenessContext((IntPtr)(-4)); } catch { }       // medidas em pixels reais, em qualquer escala
        try {
            RECT r; if (!GetWindowRect(alvo, out r)) return false;
            POINT p; GetCursorPos(out p);
            IntPtr mon = MonitorFromPoint(p, 2);                                     // MONITOR_DEFAULTTONEAREST
            MONITORINFO mi = new MONITORINFO(); mi.Size = Marshal.SizeOf(typeof(MONITORINFO));
            if (!GetMonitorInfo(mon, ref mi)) return false;
            int w = r.R - r.L, h2 = r.B - r.T, areaL = mi.Work.R - mi.Work.L, areaA = mi.Work.B - mi.Work.T;
            double dpi = 1; try { dpi = GetDpiForWindow(alvo) / 96.0; } catch { } if (dpi < 1) dpi = 1;
            int topo = (int)(40 * dpi), margem = (int)(4 * dpi);                     // os mesmos do Set-JanelaNaTela (Barra.ps1)
            double e = Math.Min(lado > 0 ? Math.Max(lado * dpi, minimo) / Math.Max(w, h2) : 1, Math.Min((areaL - 2 * margem) / (double)w, (areaA - topo - margem) / (double)h2));
            uint modo = 0x0015;                                                     // NOSIZE | NOZORDER | NOACTIVATE
            if (Math.Abs(e - 1) > 0.001) { w = (int)(w * e); h2 = (int)(h2 * e); modo = 0x0014; }
            int x = mi.Work.L + (areaL - w) / 2;
            int y = Math.Max(mi.Work.T + topo, mi.Work.T + (areaA - h2) / 2);
            SetWindowPos(alvo, IntPtr.Zero, x, y, w, h2, modo);
            return true;
        } finally { if (antes != IntPtr.Zero) { try { SetThreadDpiAwarenessContext(antes); } catch { } } }
    }
}
'@
    }
    try { [InFormaJanela]::Definir($Avd, $Icone) } catch { $false }
}

# Centraliza a janela do aparelho na tela, reduzindo-a se não couber. $Lado e $Minimo: ver Get-LadoDaJanela (skins.ps1); 0 = o tamanho que o emulador deu.
# Devolve $true se achou a janela.
function Set-JanelaCentralizada([string]$Avd, [int]$Lado = 0, [int]$Minimo = 0) {
    [void](Set-IconeDaJanela '' '')           # garante que o tipo C# está compilado
    try { [InFormaJanela]::Centralizar($Avd, $Lado, $Minimo) } catch { $false }
}

# Mesmo ícone, para uma janela nossa (o Form.Icon do .NET estraga .ico com PNG dentro).
function Set-IconeDoHandle([IntPtr]$Handle, [string]$Icone) {
    [void](Set-IconeDaJanela '' $Icone)       # garante que o tipo C# está compilado (não acha janela nenhuma e tudo bem)
    try { [InFormaJanela]::DefinirPorHandle($Handle, $Icone) } catch { $false }
}

# Espera $Segundos deixando a tela viva (no lugar de Start-Sleep, que a congelaria).
function Wait-ComTela($T, [double]$Segundos) {
    $ate = (Get-Date).AddSeconds($Segundos)
    while ((Get-Date) -lt $ate) { Start-Sleep -Milliseconds 100; Update-TelaCarregando $T }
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

# Qual aparelho está aberto: 'Tablet', 'Celular' ou $null. Lê o -avd da linha de comando do qemu (só desta instalação).
function Get-AparelhoAberto($P) {
    $q = @(Get-Process -Name 'qemu-system-x86_64*' -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path.StartsWith($P.Raiz, [StringComparison]::OrdinalIgnoreCase) })
    if ($q.Count -eq 0) { return $null }       # barato: só consulta o WMI quando há um qemu nosso
    foreach ($id in $q.Id) {
        $w = Get-CimInstance Win32_Process -Filter "ProcessId = $id" -ErrorAction SilentlyContinue
        if ($w -and $w.CommandLine -match '-avd\s+(\S+)') {
            $a = $Cfg.Avds | Where-Object { $_.Nome -eq $Matches[1] } | Select-Object -First 1
            if ($a) { return $a.Chave }
        }
    }
    $null
}

# Fecha o emulador pelo console (guarda o estado do aparelho) e espera sair; se não sair em 40 s, força.
function Stop-Emulador($P, [scriptblock]$AoEsperar = $null) {
    $antes = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try {
        & $P.Adb emu kill 2>&1 | Out-Null
        $ate = (Get-Date).AddSeconds(40)
        while (@(Get-EmuladorAtivo $P).Count -gt 0 -and (Get-Date) -lt $ate) { Start-Sleep -Milliseconds 200; if ($AoEsperar) { & $AoEsperar } }
        Get-EmuladorAtivo $P | Stop-Process -Force -ErrorAction SilentlyContinue
    } finally { $ErrorActionPreference = $antes }
}
