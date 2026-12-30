# Lógica da tela cheia (o botão da barra ao lado do X): onde fica a tela do Android dentro da janela do emulador, de que tamanho a janela precisa ser
# para ocupar o monitor e quando a fileira de botões aparece. Sem janela nenhuma, e por isso tem testes (testes\telacheia.testes.ps1). Quem
# mexe nas janelas é o Barra.ps1.
#
# Como funciona: a janela do emulador é ampliada até encostar nas bordas do monitor, na proporção dela, e uma janela preta cobre o resto. A moldura
# aparece inteira, porque os botões de ação (voltar, início, recentes e painel) estão nela. Sem moldura quem encosta é a tela do Android: a barra
# de título e as bordas ficam para fora e são recortadas.
#
# Retângulos: @{ L; T; R; B }, em pixels. Margens: @{ E; T; D; B; Fixas }, o que há entre a borda da janela e a tela do Android de cada lado.

# As margens da moldura, em frações da janela, em cada posição do aparelho: @{ Deitado; EmPe }. Do layout que o skins.ps1 gerou; $null = sem moldura.
function Get-TelaNaMoldura([string]$SkinDir) {
    if (-not $SkinDir) { return $null }
    try { $t = [IO.File]::ReadAllText((Join-Path $SkinDir 'layout')) } catch { return $null }
    $d = [regex]::Match($t, 'display \{\s*width\s+(\d+)\s*height\s+(\d+)'); $i = $t.IndexOf('layouts {')
    if (-not $d.Success -or $i -lt 0) { return $null }
    $menor = [double]$d.Groups[1].Value; $maior = [double]$d.Groups[2].Value; $r = @{}
    foreach ($p in @(@('landscape', 'Deitado'), @('portrait', 'EmPe'))) {
        $m = [regex]::Match($t.Substring($i), "(?s)$($p[0]) \{\s*width\s+(\d+)\s*height\s+(\d+).*?part2 \{\s*name\s+device\s*x\s+(\d+)\s*y\s+(\d+)")
        if (-not $m.Success) { return $null }
        $w = [double]$m.Groups[1].Value; $h = [double]$m.Groups[2].Value; $x = [double]$m.Groups[3].Value; $y = [double]$m.Groups[4].Value
        # deitado, a posição do layout é a do canto de baixo à esquerda da tela girada (rotation 3)
        if ($p[1] -eq 'Deitado') { $y -= $menor; $tl = $maior; $ta = $menor } else { $tl = $menor; $ta = $maior }
        $r[$p[1]] = @{ E = $x / $w; T = $y / $h; D = ($w - $x - $tl) / $w; B = ($h - $y - $ta) / $h }
    }
    $r
}

# As margens em pixels da janela de agora. $Moldura: do Get-TelaNaMoldura. Sem ela a tela é a área de dentro da janela ($Dentro), e a barra de título e
# as bordas não crescem com a janela (Fixas).
function Get-MargensDaTela($Moldura, $Janela, $Dentro) {
    $w = $Janela.R - $Janela.L; $h = $Janela.B - $Janela.T
    if (-not $Moldura) { return @{ E = $Dentro.L - $Janela.L; T = $Dentro.T - $Janela.T; D = $Janela.R - $Dentro.R; B = $Janela.B - $Dentro.B; Fixas = $true } }
    $f = $(if ($w -gt $h) { $Moldura.Deitado } else { $Moldura.EmPe })
    @{ E = $f.E * $w; T = $f.T * $h; D = $f.D * $w; B = $f.B * $h; Fixas = $false }
}

# A janela em tela cheia, centrada e na mesma proporção: com moldura, ela inteira ocupa o máximo do monitor; sem moldura, a tela do Android, com o
# resto para fora. $Ampliar = $false só a centra, no tamanho que tem.
function Get-JanelaCheia($Janela, $Margens, $Monitor, [bool]$Ampliar = $true) {
    $f = $(if ($Margens.Fixas) { $Margens } else { @{ E = 0; T = 0; D = 0; B = 0 } })                    # o que fica para fora
    $tl = $Janela.R - $Janela.L - $f.E - $f.D; $ta = $Janela.B - $Janela.T - $f.T - $f.B
    $ml = $Monitor.R - $Monitor.L; $ma = $Monitor.B - $Monitor.T
    $e = $(if ($Ampliar) { [Math]::Min([double]($ml / $tl), [double]($ma / $ta)) } else { 1.0 })
    $x = [int][Math]::Round($Monitor.L + ($ml - $tl * $e) / 2 - $f.E); $y = [int][Math]::Round($Monitor.T + ($ma - $ta * $e) / 2 - $f.T)
    @{ L = $x; T = $y; R = $x + [int][Math]::Round($tl * $e + $f.E + $f.D); B = $y + [int][Math]::Round($ta * $e + $f.T + $f.B) }
}

# Na conferência, depois de pedir um tamanho: 'pronta' (só falta centrar), 'pedir' (a janela ainda não está no tamanho certo) ou 'insistir' (a
# janela mudou e o emulador não redesenhou o aparelho dentro dela: aberto já girado, ele ignora o primeiro pedido e só atende o seguinte, que
# precisa ser de um tamanho diferente). $Desenho = o retângulo em que ele desenha o Android de verdade, $null se não deu para saber; $Vezes = quantos
# pedidos já foram feitos: depois de 4, fica como está.
function Get-PassoDaTelaCheia($Janela, $Alvo, $Margens, $Desenho, [int]$Vezes) {
    if ($Vezes -ge 4) { return 'pronta' }
    if ([Math]::Abs(($Alvo.R - $Alvo.L) - ($Janela.R - $Janela.L)) -gt 2 -or [Math]::Abs(($Alvo.B - $Alvo.T) - ($Janela.B - $Janela.T)) -gt 2) { return 'pedir' }
    $tela = $Janela.R - $Janela.L - $Margens.E - $Margens.D
    if ($Desenho -and [Math]::Abs($Desenho.R - $Desenho.L - $tela) -gt 0.02 * $tela) { return 'insistir' }
    'pronta'
}

# O recorte da janela sem moldura: só a tela do Android, em pixels a partir do canto da janela.
function Get-RecorteDaTela($Janela, $Margens) {
    @{ L = [int][Math]::Round($Margens.E); T = [int][Math]::Round($Margens.T)
       R = [int][Math]::Round($Janela.R - $Janela.L - $Margens.D); B = [int][Math]::Round($Janela.B - $Janela.T - $Margens.B) }
}

# Para onde a janela volta ao sair: o retângulo de antes ou, se o aparelho girou nesse meio tempo, ele deitado no mesmo centro.
function Get-JanelaDeVolta($Antes, [bool]$EmPe) {
    $w = $Antes.R - $Antes.L; $h = $Antes.B - $Antes.T
    if (($h -gt $w) -eq $EmPe) { return $Antes }
    $x = [int]($Antes.L + ($w - $h) / 2); $y = [int]($Antes.T + ($h - $w) / 2)
    @{ L = $x; T = $y; R = $x + $h; B = $y + $w }
}

# A fileira de botões aparece? Em tela cheia ela fica escondida, e volta quando o mouse encosta no topo do monitor; enquanto o ponteiro está na
# faixa dela, fica, e some 1 segundo depois. $Ate = até quando ela já ia ficar; devolve o novo limite, e está visível quem tem limite no futuro.
function Get-LimiteDosBotoes([datetime]$Ate, [datetime]$Agora, $Mouse, $Monitor, [int]$Faixa) {
    $altura = $(if ($Ate -gt $Agora) { $Faixa } else { 2 })
    $noTopo = ($Mouse.X -ge $Monitor.L -and $Mouse.X -lt $Monitor.R -and $Mouse.Y -ge $Monitor.T -and $Mouse.Y -lt $Monitor.T + $altura)
    $novo = $Agora.AddSeconds(1)
    if ($noTopo -and $novo -gt $Ate) { return $novo }
    $Ate
}
