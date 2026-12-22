# Testes da remoção de widgets da primeira abertura (scripts\lib.ps1): ler o `dumpsys appwidget` e decidir o que desativar e reativar. Sem emulador.
#   Uso:  powershell -NoProfile -ExecutionPolicy Bypass -File testes\widgets.testes.ps1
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
function Espera($Atual, $Esperado, [string]$O = 'valor') {
    $a = @($Atual) -join ','; $e = @($Esperado) -join ','
    if ($a -ne $e) { throw "$O`: esperava [$e], veio [$a]" }
}

# Recorte de um `dumpsys appwidget` real (android-35, tablet recém-ligado). $Colocados são os provedores dos widgets na tela.
function Novo-Dumpsys([string[]]$Colocados) {
    $linhas = @('Providers:', '  [0] provider=ProviderId{user:0, app:10180, cmp:ComponentInfo{com.google.android.youtube/com.google.android.youtube.Widget}}', ' ', 'Widgets:')
    $n = 0
    foreach ($c in $Colocados) {
        $linhas += "  [$n] id=$($n + 2)", '    host=HostId{user:0, app:10176, hostId:1024, pkg:com.google.android.apps.nexuslauncher}', "    provider=ProviderId{user:0, app:10160, cmp:ComponentInfo{$c}}"; $n++
    }
    ($linhas + @(' ', 'Hosts:', '  [0] hostId=HostId{user:0, app:10176, hostId:1024, pkg:com.google.android.apps.nexuslauncher}', ' ', 'Grants:')) -join "`n"
}
$relogio = 'com.google.android.deskclock/com.android.alarmclock.AnalogAppWidgetProvider'
$agenda = 'com.google.android.calendar/com.android.calendar.widget.CalendarAppWidgetProvider'

# Aparelho de mentira: responde ao `dumpsys` com o que está na tela e, ao receber o comando dos apps, tira os widgets (se $Funciona).
function Novo-Aparelho([string[]]$Colocados, [bool]$Funciona = $true) {
    $script:Tela = @($Colocados); $script:Funciona = $Funciona; $script:Comandos = @()
    @{
        Logs = [IO.Path]::GetTempPath()
        Adb  = {
            if (($args -join ' ') -eq 'shell dumpsys appwidget') { return (Novo-Dumpsys $script:Tela) -split "`n" }
            if ("$($args[1])" -match 'disable-user') { $script:Comandos += "$($args[1])"; if ($script:Funciona) { $script:Tela = @() } }
        }
    }
}
function Wait-LauncherPronto($P, [int]$Segundos = 60) { $true }   # no lugar da leitura de tela
function Start-Sleep { }
# O trecho do comando que roda no aparelho entre desativar e reativar: até 30 s, enquanto algum dos donos ainda tiver widget na tela.
function Nova-EsperaDosWidgets([string[]]$Donos) {
    'fim=$((SECONDS+30)); while [ $SECONDS -lt $fim ] && dumpsys appwidget | sed -n ''/^Widgets:/,/^Hosts:/p'' | grep -qF ' + (@($Donos | ForEach-Object { "-e '{$_/'" }) -join ' ') + '; do sleep 1; done'
}

Caso 'dois widgets: os dois apps donos, sem repetir' {
    Espera (Get-DonosDosWidgets (Novo-Dumpsys @($relogio, $agenda, $relogio))) @('com.google.android.calendar', 'com.google.android.deskclock')
}
Caso 'sem widgets colocados, os provedores disponíveis não contam' { Espera @(Get-DonosDosWidgets (Novo-Dumpsys @())).Count 0 }
Caso 'widget do próprio launcher fica de fora' {
    Espera (Get-DonosDosWidgets (Novo-Dumpsys @('com.google.android.apps.nexuslauncher/com.android.launcher3.Widget', $relogio))) 'com.google.android.deskclock'
}
Caso 'desativa e reativa num comando só, na ordem certa' {
    Espera (Set-TelaInicialLimpa (Novo-Aparelho @($relogio, $agenda))) $true 'resultado'
    Espera $script:Comandos "trap '' HUP; pm disable-user --user 0 com.google.android.calendar; pm disable-user --user 0 com.google.android.deskclock; $(Nova-EsperaDosWidgets 'com.google.android.calendar', 'com.google.android.deskclock'); pm enable com.google.android.calendar; pm enable com.google.android.deskclock" 'comando'
}
Caso 'um widget só' {
    Espera (Set-TelaInicialLimpa (Novo-Aparelho @($relogio))) $true 'resultado'
    Espera $script:Comandos "trap '' HUP; pm disable-user --user 0 com.google.android.deskclock; $(Nova-EsperaDosWidgets 'com.google.android.deskclock'); pm enable com.google.android.deskclock" 'comando'
}
Caso 'só reativa depois de o widget sair (ou do teto), e não depois de um tempo fixo' {
    [void](Set-TelaInicialLimpa (Novo-Aparelho @($relogio)))
    $c = "$($script:Comandos)"
    Espera ($c -match 'while \[ \$SECONDS -lt \$fim \] && dumpsys appwidget .*; do sleep 1; done; pm enable') $true 'espera pelo widget'
    Espera ($c -match '; sleep \d+; pm enable') $false 'tempo fixo'
}
Caso 'celular sem widget: dá certo sem desativar nada' {
    Espera (Set-TelaInicialLimpa (Novo-Aparelho @())) $true 'resultado'
    Espera $script:Comandos.Count 0 'comandos'
}
Caso 'widget que continua na tela: falha, para tentar de novo' { Espera (Set-TelaInicialLimpa (Novo-Aparelho @($relogio) $false)) $false }
Caso 'aparelho que não responde: falha, para tentar de novo' {
    Espera (Set-TelaInicialLimpa @{ Logs = [IO.Path]::GetTempPath(); Adb = { } }) $false
}

Write-Host "`n$($script:Total - $script:Falhas) de $($script:Total) casos passaram."
exit [int]($script:Falhas -gt 0)
