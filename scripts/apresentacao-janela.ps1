# A janela da apresentação do emulador (boas-vindas na primeira vez, novidades a cada versão nova). Carregado com ponto; quem chama
# (Apresentacao.ps1) já carregou config.ps1 e lib.ps1, e o processo é "DPI aware" e já chamou Application.EnableVisualStyles().
# O que mostrar vem do plano (apresentacao-logica.ps1); aqui só se desenha e se navega.
#
#   $r = Show-JanelaDaApresentacao $P $plano $versaoInstalada
#   $r.Resultado:  'Passeio'   a pessoa aceitou ver os botões (quem chama dispara o passeio);
#                  'Concluida' leu até o fim, ou disse "Agora não";
#                  'Pulada'    Pular ou Esc;
#                  'Fechada'   fechou pelo X;
#                  'Nenhuma'   o plano não tem janela (nada foi mostrado).
#
# Página com vídeo (campo "video" do passo): a imagem dele fica ao lado do texto, e o clique abre o player (apresentacao-video.ps1).
#
# Teclado: Enter, seta para a direita e Espaço avançam (na última página, fazem a ação principal); seta para a esquerda e Backspace
# voltam; Esc pula. Os botões não pegam o foco, para que o teclado fique sempre com a janela e uma tecla nunca aja duas vezes.
#
# Opções (só para teste): Escala (simula o zoom do Windows: 1.25, 1.5...), CapturarEm (pasta: salva uma imagem por página, confere se
# algum texto não cabe e fecha sozinha), Video (opções do player) e AoMostrar (bloco chamado com a janela já na tela, para dirigir o teclado e os botões).
#
# Os eventos dos controles rodam fora desta função e não enxergam as variáveis locais: o estado fica em $script:Ap e a lógica em
# funções do arquivo.

. "$PSScriptRoot\ui.ps1"
. "$PSScriptRoot\apresentacao-logica.ps1"
. "$PSScriptRoot\apresentacao-video.ps1"

$script:ApFonteTitulo = New-Object Drawing.Font 'Segoe UI Semibold', 16
$script:ApFonteGlifo = New-Object Drawing.Font 'Segoe MDL2 Assets', 24
# Ícone de cada página (Segoe MDL2 Assets, que já vem no Windows 10 e 11). Passo sem ícone próprio usa o de informação.
$script:ApGlifos = @{ 'resumo' = 0xE946; 'abrir-e-fechar' = 0xE7E8; 'android-em-portugues' = 0xE774; 'carga-no-eqm-movel' = 0xE838; 'teclado-do-pc' = 0xE765; 'videos-de-apresentacao' = 0xE714; 'passeio' = 0xE73E
    'video-resolucao-e-tela-cheia' = 0xE714; 'resolucao-da-tela' = 0xE7F4; 'aparelho-em-tela-cheia' = 0xE740; 'celular-sem-recorte' = 0xE8EA }
# A imagem do vídeo na página (a 96 DPI) e o espaço entre ela e o texto. O texto ocupa o que sobra dos 496 px.
$script:ApVideo = @{ L = 224; A = 126; Vao = 18 }
$script:ApCorTexto = [Drawing.Color]::FromArgb(52, 64, 84)

function Set-NaoSelecionavel($Controle) {
    [Windows.Forms.Control].GetMethod('SetStyle', [Reflection.BindingFlags]'NonPublic,Instance').Invoke($Controle, @([Windows.Forms.ControlStyles]::Selectable, $false))
}

# Simula o zoom do Windows (a janela a 96 DPI): escala os controles e as fontes, que no Windows crescem sozinhas por serem em pontos.
function Set-EscalaDeTeste($Controle, [double]$K) {
    function Resize-Fontes($c, $k) {
        if ($c.Font) { $c.Font = New-Object Drawing.Font($c.Font.FontFamily, [single]($c.Font.Size * $k), $c.Font.Style) }
        foreach ($filho in $c.Controls) { Resize-Fontes $filho $k }
    }
    Resize-Fontes $Controle $K
    $Controle.Scale((New-Object Drawing.SizeF ([single]$K), ([single]$K)))
}

# Textos que não cabem na caixa que têm (cortados ou escondidos). Devolve uma lista de frases; vazia = tudo cabe.
function Get-ProblemasDeTextoDaJanela($Controle, [string]$Onde = '') {
    $problemas = @()
    foreach ($c in $Controle.Controls) {
        if (-not $c.Visible) { continue }
        $texto = [string]$c.Text
        if ($texto -and ($c -is [Windows.Forms.Label])) {
            $tam = [Windows.Forms.TextRenderer]::MeasureText($texto, $c.Font, (New-Object Drawing.Size $c.Width, 100000), [Windows.Forms.TextFormatFlags]'WordBreak, NoPadding, NoPrefix')
            if ($tam.Height -gt $c.Height + 1) { $problemas += "$Onde`: o texto '$($texto.Substring(0, [Math]::Min(30, $texto.Length)))...' precisa de $($tam.Height) px de altura e a caixa tem $($c.Height)" }
        }
        elseif ($texto -and ($c -is [InForma.RoundButton])) {
            $tam = [Windows.Forms.TextRenderer]::MeasureText($texto, $c.Font, (New-Object Drawing.Size 100000, 100000), [Windows.Forms.TextFormatFlags]'SingleLine, NoPadding')
            if ($tam.Width -gt $c.Width - 8) { $problemas += "$Onde`: o botão '$texto' precisa de $($tam.Width) px de largura e tem $($c.Width)" }
        }
        $problemas += Get-ProblemasDeTextoDaJanela $c $Onde
    }
    $problemas
}

# O texto da caixa grande de uma página: o texto e, se houver, a lista de itens (um por linha, com marcador).
function Get-TextoDoCorpo($Pagina) {
    if (@($Pagina.Itens).Count -eq 0) { return [string]$Pagina.Texto }
    $linhas = @($Pagina.Itens | ForEach-Object { [string][char]0x2022 + '   ' + $_ })
    $Pagina.Texto + "`n`n" + ($linhas -join "`n")
}

# A altura da caixa de texto é a do MAIOR texto de todas as páginas (a janela não muda de tamanho de uma página para outra), com uma
# linha de folga para o caso de o Windows quebrar as linhas de outro jeito (zoom, fonte). Mede a 96 DPI, que é a medida sem escala.
function Get-LarguraDoCorpo($Pagina) { if ($Pagina.Video) { 496 - $script:ApVideo.L - $script:ApVideo.Vao } else { 496 } }
function Get-AlturaDoCorpo($Paginas, [Drawing.Font]$Fonte) {
    $bmp = New-Object Drawing.Bitmap 8, 8; $g = [Drawing.Graphics]::FromImage($bmp)
    try {
        $maior = 0
        foreach ($pg in $Paginas) {
            $h = [Windows.Forms.TextRenderer]::MeasureText($g, (Get-TextoDoCorpo $pg), $Fonte, (New-Object Drawing.Size (Get-LarguraDoCorpo $pg), 100000), [Windows.Forms.TextFormatFlags]'WordBreak, NoPadding, NoPrefix').Height
            if ($pg.Video) { $h = [Math]::Max($h, $script:ApVideo.A - 14) }      # a folga de baixo já entra na conta
            if ($h -gt $maior) { $maior = $h }
        }
        [int][Math]::Max($maior + 24, 72)
    } finally { $g.Dispose(); $bmp.Dispose() }
}

function Get-LarguraDoBotao([string]$Texto, [double]$K) {
    $w = [Windows.Forms.TextRenderer]::MeasureText($Texto, $script:Ap.FonteBotao, (New-Object Drawing.Size 100000, 100000), [Windows.Forms.TextFormatFlags]'SingleLine, NoPadding').Width
    [int][Math]::Max($w + 44 * $K, 104 * $K)
}

# A imagem do vídeo no tamanho exato em que aparece, com cantos redondos e o botão de tocar por cima. Sem o .jpg, fica um quadro escuro com o botão.
function New-MiniaturaDoVideo([string]$Jpg, [int]$L, [int]$A) {
    $bmp = New-Object Drawing.Bitmap $L, $A; $g = [Drawing.Graphics]::FromImage($bmp); $capa = $null
    try {
        $g.Clear([Drawing.Color]::White); $g.SmoothingMode = 'AntiAlias'; $g.InterpolationMode = 'HighQualityBicubic'; $g.PixelOffsetMode = 'HighQuality'
        $forma = [InForma.Ui]::Round((New-Object Drawing.RectangleF 0, 0, $L, $A), [single]($L / 24))
        try { $capa = [Drawing.Image]::FromFile($Jpg) } catch { }
        if ($capa) {
            $cheia = New-Object Drawing.Bitmap $L, $A; $gc = [Drawing.Graphics]::FromImage($cheia); $gc.InterpolationMode = 'HighQualityBicubic'; $gc.PixelOffsetMode = 'HighQuality'
            $gc.DrawImage($capa, 0, 0, $L, $A); $gc.Dispose()
            $pincel = New-Object Drawing.TextureBrush $cheia
        } else { $pincel = New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(0, 59, 114)) }
        $g.FillPath($pincel, $forma); $pincel.Dispose(); $forma.Dispose()
        if ($capa) { $cheia.Dispose() }
        $r = $A * 0.2; $cx = $L / 2.0; $cy = $A / 2.0
        $azul = New-Object Drawing.SolidBrush $corAzul; $g.FillEllipse($azul, [single]($cx - $r), [single]($cy - $r), [single](2 * $r), [single](2 * $r)); $azul.Dispose()
        $g.FillPolygon([Drawing.Brushes]::White, [Drawing.PointF[]]@((New-Object Drawing.PointF ($cx - 0.32 * $r), ($cy - 0.48 * $r)), (New-Object Drawing.PointF ($cx - 0.32 * $r), ($cy + 0.48 * $r)), (New-Object Drawing.PointF ($cx + 0.54 * $r), $cy)))
    } finally { if ($capa) { $capa.Dispose() }; $g.Dispose() }
    $bmp
}

# O clique na imagem: toca o vídeo da instalação; se ele não tocar neste computador, abre o do site no navegador.
function Invoke-VideoDaApresentacao {
    $ap = $script:Ap; $pg = $ap.Paginas[$ap.Atual]
    if (-not $pg.Video -or $ap.NoVideo) { return }
    $ap.NoVideo = $true; $ap.Miniatura.Cursor = 'AppStarting'
    try { $r = Show-VideoDaApresentacao (Join-Path $ap.PastaDosVideos "$($pg.Video).mp4") $pg.Titulo $ap.Form (@{ Icone = $ap.Icone } + $ap.OpcoesDoVideo) }
    finally { $ap.NoVideo = $false; $ap.Miniatura.Cursor = 'Hand' }
    Write-Log "apresentação: vídeo $($pg.Video) resultado=$r"
    if ($r -ne 'Falhou') { return }
    $url = "$($Cfg.SiteUrl)/videos/$($pg.Video).mp4"
    try { $ap.Form.TopMost = $false; Start-Process $url }         # senão o navegador abriria atrás desta janela
    catch { Write-LogErro 'abrir o vídeo no navegador' $_; [void][Windows.Forms.MessageBox]::Show($ap.Form, "Não consegui abrir o vídeo. Ele está em:`n$url", 'Emulador In Forma', 'OK', 'Warning') }
}

# Mostra a página $i: textos, ícone, pontinhos e quais botões aparecem (e onde).
function Set-PaginaDaApresentacao([int]$I) {
    $ap = $script:Ap; $k = $ap.K
    $ap.Atual = $I
    $pg = $ap.Paginas[$I]; $total = $ap.Paginas.Count
    $ultima = ($I -eq $total - 1)
    $ap.Rotulo.Text = "$($ap.NomeRotulo)  ·  $($I + 1) de $total"
    $ap.Titulo.Text = $pg.Titulo
    $ap.Corpo.Text = Get-TextoDoCorpo $pg
    $ap.Corpo.SetBounds([int]((28 + 496 - (Get-LarguraDoCorpo $pg)) * $k), $ap.Corpo.Top, [int]((Get-LarguraDoCorpo $pg) * $k), $ap.Corpo.Height)
    if ($pg.Video) {
        if ($ap.Miniatura.Image) { $ap.Miniatura.Image.Dispose() }
        $ap.Miniatura.Image = New-MiniaturaDoVideo (Join-Path $ap.PastaDosVideos "$($pg.Video).jpg") $ap.Miniatura.Width $ap.Miniatura.Height
    }
    $ap.Miniatura.Visible = [bool]$pg.Video
    # Ícone: a primeira página da apresentação completa mostra o ícone do tablet; as outras, um símbolo.
    if ($pg.Id -eq 'boas-vindas' -and $ap.ImagemTablet) { $ap.Figura.Image = $ap.ImagemTablet; $ap.Figura.Visible = $true; $ap.Glifo.Visible = $false }
    else {
        $cod = $(if ($script:ApGlifos.ContainsKey($pg.Id)) { $script:ApGlifos[$pg.Id] } else { 0xE946 })
        $ap.Glifo.Text = [string][char]$cod; $ap.Glifo.Visible = $true; $ap.Figura.Visible = $false
    }
    $ap.Pontos.Definir($I, $total)

    # Botões, da direita para a esquerda: o principal, e à esquerda dele o secundário ("Agora não" na última, "Voltar" nas demais).
    $textoPrim = $(if ($pg.Primario) { $pg.Primario } else { 'Próximo' })
    $ap.BtnPrim.Text = $textoPrim
    $direita = [int](576 * $k); $y = [int]($ap.YRodape * $k); $h = [int](38 * $k); $gap = [int](10 * $k)
    $wp = Get-LarguraDoBotao $textoPrim $k
    $ap.BtnPrim.SetBounds($direita - $wp, $y, $wp, $h); $x = $direita - $wp - $gap
    $ap.BtnSec.Visible = $false; $ap.BtnVoltar.Visible = $false
    if ($pg.Tipo -eq 'final') {
        $ap.BtnSec.Text = $pg.Secundario; $ws = Get-LarguraDoBotao $pg.Secundario $k
        $ap.BtnSec.SetBounds($x - $ws, $y, $ws, $h); $ap.BtnSec.Visible = $true; $x = $x - $ws - $gap
    }
    if ($I -gt 0) { $wv = Get-LarguraDoBotao 'Voltar' $k; $ap.BtnVoltar.SetBounds($x - $wv, $y, $wv, $h); $ap.BtnVoltar.Visible = $true }
    $ap.Pular.Visible = (-not $ultima)
}

function Complete-JanelaDaApresentacao([string]$Resultado) {
    $ap = $script:Ap
    if ($ap.Terminou) { return }
    $ap.Terminou = $true; $ap.Resultado = $Resultado; $ap.Ultima = $ap.Atual
    $ap.Form.Close()
}

# O que o botão principal faz na página atual.
function Invoke-AcaoPrincipalDaApresentacao {
    $ap = $script:Ap; $pg = $ap.Paginas[$ap.Atual]
    if ($pg.Tipo -eq 'final') { Complete-JanelaDaApresentacao 'Passeio' }
    elseif ($pg.Primario -eq 'Concluir') { Complete-JanelaDaApresentacao 'Concluida' }
    else { Set-PaginaDaApresentacao ($ap.Atual + 1) }
}
function Invoke-VoltarDaApresentacao { if ($script:Ap.Atual -gt 0) { Set-PaginaDaApresentacao ($script:Ap.Atual - 1) } }

function Show-JanelaDaApresentacao($P, $Plano, [version]$Instalada, [hashtable]$Opcoes = @{}) {
    $conj = Get-PaginasDaApresentacao $Plano $Instalada
    $res = @{ Resultado = 'Nenhuma'; Paginas = @($conj.Paginas).Count; Ultima = -1; Problemas = @(); Capturas = @(); Janela = $null }
    if ($res.Paginas -eq 0) { return $res }
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing

    $k = 1.0
    if ($Opcoes.Escala) { $k = [double]$Opcoes.Escala }
    else { $g = [Drawing.Graphics]::FromHwnd([IntPtr]::Zero); $k = $g.DpiX / 96.0; $g.Dispose() }
    $ap = @{ Paginas = @($conj.Paginas); NomeRotulo = $conj.Rotulo; Atual = 0; Resultado = 'Fechada'; Ultima = 0; Terminou = $false; K = $(if ($k -gt 1.01) { $k } else { 1.0 }); FonteBotao = $fonteBotao
        PastaDosVideos = (Join-Path $P.Raiz 'apresentacao'); NoVideo = $false; Icone = (Join-Path $P.Raiz 'icones\tablet.ico'); OpcoesDoVideo = $(if ($Opcoes.Video) { $Opcoes.Video } else { @{} }) }
    $script:Ap = $ap

    $f = New-Object Windows.Forms.Form
    $f.Text = "Emulador In Forma: $($conj.Rotulo)"
    $f.AutoScaleMode = 'None'; $f.FormBorderStyle = 'FixedSingle'; $f.MaximizeBox = $false; $f.MinimizeBox = $false
    $f.StartPosition = 'CenterScreen'; $f.KeyPreview = $true; $f.BackColor = $corFundo; $f.Font = $fonte
    # Na frente de tudo, de propósito: o emulador abre uma janela por cima enquanto o Android liga, e a apresentação não pode sumir atrás dela.
    $f.TopMost = $true; $f.ShowInTaskbar = $false
    # Layout vertical (a 96 DPI, antes da escala): o cartão tem o emblema e o título em cima, a caixa de texto (da altura do maior
    # texto), os pontinhos embaixo, e o rodapé com os botões logo abaixo do cartão.
    $altCorpo = Get-AlturaDoCorpo $ap.Paginas $fonte
    $yPontos = 114 + $altCorpo + 6
    $altCartao = $yPontos + 16 + 16
    $yRodape = 24 + $altCartao + 16
    $ap.YRodape = $yRodape
    $f.ClientSize = New-Object Drawing.Size 600, ($yRodape + 38 + 26)
    $iconeTablet = Join-Path $P.Raiz 'icones\tablet.ico'
    try { $f.Icon = New-Object Drawing.Icon $iconeTablet } catch { }

    $card = New-Object InForma.Card
    $card.BackColor = $corFundo; $card.SetBounds(24, 24, 552, $altCartao)
    $emblema = New-Object InForma.Card
    $emblema.Fundo = (Cor 232 240 254); $emblema.Borda = (Cor 232 240 254); $emblema.Raio = 20; $emblema.BackColor = [Drawing.Color]::White
    $emblema.SetBounds(28, 26, 72, 72)
    $glifo = New-Rotulo '' $script:ApFonteGlifo $corAzul 0 0 72 72 'MiddleCenter'
    $figura = New-Object Windows.Forms.PictureBox
    $figura.SizeMode = 'Zoom'; $figura.BackColor = [Drawing.Color]::Transparent; $figura.SetBounds(12, 12, 48, 48); $figura.Visible = $false
    $emblema.Controls.AddRange(@($glifo, $figura))
    $rotulo = New-Rotulo '' $fontePequena $corCinza 116 30 408 20
    $titulo = New-Rotulo '' $script:ApFonteTitulo $corTexto 116 52 408 62 'TopLeft'
    $corpo = New-Rotulo '' $fonte $script:ApCorTexto 28 114 496 $altCorpo 'TopLeft'
    $pontos = New-Object InForma.PageDots
    $pontos.BackColor = [Drawing.Color]::White; $pontos.SetBounds(0, $yPontos, 552, 16)
    $miniatura = New-Object Windows.Forms.PictureBox
    $miniatura.SetBounds(28, 114, $script:ApVideo.L, $script:ApVideo.A); $miniatura.BackColor = [Drawing.Color]::White; $miniatura.Cursor = 'Hand'; $miniatura.Visible = $false
    $miniatura.Add_Click({ Invoke-VideoDaApresentacao })
    $card.Controls.AddRange(@($emblema, $rotulo, $titulo, $corpo, $miniatura, $pontos))

    $pular = New-Rotulo 'Pular' $fontePequena $corCinza 24 ($yRodape + 6) 80 26 'MiddleLeft'
    $pular.Cursor = 'Hand'
    $pular.Add_MouseEnter({ param($s, $e) $s.ForeColor = $script:corTexto; $s.Font = New-Object Drawing.Font($s.Font, [Drawing.FontStyle]::Underline) })
    $pular.Add_MouseLeave({ param($s, $e) $s.ForeColor = $script:corCinza; $s.Font = $script:fontePequena })
    $pular.Add_Click({ Complete-JanelaDaApresentacao 'Pulada' })

    $btnPrim = New-Botao 'Próximo' 0 0 120 38 $true $corFundo
    $btnSec = New-Botao 'Agora não' 0 0 120 38 $false $corFundo
    $btnVoltar = New-Botao 'Voltar' 0 0 100 38 $false $corFundo
    foreach ($b in @($btnPrim, $btnSec, $btnVoltar)) { Set-NaoSelecionavel $b }
    $btnPrim.Add_Click({ Invoke-AcaoPrincipalDaApresentacao })
    $btnSec.Add_Click({ Complete-JanelaDaApresentacao 'Concluida' })
    $btnVoltar.Add_Click({ Invoke-VoltarDaApresentacao })
    $f.Controls.AddRange(@($card, $pular, $btnPrim, $btnSec, $btnVoltar))

    $f.Add_KeyDown({
        param($s, $e)
        $tratou = $true
        switch ($e.KeyCode) {
            'Return' { Invoke-AcaoPrincipalDaApresentacao }
            'Right' { Invoke-AcaoPrincipalDaApresentacao }
            'Space' { Invoke-AcaoPrincipalDaApresentacao }
            'Left' { Invoke-VoltarDaApresentacao }
            'Back' { Invoke-VoltarDaApresentacao }
            'Escape' { Complete-JanelaDaApresentacao 'Pulada' }
            default { $tratou = $false }
        }
        if ($tratou) { $e.Handled = $true; $e.SuppressKeyPress = $true }
    })

    $imagemTablet = $null
    try { $imagemTablet = Get-ImagemDoIcone $iconeTablet 48 } catch { }
    $ap.Form = $f; $ap.Rotulo = $rotulo; $ap.Titulo = $titulo; $ap.Corpo = $corpo; $ap.Glifo = $glifo; $ap.Figura = $figura
    $ap.Pontos = $pontos; $ap.Pular = $pular; $ap.BtnPrim = $btnPrim; $ap.BtnSec = $btnSec; $ap.BtnVoltar = $btnVoltar; $ap.ImagemTablet = $imagemTablet; $ap.Miniatura = $miniatura

    if ($Opcoes.Escala) { Set-EscalaDeTeste $f $k } else { Set-EscalaDoFormulario $f }
    # A fonte dos botões mudou de objeto se foi escalada à mão: pega a de agora, para medir a largura certa.
    $ap.FonteBotao = $btnPrim.Font

    try {
        if ($Opcoes.CapturarEm) {
            New-Item -ItemType Directory -Force $Opcoes.CapturarEm | Out-Null
            $f.Show(); [Windows.Forms.Application]::DoEvents()
            for ($i = 0; $i -lt $ap.Paginas.Count; $i++) {
                Set-PaginaDaApresentacao $i; [Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 120; [Windows.Forms.Application]::DoEvents()
                $res.Problemas += @(Get-ProblemasDeTextoDaJanela $f "página $($i + 1) ($($ap.Paginas[$i].Id))")
                $bmp = New-Object Drawing.Bitmap $f.Width, $f.Height
                $f.DrawToBitmap($bmp, (New-Object Drawing.Rectangle 0, 0, $f.Width, $f.Height))
                $arq = Join-Path $Opcoes.CapturarEm ('pagina-{0:00}.png' -f ($i + 1))
                $bmp.Save($arq, [Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose(); $res.Capturas += $arq
            }
            $res.Janela = @{ Largura = $f.Width; Altura = $f.Height; Escala = $ap.K }
            $res.Resultado = 'Capturada'
            $f.Close()
            return $res
        }

        Set-PaginaDaApresentacao 0
        if ($Opcoes.AoMostrar) {
            $tm = New-Object Windows.Forms.Timer; $tm.Interval = 500
            $ap.Relogio = $tm; $ap.AoMostrar = $Opcoes.AoMostrar
            $tm.Add_Tick({ $script:Ap.Relogio.Stop(); & $script:Ap.AoMostrar $script:Ap.Form $script:Ap })
            $tm.Start()
        }
        [void]$f.ShowDialog()
        $res.Resultado = $ap.Resultado; $res.Ultima = $ap.Ultima
        $res.Janela = @{ Largura = $f.Width; Altura = $f.Height; Escala = $ap.K }
        $res
    }
    finally {
        if ($ap.Relogio) { $ap.Relogio.Dispose() }
        if ($imagemTablet) { $imagemTablet.Dispose() }
        if ($miniatura.Image) { $miniatura.Image.Dispose() }
        $f.Dispose()
    }
}
