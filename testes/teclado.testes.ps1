# Testes da digitação pelo teclado do PC: o mapa do emulador (recursos\teclado\emulador.kcm) e o layout do Android (informa.kcm) têm de
# combinar tecla a tecla, e o preparo do aparelho (scripts\lib.ps1) só pode dizer que deu certo se o Android confirmou. Sem emulador.
#   Uso:  powershell -NoProfile -ExecutionPolicy Bypass -File testes\teclado.testes.ps1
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
    $a = @($Atual) -join ' '; $e = @($Esperado) -join ' '
    if ($a -cne $e) { throw "$O`: esperava [$e], veio [$a]" }
}

# Os dois arquivos viram a mesma coisa: tecla -> letras sozinha, com Shift, com Alt e com Shift+Alt ('' = nada).
$teclado = "$repo\recursos\teclado"
$emu = [ordered]@{}
foreach ($l in [IO.File]::ReadAllLines("$teclado\emulador.kcm")) {
    if ($l -match '^(#|\[|\s*$)') { continue }
    $c = $l -split '\s+'
    $emu[$c[0]] = @($c[3..6] | ForEach-Object { $n = [Convert]::ToInt32($_, 16); if ($n) { [string][char]$n } else { '' } })
}
$and = @{}
$texto = [IO.File]::ReadAllText("$teclado\apk\res\raw\informa.kcm")
foreach ($m in [regex]::Matches($texto, '(?ms)^key (\S+) \{(.*?)^\}')) {
    $corpo = $m.Groups[2].Value
    $and[$m.Groups[1].Value] = @('base', 'shift', 'alt', 'shift\+alt' | ForEach-Object {
        $v = [regex]::Match($corpo, "(?m)^\s+$_`:\s+'(.+)'\s*$").Groups[1].Value
        if ($v -match '^\\u([0-9a-f]{4})$') { [string][char][Convert]::ToInt32($Matches[1], 16) } elseif ($v.Length -eq 2) { $v.Substring(1) } else { $v }
    })
}
$todas = @($emu.Values | ForEach-Object { $_ }) | Where-Object { $_ }

Write-Host "`nOs dois mapas" -ForegroundColor Cyan
Caso 'têm as mesmas teclas' { Espera (@($emu.Keys) | Sort-Object) (@($and.Keys) | Sort-Object) 'teclas' }
Caso 'dão a mesma letra em cada tecla, sozinha, com Shift, com Alt e com os dois' {
    foreach ($t in $emu.Keys) { Espera ($and[$t] -join '|') ($emu[$t] -join '|') "tecla $t" }
}
Caso 'cobrem todas as letras acentuadas do português, maiúsculas e minúsculas' {
    foreach ($c in 'áàãâéêíóõôúüçÁÀÃÂÉÊÍÓÕÔÚÜÇ'.ToCharArray()) { if ($todas -cnotcontains [string]$c) { throw "falta $c" } }
}
Caso 'cobrem tudo o que se digita sem acento (ASCII de espaço a til)' {
    foreach ($n in 32..126) { if ($todas -cnotcontains [string][char]$n) { throw "falta $([char]$n) ($n)" } }
}
Caso 'nenhuma letra aparece em duas teclas (o emulador usaria só a primeira)' {
    $rep = @($todas | Where-Object { $_ -ne ' ' } | Group-Object -CaseSensitive | Where-Object Count -gt 1 | ForEach-Object Name); Espera $rep @() 'repetidas'
}
Caso 'o layout não usa Caps Lock: o emulador já manda a letra pronta' { if ($texto -match '(?m)^\s+[^#\n]*capslock') { throw 'há capslock no layout' } }

Write-Host "`nNo instalador" -ForegroundColor Cyan
Caso 'os três arquivos existem e vão para {app}\teclado' {
    $iss = [IO.File]::ReadAllText("$repo\instalador\instalador.iss")
    foreach ($f in 'emulador.kcm', 'teclado.apk', 'aplicar-teclado.jar') {
        if (-not (Test-Path "$teclado\$f")) { throw "falta recursos\teclado\$f" }
        if (-not $iss.Contains("..\recursos\teclado\$f`"; DestDir: `"{app}\teclado`"")) { throw "$f não está no instalador.iss" }
    }
}

Write-Host "`nO preparo do aparelho" -ForegroundColor Cyan
Caso 'o mapa vai entre aspas (nome de usuário com espaço) e só se o arquivo existir' {
    Espera (Get-MapaDeTeclas @{ Raiz = "$repo\recursos" }) "`"$teclado\emulador.kcm`"" 'com o arquivo'
    Espera (Get-MapaDeTeclas @{ Raiz = "$repo\nao-existe" }) '' 'sem o arquivo'
}
# Aparelho de mentira: guarda os ajustes e responde ao programa do layout com $Resposta. $Teimoso é o ajuste que ele não aceita mudar.
function Novo-Aparelho([string]$Resposta, [string]$Teimoso = '') {
    $script:Ajustes = @{}; $script:Comandos = @(); $script:Resposta = $Resposta; $script:Teimoso = $Teimoso
    @{ Raiz = "$repo\recursos"; Logs = [IO.Path]::GetTempPath(); Adb = {
        $c = $args -join ' '; $script:Comandos += $c
        if ($c -match 'settings put secure (\S+) (\S+)') { $script:Ajustes[$Matches[1]] = $(if ($Matches[1] -eq $script:Teimoso) { '1' } else { $Matches[2] }) }
        elseif ($c -match 'settings get secure (\S+)') { $script:Ajustes[$Matches[1]] }
        elseif ($c -match 'app_process') { $script:Resposta }
    } }
}
Caso 'tudo confirmado: desliga a caneta e o teclado na tela, aplica o layout e grava no disco por último' {
    Espera (Set-DigitacaoPeloPC (Novo-Aparelho 'ok teclado=x aplicados=6/6')) $true 'resultado'
    Espera $script:Ajustes['stylus_handwriting_enabled'] '0' 'caneta'; Espera $script:Ajustes['show_ime_with_hard_keyboard'] '0' 'teclado na tela'
    Espera $script:Comandos[-1] 'shell sync' 'último comando'
}
Caso 'layout recusado: devolve falso (tenta de novo na próxima abertura), mas ainda desliga a caneta e o teclado' {
    Espera (Set-DigitacaoPeloPC (Novo-Aparelho 'falhou teclado=x aplicados=5/6')) $false 'resultado'; Espera $script:Ajustes['stylus_handwriting_enabled'] '0' 'caneta'
}
Caso 'ajuste que o Android não aceitou: devolve falso' { Espera (Set-DigitacaoPeloPC (Novo-Aparelho 'ok teclado=x' 'show_ime_with_hard_keyboard')) $false 'resultado' }

Write-Host ''
if ($script:Falhas) { Write-Host "$($script:Falhas) de $($script:Total) casos FALHARAM." -ForegroundColor Red; exit 1 }
Write-Host "Todos os $($script:Total) casos passaram." -ForegroundColor Green; exit 0
