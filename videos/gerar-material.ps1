# Gera, a partir do próprio código do pacote, as imagens usadas nos vídeos do site: molduras, telas com o papel de parede, botões da barra,
# balões do passeio e o painel. Assim o vídeo mostra o produto como ele é. Não abre o emulador e não usa a instalação da máquina.
#   Uso:  powershell -NoProfile -ExecutionPolicy Bypass -STA -File videos\gerar-material.ps1 -Saida videos\comum\img
# O painel aparece na tela por um instante, para ser fotografado. Não vai no instalador.
param([Parameter(Mandatory)][string]$Saida)
$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
New-Item -ItemType Directory -Force $Saida | Out-Null
$Saida = (Resolve-Path $Saida).Path
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
. "$repo\scripts\config.ps1"
. "$repo\scripts\skins.ps1"
$P = @{ Raiz = "$repo\recursos"; Home = $Saida }
function Save-Png($Bmp, [string]$Nome) { $Bmp.Save((Join-Path $Saida $Nome), [Drawing.Imaging.ImageFormat]::Png); Write-Host "$Nome $($Bmp.Width)x$($Bmp.Height)" }

# ------------------------------------------------ molduras (2x) e telas
$F = 2
foreach ($s in (Get-Skins $P)) {
    if ($s.Tipo -ne 'gerada') { continue }
    foreach ($avd in $Cfg.Avds) {
        $ch = $avd.Chave
        $m = @(Get-MargemSkin $s $ch | ForEach-Object { $_ * $F })
        $tam = [int](Get-PorAparelho $s.Json.botoes.tamanho $ch $(if ($ch -eq 'Tablet') { 44 } else { 34 })) * $F
        $j = $s.Json | ConvertTo-Json -Depth 8 | ConvertFrom-Json
        $j | Add-Member -Force margem ([pscustomobject]@{ $ch.ToLower() = $m })
        $j | Add-Member -Force raio (30 * $F)
        $cor = $(if ($s.Json.botoes.cor) { $s.Json.botoes.cor } else { '#ffffff' })
        $j | Add-Member -Force botoes ([pscustomobject]@{ tamanho = $tam; cor = $cor })
        if ($j.logo) {
            $j.logo.altura = [int](Get-PorAparelho $s.Json.logo.altura $ch 40) * $F
            $j.logo | Add-Member -Force afastamento (28 * $F)
        }
        $grande = @{ Chave = $ch; Largura = $avd.Largura * $F; Altura = $avd.Altura * $F }
        $copia = $s.PSObject.Copy(); $copia.Json = $j
        $r = New-MolduraDaSkin $copia $grande
        Save-Png $r.Bitmap ("moldura-$($s.Id)-$($ch.ToLower()).png")
        Write-Host "   tela em $($r.TelaX),$($r.TelaY) $($r.TelaL)x$($r.TelaA)"
        $r.Bitmap.Dispose()
    }
}
# a área do papel de parede que o Android mostra: ele amplia 1,10 no centro (ver recursos\fundos\gerar-fundos.ps1)
foreach ($avd in $Cfg.Avds) {
    $n = $avd.Chave.ToLower(); $o = [Drawing.Bitmap]::FromFile("$repo\recursos\fundos\$n.png")
    $t = New-Object Drawing.Bitmap ($avd.Largura * $F), ($avd.Altura * $F), ([Drawing.Imaging.PixelFormat]::Format24bppRgb)
    $g = [Drawing.Graphics]::FromImage($t); $g.InterpolationMode = 'HighQualityBicubic'; $g.PixelOffsetMode = 'HighQuality'
    $w = $o.Width / 1.10; $h = $o.Height / 1.10
    $g.DrawImage($o, (New-Object Drawing.RectangleF 0, 0, $t.Width, $t.Height), (New-Object Drawing.RectangleF ([single](($o.Width - $w) / 2)), ([single](($o.Height - $h) / 2)), ([single]$w), ([single]$h)), 'Pixel')
    $g.Dispose(); $o.Dispose()
    $enc = [Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object MimeType -eq 'image/jpeg'
    $q = New-Object Drawing.Imaging.EncoderParameters 1; $q.Param[0] = New-Object Drawing.Imaging.EncoderParameter ([Drawing.Imaging.Encoder]::Quality), 93L
    $t.Save((Join-Path $Saida "tela-$n.jpg"), $enc, $q); Write-Host "tela-$n.jpg $($t.Width)x$($t.Height)"; $t.Dispose()
}

# ------------------------------------------------ botões da barra (8x), pelo desenho do próprio Barra.ps1
$fonteBarra = [IO.File]::ReadAllText("$repo\scripts\Barra.ps1")
$ini = $fonteBarra.IndexOf("@'"); $fim = $fonteBarra.IndexOf("`n'@", $ini)
$cs = $fonteBarra.Substring($ini + 2, $fim - $ini - 2)
Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing -Language CSharp -TypeDefinition $cs
$bf = [Reflection.BindingFlags]'NonPublic,Public,Instance'
$tb = [InForma.BotaoBarra]
foreach ($par in @(0, 'config'), @(1, 'print'), @(2, 'girar'), @(2, 'girar-em-pe'), @(3, 'fechar'), @(4, 'carga')) {
    foreach ($estado in 'normal', 'sobre', 'ok') {
        if ($estado -eq 'ok' -and $par[0] -ne 1) { continue }
        $b = New-Object InForma.BotaoBarra
        $b.Tipo = $par[0]
        $tb.GetField('k', $bf).SetValue($b, [single]8)
        $tb.GetField('vertical', $bf).SetValue($b, ($par[1] -eq 'girar-em-pe'))
        $tb.GetField('sobre', $bf).SetValue($b, ($estado -eq 'sobre'))
        if ($estado -eq 'ok') { $tb.GetField('resultado', $bf).SetValue($b, 1) }
        $bmp = New-Object Drawing.Bitmap $b.Lado, $b.Lado, ([Drawing.Imaging.PixelFormat]::Format32bppPArgb)
        $g = [Drawing.Graphics]::FromImage($bmp); $g.Clear([Drawing.Color]::Transparent)
        [void]$tb.GetMethod('Pintar', $bf).Invoke($b, @($g)); $g.Dispose()
        Save-Png $bmp "btn-$($par[1])-$estado.png"; $bmp.Dispose(); $b.Dispose()
    }
}
# os do botoes.html: tela cheia (entrar e sair), a resolução com cada texto que ela mostra e a lista que ela abre (4x), com o mouse em cada opção
New-Item -ItemType Directory -Force "$Saida\botoes" | Out-Null
foreach ($par in @(6, 'cheia', ''), @(6, 'sair', ''), @(5, 'tela-1280', '1280x800'), @(5, 'tela-espera', '...'), @(5, 'tela-1920', '1920x1200')) {
    foreach ($estado in 'normal', 'sobre', 'ok') {
        if ($estado -eq 'ok' -and $par[1] -ne 'tela-1920') { continue }
        $b = New-Object InForma.BotaoBarra
        $b.Tipo = $par[0]
        $tb.GetField('k', $bf).SetValue($b, [single]8)
        $tb.GetField('cheia', $bf).SetValue($b, ($par[1] -eq 'sair'))
        $tb.GetField('sobre', $bf).SetValue($b, ($estado -eq 'sobre'))
        if ($estado -eq 'ok') { $tb.GetField('resultado', $bf).SetValue($b, 1) }
        if ($par[2]) { $b.DefinirTexto($par[2]) }
        $bmp = New-Object Drawing.Bitmap $(if ($par[2]) { $b.Width } else { $b.Lado }), $b.Lado, ([Drawing.Imaging.PixelFormat]::Format32bppPArgb)
        if (-not $par[2]) { $b.Size = $bmp.Size }
        $g = [Drawing.Graphics]::FromImage($bmp); $g.Clear([Drawing.Color]::Transparent)
        [void]$tb.GetMethod('Pintar', $bf).Invoke($b, @($g)); $g.Dispose()
        Save-Png $bmp "botoes\$($par[1])-$estado.png"; $bmp.Dispose(); $b.Dispose()
    }
}
. "$repo\scripts\resolucao-logica.ps1"
. "$repo\scripts\resolucao-janela.ps1"
$telas = @(Get-TelasDoAparelho $Cfg.Avds[0])
$lista = New-Object InForma.ListaDeTelas
$lista.Avisar('Texto nítido ao reabrir o emulador.'); $lista.Escala = 4
$lista.Definir([string[]]@($telas | ForEach-Object { $_.Nome }), [string[]]@($telas | ForEach-Object { $_.Rotulo }), 1)
foreach ($i in 1, 2, 3) {
    [InForma.ListaDeTelas].GetField('sobre', $bf).SetValue($lista, $i)
    $bmp = New-Object Drawing.Bitmap $lista.Width, $lista.Height
    $lista.DrawToBitmap($bmp, (New-Object Drawing.Rectangle 0, 0, $bmp.Width, $bmp.Height)); Save-Png $bmp "botoes\lista-$i.png"; $bmp.Dispose()
}
$lista.Dispose()

# ------------------------------------------------ painel (2x): uma cópia dos scripts numa pasta temporária, que fotografa a janela em vez de esperar
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('informa-material-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Force "$tmp\scripts", "$tmp\icones" | Out-Null
try {
    Copy-Item "$repo\scripts\*.ps1" "$tmp\scripts"; Copy-Item "$repo\recursos\icones\*" "$tmp\icones"; Copy-Item "$repo\recursos\skins" "$tmp\skins" -Recurse
    $bom = New-Object Text.UTF8Encoding $true
    $ui = [IO.File]::ReadAllText("$tmp\scripts\ui.ps1")
    $ui = $ui.Replace('g.DpiX / 96f', "$($F)f")
    $ui = [regex]::Replace($ui, "(Drawing\.Font 'Segoe UI[^']*', )([\d.]+)", { param($x) $x.Groups[1].Value + ([double]::Parse($x.Groups[2].Value, [Globalization.CultureInfo]::InvariantCulture) * $F).ToString([Globalization.CultureInfo]::InvariantCulture) })
    [IO.File]::WriteAllText("$tmp\scripts\ui.ps1", $ui, $bom)
    $pa = [IO.File]::ReadAllText("$tmp\scripts\Painel.ps1")
    $pa = $pa.Replace("Local\InFormaEmuladorPainel", "Local\InFormaMaterialDoVideo")
    $pa = $pa.Replace('Get-ImagemDoIcone $Icone 68', "Get-ImagemDoIcone `$Icone $(68 * $F)")
    $pa = $pa.Replace('New-Rotulo "v$($Cfg.Versao)"', "New-Rotulo ''")      # o número da versão envelheceria no vídeo
    $corte = $pa.IndexOf('$f.Add_Shown({')
    $pa = $pa.Substring(0, $corte) + @"
`$f.StartPosition = 'Manual'; `$f.Location = New-Object Drawing.Point 20, 10
`$f.Scale((New-Object Drawing.SizeF $F, $F))
`$f.Show(); Update-Painel; [Windows.Forms.Application]::DoEvents()
foreach (`$estado in 'fechado', 'aberto') {
    if (`$estado -eq 'aberto') { function Get-AparelhoAberto(`$x) { 'Tablet' }; Update-Painel; [Windows.Forms.Application]::DoEvents() }
    `$b = New-Object Drawing.Bitmap `$corpo.Width, `$corpo.Height
    `$corpo.DrawToBitmap(`$b, (New-Object Drawing.Rectangle 0, 0, `$b.Width, `$b.Height))
    `$b.Save('$Saida\painel-' + `$estado + '.png'); "painel-`$estado.png `$(`$b.Width)x`$(`$b.Height)"; `$b.Dispose()
}
foreach (`$k in `$script:Cartoes.Keys) { `$c = `$script:Cartoes[`$k]; "  cartao `$k `$(`$c.Painel.Bounds) botao `$(`$c.Botao.Bounds)" }
`$f.Close()
"@
    [IO.File]::WriteAllText("$tmp\scripts\Painel.ps1", $pa, $bom)
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File "$tmp\scripts\Painel.ps1"
} finally { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }

# ------------------------------------------------ balões do passeio (3x)
. "$repo\scripts\apresentacao-logica.ps1"
. "$repo\scripts\passeio-logica.ps1"
. "$repo\scripts\passeio-janelas.ps1"
$todos = Get-PassosDaApresentacao $P
$todos = @($todos | Where-Object { $_.Tipo -eq 'balao' })
$b = New-Object InForma.BalaoPasseio; $b.Escala = 3
# distância da seta até o canto do cartão: a de cada botão da barra, com o cartão parado
$seta = @{ 'aplicar-carga' = 571; 'girar-aparelho' = 667; 'print-da-tela' = 763 }
foreach ($id in 'aplicar-carga', 'girar-aparelho', 'print-da-tela') {
    $i = [array]::IndexOf(@($todos | ForEach-Object { $_.Id }), $id); $q = $todos[$i]
    $b.Titulo = $q.Titulo; $b.Texto = $q.Texto; $b.Contador = "$($i + 1) de $($todos.Count)"; $b.TemVoltar = ($i -gt 0); $b.TextoPrimario = 'Próximo'
    [void]$b.Preparar(); $b.Colocar(100, 100, 'topo', $seta[$id])
    $bmp = $b.Renderizar(); Save-Png $bmp "balao-$id.png"; $bmp.Dispose()
}
$b.Dispose()
$a = New-Object InForma.AnelPasseio; $a.Escala = 3
$a.Definir((New-Object Drawing.Rectangle 100, 100, 78, 78), $false)
$o = New-Object Drawing.Point; $bmp = $a.Renderizar([ref]$o); Save-Png $bmp 'anel-botao.png'; Write-Host "   origem $($o.X - 100),$($o.Y - 100)"; $bmp.Dispose(); $a.Dispose()

# ------------------------------------------------ telas de espera (2x): a de abrir o aparelho e a de aplicar a carga
# A barra "marquee" do Windows não se fotografa bem: fica de fora aqui e o vídeo a desenha no lugar (20,140 420x14, em 460x200).
. "$repo\scripts\lib.ps1"
foreach ($t in @(
        @('espera-abrindo', 'Abrindo o tablet...', 'Primeira abertura deste aparelho: o Android está se preparando e pode levar alguns minutos. A janela do emulador fica preta nesse tempo, é normal. Nas próximas vezes é bem mais rápido.'),
        @('espera-quase', 'Quase pronto...', 'Colocando o Android em português (só na primeira abertura).'),
        @('espera-carga', 'Aplicando a carga...', 'Copiando o banco e 48 anexo(s) para o aparelho.'))) {
    $tela = New-TelaCarregando $t[1] $t[2] "$repo\recursos\icones\tablet.ico"
    $jan = $tela.Form; $jan.Hide()      # não pode se chamar $f: o PowerShell não diferencia do $F da escala
    foreach ($c in $jan.Controls) {
        $c.Font = New-Object Drawing.Font $c.Font.FontFamily, ($c.Font.Size * $F)
        if ($c -is [Windows.Forms.ProgressBar] -or $c -eq $tela.Tempo) { $c.Visible = $false }
        if ($c -is [Windows.Forms.PictureBox]) { $c.Image = Get-ImagemDoIcone "$repo\recursos\icones\tablet.ico" (64 * $F) }
    }
    $jan.Scale((New-Object Drawing.SizeF $F, $F))
    $bmp = New-Object Drawing.Bitmap (460 * $F), (200 * $F); $g = [Drawing.Graphics]::FromImage($bmp); $g.Clear([Drawing.Color]::White)
    foreach ($c in $jan.Controls) {
        if ($c -is [Windows.Forms.ProgressBar] -or $c -eq $tela.Tempo) { continue }
        $m = New-Object Drawing.Bitmap $c.Width, $c.Height
        $c.DrawToBitmap($m, (New-Object Drawing.Rectangle 0, 0, $c.Width, $c.Height)); $g.DrawImage($m, $c.Left, $c.Top); $m.Dispose()
    }
    $g.Dispose(); Save-Png $bmp "$($t[0]).png"; $bmp.Dispose(); Close-TelaCarregando $tela
}
