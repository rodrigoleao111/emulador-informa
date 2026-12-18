# Gera os papéis de parede do emulador (tablet.png e celular.png, nesta pasta) a partir das artes originais.
# Uso: .\gerar-fundos.ps1 -Tablet "C:\...\arte-16x9.png" -Celular "C:\...\arte-retrato.png"
# Cada fundo sai no tamanho exato da tela do aparelho (o Android não precisa recortar nada por conta própria) e já com o zoom do
# Android descontado: na tela inicial o Android amplia o papel de parede em ~10%, centrado. Por isso a arte é reduzida em 1/Zoom no
# centro; o que sobra fora fica fora da área visível. Se a arte aparecer ampliada ou encolhida no aparelho, ajuste -Zoom.
param(
    [Parameter(Mandatory)][string]$Tablet,
    [Parameter(Mandatory)][string]$Celular,
    [double]$ZoomTablet = 1.10,
    [double]$ZoomCelular = 1.10,
    [int]$TopoCelular = 230,
    [string]$Saida = $PSScriptRoot
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

function New-Grafico([Drawing.Bitmap]$bmp) {
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.InterpolationMode = 'HighQualityBicubic'; $g.PixelOffsetMode = 'HighQuality'; $g.SmoothingMode = 'HighQuality'
    $g
}

# Reduz a arte em 1/z no centro. Por baixo vai a própria arte esticada, só para não sobrar buraco; a folga de 0,4% evita um fio
# dela na borda quando o Android arredonda o recorte.
function Compensar([Drawing.Bitmap]$arte, [double]$z) {
    $W = $arte.Width; $H = $arte.Height
    $r = New-Object Drawing.Bitmap $W, $H
    $g = New-Grafico $r
    $g.DrawImage($arte, 0, 0, $W, $H)
    $f = 1 / $z + 0.004
    $w2 = $W * $f; $h2 = $H * $f
    $g.DrawImage($arte, [single](($W - $w2) / 2), [single](($H - $h2) / 2), [single]$w2, [single]$h2)
    $g.Dispose(); $r
}

# TABLET 1280x800 (16:10) a partir de uma arte 16:9: preenche a altura e corta um pouco dos lados.
$o = [Drawing.Bitmap]::FromFile((Resolve-Path $Tablet))
$t = New-Object Drawing.Bitmap 1280, 800
$g = New-Grafico $t
$larg = $o.Width * (800 / $o.Height)
$g.DrawImage($o, [single]((1280 - $larg) / 2), 0, [single]$larg, 800); $g.Dispose(); $o.Dispose()
$tz = Compensar $t $ZoomTablet; $t.Dispose()
$tz.Save((Join-Path $Saida 'tablet.png'), [Drawing.Imaging.ImageFormat]::Png); $tz.Dispose()

# CELULAR 720x1600 (9:20) a partir de uma arte quase quadrada em retrato: a arte inteira na largura, com a parte de baixo dissolvendo
# na cor do fundo dela (lida do canto superior direito); o resto da tela, onde ficam os ícones, é só essa cor. A arte começa
# $TopoCelular px abaixo do topo: a data do Pixel Launcher (que não dá para esconder) fica nessa faixa lisa, sem cair em cima do logo.
$o = [Drawing.Bitmap]::FromFile((Resolve-Path $Celular))
$base = $o.GetPixel($o.Width - 1, 0)
$azul = [Drawing.Color]::FromArgb(255, $base.R, $base.G, $base.B)
$c = New-Object Drawing.Bitmap 720, 1600
$g = New-Grafico $c
$g.Clear($azul)
$altArte = $o.Height * 720 / $o.Width
$g.DrawImage($o, 0, $TopoCelular, 720, [single]$altArte)
$fade = 190
$r = New-Object Drawing.Rectangle 0, ([int]($TopoCelular + $altArte - $fade)), 720, ($fade + 1)
$pb = New-Object Drawing.Drawing2D.LinearGradientBrush $r, ([Drawing.Color]::FromArgb(0, $azul.R, $azul.G, $azul.B)), $azul, 90
$g.FillRectangle($pb, $r); $pb.Dispose(); $g.Dispose(); $o.Dispose()
$cz = Compensar $c $ZoomCelular; $c.Dispose()
$cz.Save((Join-Path $Saida 'celular.png'), [Drawing.Imaging.ImageFormat]::Png); $cz.Dispose()

"Gerados em ${Saida}: tablet.png e celular.png"
