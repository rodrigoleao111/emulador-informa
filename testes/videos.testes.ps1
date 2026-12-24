# Testes da tela "Ver apresentação" (scripts\tela-videos.ps1): cada cartão aponta para uma página que existe em docs\, e clicar em qualquer
# parte dele (ou no botão) pede ao Windows para abrir o endereço certo. O navegador NÃO abre: o Start-Process é trocado por um que só anota.
#   Uso:  powershell -NoProfile -ExecutionPolicy Bypass -STA -File testes\videos.testes.ps1
# A janela aparece na tela por um instante (os cliques são mensagens do Windows, sem mexer no mouse).
# Sai com código 0 se tudo passou, 1 se algum caso falhou. Não vai no instalador.

$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type -Namespace InForma -Name VideosTeste -MemberDefinition '
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);'
[void][InForma.VideosTeste]::SetProcessDPIAware()
[Windows.Forms.Application]::EnableVisualStyles()
. "$repo\scripts\config.ps1"
. "$repo\scripts\lib.ps1"
. "$repo\scripts\ui.ps1"
. "$repo\scripts\tela-videos.ps1"

$script:Total = 0; $script:Falhas = 0
function Caso([string]$Nome, [scriptblock]$Corpo) {
    $script:Total++
    try { & $Corpo; Write-Host "  ok     $Nome" -ForegroundColor DarkGreen }
    catch { $script:Falhas++; Write-Host "  FALHOU $Nome`n         $($_.Exception.Message)" -ForegroundColor Red }
}
function Espera($Atual, $Esperado, [string]$O = 'valor') {
    $a = @($Atual) -join ','; $e = @($Esperado) -join ','
    if ($a -ne $e) { throw "$O`: esperava [$e], veio [$a]" }
}

function Start-Process([string]$FilePath) { [void]$script:Abertos.Add($FilePath) }
function Write-Log { }

# Abre a tela de verdade e roda $Acao com ela na frente (dentro do laço modal); depois fecha.
function Com-Tela([scriptblock]$Acao) {
    $script:Abertos = New-Object Collections.ArrayList; $script:Acao = $Acao; $script:Erro = $null
    $script:Relogio = New-Object Windows.Forms.Timer; $script:Relogio.Interval = 200
    $script:Relogio.Add_Tick({ $script:Relogio.Stop(); try { & $script:Acao } catch { $script:Erro = $_ } finally { $script:VdT.Close() } })
    $script:Relogio.Start()
    Show-TelaVideos @{ Raiz = "$repo\recursos" } $null
    $script:Relogio.Dispose()
    if ($script:Erro) { throw $script:Erro }
}
function Get-Cartoes { @($script:VdT.Controls | Where-Object { $_ -is [InForma.Card] } | Sort-Object Left) }
function Clica($Controle) { foreach ($m in 0x0201, 0x0202) { [void][InForma.VideosTeste]::SendMessage($Controle.Handle, $m, [IntPtr]1, [IntPtr]0x00050005) } }

$site = 'https://rodrigoleao111.github.io/emulador-informa'
$esperados = @("$site/#videos", "$site/eqm-movel/", "$site/eqm-intervencao/")

Caso 'são três cartões: Emulador, EqM Móvel e EqM Intervenção' { Espera ($script:PaginasDeVideos | ForEach-Object { $_.Nome }) @('Emulador', 'EqM Móvel', 'EqM Intervenção') }
Caso 'cada página existe em docs\ (e a âncora, dentro dela)' {
    foreach ($pg in $script:PaginasDeVideos) {
        $pasta, $ancora = $pg.Caminho -split '#'
        $arq = Join-Path "$repo\docs" (Join-Path $pasta 'index.html')
        if (-not (Test-Path $arq)) { throw "$($pg.Nome): não achei $arq" }
        if ($ancora -and (Get-Content $arq -Raw -Encoding UTF8) -notmatch "id=`"$ancora`"") { throw "$($pg.Nome): sem id=`"$ancora`" em $arq" }
    }
}
Caso 'o ícone de cada cartão tem o PNG de origem em recursos\icones' {
    foreach ($pg in $script:PaginasDeVideos) { $png = Join-Path "$repo\recursos\icones" ([IO.Path]::ChangeExtension($pg.Icone, '.png')); if (-not (Test-Path $png)) { throw "falta $png" } }
}
Caso 'o botão de cada cartão abre a página dele' {
    Com-Tela { foreach ($c in Get-Cartoes) { ($c.Controls | Where-Object { $_ -is [InForma.RoundButton] }).PerformClick() } }
    Espera $script:Abertos $esperados 'endereços'
}
Caso 'clicar no fundo, na imagem, no nome ou no texto do cartão também abre' {
    Com-Tela { foreach ($c in Get-Cartoes) { Clica $c; foreach ($f in $c.Controls) { if ($f -isnot [InForma.RoundButton]) { Clica $f } } } }
    Espera $script:Abertos @($esperados | ForEach-Object { $_, $_, $_, $_ }) 'endereços'
}
Caso 'os textos cabem nos cartões' {
    Com-Tela {
        foreach ($l in (Get-Cartoes | ForEach-Object { $_.Controls } | Where-Object { $_ -is [Windows.Forms.Label] })) {
            $m = [Windows.Forms.TextRenderer]::MeasureText($l.Text, $l.Font, (New-Object Drawing.Size $l.Width, 0), 'WordBreak')
            if ($m.Height -gt $l.Height -or $m.Width -gt $l.Width) { throw "não cabe: '$($l.Text)' ($m em $($l.Size))" }
        }
    }
}
Caso 'sem navegador: avisa com o endereço e não derruba o painel' {
    function Start-Process { throw 'sem navegador' }
    function Write-LogErro { }
    # A caixa de aviso é modal: o relógio a acha pelo título e a fecha.
    Add-Type -Namespace InForma -Name CaixaTeste -MemberDefinition '
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindow(string c, string t);
        [DllImport("user32.dll")] public static extern IntPtr PostMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);'
    $script:Fechou = $false
    $fecha = New-Object Windows.Forms.Timer; $fecha.Interval = 300
    $fecha.Add_Tick({ $h = [InForma.CaixaTeste]::FindWindow('#32770', 'Emulador In Forma'); if ($h -ne [IntPtr]::Zero) { $script:Fechou = $true; [void][InForma.CaixaTeste]::PostMessage($h, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero) } })
    $fecha.Start()
    try { Com-Tela { Open-PaginaDeVideos '/#videos' } } finally { $fecha.Dispose() }
    Espera $script:Fechou $true 'caixa de aviso'
}

Write-Host "`n$($script:Total - $script:Falhas) de $($script:Total) casos passaram." -ForegroundColor $(if ($script:Falhas) { 'Red' } else { 'Green' })
exit $(if ($script:Falhas) { 1 } else { 0 })
