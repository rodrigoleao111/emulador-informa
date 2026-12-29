# Testes da medida da tela no config.ini (Set-MedidaDaTela e Set-SkinNoAvd, em scripts\skins.ps1). Com moldura ela tem de ser a mesma do
# layout, senão o boot rápido grava largura e altura trocadas e o toque cai deslocado. Aparelhos fictícios em pasta temporária, sem emulador.
#   Uso:  powershell -NoProfile -ExecutionPolicy Bypass -File testes\medida.testes.ps1
# Sai com código 0 se tudo passou, 1 se algum caso falhou. Não vai no instalador.

$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
. "$repo\scripts\config.ps1"
. "$repo\scripts\lib.ps1"
. "$repo\scripts\skins.ps1"

$script:Total = 0; $script:Falhas = 0
function Caso([string]$Nome, [scriptblock]$Corpo) {
    $script:Total++
    try { & $Corpo; Write-Host "  ok     $Nome" -ForegroundColor DarkGreen }
    catch { $script:Falhas++; Write-Host "  FALHOU $Nome`n         $($_.Exception.Message)" -ForegroundColor Red }
}
function Espera($Atual, $Esperado, [string]$O = 'valor') { if ("$Atual" -cne "$Esperado") { throw "$O`: esperava [$Esperado], veio [$Atual]" } }

$raiz = Join-Path ([IO.Path]::GetTempPath()) "informa-medida-$PID"
$P = Get-Pastas $raiz
$tablet = $Cfg.Avds | Where-Object { $_.Chave -eq 'Tablet' }
$celular = $Cfg.Avds | Where-Object { $_.Chave -eq 'Celular' }
$moldura = @{ Nome = 'preta-tablet'; Caminho = 'C:\x\preta-tablet' }

# Um aparelho com a medida pedida (com espaços em volta do "=", como o emulador regrava o arquivo), um snapshot e os dados da pessoa.
function New-Aparelho($Avd, [string]$W, [string]$H) {
    $script:Dir = Join-Path $P.Avd "$($Avd.Nome).avd"
    if (Test-Path $script:Dir) { Remove-Item $script:Dir -Recurse -Force }
    New-Item -ItemType Directory -Force (Join-Path $script:Dir 'snapshots\default_boot') | Out-Null
    [IO.File]::WriteAllText((Join-Path $script:Dir 'snapshots\default_boot\ram.img'), 'x')
    [IO.File]::WriteAllText((Join-Path $script:Dir 'userdata-qemu.img.qcow2'), 'dados')
    [IO.File]::WriteAllLines((Join-Path $script:Dir 'config.ini'), @('hw.lcd.vsync = 60', "hw.lcd.width = $W", "hw.lcd.height = $H", 'hw.initialOrientation = landscape'))
}
function Get-Medida {
    $t = [IO.File]::ReadAllText((Join-Path $script:Dir 'config.ini'))
    "$([regex]::Match($t, '(?m)^hw\.lcd\.width\s*=\s*(\d+)').Groups[1].Value)x$([regex]::Match($t, '(?m)^hw\.lcd\.height\s*=\s*(\d+)').Groups[1].Value)"
}
function Test-Snapshot { Test-Path (Join-Path $script:Dir 'snapshots\default_boot\ram.img') }

try {
    Write-Host "`nTablet" -ForegroundColor Cyan
    Caso 'com moldura: a medida fica em retrato e o snapshot antigo sai' {
        New-Aparelho $tablet 1280 800; Set-SkinNoAvd $P $tablet $moldura
        Espera (Get-Medida) '800x1280' 'medida'; Espera (Test-Snapshot) $false 'snapshot'
    }
    Caso 'os dados da pessoa e a orientação inicial ficam como estavam' {
        Espera ([IO.File]::ReadAllText((Join-Path $script:Dir 'userdata-qemu.img.qcow2'))) 'dados' 'userdata'
        if ([IO.File]::ReadAllText((Join-Path $script:Dir 'config.ini')) -notmatch '(?m)^hw\.initialOrientation = landscape') { throw 'a orientação inicial mudou' }
    }
    Caso 'na abertura seguinte a medida já está certa e o snapshot novo fica' {
        New-Aparelho $tablet 800 1280; Set-SkinNoAvd $P $tablet $moldura
        Espera (Get-Medida) '800x1280' 'medida'; Espera (Test-Snapshot) $true 'snapshot'
    }
    Caso 'sem moldura: a medida deitada já é a certa e o snapshot fica' {
        New-Aparelho $tablet 1280 800; Set-SkinNoAvd $P $tablet $null
        Espera (Get-Medida) '1280x800' 'medida'; Espera (Test-Snapshot) $true 'snapshot'
    }
    Caso 'tirar a moldura volta a medida deitada e descarta o snapshot' {
        New-Aparelho $tablet 800 1280; Set-SkinNoAvd $P $tablet $null
        Espera (Get-Medida) '1280x800' 'medida'; Espera (Test-Snapshot) $false 'snapshot'
    }
    Caso 'aparelho recém-criado, ainda sem snapshot, recebe a medida' {
        New-Aparelho $tablet 2560 1600; Remove-Item (Join-Path $script:Dir 'snapshots') -Recurse -Force; Set-SkinNoAvd $P $tablet $moldura
        Espera (Get-Medida) '800x1280' 'medida'
    }
    Caso 'snapshot preso por outro programa: a medida não muda, para a próxima abertura tentar de novo' {
        New-Aparelho $tablet 1280 800
        $preso = [IO.File]::Open((Join-Path $script:Dir 'snapshots\default_boot\ram.img'), 'Open', 'Read', 'None')
        try { Set-SkinNoAvd $P $tablet $moldura } finally { $preso.Dispose() }
        Espera (Get-Medida) '1280x800' 'medida'
        Set-SkinNoAvd $P $tablet $moldura
        Espera (Get-Medida) '800x1280' 'medida na segunda vez'; Espera (Test-Snapshot) $false 'snapshot'
    }

    Write-Host "`nCelular" -ForegroundColor Cyan
    Caso 'já é retrato: com ou sem moldura a medida e o snapshot ficam' {
        foreach ($g in @($moldura, $null)) {
            New-Aparelho $celular 720 1600; Set-SkinNoAvd $P $celular $g
            Espera (Get-Medida) '720x1600' 'medida'; Espera (Test-Snapshot) $true 'snapshot'
        }
    }

    Write-Host "`nInstalador" -ForegroundColor Cyan
    Caso 'o Instalar.ps1 não grava a medida (uma atualização descartaria o boot rápido)' {
        if ([IO.File]::ReadAllText("$repo\scripts\Instalar.ps1") -match "'hw\.lcd\.(width|height)'") { throw 'o Instalar.ps1 grava hw.lcd.width ou hw.lcd.height' }
    }
}
finally { if (Test-Path $raiz) { Remove-Item $raiz -Recurse -Force } }

Write-Host "`n$($script:Total - $script:Falhas) de $script:Total passaram"
exit $(if ($script:Falhas) { 1 } else { 0 })
