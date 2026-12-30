# Skins (molduras) do emulador. Carregado com ponto pelo Iniciar.ps1, pelo Painel.ps1 e pela tela de aparência.
#
# Uma skin é uma PASTA em {app}\skins\<id>\ com um skin.json (e, se quiser, uma logo ou as próprias imagens da moldura).
# Para criar uma nova basta copiar uma pasta existente e editar o skin.json: ela aparece sozinha na tela de aparência.
# O formato do skin.json está em docs\criar-skin.md.
#
# Como o emulador enxerga a skin: ele não lê o skin.json. Ao abrir o aparelho, o Iniciar.ps1 pede para este arquivo gerar,
# em {app}\home\skins\<id>-<tablet|celular>\, a pasta que o emulador entende (uma imagem da moldura + um arquivo "layout"
# dizendo onde fica a tela do Android dentro dela) e aponta o config.ini do aparelho para essa pasta.
# O resultado é guardado com uma chave (hash do skin.json e dos arquivos): só é gerado de novo se algo mudou.

Add-Type -AssemblyName System.Drawing

# Pinta o RGB dos pixels totalmente transparentes (alfa 0) com a cor do contorno da moldura. O GDI+ zera esse RGB ao desenhar (Clear
# não adianta), mas gravando os bytes direto ele sobrevive no PNG. Ao redimensionar a moldura o emulador mistura os pixels vizinhos;
# misturar a borda com "preto transparente" dava pontos claros nas quinas.
if (-not ('InForma.PngUtil' -as [type])) {
    Add-Type -ReferencedAssemblies System.Drawing -Language CSharp -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
namespace InForma {
    public static class PngUtil {
        public static void CorDosTransparentes(Bitmap bmp, int r, int g, int b) {
            Rectangle ret = new Rectangle(0, 0, bmp.Width, bmp.Height);
            BitmapData d = bmp.LockBits(ret, ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            try {
                byte[] bytes = new byte[Math.Abs(d.Stride) * d.Height];
                Marshal.Copy(d.Scan0, bytes, 0, bytes.Length);
                for (int y = 0; y < d.Height; y++) {
                    int linha = y * d.Stride;
                    for (int x = 0; x < d.Width; x++) {
                        int i = linha + x * 4;
                        if (bytes[i + 3] == 0) { bytes[i] = (byte)b; bytes[i + 1] = (byte)g; bytes[i + 2] = (byte)r; }
                    }
                }
                Marshal.Copy(bytes, 0, d.Scan0, bytes.Length);
            } finally { bmp.UnlockBits(d); }
        }
    }
}
'@
}

# Mude este número quando mudar o desenho do gerador, para forçar a regeração das molduras já guardadas.
$script:VersaoGeradorSkin = 15

# ---------------------------------------------------------------- Preferências do painel (home\painel.json)
function Get-Preferencias($P) {
    $pref = @{ Compatibilidade = $false; Skin = 'preta'; BootRapido = $true }
    try {
        $j = Get-Content (Join-Path $P.Home 'painel.json') -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($null -ne $j.Compatibilidade) { $pref.Compatibilidade = [bool]$j.Compatibilidade }
        if ($j.Skin) { $pref.Skin = [string]$j.Skin }
        if ($null -ne $j.BootRapido) { $pref.BootRapido = [bool]$j.BootRapido }
    } catch { }
    $pref
}
function Save-Preferencias($P, [hashtable]$Pref) {
    try {
        New-Item -ItemType Directory -Force $P.Home | Out-Null
        ($Pref | ConvertTo-Json) | Set-Content (Join-Path $P.Home 'painel.json') -Encoding UTF8
    } catch { }
}

# ---------------------------------------------------------------- Descoberta das skins
function Get-PastaSkins($P) { Join-Path $P.Raiz 'skins' }

# Lê a pasta de uma skin. Devolve $null se não tem skin.json ou se ele está quebrado (a skin simplesmente não aparece).
function Read-Skin([string]$Pasta) {
    $arq = Join-Path $Pasta 'skin.json'
    if (-not (Test-Path $arq)) { return $null }
    try { $j = Get-Content $arq -Raw -Encoding UTF8 | ConvertFrom-Json } catch { return $null }
    if (-not $j) { return $null }
    $id = Split-Path $Pasta -Leaf
    [pscustomobject]@{
        Id        = $id
        Nome      = $(if ($j.nome) { [string]$j.nome } else { $id })
        Descricao = [string]$j.descricao
        Ordem     = $(if ($null -ne $j.ordem) { [int]$j.ordem } else { 100 })
        Tipo      = $(if ($j.tipo) { ([string]$j.tipo).ToLower() } else { 'gerada' })
        Pasta     = $Pasta
        Json      = $j
    }
}

function Get-Skins($P) {
    $raiz = Get-PastaSkins $P
    if (-not (Test-Path $raiz)) { return @() }
    @(Get-ChildItem $raiz -Directory | ForEach-Object { Read-Skin $_.FullName } | Where-Object { $_ } | Sort-Object Ordem, Nome)
}

# A skin escolhida; se ela sumiu (pasta apagada), cai na primeira "nenhuma" e, em último caso, em $null (= sem moldura).
function Get-SkinEscolhida($P, [string]$Id) {
    $todas = Get-Skins $P
    $s = $todas | Where-Object { $_.Id -eq $Id } | Select-Object -First 1
    if (-not $s) { $s = $todas | Where-Object { $_.Tipo -eq 'nenhuma' } | Select-Object -First 1 }
    $s
}

# ---------------------------------------------------------------- Desenho
function New-CaminhoArredondado([double]$X, [double]$Y, [double]$W, [double]$H, [double]$R) {
    $p = New-Object Drawing.Drawing2D.GraphicsPath
    $d = [Math]::Min($R * 2, [Math]::Min($W, $H))
    if ($d -lt 1) { $p.AddRectangle((New-Object Drawing.RectangleF ([single]$X), ([single]$Y), ([single]$W), ([single]$H))); return , $p }
    $p.AddArc([single]$X, [single]$Y, [single]$d, [single]$d, 180, 90)
    $p.AddArc([single]($X + $W - $d), [single]$Y, [single]$d, [single]$d, 270, 90)
    $p.AddArc([single]($X + $W - $d), [single]($Y + $H - $d), [single]$d, [single]$d, 0, 90)
    $p.AddArc([single]$X, [single]($Y + $H - $d), [single]$d, [single]$d, 90, 90)
    $p.CloseFigure()
    , $p
}

function ConvertTo-CorSkin($Texto, [Drawing.Color]$Padrao) {
    if (-not $Texto) { return $Padrao }
    try { [Drawing.ColorTranslator]::FromHtml([string]$Texto) } catch { $Padrao }
}

# Lê um bitmap sem deixar o arquivo preso (o GDI+ mantém aberto o arquivo de um Bitmap carregado direto).
function Read-BitmapLivre([string]$Arquivo) {
    $bytes = [IO.File]::ReadAllBytes($Arquivo)
    $ms = New-Object IO.MemoryStream (, $bytes)
    $img = [Drawing.Image]::FromStream($ms)
    $bmp = New-Object Drawing.Bitmap $img
    $img.Dispose(); $ms.Dispose()
    $bmp
}

# Valor por aparelho: o campo pode ser um valor só (vale para os dois) ou { "tablet": ..., "celular": ... }.
function Get-PorAparelho($Campo, [string]$Chave, $Padrao) {
    if ($null -eq $Campo) { return $Padrao }
    $k = $Chave.ToLower()
    if ($Campo -is [string] -or $Campo -is [ValueType]) { return $Campo }
    $v = $Campo.PSObject.Properties[$k]
    if ($v -and $null -ne $v.Value) { return $v.Value }
    $Padrao
}

# Margens da moldura em pixels do aparelho: esquerda, topo, direita, base.
function Get-MargemSkin($S, [string]$Chave) {
    $m = @()
    if ($S.Json.margem) { $v = Get-PorAparelho $S.Json.margem $Chave $null; if ($v) { $m = @($v | ForEach-Object { [int]$_ }) } }
    if ($m.Count -ne 4) { $m = if ($Chave -eq 'Tablet') { @(60, 60, 60, 60) } else { @(36, 50, 36, 50) } }
    $m
}

# Botões de ação (voltar, início, recentes) na faixa de baixo da moldura, no centro da tela. Só existem se o skin.json tiver "botoes"
# e a margem de baixo couber o botão. Devolve a lista de @{ Nome; X; Y; Tam } em pixels da imagem natural da moldura; os mesmos
# retângulos servem para desenhar os ícones e para declarar as áreas clicáveis no layout do emulador.
function Get-BotoesDaSkin($S, [string]$Chave, $Avd, $m, [int]$W, [int]$H) {
    $b = $S.Json.botoes
    # Ligados por padrão em toda skin gerada; o skin.json só precisa de "botoes" para mudar tamanho/cor ou de "ativo": false para desligar.
    if ($b -and $null -ne $b.ativo -and -not [bool]$b.ativo) { return @() }
    $tam = [int](Get-PorAparelho $b.tamanho $Chave $(if ($Chave -eq 'Tablet') { 44 } else { 34 }))
    if ($m[3] -lt ($tam + 12)) { return @() }
    $espaco = [double](Get-PorAparelho $b.espaco $Chave ($tam * 2.3))
    $cx = $m[0] + [int]$Avd.Largura / 2.0; $cy = $H - $m[3] / 2.0
    # O quarto botão ("painel", um ícone de grade) abre o painel do emulador: não é botão do aparelho, então não vai no layout; o
    # Barra.ps1 põe uma área clicável por cima dele (a posição vai para o painel.json). "painel": false no skin.json o tira.
    # O círculo (home) fica SEMPRE no centro da tela; ◁ à esquerda dele, □ e o botão do painel à direita.
    $nomes = @('back', 'home', 'app-switch')
    if (-not ($b -and $null -ne $b.painel -and -not [bool]$b.painel)) { $nomes += 'painel' }
    $i = 0
    foreach ($nome in $nomes) {
        @{ Nome = $nome; X = [int][Math]::Round($cx + ($i - 1) * $espaco - $tam / 2.0); Y = [int][Math]::Round($cy - $tam / 2.0); Tam = $tam }
        $i++
    }
}

# Desenha a moldura de uma skin do tipo "gerada" ou "imagem" para o aparelho $Avd (um item de $Cfg.Avds).
# Devolve @{ Bitmap; TelaX; TelaY; TelaL; TelaA }: a imagem (fundo transparente nos cantos) e o retângulo onde o emulador
# desenha a tela do Android. O chamador descarta o Bitmap.
# Aparelho numa resolução escolhida (Get-AvdNaTela, resolucao-logica.ps1): as medidas do skin.json são sempre em pixels do aparelho de fábrica, e
# o desenho inteiro é ampliado na proporção da tela. Na janela a moldura fica igual em toda resolução.
function New-MolduraDaSkin($S, $Avd) {
    $telaL = [int]$Avd.Largura; $telaA = [int]$Avd.Altura; $chave = $Avd.Chave
    if ($Avd.Fabrica) { $Avd = $Avd.Fabrica }
    $tl = [int]$Avd.Largura; $ta = [int]$Avd.Altura; $k = $telaL / $tl

    if ($S.Tipo -eq 'imagem') {
        $info = Get-PorAparelho $S.Json.imagens $chave $null
        if (-not $info -or -not $info.arquivo) { throw "A skin '$($S.Id)' não define a imagem do $($chave.ToLower())." }
        $arq = Join-Path $S.Pasta ([string]$info.arquivo)
        if (-not (Test-Path $arq)) { throw "Imagem da skin '$($S.Id)' não encontrada: $($info.arquivo)" }
        $tela = @($info.tela | ForEach-Object { [int]$_ })
        if ($tela.Count -ne 2) { throw "A skin '$($S.Id)' precisa de 'tela': [x, y] para o $($chave.ToLower())." }
        $bmp = Read-BitmapLivre $arq
        if ($k -ne 1) {
            $maior = New-Object Drawing.Bitmap $bmp, ([int][Math]::Round($bmp.Width * $k)), ([int][Math]::Round($bmp.Height * $k))
            $bmp.Dispose(); $bmp = $maior
        }
        return @{ Bitmap = $bmp; TelaX = [int][Math]::Round($tela[0] * $k); TelaY = [int][Math]::Round($tela[1] * $k); TelaL = $telaL; TelaA = $telaA; Botoes = @() }
    }

    $m = Get-MargemSkin $S $chave
    $W = $tl + $m[0] + $m[2]; $H = $ta + $m[1] + $m[3]
    $bmp = New-Object Drawing.Bitmap ([int][Math]::Round($W * $k)), ([int][Math]::Round($H * $k)), ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'; $g.InterpolationMode = 'HighQualityBicubic'; $g.PixelOffsetMode = 'HighQuality'
    $g.Clear([Drawing.Color]::Transparent)
    if ($k -ne 1) { $g.ScaleTransform([single]($bmp.Width / $W), [single]($bmp.Height / $H)) }        # daqui em diante tudo é em pixels do aparelho de fábrica
    $j = $S.Json
    try {
        $corpo = @($j.corpo | Where-Object { $_ })
        $c1 = ConvertTo-CorSkin ($corpo | Select-Object -First 1) ([Drawing.Color]::FromArgb(17, 20, 24))
        $c2 = if ($corpo.Count -ge 2) { ConvertTo-CorSkin $corpo[1] $c1 } else { $c1 }
        $contorno = ConvertTo-CorSkin $j.contorno ([Drawing.Color]::FromArgb(43, 48, 55))
        $vidro = ConvertTo-CorSkin $j.vidro ([Drawing.Color]::FromArgb(8, 10, 14))
        $raio = [double](Get-PorAparelho $j.raio $chave 30)

        # corpo do aparelho: primeiro o contorno (borda de 3 px) e, por cima, o corpo com degradê.
        # A borda EXTERNA é desenhada SEM antialiasing: o PNG fica só com alfa 0 ou 255 nas quinas. O emulador pinta os pixels de alfa
        # parcial (o antialiasing do GDI+) sobre um fundo claro e redimensiona a moldura sem suavizar, e o resultado eram degraus claros
        # (um serrilhado branco) ao longo das curvas. Sem pixels de alfa parcial na borda, não há o que clarear. As bordas retas (que
        # encostam no limite da imagem) já saíam limpas. O corpo por dentro continua com antialiasing: está sobre o contorno, opaco.
        $g.SmoothingMode = 'None'
        $caminho = New-CaminhoArredondado 0 0 $W $H $raio
        $pc = New-Object Drawing.SolidBrush $contorno
        $g.FillPath($pc, $caminho); $pc.Dispose(); $caminho.Dispose()
        $g.SmoothingMode = 'AntiAlias'
        $borda = 3.0
        $caminho = New-CaminhoArredondado $borda $borda ($W - 2 * $borda) ($H - 2 * $borda) ([Math]::Max(2.0, $raio - $borda))
        $pincel = New-Object Drawing.Drawing2D.LinearGradientBrush (New-Object Drawing.Point 0, 0), (New-Object Drawing.Point $W, $H), $c1, $c2
        $g.FillPath($pincel, $caminho)
        $pincel.Dispose(); $caminho.Dispose()

        # vidro: faixa escura em volta da tela. Padrão 0 = a tela encosta direto na moldura, sem margem; só desenha se o skin.json pedir.
        $esp = [double](Get-PorAparelho $j.vidroEspessura $chave 0)
        if ($esp -gt 0) {
            $caminho = New-CaminhoArredondado ($m[0] - $esp) ($m[1] - $esp) ($tl + 2 * $esp) ($ta + 2 * $esp) ($esp + 4)
            $pb = New-Object Drawing.SolidBrush $vidro
            $g.FillPath($pb, $caminho); $pb.Dispose(); $caminho.Dispose()
        }

        # câmera frontal: no tablet (paisagem) fica no meio da lateral esquerda; no celular, no meio do topo
        if ($null -eq $j.camera -or [bool]$j.camera) {
            if ($chave -eq 'Tablet') { $cx = $m[0] / 2.0; $cy = $H / 2.0 } else { $cx = $W / 2.0; $cy = $m[1] / 2.0 }
            if (($chave -eq 'Tablet' -and $m[0] -ge 30) -or ($chave -ne 'Tablet' -and $m[1] -ge 30)) {
                $b1 = New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(40, 48, 60)); $b2 = New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(14, 18, 24))
                $g.FillEllipse($b1, [single]($cx - 9), [single]($cy - 9), 18, 18); $g.FillEllipse($b2, [single]($cx - 5), [single]($cy - 5), 10, 10)
                $b1.Dispose(); $b2.Dispose()
            }
        }

        # botões de ação: ◁ ○ □ em linha fina, na cor do skin.json (padrão branco)
        $botoes = @(Get-BotoesDaSkin $S $chave $Avd $m $W $H)
        if ($botoes.Count -gt 0) {
            $corIcone = ConvertTo-CorSkin $j.botoes.cor ([Drawing.Color]::White)
            foreach ($bt in $botoes) {
                $pi = New-Object Drawing.Pen $corIcone, ([single][Math]::Max(2, $bt.Tam * 0.07))
                $pi.LineJoin = 'Round'
                $bx = $bt.X + $bt.Tam / 2.0; $by = $bt.Y + $bt.Tam / 2.0; $r = $bt.Tam * 0.26
                if ($bt.Nome -eq 'back') {
                    $pts = [Drawing.PointF[]]@((New-Object Drawing.PointF ([single]($bx + $r * 0.75), [single]($by - $r))), (New-Object Drawing.PointF ([single]($bx - $r * 0.85), [single]$by)), (New-Object Drawing.PointF ([single]($bx + $r * 0.75), [single]($by + $r))))
                    $g.DrawPolygon($pi, $pts)
                } elseif ($bt.Nome -eq 'painel') {
                    # ▦ grade de 2x2 quadradinhos (o "menu de apps")
                    $q = $r * 0.78; $gap = $r * 0.16
                    foreach ($dx in -1, 1) { foreach ($dy in -1, 1) {
                        $cam3 = New-CaminhoArredondado ($bx + ($dx * ($gap + $q / 2.0)) - $q / 2.0) ($by + ($dy * ($gap + $q / 2.0)) - $q / 2.0) $q $q ($q * 0.22)
                        $g.DrawPath($pi, $cam3); $cam3.Dispose()
                    } }
                } elseif ($bt.Nome -eq 'home') {
                    $g.DrawEllipse($pi, [single]($bx - $r), [single]($by - $r), [single](2 * $r), [single](2 * $r))
                } else {
                    $cam2 = New-CaminhoArredondado ($bx - $r * 0.9) ($by - $r * 0.9) (1.8 * $r) (1.8 * $r) ($r * 0.28)
                    $g.DrawPath($pi, $cam2); $cam2.Dispose()
                }
                $pi.Dispose()
            }
        }

        # logo num selo arredondado, num canto da moldura
        if ($j.logo -and $j.logo.arquivo) {
            $arqLogo = Join-Path $S.Pasta ([string]$j.logo.arquivo)
            if (Test-Path $arqLogo) {
                $logo = Read-BitmapLivre $arqLogo
                try {
                    $alt = [double](Get-PorAparelho $j.logo.altura $chave 40)
                    $lar = $alt * $logo.Width / $logo.Height
                    $pad = [double](Get-PorAparelho $j.logo.margemInterna $chave ([Math]::Round($alt * 0.3)))
                    $bw = $lar + 2 * $pad; $bh = $alt + 2 * $pad
                    $pos = [string](Get-PorAparelho $j.logo.posicao $chave 'base-esquerda')
                    $afasta = [double](Get-PorAparelho $j.logo.afastamento $chave 28)
                    $x = if ($pos -like '*direita') { $W - $afasta - $bw } else { $afasta }
                    $y = if ($pos -like 'topo*') { ($m[1] - $bh) / 2.0 } else { $H - $m[3] + ($m[3] - $bh) / 2.0 }
                    $fundoLogo = ConvertTo-CorSkin $j.logo.fundo ([Drawing.Color]::White)
                    $cam = New-CaminhoArredondado $x $y $bw $bh ($bh * 0.28)
                    $pbl = New-Object Drawing.SolidBrush $fundoLogo
                    $g.FillPath($pbl, $cam); $pbl.Dispose(); $cam.Dispose()
                    $g.DrawImage($logo, [single]($x + $pad), [single]($y + $pad), [single]$lar, [single]$alt)
                } finally { $logo.Dispose() }
            }
        }
    }
    finally { $g.Dispose() }
    [InForma.PngUtil]::CorDosTransparentes($bmp, $contorno.R, $contorno.G, $contorno.B)
    if ($k -ne 1) { foreach ($bt in $botoes) { foreach ($c in 'X', 'Y', 'Tam') { $bt[$c] = [int][Math]::Round($bt[$c] * $k) } } }
    @{ Bitmap = $bmp; TelaX = [int][Math]::Round($m[0] * $k); TelaY = [int][Math]::Round($m[1] * $k); TelaL = $telaL; TelaA = $telaA; Botoes = $botoes }
}

# ---------------------------------------------------------------- Pré-visualização (tela de aparência)
# Moldura + uma "tela" de exemplo, reduzida para caber em $AlturaMax pixels de altura.
function New-PreviewDaSkin($S, $Avd, [int]$AlturaMax) {
    $tl = [int]$Avd.Largura; $ta = [int]$Avd.Altura
    if ($S.Tipo -eq 'nenhuma') { $m = @(0, 0, 0, 0); $W = $tl; $H = $ta; $moldura = $null }
    else { $moldura = New-MolduraDaSkin $S $Avd; $W = $moldura.Bitmap.Width; $H = $moldura.Bitmap.Height; $m = @($moldura.TelaX, $moldura.TelaY, 0, 0) }
    $esc = $AlturaMax / [double]$H
    $saida = New-Object Drawing.Bitmap ([int][Math]::Ceiling($W * $esc)), ([int]$AlturaMax), ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($saida)
    $g.SmoothingMode = 'AntiAlias'; $g.InterpolationMode = 'HighQualityBicubic'; $g.PixelOffsetMode = 'HighQuality'
    $g.Clear([Drawing.Color]::Transparent)
    try {
        # a moldura vai primeiro: no emulador a tela do Android é desenhada POR CIMA dela, e aqui a tela de exemplo faz esse papel
        if ($moldura) { $g.DrawImage($moldura.Bitmap, 0, 0, $saida.Width, $saida.Height) }
        $tx = $m[0] * $esc; $ty = $m[1] * $esc; $tw = $tl * $esc; $th = $ta * $esc
        # tela de exemplo: barra azul de título e alguns cartões, só para dar escala
        $fundo = New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(243, 245, 249)); $g.FillRectangle($fundo, [single]$tx, [single]$ty, [single]$tw, [single]$th); $fundo.Dispose()
        $topo = New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(29, 78, 216)); $g.FillRectangle($topo, [single]$tx, [single]$ty, [single]$tw, [single]($th * 0.1)); $topo.Dispose()
        $cb = New-Object Drawing.SolidBrush ([Drawing.Color]::White)
        $cols = if ($Avd.Chave -eq 'Tablet') { 2 } else { 1 }
        $cw = ($tw - $tw * 0.06 * ($cols + 1)) / $cols
        for ($i = 0; $i -lt 3; $i++) {
            for ($c = 0; $c -lt $cols; $c++) {
                if ($cols -eq 2 -and $i -eq 2 -and $c -eq 1) { continue }
                $cx = $tx + $tw * 0.06 + $c * ($cw + $tw * 0.06); $cy = $ty + $th * 0.14 + $i * $th * 0.17
                $g.FillRectangle($cb, [single]$cx, [single]$cy, [single]$cw, [single]($th * 0.13))
            }
        }
        $cb.Dispose()
        if (-not $moldura) { $pena = New-Object Drawing.Pen ([Drawing.Color]::FromArgb(207, 212, 220)), 1; $g.DrawRectangle($pena, 0, 0, $saida.Width - 1, $saida.Height - 1); $pena.Dispose() }
    }
    finally { $g.Dispose(); if ($moldura) { $moldura.Bitmap.Dispose() } }
    $saida
}

# ---------------------------------------------------------------- Geração para o emulador
# Chave que muda quando o skin.json, qualquer arquivo da pasta da skin ou o gerador mudam.
function Get-ChaveSkin($S, $Avd) {
    $partes = New-Object Collections.ArrayList
    [void]$partes.Add("g$script:VersaoGeradorSkin|$($Avd.Chave)|$($Avd.Largura)x$($Avd.Altura)")
    foreach ($f in (Get-ChildItem $S.Pasta -File | Sort-Object Name)) { [void]$partes.Add("$($f.Name):$($f.Length):$($f.LastWriteTimeUtc.Ticks)") }
    $sha = [Security.Cryptography.SHA1]::Create()
    ([BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes(($partes -join "`n"))))).Replace('-', '')
}

# Prepara a pasta que o emulador lê e devolve @{ Nome; Caminho } (ou $null para "sem moldura"). Lança erro se a skin é inválida:
# quem chama decide cair na "sem moldura" (o Iniciar.ps1 nunca deixa a skin impedir o emulador de abrir).
#
# Convenção do emulador (igual às skins oficiais do Google, ex.: nexus_10): a tela do Android é declarada SEMPRE em retrato
# (largura = o lado menor) e há dois layouts: "portrait" (tela sem rotação) e "landscape" (tela com "rotation 3", ou seja, girada
# 90° anti-horário). Quem decide qual dos dois aparece primeiro é o hw.initialOrientation do AVD, e girar o aparelho na barra
# lateral troca de um para o outro. Por isso se gera uma imagem de moldura para cada orientação: a da orientação natural do
# aparelho (paisagem no tablet, retrato no celular) é a desenhada, e a outra é ela girada, como num aparelho de verdade.
function New-SkinDoEmulador($P, $S, $Avd) {
    if (-not $S -or $S.Tipo -eq 'nenhuma') { return $null }
    $nome = "$($S.Id)-$($Avd.Chave.ToLower())"
    $dir = Join-Path (Join-Path $P.Home 'skins') $nome
    $chave = Get-ChaveSkin $S $Avd
    $arqChave = Join-Path $dir '.chave'
    if ((Test-Path (Join-Path $dir 'layout')) -and (Test-Path (Join-Path $dir 'retrato.png')) -and (Test-Path (Join-Path $dir 'paisagem.png')) -and (Test-Path $arqChave) -and ((Get-Content $arqChave -Raw).Trim() -eq $chave)) {
        return @{ Nome = $nome; Caminho = $dir }
    }
    New-Item -ItemType Directory -Force $dir | Out-Null
    $r = New-MolduraDaSkin $S $Avd
    $girada = $null
    try {
        $W0 = $r.Bitmap.Width; $H0 = $r.Bitmap.Height; $mx = $r.TelaX; $my = $r.TelaY
        $pw = [Math]::Min($r.TelaL, $r.TelaA); $ph = [Math]::Max($r.TelaL, $r.TelaA)
        $girada = $r.Bitmap.Clone()
        if ($Avd.Largura -gt $Avd.Altura) {
            # natural = paisagem (tablet). Retrato = paisagem girada 90° horário.
            $girada.RotateFlip([Drawing.RotateFlipType]::Rotate90FlipNone)
            $r.Bitmap.Save((Join-Path $dir 'paisagem.png'), [Drawing.Imaging.ImageFormat]::Png)
            $girada.Save((Join-Path $dir 'retrato.png'), [Drawing.Imaging.ImageFormat]::Png)
            $retW = $H0; $retH = $W0; $retX = $H0 - $my - $pw; $retY = $mx
            $paiW = $W0; $paiH = $H0; $paiX = $mx; $paiY = $my + $pw
        } else {
            # natural = retrato (celular). Paisagem = retrato girado 90° anti-horário.
            $girada.RotateFlip([Drawing.RotateFlipType]::Rotate270FlipNone)
            $r.Bitmap.Save((Join-Path $dir 'retrato.png'), [Drawing.Imaging.ImageFormat]::Png)
            $girada.Save((Join-Path $dir 'paisagem.png'), [Drawing.Imaging.ImageFormat]::Png)
            $retW = $W0; $retH = $H0; $retX = $mx; $retY = $my
            $paiW = $H0; $paiH = $W0; $paiX = $my; $paiY = $W0 - $mx
        }
        # Áreas clicáveis dos botões de ação: o emulador as trata como botões físicos do aparelho (back, home, app-switch).
        # A mesma imagem translucente (botao.png) aparece no clique. As posições seguem a rotação da moldura de cada orientação.
        $blocoRetrato = ''; $blocoPaisagem = ''
        $arqGeo = Join-Path $dir 'painel.json'
        Remove-Item $arqGeo -Force -ErrorAction SilentlyContinue
        if ($r.Botoes.Count -gt 0) {
            $tamB = $r.Botoes[0].Tam
            $bb = New-Object Drawing.Bitmap $tamB, $tamB, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
            $gb = [Drawing.Graphics]::FromImage($bb); $gb.SmoothingMode = 'AntiAlias'; $gb.Clear([Drawing.Color]::Transparent)
            $pbb = New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(70, 255, 255, 255)); $gb.FillEllipse($pbb, 1, 1, $tamB - 2, $tamB - 2)
            $pbb.Dispose(); $gb.Dispose(); $bb.Save((Join-Path $dir 'botao.png'), [Drawing.Imaging.ImageFormat]::Png); $bb.Dispose()
            $geoPainel = @{}
            foreach ($bt in $r.Botoes) {
                if ($Avd.Largura -gt $Avd.Altura) {
                    $pos = @{ Paisagem = @($bt.X, $bt.Y); Retrato = @(($H0 - $bt.Y - $bt.Tam), $bt.X) }
                } else {
                    $pos = @{ Retrato = @($bt.X, $bt.Y); Paisagem = @($bt.Y, ($W0 - $bt.X - $bt.Tam)) }
                }
                if ($bt.Nome -eq 'painel') {
                    # só a posição (o emulador não conhece este botão): o Barra.ps1 a lê para pôr a área clicável
                    $geoPainel.retrato = @{ larg = $retW; alt = $retH; x = $pos.Retrato[0]; y = $pos.Retrato[1]; tam = $bt.Tam }
                    $geoPainel.paisagem = @{ larg = $paiW; alt = $paiH; x = $pos.Paisagem[0]; y = $pos.Paisagem[1]; tam = $bt.Tam }
                    continue
                }
                $blocoRetrato += "`n            $($bt.Nome) {`n                image   botao.png`n                x       $($pos.Retrato[0])`n                y       $($pos.Retrato[1])`n            }"
                $blocoPaisagem += "`n            $($bt.Nome) {`n                image   botao.png`n                x       $($pos.Paisagem[0])`n                y       $($pos.Paisagem[1])`n            }"
            }
            $blocoRetrato = "`n        buttons {$blocoRetrato`n        }"
            $blocoPaisagem = "`n        buttons {$blocoPaisagem`n        }"
            if ($geoPainel.Count -gt 0) { [IO.File]::WriteAllText($arqGeo, ($geoPainel | ConvertTo-Json -Depth 4), (New-Object Text.UTF8Encoding $false)) }
        }
        $layout = @"
parts {
    device {
        display {
            width   $pw
            height  $ph
            x       0
            y       0
        }
    }
    portrait {
        background {
            image   retrato.png
        }$blocoRetrato
    }
    landscape {
        background {
            image   paisagem.png
        }$blocoPaisagem
    }
}
layouts {
    portrait {
        width     $retW
        height    $retH
        event     EV_SW:0:1
        part1 {
            name    portrait
            x       0
            y       0
        }
        part2 {
            name    device
            x       $retX
            y       $retY
        }
    }
    landscape {
        width     $paiW
        height    $paiH
        event     EV_SW:0:0
        part1 {
            name    landscape
            x       0
            y       0
        }
        part2 {
            name    device
            x       $paiX
            y       $paiY
            rotation 3
        }
    }
}
"@
        [IO.File]::WriteAllText((Join-Path $dir 'layout'), $layout.Replace("`r`n", "`n"), (New-Object Text.UTF8Encoding $false))
    }
    finally { $r.Bitmap.Dispose(); if ($girada) { $girada.Dispose() } }
    [IO.File]::WriteAllText($arqChave, $chave, (New-Object Text.UTF8Encoding $false))
    @{ Nome = $nome; Caminho = $dir }
}

# Grava no config.ini a densidade e a medida da tela, igual à da moldura (retrato: o lado menor é a largura, como no layout que o
# New-SkinDoEmulador gera). Com moldura quem manda na medida é o layout, e o emulador ignora a daqui: isto só mantém o arquivo coerente. NÃO é
# o que evita o toque deslocado (a 1.4.3 achou que fosse); isso é com o Repair-MedidaDoBootRapido, logo abaixo. Quando a medida ou a densidade
# mudam (outra resolução escolhida, ou pôr e tirar a moldura), o snapshot é apagado e a abertura seguinte é a completa. Se não der para apagar, a medida fica como estava, para a próxima abertura tentar de novo.
function Set-MedidaDaTela($P, $Avd, [bool]$ComMoldura) {
    $pasta = Join-Path $P.Avd "$($Avd.Nome).avd"; $ini = Join-Path $pasta 'config.ini'
    $w = [int]$Avd.Largura; $h = [int]$Avd.Altura; $dpi = [int]$Avd.Densidade
    if ($ComMoldura) { $w = [Math]::Min([int]$Avd.Largura, [int]$Avd.Altura); $h = [Math]::Max([int]$Avd.Largura, [int]$Avd.Altura) }
    $texto = [IO.File]::ReadAllText($ini)
    if ($texto -match "(?m)^hw\.lcd\.width\s*=\s*$w\s*$" -and $texto -match "(?m)^hw\.lcd\.height\s*=\s*$h\s*$" -and $texto -match "(?m)^hw\.lcd\.density\s*=\s*$dpi\s*$") { return }
    $snapshots = Join-Path $pasta 'snapshots'
    if (Test-Path -LiteralPath $snapshots) {
        try { Remove-Item -LiteralPath $snapshots -Recurse -Force -ErrorAction Stop }
        catch { Write-Log "medida da tela: não consegui apagar o boot rápido de $($Avd.Nome): $($_.Exception.Message)" 'AVISO'; return }
    }
    Set-IniValor $ini 'hw.lcd.width' $w
    Set-IniValor $ini 'hw.lcd.height' $h
    Set-IniValor $ini 'hw.lcd.density' $dpi
    Write-Log "medida da tela: $($Avd.Nome) em ${w}x$h a $dpi dpi; se havia boot rápido, foi descartado"
}

# Conserta o boot rápido que faz todo toque cair deslocado. De vez em quando o emulador (37.3.10) grava no snapshot a medida da tela com
# largura e altura trocadas (1280x800 num tablet de 800x1280) e, ao abrir por ele, divide o toque pela medida errada; o Android está certo, e
# girar não corrige. O que dispara isso não foi achado: por isso se confere a cada abertura, em vez de evitar. O registro fica no estado da
# máquina, dentro do cache.img.qcow2, em inteiros de 32 bits (big-endian): quantas telas (1), número da tela (0), x, y, largura, altura,
# densidade, flag e uma imagem em uso. O bom tem x e y em -1, a medida da moldura e imagem 0; o trocado, x e y em 0. São 32 bytes exatos, o
# que descarta achar outra coisa. Chamar só com moldura e com o emulador fechado. Devolve quantos registros consertou; nunca lança erro.
function Repair-MedidaDoBootRapido($P, $Avd) {
    $arquivo = Join-Path $P.Avd "$($Avd.Nome).avd\cache.img.qcow2"
    if (-not (Test-Path -LiteralPath $arquivo)) { return 0 }
    $menor = [Math]::Min([int]$Avd.Largura, [int]$Avd.Altura); $maior = [Math]::Max([int]$Avd.Largura, [int]$Avd.Altura); $dpi = [int]$Avd.Densidade
    $emBytes = { param([int[]]$Numeros) foreach ($n in $Numeros) { [BitConverter]::GetBytes([Net.IPAddress]::HostToNetworkOrder($n)) } }
    $latin = [Text.Encoding]::GetEncoding(28591)       # um byte por caractere: deixa procurar bytes com o IndexOf, que é rápido
    $trocado = $latin.GetString([byte[]](& $emBytes @(1, 0, 0, 0, $maior, $menor, $dpi, 0)))
    [byte[]]$certo = & $emBytes @(1, 0, -1, -1, $menor, $maior, $dpi, 0, 0)
    $fluxo = $null; $feitos = 0
    try {
        $fluxo = [IO.File]::Open($arquivo, 'Open', 'ReadWrite', 'None')
        $bloco = New-Object byte[] (4MB); $sobra = $certo.Length - 1; $inicio = [long]0      # os blocos se sobrepõem: o registro pode cair na emenda
        while ($inicio -lt $fluxo.Length) {
            $fluxo.Position = $inicio
            $lidos = $fluxo.Read($bloco, 0, $bloco.Length)
            if ($lidos -lt $certo.Length) { break }
            $texto = $latin.GetString($bloco, 0, $lidos)
            $i = $texto.IndexOf($trocado, [StringComparison]::Ordinal)
            while ($i -ge 0 -and $i + $certo.Length -le $lidos) {
                $fluxo.Position = $inicio + $i
                $fluxo.Write($certo, 0, $certo.Length); $feitos++
                $i = $texto.IndexOf($trocado, $i + $certo.Length, [StringComparison]::Ordinal)
            }
            $inicio += $lidos - $sobra
        }
    }
    catch { Write-Log "boot rápido: não consegui conferir a medida da tela de $($Avd.Nome): $($_.Exception.Message)" 'AVISO' }
    finally { if ($fluxo) { $fluxo.Dispose() } }
    if ($feitos) { Write-Log "boot rápido: medida da tela de $($Avd.Nome) estava trocada (${maior}x$menor) e voltou a ${menor}x$maior; registros=$feitos" }
    return $feitos
}

# Aponta o config.ini do aparelho para a skin (ou volta à tela pura, na medida do aparelho, quando $Gerada é $null).
function Set-SkinNoAvd($P, $Avd, $Gerada) {
    $ini = Join-Path $P.Avd "$($Avd.Nome).avd\config.ini"
    if (-not (Test-Path $ini)) { return }
    Set-MedidaDaTela $P $Avd ([bool]$Gerada)
    if ($Gerada) {
        Set-IniValor $ini 'skin.name' $Gerada.Nome
        Set-IniValor $ini 'skin.path' $Gerada.Caminho
        Set-IniValor $ini 'skin.dynamic' 'no'
        Set-IniValor $ini 'showDeviceFrame' 'yes'
    } else {
        Set-IniValor $ini 'skin.name' "$($Avd.Largura)x$($Avd.Altura)"
        Set-IniValor $ini 'skin.path' "$($Avd.Largura)x$($Avd.Altura)"
        Set-IniValor $ini 'skin.dynamic' 'yes'
        Set-IniValor $ini 'showDeviceFrame' 'no'
    }
}

# De que tamanho a janela deve abrir numa resolução escolhida: @{ Lado; Minimo }, os dois do lado maior dela. O emulador a faz proporcional à tela do
# aparelho, a 75% (medido no 37.3.10), e em Full HD ela tomaria o monitor inteiro. Lado, em pixels a 100% de escala do Windows, é o tamanho dela
# na resolução de fábrica: aumentar a resolução é para caber mais na mesma janela. Minimo, em pixels do monitor, é o que a mantém nítida (62,5% da
# moldura): só passa do Lado em Full HD num monitor a 100%. Na de fábrica os dois são 0: quem decide é o emulador. $Gerada = $null é "sem moldura".
function Get-LadoDaJanela($Gerada, $Avd) {
    if (-not $Avd.Fabrica) { return @{ Lado = 0; Minimo = 0 } }
    $lado = [Math]::Max([int]$Avd.Largura, [int]$Avd.Altura)
    if ($Gerada) {
        try { $m = [regex]::Match([IO.File]::ReadAllText((Join-Path $Gerada.Caminho 'layout')), '\slandscape \{\s+width\s+(\d+)'); if ($m.Success) { $lado = [int]$m.Groups[1].Value } } catch { }
    }
    @{ Lado = [int](0.75 * $lado * $Avd.Fabrica.Largura / $Avd.Largura); Minimo = [int](0.625 * $lado) }
}
