# Gera dist\Instalar-Emulador-InForma-<versão>.exe com o Inno Setup 6.
# Uso:  .\build.ps1                    instalador de verdade (versão de scripts\config.ps1)
#       .\build.ps1 -Teste <pasta>     instalador de TESTE em <pasta>, com outro AppId e outro grupo do menu Iniciar,
#                                      para testar sem tocar numa instalação real do emulador

param([string]$Teste = '')

$ErrorActionPreference = 'Stop'
$raiz = $PSScriptRoot
. "$raiz\scripts\config.ps1"

# O Windows PowerShell 5.1 e o Inno só leem acentos corretamente em arquivos UTF-8 com BOM.
# (O .cmd é a exceção: tem de ficar em ASCII, sem BOM, e por isso não entra aqui.)
$utf8bom = New-Object Text.UTF8Encoding $true
$arquivos = @(Get-ChildItem "$raiz\scripts\*.ps1") + @(Get-Item "$raiz\instalador\instalador.iss") + @(Get-Item "$raiz\recursos\licenca.txt")
foreach ($f in $arquivos) {
    $txt = [IO.File]::ReadAllText($f.FullName)
    [IO.File]::WriteAllText($f.FullName, $txt, $utf8bom)
}

# Ícones: a fonte são os PNGs 512x512 com fundo transparente em recursos\icones; os .ico saem deles (16 a 256 px, em PNG dentro do .ico).
function New-Icone([string]$Png, [string]$Ico) {
    Add-Type -AssemblyName System.Drawing
    $origem = [Drawing.Image]::FromFile($Png)
    try {
        $entradas = foreach ($t in 16, 24, 32, 48, 64, 128, 256) {
            $bmp = New-Object Drawing.Bitmap $t, $t, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
            $g = [Drawing.Graphics]::FromImage($bmp)
            $g.InterpolationMode = 'HighQualityBicubic'; $g.SmoothingMode = 'HighQuality'; $g.PixelOffsetMode = 'HighQuality'
            $g.Clear([Drawing.Color]::Transparent)
            $g.DrawImage($origem, 0, 0, $t, $t); $g.Dispose()
            $ms = New-Object IO.MemoryStream
            $bmp.Save($ms, [Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
            , @($t, $ms.ToArray())
        }
        $fs = [IO.File]::Create($Ico); $bw = New-Object IO.BinaryWriter $fs
        $bw.Write([uint16]0); $bw.Write([uint16]1); $bw.Write([uint16]$entradas.Count)      # cabeçalho ICONDIR
        $deslocamento = 6 + 16 * $entradas.Count
        foreach ($e in $entradas) {
            $lado = if ($e[0] -ge 256) { 0 } else { $e[0] }                                  # 0 significa 256
            $bw.Write([byte]$lado); $bw.Write([byte]$lado); $bw.Write([byte]0); $bw.Write([byte]0)
            $bw.Write([uint16]1); $bw.Write([uint16]32); $bw.Write([uint32]$e[1].Length); $bw.Write([uint32]$deslocamento)
            $deslocamento += $e[1].Length
        }
        foreach ($e in $entradas) { $bw.Write($e[1]) }
        $bw.Close(); $fs.Close()
    } finally { $origem.Dispose() }
}
foreach ($png in Get-ChildItem "$raiz\recursos\icones\*.png") {
    $ico = [IO.Path]::ChangeExtension($png.FullName, '.ico')
    if (-not (Test-Path $ico) -or (Get-Item $ico).LastWriteTime -lt $png.LastWriteTime) { New-Icone $png.FullName $ico; "ícone gerado: $(Split-Path $ico -Leaf)" }
}

$iscc = @("$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe", "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe", "$env:ProgramFiles\Inno Setup 6\ISCC.exe") |
    Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $iscc) { throw 'Inno Setup 6 não encontrado. Instale em https://jrsoftware.org/isdl.php' }

$opcoes = @("/DAppVersao=$($Cfg.Versao)")
if ($Teste) {
    New-Item -ItemType Directory -Force $Teste | Out-Null
    $opcoes += '/DAppGuid={{0F5E2B7A-3C41-4D9E-8A66-1B7C94E0D2F3}', '/DGrupoMenu=In Forma TESTE', "/O$Teste", '/FInstalar-TESTE'
}
& $iscc @opcoes "$raiz\instalador\instalador.iss"
if ($LASTEXITCODE -ne 0) { throw 'Falha ao compilar o instalador.' }
$saida = if ($Teste) { $Teste } else { "$raiz\dist" }

# O .sha256 vai junto do instalador no release: a atualização automática só executa o .exe se o hash baixado bater.
# Formato "<hash>  <nome>" (o mesmo do sha256sum), em ASCII e com LF.
$exeAtual = Join-Path $saida ($(if ($Teste) { 'Instalar-TESTE' } else { "Instalar-Emulador-InForma-$($Cfg.Versao)" }) + '.exe')
$hash = (Get-FileHash $exeAtual -Algorithm SHA256).Hash.ToLower()
[IO.File]::WriteAllText("$exeAtual.sha256", "$hash  $(Split-Path $exeAtual -Leaf)`n", (New-Object Text.ASCIIEncoding))

Get-ChildItem "$saida\*.exe" | ForEach-Object { '{0}  {1:N1} MB' -f $_.FullName, ($_.Length / 1MB) }
"sha256 de $(Split-Path $exeAtual -Leaf): $hash"
