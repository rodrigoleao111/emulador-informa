# Abre a janela de boas-vindas ou de novidades SEM emulador e sem tocar na instalação, para ver os textos e o visual.
# Monta o plano a partir do recursos\apresentacao\passos.json de verdade, com um estado de mentira numa pasta temporária.
#   Uso:  powershell -NoProfile -ExecutionPolicy Bypass -File testes\ver-apresentacao.ps1 -Modo Completa
#         powershell -NoProfile -ExecutionPolicy Bypass -File testes\ver-apresentacao.ps1 -Modo Novidades -Base 1.2.0
#   -Escala 1.25   simula o zoom do Windows (125%);  -CapturarEm <pasta>   salva uma imagem por página e confere se algum texto não cabe.
# Não vai no instalador. A janela tem de abrir num PowerShell em modo STA (o padrão do powershell.exe).

param(
    [ValidateSet('Completa', 'Novidades')][string]$Modo = 'Completa',
    [string]$Base = '1.2.0',          # (Novidades) a última versão que a pessoa "já viu"
    [string]$Versao = '',             # a versão instalada; vazio = a maior entre a do config.ps1 e a do conteúdo
    [double]$Escala = 0,
    [string]$CapturarEm = ''
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type -Namespace InForma -Name DpiTeste -MemberDefinition '[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();'
[void][InForma.DpiTeste]::SetProcessDPIAware()
[Windows.Forms.Application]::EnableVisualStyles()

. "$repo\scripts\config.ps1"
. "$repo\scripts\lib.ps1"
. "$repo\scripts\apresentacao-logica.ps1"
. "$repo\scripts\apresentacao-janela.ps1"

$tmp = Join-Path ([IO.Path]::GetTempPath()) ("informa-ver-apresentacao-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
$P = @{ Raiz = (Join-Path $repo 'recursos'); Home = (Join-Path $tmp 'home') }
New-Item -ItemType Directory -Force $P.Home | Out-Null
try {
    $passos = Get-PassosDaApresentacao $P
    $maior = @(@($passos) | Where-Object { $_.Desde } | ForEach-Object { $_.Desde } | Sort-Object)[-1]
    $instalada = $(if ($Versao) { [version]$Versao } elseif ($maior -and $maior -gt [version]$Cfg.Versao) { $maior } else { [version]$Cfg.Versao })
    if ($Modo -eq 'Novidades') { [void](Save-EstadoApresentacao $P ([version]$Base) @()) }
    $plano = Get-PlanoDaApresentacao $P $instalada
    Write-Host "Modo do plano: $($plano.Modo) | versão instalada simulada: $instalada | janelas: $(@($plano.Janelas).Count) | balões: $(@($plano.Baloes).Count)"
    $op = @{}
    if ($Escala -gt 0) { $op.Escala = $Escala }
    if ($CapturarEm) { $op.CapturarEm = $CapturarEm }
    $r = Show-JanelaDaApresentacao $P $plano $instalada $op
    Write-Host "Resultado: $($r.Resultado) | páginas: $($r.Paginas) | última vista: $($r.Ultima + 1)"
    if ($r.Problemas.Count) { $r.Problemas | ForEach-Object { Write-Host "  PROBLEMA: $_" -ForegroundColor Red } }
    if ($r.Capturas.Count) { $r.Capturas | ForEach-Object { Write-Host "  $_" } }
}
finally { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
