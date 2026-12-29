# Testes das animações do Android (Set-AnimacaoDosApps, em scripts\lib.ps1, e o preparo em scripts\Iniciar.ps1): as de dentro dos apps ficam
# ligadas, também em quem já usava o pacote, e só as de janela e de troca de tela são desligadas. Sem emulador.
#   Uso:  powershell -NoProfile -ExecutionPolicy Bypass -File testes\animacoes.testes.ps1
# Sai com código 0 se tudo passou, 1 se algum caso falhou. Não vai no instalador.

$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
. "$repo\scripts\config.ps1"
. "$repo\scripts\lib.ps1"

$script:Total = 0; $script:Falhas = 0
function Caso([string]$Nome, [scriptblock]$Corpo) {
    $script:Total++
    try { & $Corpo; Write-Host "  ok     $Nome" -ForegroundColor DarkGreen }
    catch { $script:Falhas++; Write-Host "  FALHOU $Nome`n         $($_.Exception.Message)" -ForegroundColor Red }
}
function Espera($Atual, $Esperado, [string]$O = 'valor') { if ("$Atual" -cne "$Esperado") { throw "$O`: esperava [$Esperado], veio [$Atual]" } }

# Aparelho de mentira, como o de quem usava a 1.4.3: as três escalas em 0. $Aceita = $false é o Android que não grava a mudança.
function Novo-Aparelho([bool]$Aceita = $true, [string]$Formato = '{0}') {
    $script:Escalas = @{ window_animation_scale = '0'; transition_animation_scale = '0'; animator_duration_scale = '0' }
    $script:Aceita = $Aceita; $script:Formato = $Formato
    @{ Adb = {
        $c = $args -join ' '
        if ($c -match 'settings put global (\S+) (\S+)') { if ($script:Aceita) { $script:Escalas[$Matches[1]] = $script:Formato -f $Matches[2] } }
        elseif ($c -match 'settings get global (\S+)') { $script:Escalas[$Matches[1]] }
    } }
}

Write-Host "`nNo aparelho" -ForegroundColor Cyan
Caso 'liga as animações dos apps e não mexe nas de janela' {
    Espera (Set-AnimacaoDosApps (Novo-Aparelho)) $true 'resultado'
    Espera $script:Escalas['animator_duration_scale'] '1' 'apps'
    Espera $script:Escalas['window_animation_scale'] '0' 'janelas'; Espera $script:Escalas['transition_animation_scale'] '0' 'troca de tela'
}
Caso 'o Android que responde "1.0" também confirma' { Espera (Set-AnimacaoDosApps (Novo-Aparelho $true '{0}.0')) $true 'resultado' }
Caso 'ajuste que o Android não aceitou: devolve falso (tenta de novo na próxima abertura)' { Espera (Set-AnimacaoDosApps (Novo-Aparelho $false)) $false 'resultado' }
Caso 'aparelho que não responde: devolve falso' { Espera (Set-AnimacaoDosApps @{ Adb = { } }) $false 'resultado' }

Write-Host "`nNa abertura (Iniciar.ps1)" -ForegroundColor Cyan
$iniciar = [IO.File]::ReadAllText("$repo\scripts\Iniciar.ps1")
Caso 'só as escalas de janela e de troca de tela são zeradas' {
    $lista = [regex]::Match($iniciar, '(?m)^\s*foreach \(\$s in (.+?)\) \{\s*$').Groups[1].Value
    Espera $lista "'window_animation_scale', 'transition_animation_scale'" 'escalas zeradas'
    if ($iniciar.Contains('animator_duration_scale')) { throw 'o Iniciar.ps1 voltou a mexer na escala dos apps' }
}
Caso 'o passo roda antes de a abertura de um aparelho que já existia terminar' {
    $passo = $iniciar.IndexOf('if (Set-AnimacaoDosApps $P)'); $fim = $iniciar.IndexOf('if (-not $primeira) { Set-TelaCarregando')
    if ($passo -lt 0 -or $fim -lt 0 -or $passo -gt $fim) { throw "passo=$passo fim=$fim" }
}
Caso 'a marca é do aparelho, só é gravada com a confirmação e sai no Restaurar' {
    if (-not $iniciar.Contains('if (Set-AnimacaoDosApps $P) { New-Item -ItemType File -Force $marcaAnimacaoApps')) { throw 'a marca não depende da confirmação' }
    Espera ([regex]::Matches($iniciar, [regex]::Escape('animacao-apps-$($avd.Nome).ok')).Count) 2 'usos do nome da marca (Restaurar e definição)'
}

Write-Host ''
if ($script:Falhas) { Write-Host "$($script:Falhas) de $($script:Total) casos FALHARAM." -ForegroundColor Red; exit 1 }
Write-Host "Todos os $($script:Total) casos passaram." -ForegroundColor Green; exit 0
