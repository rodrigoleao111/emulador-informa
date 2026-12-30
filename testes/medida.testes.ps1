# Testes da medida da tela (scripts\skins.ps1): a do config.ini (Set-MedidaDaTela e Set-SkinNoAvd) e a que o emulador grava no boot rápido,
# que às vezes sai trocada e desloca o toque (Repair-MedidaDoBootRapido). Aparelhos fictícios em pasta temporária, sem emulador.
#   Uso:  powershell -NoProfile -ExecutionPolicy Bypass -File testes\medida.testes.ps1
# Sai com código 0 se tudo passou, 1 se algum caso falhou. Não vai no instalador.

$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
. "$repo\scripts\config.ps1"
. "$repo\scripts\lib.ps1"
. "$repo\scripts\skins.ps1"
. "$repo\scripts\resolucao-logica.ps1"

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
function New-Aparelho($Avd, [string]$W, [string]$H, [int]$Dpi = $Avd.Densidade) {
    $script:Dir = Join-Path $P.Avd "$($Avd.Nome).avd"
    if (Test-Path $script:Dir) { Remove-Item $script:Dir -Recurse -Force }
    New-Item -ItemType Directory -Force (Join-Path $script:Dir 'snapshots\default_boot') | Out-Null
    [IO.File]::WriteAllText((Join-Path $script:Dir 'snapshots\default_boot\ram.img'), 'x')
    [IO.File]::WriteAllText((Join-Path $script:Dir 'userdata-qemu.img.qcow2'), 'dados')
    [IO.File]::WriteAllLines((Join-Path $script:Dir 'config.ini'), @('hw.lcd.vsync = 60', "hw.lcd.width = $W", "hw.lcd.height = $H", "hw.lcd.density = $Dpi", 'hw.initialOrientation = landscape'))
}
function Get-Medida {
    $t = [IO.File]::ReadAllText((Join-Path $script:Dir 'config.ini'))
    "$([regex]::Match($t, '(?m)^hw\.lcd\.width\s*=\s*(\d+)').Groups[1].Value)x$([regex]::Match($t, '(?m)^hw\.lcd\.height\s*=\s*(\d+)').Groups[1].Value)"
}
function Get-Dpi { [regex]::Match([IO.File]::ReadAllText((Join-Path $script:Dir 'config.ini')), '(?m)^hw\.lcd\.density\s*=\s*(\d+)').Groups[1].Value }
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

    Write-Host "`nBoot rápido com a medida trocada" -ForegroundColor Cyan
    # Um cache.img.qcow2 de mentira: bytes quaisquer, com os registros pedidos nas posições pedidas.
    function New-Cache($Avd, [int]$Tamanho, [hashtable]$Registros) {
        New-Aparelho $Avd 800 1280
        $script:Cache = Join-Path $script:Dir 'cache.img.qcow2'
        $b = New-Object byte[] $Tamanho; (New-Object Random 7).NextBytes($b)
        foreach ($pos in $Registros.Keys) { [Array]::Copy((ConvertTo-Registro $Registros[$pos]), 0, $b, $pos, 36) }
        [IO.File]::WriteAllBytes($script:Cache, $b)
        , $b
    }
    function ConvertTo-Registro([int[]]$N) { [byte[]]$r = foreach ($x in $N) { $v = [BitConverter]::GetBytes($x); [Array]::Reverse($v); $v }; , $r }
    function Read-Registro([int]$Pos) {
        $b = [IO.File]::ReadAllBytes($script:Cache)
        (0..8 | ForEach-Object { $v = $b[($Pos + 4 * $_)..($Pos + 4 * $_ + 3)]; [Array]::Reverse($v); [BitConverter]::ToInt32($v, 0) }) -join ','
    }
    function Get-Resumo([byte[]]$B) { [BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash($B)) }
    $trocado = @(1, 0, 0, 0, 1280, 800, 213, 0, 7); $bom = @(1, 0, -1, -1, 800, 1280, 213, 0, 0)

    Caso 'os registros trocados viram o certo, e nenhum outro byte do arquivo muda' {
        $antes = New-Cache $tablet 300000 @{ 1003 = $trocado; 200001 = @(1, 0, 0, 0, 1280, 800, 213, 0, 8) }
        Espera (Repair-MedidaDoBootRapido $P $tablet) 2 'consertados'
        Espera (Read-Registro 1003) ($bom -join ',') 'primeiro'; Espera (Read-Registro 200001) ($bom -join ',') 'segundo'
        foreach ($pos in 1003, 200001) { [Array]::Copy((ConvertTo-Registro $bom), 0, $antes, $pos, 36) }
        Espera (Get-Resumo ([IO.File]::ReadAllBytes($script:Cache))) (Get-Resumo $antes) 'arquivo'
    }
    Caso 'na segunda vez não há nada a fazer' { Espera (Repair-MedidaDoBootRapido $P $tablet) 0 'consertados' }
    Caso 'registro bom, ou parecido mas de outra densidade ou medida, fica como está' {
        $antes = New-Cache $tablet 100000 @{ 500 = $bom; 5000 = @(1, 0, 0, 0, 1280, 800, 320, 0, 7); 9000 = @(1, 0, 0, 0, 800, 1280, 213, 0, 7); 12000 = @(2, 0, 0, 0, 1280, 800, 213, 0, 7) }
        Espera (Repair-MedidaDoBootRapido $P $tablet) 0 'consertados'
        Espera (Get-Resumo ([IO.File]::ReadAllBytes($script:Cache))) (Get-Resumo $antes) 'arquivo'
    }
    Caso 'na emenda entre dois blocos de leitura e no fim do arquivo também acha' {
        foreach ($recuo in 1, 18, 32, 35, 36) {
            [void](New-Cache $tablet (4MB + 5000) @{ (4MB - $recuo) = $trocado; (4MB + 5000 - 36) = $trocado })
            Espera (Repair-MedidaDoBootRapido $P $tablet) 2 "consertados com recuo $recuo"
            Espera (Read-Registro (4MB - $recuo)) ($bom -join ',') "recuo $recuo"
        }
    }
    Caso 'celular: vale a medida e a densidade dele' {
        [void](New-Cache $celular 50000 @{ 777 = @(1, 0, 0, 0, 1600, 720, 320, 0, 9) })
        Espera (Repair-MedidaDoBootRapido $P $celular) 1 'consertados'; Espera (Read-Registro 777) '1,0,-1,-1,720,1600,320,0,0' 'registro'
    }
    Caso 'sem o arquivo, ou com ele em uso, não consertar não é erro' {
        [void](New-Cache $tablet 50000 @{ 777 = $trocado })
        $preso = [IO.File]::Open($script:Cache, 'Open', 'Read', 'Read')
        try { Espera (Repair-MedidaDoBootRapido $P $tablet) 0 'em uso' } finally { $preso.Dispose() }
        Remove-Item $script:Cache; Espera (Repair-MedidaDoBootRapido $P $tablet) 0 'sem arquivo'
    }

    Write-Host "`nNa resolução escolhida" -ForegroundColor Cyan
    Caso 'tablet: abre com a medida e a densidade escolhidas, e só a primeira vez descarta o boot rápido' {
        foreach ($g in $moldura, $null) {
            foreach ($t in @(Get-TelasDoAparelho $tablet | Where-Object { -not $_.Padrao })) {
                New-Aparelho $tablet 1280 800; $na = Get-AvdNaTela $tablet $t; Set-SkinNoAvd $P $na $g
                $esperada = $(if ($g) { "$($t.Altura)x$($t.Largura)" } else { $t.Nome })
                Espera "$(Get-Medida) $(Get-Dpi)" "$esperada $($t.Densidade)" "$($t.Nome) moldura=$([bool]$g)"; Espera (Test-Snapshot) $false 'snapshot na troca'
                New-Item -ItemType Directory -Force (Join-Path $script:Dir 'snapshots\default_boot') | Out-Null; [IO.File]::WriteAllText((Join-Path $script:Dir 'snapshots\default_boot\ram.img'), 'x')
                Set-SkinNoAvd $P $na $g; Espera (Test-Snapshot) $true 'snapshot na abertura seguinte'
            }
        }
    }
    Caso 'celular: o painel não muda com a resolução, e o boot rápido fica' {
        foreach ($t in Get-TelasDoAparelho $celular) { New-Aparelho $celular 720 1600; Set-SkinNoAvd $P (Get-AvdNaTela $celular $t) $null; Espera "$(Get-Medida) $(Get-Dpi) $(Test-Snapshot)" '720x1600 320 True' $t.Nome }
    }
    Caso 'só a densidade mudou: também descarta o boot rápido' {
        New-Aparelho $tablet 800 1280 320; Set-SkinNoAvd $P $tablet $moldura; Espera (Get-Dpi) '213' 'densidade'; Espera (Test-Snapshot) $false 'snapshot'
    }

    Write-Host "`nInstalador" -ForegroundColor Cyan
    Caso 'o Instalar.ps1 não grava a medida (uma atualização descartaria o boot rápido)' {
        if ([IO.File]::ReadAllText("$repo\scripts\Instalar.ps1") -match "'hw\.lcd\.(width|height|density)'") { throw 'o Instalar.ps1 grava hw.lcd.width, height ou density' }
    }
}
finally { if (Test-Path $raiz) { Remove-Item $raiz -Recurse -Force } }

Write-Host "`n$($script:Total - $script:Falhas) de $script:Total passaram"
exit $(if ($script:Falhas) { 1 } else { 0 })
