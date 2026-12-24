# Tela "Ver apresentação": três cartões (Emulador, EqM Móvel e EqM Intervenção). O clique em qualquer ponto do cartão abre, no navegador
# padrão, a página do site com os vídeos daquele assunto. Carregado com ponto pelo Painel.ps1, DEPOIS do ui.ps1 (InForma.Card, cores e fontes).
#
# Os eventos dos controles rodam fora da função e não enxergam as variáveis locais dela: o que eles usam vai em $script:Vd*.

# Caminho = o que vem depois de $Cfg.SiteUrl. As páginas são as de docs\ (o GitHub Pages as publica).
$script:PaginasDeVideos = @(
    @{ Nome = 'Emulador';        Icone = 'tablet.ico';          Caminho = '/#videos';          Texto = 'Como instalar e usar o emulador.' },
    @{ Nome = 'EqM Móvel';       Icone = 'eqm-movel.ico';       Caminho = '/eqm-movel/';       Texto = 'O trabalho de campo, do começo ao fim.' },
    @{ Nome = 'EqM Intervenção'; Icone = 'eqm-intervencao.ico'; Caminho = '/eqm-intervencao/'; Texto = 'A solicitação, do pedido ao acompanhamento.' }
)

function Open-PaginaDeVideos([string]$Caminho) {
    $url = $Cfg.SiteUrl + $Caminho
    Write-Log "vídeos abertos no navegador: $url"
    try { Start-Process $url }
    catch {
        Write-LogErro 'abrir os vídeos no navegador' $_
        [void][System.Windows.Forms.MessageBox]::Show($script:VdT, "Não consegui abrir o navegador. Os vídeos estão em:`n$url", 'Emulador In Forma', 'OK', 'Warning')
    }
}

function Show-TelaVideos($P, $Dono) {
    $script:VdP = $P
    $t = New-Object System.Windows.Forms.Form
    $script:VdT = $t
    $t.Text = 'Ver apresentação'
    $t.AutoScaleMode = 'None'
    $t.FormBorderStyle = 'FixedDialog'; $t.MaximizeBox = $false; $t.MinimizeBox = $false
    $t.StartPosition = 'CenterParent'; $t.BackColor = $corFundo; $t.Font = $fonte
    $t.ClientSize = New-Object Drawing.Size 640, 386

    $t.Controls.Add((New-Rotulo 'Vídeos de apresentação' $fonteGrande $corTexto 24 16 592 36))
    $t.Controls.Add((New-Rotulo 'Escolha o que quer ver. Os vídeos abrem no navegador.' $fontePequena $corCinza 24 52 592 22))

    $x = 24
    foreach ($pg in $script:PaginasDeVideos) {
        $c = New-Object InForma.Card
        $c.SetBounds($x, 90, 188, 224); $c.BackColor = $corFundo; $c.Cursor = 'Hand'
        $pb = New-Object System.Windows.Forms.PictureBox
        $pb.SetBounds(60, 18, 68, 68); $pb.SizeMode = 'Zoom'; $pb.BackColor = [Drawing.Color]::Transparent
        try { $pb.Image = Get-ImagemDoIcone (Join-Path $P.Raiz "icones\$($pg.Icone)") 68 } catch { }
        $nome = New-Rotulo $pg.Nome $fonteNome $corTexto 4 92 180 26 'MiddleCenter'
        $desc = New-Rotulo $pg.Texto $fontePequena $corCinza 14 120 160 40 'TopCenter'
        $b = New-Botao 'Ver vídeos' 24 170 140 36 $true ([Drawing.Color]::White)
        $c.Controls.AddRange(@($pb, $nome, $desc, $b))
        foreach ($o in @($c, $pb, $nome, $desc, $b)) { $o.Tag = $pg.Caminho; $o.Add_Click({ param($s, $e) Open-PaginaDeVideos $s.Tag }) }
        $t.Controls.Add($c)
        $x += 188 + 14
    }

    $btnFechar = New-Botao 'Fechar' 488 332 128 38 $false $corFundo
    $btnFechar.Add_Click({ $script:VdT.Close() })
    $t.Controls.Add($btnFechar)
    $t.CancelButton = $btnFechar

    $t.Add_Shown({ [void](Set-IconeDoHandle $script:VdT.Handle (Join-Path $script:VdP.Raiz 'icones\tablet.ico')) })
    Set-EscalaDoFormulario $t
    [void]$t.ShowDialog($Dono)
    $t.Dispose()
}
