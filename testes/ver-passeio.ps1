# Desenha os balões do passeio em arquivos PNG (sem emulador e sem abrir janela), para ver os textos e o visual em cada escala e lado da seta.
#   Uso:  powershell -NoProfile -ExecutionPolicy Bypass -STA -File testes\ver-passeio.ps1 -Saida <pasta> [-Escala 1.5]
# Cria uma imagem por passo do passos.json (um balão por vez, com a seta no lado em que ele ficaria) e uma folha com todos. Não vai no instalador.
param(
    [Parameter(Mandatory)][string]$Saida,
    [double]$Escala = 1.0
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
. "$repo\scripts\config.ps1"
. "$repo\scripts\apresentacao-logica.ps1"
. "$repo\scripts\passeio-logica.ps1"
. "$repo\scripts\passeio-janelas.ps1"
New-Item -ItemType Directory -Force $Saida | Out-Null

$P = @{ Raiz = "$repo\recursos"; Home = $Saida }
$todos = Get-PassosDaApresentacao $P
$baloes = @($todos | Where-Object { $_.Tipo -eq 'balao' })
$lados = @{ 'btn-carga' = 'topo'; 'btn-girar' = 'topo'; 'btn-print' = 'topo'; 'btn-tela' = 'topo'; 'btn-config' = 'topo'; 'btn-cheia' = 'topo'; 'btn-fechar' = 'topo'; 'moldura-navegacao' = 'base'; 'janela-emulador' = 'nenhum' }
$imgs = @()
$b = New-Object InForma.BalaoPasseio
$b.Escala = $Escala
for ($i = 0; $i -lt $baloes.Count; $i++) {
    $p = $baloes[$i]
    $b.Titulo = $p.Titulo; $b.Texto = $p.Texto; $b.Contador = "$($i + 1) de $($baloes.Count)"; $b.TemVoltar = ($i -gt 0)
    $b.TextoPrimario = $(if ($i -eq $baloes.Count - 1) { 'Concluir' } else { 'Próximo' })
    $t = $b.Preparar(); $lado = $lados[$p.Alvo]
    $b.Colocar(100, 100, $lado, [int](60 * $Escala))
    $bmp = $b.Renderizar()
    # sobre um fundo claro e outro escuro, lado a lado, para ver a sombra e a borda nos dois
    $f = New-Object Drawing.Bitmap ($bmp.Width * 2 + 30), ($bmp.Height + 20)
    $g = [Drawing.Graphics]::FromImage($f)
    $g.FillRectangle((New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(236, 238, 242))), 0, 0, $bmp.Width + 15, $f.Height)
    $g.FillRectangle((New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(24, 28, 34))), $bmp.Width + 15, 0, $f.Width, $f.Height)
    $g.DrawImage($bmp, 5, 10); $g.DrawImage($bmp, $bmp.Width + 20, 10); $g.Dispose()
    $arq = Join-Path $Saida ('balao-{0:00}-{1}.png' -f ($i + 1), $p.Id); $f.Save($arq); $f.Dispose(); $bmp.Dispose(); $imgs += $arq
    Write-Host ("{0}  cartão {1}x{2}  seta={3}" -f $p.Id, $t.Width, $t.Height, $lado)
}
$b.Dispose()
Write-Host "imagens em $Saida"
