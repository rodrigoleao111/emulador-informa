# Telas "Manutenção" e "Liberar espaço". Carregado com ponto pelo Painel.ps1, DEPOIS de ele carregar o ui.ps1 (os controles
# InForma.Card e InForma.RoundButton, as cores e as fontes: $corAzul, $fonte...), e depois do manutencao.ps1 (a lógica).
#
# Os eventos dos controles rodam fora das funções e não enxergam as variáveis locais nem as funções aninhadas: o que eles usam fica
# em $script:Mn* e em funções do nível do arquivo.

function New-CartaoMn([int]$Y, [string]$Titulo, [string]$Texto, [string]$TextoBotao) {
    $c = New-Object InForma.Card
    $c.SetBounds(24, $Y, 552, 112); $c.BackColor = $corFundo
    $desc = New-Rotulo $Texto $fontePequena $corCinza 20 42 345 64 'TopLeft'
    $b = New-Botao $TextoBotao 380 36 154 38 $false ([Drawing.Color]::White)
    $c.Controls.AddRange(@((New-Rotulo $Titulo $fonteNome $corTexto 20 10 340 28), $desc, $b))
    @{ Painel = $c; Texto = $desc; Botao = $b }
}

function Get-ResumoDeEspaco($P) {
    $itens = @(Get-ItensDeLimpeza $P)
    $total = [int64](($itens | Measure-Object Bytes -Sum).Sum)
    "A instalação ocupa $(Format-Tamanho (Get-TamanhoBytes $P.Raiz)) em disco. Dá para recuperar até $(Format-Tamanho $total) sem apagar nada que seja seu (apps e dados dos aparelhos ficam)."
}

function Invoke-GerarRelatorio {
    $P = $script:MnP
    $aviso = "O relatório (um arquivo .zip na Área de Trabalho) leva:`n`n" +
             "- versão do pacote, Windows, processador, memória, disco e placa de vídeo;`n" +
             "- se a virtualização funciona e se o computador alcança o Google e o GitHub;`n" +
             "- a configuração dos aparelhos e os registros recentes do emulador.`n`n" +
             "NÃO leva dados dos aparelhos (apps, login, arquivos, capturas de tela), senhas, nem o nome do usuário ou da máquina (trocados por marcadores).`n`n" +
             "Gerar agora? Leva uns 10 a 20 segundos."
    if ([System.Windows.Forms.MessageBox]::Show($script:MnT, $aviso, 'Relatório de suporte', 'YesNo', 'Question') -ne 'Yes') { return }

    $b = $script:MnCartoes.Relatorio.Botao
    $textoAntes = $b.Text
    $b.Enabled = $false; $b.Text = 'Gerando...'; $script:MnT.Cursor = 'AppStarting'
    [System.Windows.Forms.Application]::DoEvents()
    $arqResultado = Join-Path $P.Logs 'relatorio-resultado.txt'
    Remove-Item $arqResultado -ErrorAction SilentlyContinue
    Write-Log 'relatório de suporte pedido'
    try {
        $proc = Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe') -PassThru -WindowStyle Hidden `
            -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', (Join-Path $PSScriptRoot 'Relatorio.ps1')
        $limite = (Get-Date).AddSeconds(120)
        while (-not $proc.HasExited -and (Get-Date) -lt $limite) {
            Start-Sleep -Milliseconds 150; [System.Windows.Forms.Application]::DoEvents()
            if ($script:MnT.IsDisposed) { return }
        }
    } catch { Write-LogErro 'relatório de suporte' $_ }
    $script:MnT.Cursor = 'Default'; $b.Enabled = $true; $b.Text = $textoAntes

    $r = @(); if (Test-Path $arqResultado) { $r = @(Get-Content $arqResultado -Encoding UTF8) }
    if ($r.Count -ge 2 -and $r[0] -eq 'OK' -and (Test-Path -LiteralPath $r[1])) {
        [void][System.Windows.Forms.MessageBox]::Show($script:MnT, "Relatório gerado:`n$($r[1])`n`nEnvie esse arquivo ao suporte. Vou abrir a pasta dele.", 'Relatório de suporte', 'OK', 'Information')
        Start-Process explorer.exe -ArgumentList "/select,`"$($r[1])`""
    } else {
        $motivo = $(if ($r.Count -ge 2) { $r[1] } else { 'o relatório não terminou' })
        [void][System.Windows.Forms.MessageBox]::Show($script:MnT, "Não consegui gerar o relatório: $motivo`n`nOs registros estão em:`n$($P.Logs)", 'Relatório de suporte', 'OK', 'Warning')
    }
}

function Show-TelaManutencao($P, $Dono) {
    $script:MnP = $P
    $t = New-Object System.Windows.Forms.Form
    $script:MnT = $t
    $t.Text = 'Manutenção'
    $t.AutoScaleMode = 'None'
    $t.FormBorderStyle = 'FixedDialog'; $t.MaximizeBox = $false; $t.MinimizeBox = $false
    $t.StartPosition = 'CenterParent'; $t.BackColor = $corFundo; $t.Font = $fonte
    $t.ClientSize = New-Object Drawing.Size 600, 506

    $t.Controls.Add((New-Rotulo 'Manutenção' $fonteGrande $corTexto 24 16 400 36))
    $t.Controls.Add((New-Rotulo 'Para quando o emulador está pesado, o disco enche ou o suporte pede informações.' $fontePequena $corCinza 24 52 552 22))

    $script:MnCartoes = @{}
    $script:MnCartoes.Espaco = New-CartaoMn 88 'Liberar espaço em disco' 'Calculando...' 'Liberar espaço...'
    $script:MnCartoes.Relatorio = New-CartaoMn 212 'Relatório de suporte' 'Reúne dados do computador e os registros num arquivo .zip na Área de Trabalho, para enviar ao suporte. Não leva dados dos aparelhos nem senhas.' 'Gerar relatório'
    $script:MnCartoes.Registros = New-CartaoMn 336 'Registros' 'O histórico do que o emulador fez (aberturas, tempos de boot, falhas). O suporte pode pedir um arquivo desta pasta.' 'Abrir a pasta'
    foreach ($k in 'Espaco', 'Relatorio', 'Registros') { $t.Controls.Add($script:MnCartoes[$k].Painel) }

    $script:MnCartoes.Espaco.Botao.Add_Click({
        if (Show-TelaLiberarEspaco $script:MnP $script:MnT) {
            $script:MnCartoes.Espaco.Texto.Text = Get-ResumoDeEspaco $script:MnP
        }
    })
    $script:MnCartoes.Relatorio.Botao.Add_Click({ Invoke-GerarRelatorio })
    $script:MnCartoes.Registros.Botao.Add_Click({
        New-Item -ItemType Directory -Force $script:MnP.Logs | Out-Null
        Start-Process explorer.exe -ArgumentList "`"$($script:MnP.Logs)`""
    })

    $btnFechar = New-Botao 'Fechar' 448 452 128 38 $true $corFundo
    $btnFechar.Add_Click({ $script:MnT.Close() })
    $t.Controls.Add($btnFechar)
    $t.AcceptButton = $btnFechar; $t.CancelButton = $btnFechar

    # O cálculo do espaço percorre milhares de arquivos do SDK: roda depois de a janela aparecer, para ela não nascer travada.
    $t.Add_Shown({
        [void](Set-IconeDoHandle $script:MnT.Handle (Join-Path $script:MnP.Raiz 'icones\tablet.ico'))
        $script:MnT.Cursor = 'AppStarting'; [System.Windows.Forms.Application]::DoEvents()
        try { $script:MnCartoes.Espaco.Texto.Text = Get-ResumoDeEspaco $script:MnP } catch { $script:MnCartoes.Espaco.Texto.Text = 'Não consegui medir o espaço agora.' }
        $script:MnT.Cursor = 'Default'
    })
    Set-EscalaDoFormulario $t
    [void]$t.ShowDialog($Dono)
    $t.Dispose()
}

# ---------------------------------------------------------------- Liberar espaço
function Show-TelaLiberarEspaco($P, $Dono) {
    $script:LeP = $P
    $script:LeItens = @(Get-ItensDeLimpeza $P)
    $script:LeAberto = [bool](Get-EmuladorAtivo $P)
    $script:LeLiberou = $false
    $pref = Get-Preferencias $P

    $t = New-Object System.Windows.Forms.Form
    $script:LeT = $t
    $t.Text = 'Liberar espaço'
    $t.AutoScaleMode = 'None'
    $t.FormBorderStyle = 'FixedDialog'; $t.MaximizeBox = $false; $t.MinimizeBox = $false
    $t.StartPosition = 'CenterParent'; $t.BackColor = $corFundo; $t.Font = $fonte
    $t.ClientSize = New-Object Drawing.Size 600, 640

    $t.Controls.Add((New-Rotulo 'Liberar espaço' $fonteGrande $corTexto 24 16 400 36))
    $sub = $(if ($script:LeAberto) { 'O emulador está aberto: feche-o para poder apagar o boot rápido.' } else { 'Marque o que quer apagar. Nada aqui apaga apps, login ou arquivos dos aparelhos.' })
    $t.Controls.Add((New-Rotulo $sub $fontePequena $corCinza 24 52 552 22))

    $lista = New-Object System.Windows.Forms.Panel
    $lista.SetBounds(24, 88, 552, 350); $lista.AutoScroll = $true; $lista.BackColor = $corFundo
    $t.Controls.Add($lista)

    $script:LeChecks = @{}
    $y = 0
    foreach ($it in $script:LeItens) {
        $bloqueado = ($it.ExigeFechado -and $script:LeAberto)
        $chk = New-Object System.Windows.Forms.CheckBox
        $chk.Text = "$($it.Nome)  -  $(Format-Tamanho $it.Bytes)"; $chk.Font = $fonteBotao; $chk.ForeColor = $corTexto; $chk.BackColor = $corFundo
        $chk.SetBounds(0, $y, 530, 26)
        $chk.Checked = ((-not $bloqueado) -and ($it.Custo -like 'nenhum*'))      # o que tem custo começa desmarcado
        $chk.Enabled = (-not $bloqueado)
        $lista.Controls.Add($chk)
        $texto = "$($it.Descricao)`nO que custa: $($it.Custo)"
        $lista.Controls.Add((New-Rotulo $texto $fontePequena $corCinza 24 ($y + 26) 506 68 'TopLeft'))
        $script:LeChecks[$it.Id] = $chk
        $y += 100
    }
    if ($script:LeItens.Count -eq 0) { $lista.Controls.Add((New-Rotulo 'Não há nada para liberar agora.' $fonte $corCinza 0 8 500 24)) }

    $linha = New-Object System.Windows.Forms.Panel
    $linha.SetBounds(24, 450, 552, 1); $linha.BackColor = $corLinha
    $t.Controls.Add($linha)

    $script:LeChkBoot = New-Object System.Windows.Forms.CheckBox
    $c = $script:LeChkBoot
    $c.Text = 'Não guardar o boot rápido daqui para frente'; $c.Font = $fonteBotao; $c.ForeColor = $corTexto; $c.BackColor = $corFundo
    $c.SetBounds(24, 462, 552, 26); $c.Checked = (-not $pref.BootRapido)
    $t.Controls.Add($c)
    $t.Controls.Add((New-Rotulo 'Todo boot passa a ser o completo (69 a 84 segundos numa máquina forte, mais em PC fraco), mas o aparelho deixa de ocupar uns 2,5 GB cada. Só vale a pena com o disco muito cheio. Vale na próxima abertura.' $fontePequena $corCinza 45 488 531 60 'TopLeft'))

    $btnCancelar = New-Botao 'Cancelar' 316 586 120 38 $false $corFundo
    $btnLiberar = New-Botao 'Liberar espaço' 448 586 128 38 $true $corFundo
    $btnLiberar.Add_Click({ Invoke-Liberar })
    $btnCancelar.Add_Click({ $script:LeT.Close() })
    $t.Controls.AddRange(@($btnCancelar, $btnLiberar))
    $t.AcceptButton = $btnLiberar; $t.CancelButton = $btnCancelar

    $t.Add_Shown({ [void](Set-IconeDoHandle $script:LeT.Handle (Join-Path $script:LeP.Raiz 'icones\tablet.ico')) })
    Set-EscalaDoFormulario $t
    [void]$t.ShowDialog($Dono)
    $t.Dispose()
    $script:LeLiberou
}

function Invoke-Liberar {
    $P = $script:LeP
    $marcados = @($script:LeItens | Where-Object { $script:LeChecks[$_.Id] -and $script:LeChecks[$_.Id].Checked })
    $pref = Get-Preferencias $P
    $querSemBoot = $script:LeChkBoot.Checked
    $mudouBoot = ($querSemBoot -ne (-not $pref.BootRapido))
    if ($marcados.Count -eq 0 -and -not $mudouBoot) { $script:LeT.Close(); return }

    $script:LeT.Cursor = 'AppStarting'; [System.Windows.Forms.Application]::DoEvents()
    $liberado = [int64]0
    try {
        if ($mudouBoot) {
            $pref.BootRapido = (-not $querSemBoot); Save-Preferencias $P $pref
            Write-Log "boot rápido: $(if ($pref.BootRapido) { 'ligado' } else { 'DESLIGADO' }) (tela Liberar espaço)"
        }
        if ($marcados.Count -gt 0) { $liberado = Invoke-Limpeza $P $marcados }
    } catch { Write-LogErro 'liberar espaço' $_ }
    $script:LeT.Cursor = 'Default'
    $script:LeLiberou = $true

    $msg = $(if ($marcados.Count -gt 0) { "Liberei $(Format-Tamanho $liberado)." } else { 'Nada foi apagado.' })
    if ($mudouBoot) { $msg += "`n`n" + $(if ($querSemBoot) { 'O boot rápido foi desligado: a próxima abertura de cada aparelho faz o boot completo.' } else { 'O boot rápido foi ligado de novo.' }) }
    [void][System.Windows.Forms.MessageBox]::Show($script:LeT, $msg, 'Liberar espaço', 'OK', 'Information')
    $script:LeT.Close()
}
