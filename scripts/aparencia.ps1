# Tela "Aparência": a pessoa escolhe a moldura (skin) dos aparelhos e se a barra lateral do emulador fica escondida.
# Carregado com ponto pelo Painel.ps1, DEPOIS de ele compilar os controles InForma.Card e InForma.RoundButton e de definir as
# cores e fontes ($corAzul, $fonte...). Lê as skins de {app}\skins (ver skins.ps1) a cada vez que abre: uma skin nova copiada
# para lá aparece sozinha, sem reinstalar nada.
#
# A escolha é gravada em home\painel.json e vale na próxima abertura de um aparelho (o emulador lê a skin ao iniciar).

# Os eventos dos controles rodam fora desta função e não enxergam as variáveis locais dela: o que eles usam vai em $script:Ap*.
function Show-TelaAparencia($P, $Dono) {
    $script:ApP = $P
    $skins = Get-Skins $P
    $pref = Get-Preferencias $P
    $escolhida = ($skins | Where-Object { $_.Id -eq $pref.Skin } | Select-Object -First 1)
    if (-not $escolhida) { $escolhida = $skins | Where-Object { $_.Tipo -eq 'nenhuma' } | Select-Object -First 1 }
    if (-not $escolhida) { $escolhida = $skins | Select-Object -First 1 }
    $script:SkinMarcada = $(if ($escolhida) { $escolhida.Id } else { 'sem-moldura' })

    $t = New-Object System.Windows.Forms.Form
    $t.Text = 'Aparência do emulador'
    $t.AutoScaleMode = 'None'
    $t.FormBorderStyle = 'FixedDialog'; $t.MaximizeBox = $false; $t.MinimizeBox = $false
    $t.StartPosition = 'CenterParent'; $t.BackColor = $corFundo; $t.Font = $fonte
    $t.ClientSize = New-Object Drawing.Size 600, 646

    $t.Controls.Add((New-Rotulo 'Aparência' $fonteGrande $corTexto 24 16 400 36))
    $t.Controls.Add((New-Rotulo 'Escolha a moldura dos aparelhos. Vale na próxima vez que abrir o tablet ou o celular.' $fontePequena $corCinza 24 52 552 22))

    # Lista com rolagem: cabe qualquer número de skins sem mexer no resto da tela.
    $lista = New-Object System.Windows.Forms.Panel
    $lista.SetBounds(0, 84, 600, 384); $lista.AutoScroll = $true; $lista.BackColor = $corFundo
    $t.Controls.Add($lista)

    $script:ApCartoes = @{}
    $script:ApMarcar = {
        param([string]$Id)
        $script:SkinMarcada = $Id
        foreach ($k in $script:ApCartoes.Keys) {
            $c = $script:ApCartoes[$k]
            $ativo = ($k -eq $Id)
            $c.Painel.DefinirBorda($(if ($ativo) { $corAzul } else { $corLinha }))
            $c.Selo.Text = $(if ($ativo) { 'Em uso' } else { '' })
        }
    }

    $y = 0
    $tablet = $Cfg.Avds | Where-Object { $_.Chave -eq 'Tablet' } | Select-Object -First 1
    $celular = $Cfg.Avds | Where-Object { $_.Chave -eq 'Celular' } | Select-Object -First 1
    $script:ApT = $t
    $t.Cursor = 'AppStarting'
    foreach ($s in $skins) {
        $c = New-Object InForma.Card
        $c.SetBounds(24, $y, 552, 120); $c.BackColor = $corFundo; $c.Cursor = 'Hand'; $c.Tag = $s.Id

        # miniaturas: o tablet e o celular com a moldura (a tela é só um desenho de exemplo)
        $pbT = New-Object System.Windows.Forms.PictureBox; $pbT.SizeMode = 'Zoom'; $pbT.BackColor = [Drawing.Color]::Transparent
        $pbC = New-Object System.Windows.Forms.PictureBox; $pbC.SizeMode = 'Zoom'; $pbC.BackColor = [Drawing.Color]::Transparent
        try {
            $imgT = New-PreviewDaSkin $s $tablet 76; $imgC = New-PreviewDaSkin $s $celular 100
            $pbT.Image = $imgT; $pbC.Image = $imgC
            $pbT.SetBounds(14, [int]((120 - $imgT.Height) / 2), $imgT.Width, $imgT.Height); $pbC.SetBounds(14 + $imgT.Width + 14, [int]((120 - $imgC.Height) / 2), $imgC.Width, $imgC.Height)
            $xTexto = 14 + $imgT.Width + 14 + $imgC.Width + 20
        } catch { $xTexto = 14 }

        $nome = New-Rotulo $s.Nome $fonteNome $corTexto $xTexto 12 (530 - $xTexto) 28
        $desc = New-Rotulo $s.Descricao $fonte $corCinza $xTexto 42 (530 - $xTexto) 48 'TopLeft'
        $selo = New-Rotulo '' $fonteStatus $corAzul $xTexto 92 (530 - $xTexto) 22
        $c.Controls.AddRange(@($pbT, $pbC, $nome, $desc, $selo))
        $script:ApCartoes[$s.Id] = @{ Painel = $c; Selo = $selo }

        $c.Add_Click({ param($o, $e) & $script:ApMarcar $o.Tag })
        foreach ($f in @($pbT, $pbC, $nome, $desc, $selo)) { $f.Add_Click({ param($o, $e) & $script:ApMarcar $o.Parent.Tag }) }

        $lista.Controls.Add($c)
        $y += 120 + 10
    }
    $t.Cursor = 'Default'
    if ($skins.Count -eq 0) { $lista.Controls.Add((New-Rotulo 'Nenhuma skin encontrada na pasta skins.' $fonte $corCinza 24 8 500 24)) }
    & $script:ApMarcar $script:SkinMarcada

    $linha = New-Object System.Windows.Forms.Panel
    $linha.SetBounds(24, 480, 552, 1); $linha.BackColor = $corLinha
    $t.Controls.Add($linha)

    $script:ApChk = New-Object System.Windows.Forms.CheckBox
    $chk = $script:ApChk
    $chk.Text = 'Esconder a barra lateral do emulador'; $chk.Font = $fonte; $chk.ForeColor = $corTexto; $chk.BackColor = $corFundo
    $chk.SetBounds(24, 492, 552, 26); $chk.Checked = $pref.EsconderBarra
    $t.Controls.Add($chk)
    $t.Controls.Add((New-Rotulo 'Um botão pequeno no canto da janela do emulador mostra a barra de novo quando precisar (girar o aparelho, captura de tela, volume). Usa cerca de 70 MB de memória enquanto o aparelho está aberto: desmarque em PC bem fraco.' $fontePequena $corCinza 45 518 531 56 'TopLeft'))

    $btnCancelar = New-Botao 'Cancelar' 316 592 120 38 $false $corFundo
    $btnSalvar = New-Botao 'Salvar' 448 592 128 38 $true $corFundo
    $btnSalvar.Add_Click({
        $novo = Get-Preferencias $script:ApP
        $novo.Skin = $script:SkinMarcada; $novo.EsconderBarra = $script:ApChk.Checked
        Save-Preferencias $script:ApP $novo
        $script:ApT.DialogResult = 'OK'; $script:ApT.Close()
    })
    $btnCancelar.Add_Click({ $script:ApT.DialogResult = 'Cancel'; $script:ApT.Close() })
    $t.Controls.AddRange(@($btnCancelar, $btnSalvar))
    $t.AcceptButton = $btnSalvar; $t.CancelButton = $btnCancelar

    $t.Add_Shown({ [void](Set-IconeDoHandle $script:ApT.Handle (Join-Path $script:ApP.Raiz 'icones\tablet.ico')) })
    Set-EscalaDoFormulario $t
    $r = $t.ShowDialog($Dono)
    $t.Dispose()
    $r -eq 'OK'
}
