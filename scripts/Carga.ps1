# Aplica uma carga pronta (o banco do EqM Móvel e a pasta Anexos) no app instalado no aparelho aberto. É o botão de carga acima da janela
# do emulador: o Barra.ps1 abre este script à parte, porque copiar uma carga grande leva tempo e travaria os botões.
#
#   1. acha os EqM Móvel instalados (se houver mais de um, pergunta qual; se não houver nenhum, oferece instalar um .apk e segue);
#   2. pede o arquivo: o .zip de backup do app (a senha é o último bloco do nome) ou o .db solto, com a pasta Anexos;
#   3. se o app já tem carga, pergunta se quer substituir;
#   4. numa cópia do banco, aponta os anexos para a pasta do app escolhido (o arquivo original nunca é alterado);
#   5. copia para uma pasta ao lado, confere, fecha o app, troca e abre o app.
# Até a troca do passo 5 nada do que está no aparelho é tocado. A lógica sem janela está no carga-logica.ps1.

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type -Namespace InForma -Name CargaShell -MemberDefinition '[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();'
[void][InForma.CargaShell]::SetProcessDPIAware()
[System.Windows.Forms.Application]::EnableVisualStyles()
. "$PSScriptRoot\config.ps1"
. "$PSScriptRoot\lib.ps1"
. "$PSScriptRoot\ui.ps1"
. "$PSScriptRoot\carga-logica.ps1"

$P = Get-Pastas (Split-Path $PSScriptRoot -Parent)
Initialize-Ambiente $P
Initialize-Log $P 'carga'

# Uma carga por vez: um segundo clique no botão com a janela já aberta não faz nada.
$mutex = New-Object Threading.Mutex($false, 'Local\InFormaEmuladorCarga')
$temMutex = $false
try { $temMutex = $mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $temMutex = $true }
if (-not $temMutex) { exit 0 }

$script:Tela = $null
$icone = Join-Path $P.Raiz 'icones\tablet.ico'

# Roda o adb mantendo a tela viva. Devolve @{ Codigo; Saida }. A saída do adb é UTF-8 (nomes de arquivo com acento).
function Invoke-Adb([string]$Argumentos, [int]$Segundos = 30) {
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $P.Adb; $psi.Arguments = $Argumentos
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
    $psi.StandardOutputEncoding = [Text.Encoding]::UTF8; $psi.StandardErrorEncoding = [Text.Encoding]::UTF8
    $proc = [Diagnostics.Process]::Start($psi)
    try {
        $saida = $proc.StandardOutput.ReadToEndAsync(); $erro = $proc.StandardError.ReadToEndAsync()
        $ate = (Get-Date).AddSeconds($Segundos)
        while (-not $proc.WaitForExit(80)) {
            Update-TelaCarregando $script:Tela
            if ((Get-Date) -gt $ate) { try { $proc.Kill() } catch { }; throw 'O aparelho não respondeu a tempo.' }
        }
        [void][Threading.Tasks.Task]::WaitAll(@($saida, $erro), 3000)
        @{ Codigo = $proc.ExitCode; Saida = $(if ($saida.IsCompleted) { $saida.Result } else { '' }) + $(if ($erro.IsCompleted) { $erro.Result } else { '' }) }
    }
    finally { $proc.Dispose() }
}
# Os comandos vão entre aspas para o adb entregá-los inteiros ao Android; por isso nenhum deles pode ter aspas duplas.
function Invoke-NoAparelho([string]$Comando, [int]$Segundos = 30) { (Invoke-Adb "shell `"$Comando`"" $Segundos).Saida }

# Nenhum EqM Móvel instalado: oferece escolher o .apk. Devolve $true se a pessoa quis.
function Show-SemEqm {
    $t = New-Object System.Windows.Forms.Form
    $t.Text = 'Aplicar carga no EqM Móvel'
    $t.AutoScaleMode = 'None'
    $t.FormBorderStyle = 'FixedDialog'; $t.MaximizeBox = $false; $t.MinimizeBox = $false
    $t.StartPosition = 'CenterScreen'; $t.TopMost = $true; $t.BackColor = $corFundo; $t.Font = $fonte
    $t.Controls.Add((New-Rotulo 'O EqM Móvel não está instalado' $fonteNome $corTexto 24 16 412 30))
    $t.Controls.Add((New-Rotulo 'Escolha o .apk do EqM Móvel que você quer instalar neste aparelho. Depois da instalação, você escolhe a carga.' $fontePequena $corCinza 24 50 412 40 'TopLeft'))
    $b = New-Botao 'Escolher o .apk' 156 108 150 36 $true $corFundo
    $b.Add_Click({ param($s, $e) $s.FindForm().Tag = $true; $s.FindForm().Close() })
    $c = New-Botao 'Cancelar' 316 108 120 36 $false $corFundo
    $c.Add_Click({ param($s, $e) $s.FindForm().Close() })
    $t.Controls.Add($b); $t.Controls.Add($c); $t.AcceptButton = $b; $t.CancelButton = $c
    $t.ClientSize = New-Object Drawing.Size 460, 164
    $t.Add_Shown({ param($s, $e) $s.Activate() })
    Set-EscalaDoFormulario $t
    [void]$t.ShowDialog()
    $quis = [bool]$t.Tag
    $t.Dispose()
    $quis
}

# Mais de um EqM Móvel instalado: um botão por app. Devolve o app escolhido ou $null.
function Show-EscolhaDoApp($Apps) {
    $t = New-Object System.Windows.Forms.Form
    $t.Text = 'Aplicar carga no EqM Móvel'
    $t.AutoScaleMode = 'None'
    $t.FormBorderStyle = 'FixedDialog'; $t.MaximizeBox = $false; $t.MinimizeBox = $false
    $t.StartPosition = 'CenterScreen'; $t.TopMost = $true; $t.BackColor = $corFundo; $t.Font = $fonte
    $t.Controls.Add((New-Rotulo 'Em qual EqM Móvel?' $fonteNome $corTexto 24 16 412 30))
    $t.Controls.Add((New-Rotulo 'Há mais de um instalado neste aparelho.' $fontePequena $corCinza 24 46 412 22))
    $y = 82
    foreach ($a in $Apps) {
        $b = New-Botao "$($a.Nome)   $($a.Versao)" 24 $y 412 42 $false $corFundo
        $b.Tag = $a
        $b.Add_Click({ param($s, $e) $s.FindForm().Tag = $s.Tag; $s.FindForm().Close() })
        $t.Controls.Add($b); $y += 50
    }
    $c = New-Botao 'Cancelar' 316 ($y + 8) 120 36 $false $corFundo
    $c.Add_Click({ param($s, $e) $s.FindForm().Close() })
    $t.Controls.Add($c); $t.CancelButton = $c
    $t.ClientSize = New-Object Drawing.Size 460, ($y + 60)
    $t.Add_Shown({ param($s, $e) $s.Activate() })
    Set-EscalaDoFormulario $t
    [void]$t.ShowDialog()
    $escolhido = $t.Tag
    $t.Dispose()
    $escolhido
}

# O seletor do Windows, na frente do emulador (precisa de uma janela dona que esteja no topo). Devolve o caminho ou ''.
function Show-Seletor($Dialogo, [string]$Propriedade) {
    $dono = New-Object System.Windows.Forms.Form
    $dono.TopMost = $true; $dono.ShowInTaskbar = $false; $dono.Opacity = 0; $dono.Width = 1; $dono.Height = 1; $dono.StartPosition = 'CenterScreen'
    $dono.Show(); $dono.Activate()
    try { if ($Dialogo.ShowDialog($dono) -eq 'OK') { [string]$Dialogo.$Propriedade } else { '' } }
    finally { $dono.Close(); $dono.Dispose(); $Dialogo.Dispose() }
}
function Get-ArquivoDoApk {
    $d = New-Object System.Windows.Forms.OpenFileDialog
    $d.Title = 'Escolha o .apk do EqM Móvel para instalar'
    $d.Filter = 'Aplicativo Android (*.apk)|*.apk'
    Show-Seletor $d 'FileName'
}
function Get-ArquivoDaCarga {
    $d = New-Object System.Windows.Forms.OpenFileDialog
    $d.Title = 'Escolha a carga: o backup (.zip) ou o banco (.db) do EqM Móvel'
    $d.Filter = 'Carga do EqM Móvel (*.zip;*.db)|*.zip;*.db'
    Show-Seletor $d 'FileName'
}

# A pasta Anexos que acompanha um .db solto: a que está ao lado dele ou a que a pessoa apontar. '' = carga sem anexos; $null = desistiu.
function Get-PastaDeAnexos([string]$Banco) {
    $ao_lado = Join-Path (Split-Path $Banco) 'Anexos'
    if (Test-Path -LiteralPath $ao_lado -PathType Container) { return $ao_lado }
    $r = Show-CaixaTopo "Não há uma pasta Anexos ao lado do banco escolhido.`n`nQuer escolher a pasta Anexos? (Não = aplicar só o banco)" 'Question' 'YesNoCancel'
    if ($r -eq 'Cancel') { return $null }
    if ($r -eq 'No') { return '' }
    $d = New-Object System.Windows.Forms.FolderBrowserDialog
    $d.Description = 'Escolha a pasta Anexos da carga'; $d.ShowNewFolderButton = $false; $d.SelectedPath = Split-Path $Banco
    $pasta = Show-Seletor $d 'SelectedPath'
    if ($pasta) { $pasta } else { $null }
}

function New-PastaDeTrabalho {
    $d = Join-Path $P.Tmp ('carga-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Force $d | Out-Null
    $d
}

function Open-App([string]$Pacote) {
    # Pelo nome da tela inicial, e não com o "monkey", que tem fama de mexer na rotação automática do aparelho.
    $saida = Invoke-NoAparelho "am start -n `$(cmd package resolve-activity --brief -c android.intent.category.LAUNCHER $Pacote | tail -n 1)"
    if ($saida -match 'Error') { throw 'Não consegui abrir o EqM Móvel.' }
}

$trabalho = $null; $app = $null; $arquivo = ''; $noAparelho = $false; $aviso = ''
try {
    Write-Log 'aplicar carga: pedida'
    if ((Invoke-NoAparelho 'getprop sys.boot_completed').Trim() -ne '1') { throw 'O aparelho ainda está iniciando. Espere a tela inicial do Android e tente de novo.' }

    $apps = @(ConvertFrom-ListaDeApps (Invoke-NoAparelho $script:ComandoDosApps))
    if ($apps.Count -eq 0) {
        $apk = $(if (Show-SemEqm) { Get-ArquivoDoApk } else { '' })
        if (-not $apk) { Write-Log 'aplicar carga: não há EqM Móvel instalado e nenhum .apk foi escolhido'; exit 0 }
        $script:Tela = New-TelaCarregando 'Instalando o EqM Móvel...' 'Isso pode levar alguns segundos.' $icone
        $instalou = Invoke-Adb "install -t `"$apk`"" 600           # -t: aceita também o .apk de depuração
        if ($instalou.Saida -notmatch '(?m)^Success') { throw (Get-MotivoDaInstalacao $instalou.Saida) }
        $apps = @(ConvertFrom-ListaDeApps (Invoke-NoAparelho $script:ComandoDosApps))
        if ($apps.Count -eq 0) { throw "O app foi instalado, mas não é um EqM Móvel.`n`nClique de novo no botão de carga e escolha o .apk do EqM Móvel." }
        Write-Log "EqM Móvel instalado: app=$($apps[0].Pacote) versao=$($apps[0].Versao)"
        Close-TelaCarregando $script:Tela; $script:Tela = $null
    }
    $app = $(if ($apps.Count -eq 1) { $apps[0] } else { Show-EscolhaDoApp $apps })
    if (-not $app) { Write-Log 'aplicar carga: cancelada na escolha do app'; exit 0 }

    $arquivo = Get-ArquivoDaCarga
    if (-not $arquivo) { Write-Log 'aplicar carga: cancelada na escolha do arquivo'; exit 0 }
    $ehZip = [IO.Path]::GetExtension($arquivo) -eq '.zip'

    if ($ehZip) {
        $script:Tela = New-TelaCarregando 'Aplicando a carga...' 'Abrindo o backup.' $icone
        $trabalho = New-PastaDeTrabalho
        $tarefa = [InForma.ZipDaCarga]::ExtrairAsync($arquivo, (Get-SenhaDoBackup $arquivo), $trabalho)
        while (-not $tarefa.IsCompleted) { Wait-ComTela $script:Tela 0.1 }
        if ($tarefa.IsFaulted) {
            $e = $tarefa.Exception.GetBaseException()
            if ($e -is [UnauthorizedAccessException] -and $e.Message -eq 'A senha não confere.') {
                throw "A senha do .zip não confere.`n`nEla é lida do último bloco do nome do arquivo (o id do aparelho): se o arquivo foi renomeado, volte ao nome original, como`neqmmovel_backup_01_01_2026_10_00_00_share_<id do aparelho>.zip"
            }
            throw $e
        }
        $banco = Join-Path $trabalho $script:NomeDoBanco
        $anexos = Join-Path $trabalho 'Anexos'
        if (-not (Test-Path -LiteralPath $banco)) { throw "Não há um $script:NomeDoBanco dentro do .zip escolhido." }
    } else {
        $banco = $arquivo
        $anexos = Get-PastaDeAnexos $banco
        if ($null -eq $anexos) { Write-Log 'aplicar carga: cancelada na escolha dos anexos'; exit 0 }
    }
    if (-not (Test-BancoSqlite $banco)) { throw 'O arquivo escolhido não é um banco de dados do EqM Móvel.' }
    $totalAnexos = $(if ($anexos -and (Test-Path -LiteralPath $anexos)) { @(Get-ChildItem -LiteralPath $anexos -File -Recurse -Force).Count } else { 0 })

    $existe = ConvertFrom-OQueExiste (Invoke-NoAparelho (Get-ComandoDoQueExiste $app.Pacote))
    if ($existe.Banco -or $existe.Anexos -gt 0) {
        Close-TelaCarregando $script:Tela; $script:Tela = $null
        $tem = @($(if ($existe.Banco) { 'um banco' }), $(if ($existe.Anexos -gt 0) { "$($existe.Anexos) anexo(s)" }) | Where-Object { $_ }) -join ' e '
        $fica = $(if ($existe.Anexos -gt 0 -and $totalAnexos -eq 0) { "`n`nA carga escolhida não tem anexos: os que estão no aparelho ficam como estão." } else { '' })
        $r = Show-CaixaTopo "O $($app.Nome) já tem $tem neste aparelho.`n`nSubstituir pela carga escolhida? O que foi feito no app e ainda não foi sincronizado se perde.$fica" 'Warning' 'YesNo'
        if ($r -ne 'Yes') { Write-Log 'aplicar carga: o usuário não quis substituir'; exit 0 }
    }
    if (-not $script:Tela) { $script:Tela = New-TelaCarregando 'Aplicando a carga...' ' ' $icone }

    if (-not $ehZip) {
        $trabalho = New-PastaDeTrabalho
        $banco = Join-Path $trabalho $script:NomeDoBanco
        Copy-Item -LiteralPath $arquivo $banco
        (Get-Item -LiteralPath $banco).IsReadOnly = $false
    }
    $caminhos = 0
    try { $caminhos = [InForma.BancoDaCarga]::AjustarCaminhos($banco, (Get-PastaDeAnexosNoBanco $app.Pacote)) }
    catch {
        # Sem o ajuste a carga ainda serve: só as fotos de outro app é que não abrem.
        Write-LogErro 'ajuste do caminho dos anexos' $_
        $aviso = "A carga foi aplicada, mas não consegui ajustar no banco o caminho dos anexos.`n`nSe ela veio do app de outro cliente, as fotos não vão abrir."
    }

    Set-TelaCarregando $script:Tela '' $(if ($totalAnexos) { "Copiando o banco e $totalAnexos anexo(s) para o aparelho." } else { 'Copiando o banco para o aparelho.' })
    $nova = "$(Get-PastaDoApp $app.Pacote)/.carga-nova"
    $noAparelho = $true
    [void](Invoke-NoAparelho "rm -rf $nova; mkdir -p $nova")      # -p: o app que nunca foi aberto ainda não tem a pasta de dados
    $envio = Invoke-Adb "push `"$banco`" $nova/$script:NomeDoBanco" 600
    if ($envio.Codigo -ne 0) { throw "Não consegui copiar o banco para o aparelho.`n$($envio.Saida.Trim())" }
    if ($totalAnexos) {
        $envio = Invoke-Adb "push `"$anexos`" $nova/Anexos" 1800
        if ($envio.Codigo -ne 0) { throw "Não consegui copiar os anexos para o aparelho.`n$($envio.Saida.Trim())" }
    }
    $chegou = Invoke-NoAparelho "stat -c BANCO=%s $nova/$script:NomeDoBanco; echo ANEXOS=`$(find $nova/Anexos -type f 2>/dev/null | wc -l)"
    if ($chegou -notmatch "BANCO=$((Get-Item -LiteralPath $banco).Length)\b" -or $chegou -notmatch "ANEXOS=$totalAnexos\b") { throw 'A cópia chegou incompleta ao aparelho.' }

    Set-TelaCarregando $script:Tela '' "Abrindo o $($app.Nome) com a carga nova."
    [void](Invoke-NoAparelho "am force-stop $($app.Pacote)")
    $troca = Invoke-NoAparelho (Get-ComandoDaTroca $app.Pacote ($totalAnexos -gt 0)) 120
    if ($troca -notmatch 'CARGA_OK') { throw "Não consegui trocar a carga no aparelho.`n$($troca.Trim())" }
    $noAparelho = $false
    Write-Log "carga aplicada: app=$($app.Pacote) versao=$($app.Versao) origem=$(if ($ehZip) { 'zip' } else { 'db' }) banco_kb=$([int]((Get-Item -LiteralPath $banco).Length / 1KB)) anexos=$totalAnexos caminhos_ajustados=$caminhos substituiu=$($existe.Banco)"
    Open-App $app.Pacote
    Wait-ComTela $script:Tela 1.5
    if ($aviso) { Close-TelaCarregando $script:Tela; $script:Tela = $null; [void](Show-CaixaTopo $aviso 'Warning') }
}
catch {
    # O nome do .zip traz a senha dele, e o registro vai no relatório de suporte.
    $msg = $_.Exception.Message
    if ($arquivo) { $msg = $msg.Replace($arquivo, '<arquivo escolhido>') }
    Write-Log "aplicar carga falhou: $msg ($($_.InvocationInfo.ScriptLineNumber))" 'ERRO'
    Close-TelaCarregando $script:Tela; $script:Tela = $null
    [void](Show-CaixaTopo $msg 'Warning')
}
finally {
    if ($noAparelho) { try { [void](Invoke-NoAparelho "rm -rf $(Get-PastaDoApp $app.Pacote)/.carga-nova") } catch { } }
    Close-TelaCarregando $script:Tela
    if ($trabalho) { Remove-Item -LiteralPath $trabalho -Recurse -Force -ErrorAction SilentlyContinue }
    try { $mutex.ReleaseMutex() } catch { }
    $mutex.Dispose()
}
