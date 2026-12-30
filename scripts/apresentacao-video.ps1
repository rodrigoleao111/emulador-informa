# O player dos vídeos da apresentação: uma janela à parte, por cima dela, que toca um .mp4 da instalação e se fecha quando ele termina. Carregado
# com ponto pelo apresentacao-janela.ps1.
#
#   Show-VideoDaApresentacao $arquivo $titulo $dono   devolve 'Terminou', 'Fechado' (X ou Esc) ou 'Falhou' (quem chama abre o do site)
#
# Quem toca é o MediaElement do WPF, que já vem no Windows e usa a placa de vídeo. Ele depende do Windows Media Player: no Windows "N", ou sem esse
# recurso, a resposta é 'Falhou'. O WPF só é carregado aqui dentro: quem não clica no vídeo não paga a memória dele.
#
# Opções: Icone (.ico da barra de título) e, só para teste, De (começa neste segundo), Mudo e AoMostrar (bloco chamado meio segundo depois de o
# vídeo começar).

function Switch-PausaDoVideo {
    $vd = $script:Vd
    if (-not $vd.Aberto) { return }
    $vd.Pausado = -not $vd.Pausado
    if ($vd.Pausado) { $vd.Midia.Pause() } else { $vd.Midia.Play() }
    $vd.Simbolo.Visibility = $(if ($vd.Pausado) { 'Visible' } else { 'Collapsed' })
}
function Close-VideoDaApresentacao([string]$Resultado) {
    if ($script:Vd.Resultado) { return }
    $script:Vd.Resultado = $Resultado; $script:Vd.Janela.Close()
}

function Show-VideoDaApresentacao([string]$Arquivo, [string]$Titulo, $Dono, [hashtable]$Opcoes = @{}) {
    if (-not (Test-Path -LiteralPath $Arquivo)) { return 'Falhou' }
    $vd = @{ Resultado = ''; Aberto = $false; Pausado = $false; Opcoes = $Opcoes; Limite = (Get-Date).AddSeconds(10) }
    $script:Vd = $vd
    try {
        Add-Type -AssemblyName PresentationCore, PresentationFramework, WindowsBase
        # O maior 16:9 que cabe com folga no monitor da apresentação, até 1280x720. O WPF mede em unidades de 1/96 de polegada; o Screen, em pixels.
        $g = [Drawing.Graphics]::FromHwnd([IntPtr]::Zero); $k = $g.DpiX / 96.0; $g.Dispose()
        $area = [Windows.Forms.Screen]::FromHandle($Dono.Handle).WorkingArea
        $larg = [Math]::Floor([Math]::Min(1280, [Math]::Min(0.92 * $area.Width / $k, (0.92 * $area.Height / $k - 40) * 16 / 9))); $alt = [Math]::Floor($larg * 9 / 16)

        $w = New-Object System.Windows.Window
        $w.Title = "$Titulo (clique para pausar, Esc para fechar)"
        $w.ResizeMode = 'NoResize'; $w.SizeToContent = 'WidthAndHeight'; $w.ShowInTaskbar = $false; $w.Topmost = $true; $w.Background = [System.Windows.Media.Brushes]::Black
        $w.WindowStartupLocation = 'Manual'
        $w.Left = ($area.Left + $area.Width / 2) / $k - $larg / 2; $w.Top = ($area.Top + $area.Height / 2) / $k - $alt / 2 - 16
        (New-Object System.Windows.Interop.WindowInteropHelper $w).Owner = $Dono.Handle

        $m = New-Object System.Windows.Controls.MediaElement
        $m.LoadedBehavior = 'Manual'; $m.UnloadedBehavior = 'Close'; $m.Stretch = 'Uniform'; $m.Volume = 0.7; $m.IsMuted = [bool]$Opcoes.Mudo
        $barra = New-Object System.Windows.Shapes.Rectangle
        $barra.Height = 4; $barra.Width = 0; $barra.HorizontalAlignment = 'Left'; $barra.VerticalAlignment = 'Bottom'
        $barra.Fill = New-Object System.Windows.Media.SolidColorBrush ([System.Windows.Media.Color]::FromRgb(37, 99, 235))
        $simbolo = New-Object System.Windows.Controls.TextBlock
        $simbolo.Text = [string][char]0xE768; $simbolo.FontFamily = New-Object System.Windows.Media.FontFamily 'Segoe MDL2 Assets'; $simbolo.FontSize = 96
        $simbolo.Foreground = [System.Windows.Media.Brushes]::White; $simbolo.HorizontalAlignment = 'Center'; $simbolo.VerticalAlignment = 'Center'; $simbolo.Visibility = 'Collapsed'
        $simbolo.Effect = New-Object System.Windows.Media.Effects.DropShadowEffect
        $grade = New-Object System.Windows.Controls.Grid
        $grade.Width = $larg; $grade.Height = $alt; $grade.Background = [System.Windows.Media.Brushes]::Black; $grade.Cursor = [System.Windows.Input.Cursors]::Hand
        foreach ($z in @($m, $barra, $simbolo)) { [void]$grade.Children.Add($z) }
        $w.Content = $grade
        $vd.Janela = $w; $vd.Midia = $m; $vd.Barra = $barra; $vd.Simbolo = $simbolo; $vd.Largura = $larg

        $m.Add_MediaOpened({ $script:Vd.Aberto = $true; if ($script:Vd.Opcoes.De) { $script:Vd.Midia.Position = [TimeSpan]::FromSeconds($script:Vd.Opcoes.De) } })
        $m.Add_MediaEnded({ Close-VideoDaApresentacao 'Terminou' })
        $m.Add_MediaFailed({ param($s, $e) $script:Vd.Erro = $e.ErrorException.Message; Close-VideoDaApresentacao 'Falhou' })
        $grade.Add_MouseLeftButtonUp({ Switch-PausaDoVideo })
        $w.Add_KeyDown({ param($s, $e) if ($e.Key -eq 'Escape') { Close-VideoDaApresentacao 'Fechado' } elseif ($e.Key -eq 'Space') { Switch-PausaDoVideo } })

        $rel = New-Object System.Windows.Threading.DispatcherTimer
        $rel.Interval = [TimeSpan]::FromMilliseconds(200)
        $rel.Add_Tick({
            $vd = $script:Vd
            if (-not $vd.Aberto) { if ((Get-Date) -gt $vd.Limite) { $vd.Erro = 'o vídeo não abriu em 10 s'; Close-VideoDaApresentacao 'Falhou' }; return }
            if ($vd.Midia.NaturalDuration.HasTimeSpan) { $vd.Barra.Width = $vd.Largura * [Math]::Min(1, $vd.Midia.Position.TotalSeconds / $vd.Midia.NaturalDuration.TimeSpan.TotalSeconds) }
            if ($vd.Opcoes.AoMostrar -and $vd.Midia.Position.TotalSeconds -gt [double]$vd.Opcoes.De + 0.5) { $bloco = $vd.Opcoes.AoMostrar; $vd.Opcoes.AoMostrar = $null; & $bloco $vd }
        })
        $w.Add_Loaded({
            if ($script:Vd.Opcoes.Icone) { [void](Set-IconeDoHandle (New-Object System.Windows.Interop.WindowInteropHelper $script:Vd.Janela).Handle $script:Vd.Opcoes.Icone) }
            $script:Vd.Midia.Play()
        })
        $m.Source = New-Object Uri $Arquivo
        $rel.Start()
        try { [void]$w.ShowDialog() } finally { $rel.Stop(); $m.Close() }
        if (-not $vd.Resultado) { $vd.Resultado = 'Fechado' }
    }
    catch { $vd.Erro = $_.Exception.Message; $vd.Resultado = 'Falhou'; if ($vd.Janela) { try { $vd.Janela.Close() } catch { } } }
    if ($vd.Erro) { Write-Log "vídeo da apresentação: $($vd.Erro)" 'AVISO' }
    $vd.Resultado
}
