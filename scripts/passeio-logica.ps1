# A lógica do passeio pelos botões (os balões do Barra.ps1), sem janela nenhuma: ler o recado, escolher os passos, andar entre eles e decidir
# onde o balão fica em relação ao que ele aponta. Fica à parte para poder ser testada sem emulador; o Barra.ps1 só desenha o que sai daqui.
# Carrega com ponto DEPOIS do apresentacao-logica.ps1 (usa as funções dele). Retângulos são @{ L; T; R; B } em pixels de tela.

$script:SinalValidoMinutos = 30    # um recado mais velho que isso é de uma sessão que já acabou: descartado
$script:Preferencias = @{
    # onde o balão prefere ficar, em ordem, em relação ao alvo
    'botao'     = @('baixo', 'esquerda', 'direita', 'cima')       # os botões ficam acima da janela: o balão desce sobre a janela
    'navegacao' = @('cima', 'esquerda', 'direita', 'baixo')       # a faixa de navegação fica na beira da janela: o balão sobe para dentro dela
    'lateral'   = @('esquerda', 'direita', 'cima', 'baixo')       # faixa alta e estreita (aparelho girado na moldura): o balão fica ao lado dela
}

# Lê e CONSOME o recado (apaga o arquivo): devolve @{ Ids } ou $null se não há, está quebrado ou é velho demais.
function Read-SinalDoPasseio($P) {
    $arq = Get-ArquivoDoSinal $P
    if (-not (Test-Path -LiteralPath $arq)) { return $null }
    $r = $null
    try {
        $j = [IO.File]::ReadAllText($arq, [Text.Encoding]::UTF8) | ConvertFrom-Json
        $ids = @(@($j.Baloes) | Where-Object { $_ } | ForEach-Object { [string]$_ })
        $hora = [datetime]::MinValue
        $ok = [datetime]::TryParse([string]$j.Hora, [ref]$hora)
        if ($ids.Count -gt 0 -and $ok -and ((Get-Date) - $hora).TotalMinutes -le $script:SinalValidoMinutos) { $r = @{ Ids = $ids } }
    } catch { $r = $null }
    Remove-Item -LiteralPath $arq -Force -ErrorAction SilentlyContinue
    $r
}

# Os passos do recado, na ordem dele, tirados do passos.json: só balões de alvo conhecido (id repetido ou desconhecido some).
function Get-BaloesDoRecado($P, $Ids) {
    $todos = Get-PassosDaApresentacao $P
    if ($null -eq $todos) { return @() }
    $vistos = @{}; $lista = @()
    foreach ($id in @($Ids)) {
        if ($vistos.ContainsKey($id)) { continue }
        $p = @($todos | Where-Object { $_.Id -eq $id -and $_.Tipo -eq 'balao' -and $script:AlvosDaApresentacao -contains $_.Alvo }) | Select-Object -First 1
        if ($p) { $vistos[$id] = $true; $lista += $p }
    }
    @($lista)
}

# ---------------------------------------------------------------- A máquina de estados: onde o passeio está
# Fim: $null enquanto corre; 'Concluido' (passou pelo último) ou 'Pulado' (a pessoa dispensou).
function New-Passeio($Passos) { @{ Passos = @($Passos); Indice = 0; Fim = $(if (@($Passos).Count -eq 0) { 'Concluido' } else { $null }) } }
function Get-PassoDoPasseio($Passeio) { if ($Passeio.Fim -or $Passeio.Indice -ge $Passeio.Passos.Count) { $null } else { $Passeio.Passos[$Passeio.Indice] } }
function Step-Passeio($Passeio, [string]$Acao) {
    if ($Passeio.Fim) { return $Passeio }
    switch ($Acao) {
        'Proximo' { if ($Passeio.Indice -ge $Passeio.Passos.Count - 1) { $Passeio.Fim = 'Concluido' } else { $Passeio.Indice++ } }
        'Voltar'  { if ($Passeio.Indice -gt 0) { $Passeio.Indice-- } }
        'Pular'   { $Passeio.Fim = 'Pulado' }
    }
    $Passeio
}
# Tira o passo atual da lista (o alvo dele não existe agora: janela minúscula, botão escondido...). Não conta como pulado: a lista é que encolhe.
function Remove-PassoDoPasseio($Passeio) {
    if ($Passeio.Fim -or $Passeio.Indice -ge $Passeio.Passos.Count) { return $Passeio }
    $resto = New-Object Collections.ArrayList
    for ($i = 0; $i -lt $Passeio.Passos.Count; $i++) { if ($i -ne $Passeio.Indice) { [void]$resto.Add($Passeio.Passos[$i]) } }
    $Passeio.Passos = @($resto.ToArray())
    if ($Passeio.Passos.Count -eq 0) { $Passeio.Fim = 'Concluido' }
    elseif ($Passeio.Indice -ge $Passeio.Passos.Count) { $Passeio.Indice = $Passeio.Passos.Count - 1 }
    $Passeio
}
function Get-TextoDoBotaoPrincipal($Passeio) { if ($Passeio.Indice -ge $Passeio.Passos.Count - 1) { 'Concluir' } else { 'Próximo' } }

# ---------------------------------------------------------------- Onde fica cada alvo
function New-Ret([double]$L, [double]$T, [double]$R, [double]$B) { @{ L = [int][Math]::Round($L); T = [int][Math]::Round($T); R = [int][Math]::Round($R); B = [int][Math]::Round($B) } }

# A faixa dos botões de navegação (voltar, início, recentes). Com moldura, o botão do painel (o quarto ícone) tem posição conhecida e a faixa
# é simétrica em torno do centro da janela (o círculo do início fica no meio); a faixa pode estar embaixo ou, com o aparelho girado, na lateral.
# Sem moldura ($Painel = $null) são os botões do próprio Android, na beira de baixo da tela.
function Get-RetanguloDaNavegacao($Janela, $Painel, [double]$K) {
    $w = $Janela.R - $Janela.L; $h = $Janela.B - $Janela.T
    $cx = $Janela.L + $w / 2.0; $cy = $Janela.T + $h / 2.0
    if ($null -eq $Painel) {
        return New-Ret ($cx - $w * 0.16) ($Janela.B - [Math]::Max($h * 0.12, 36 * $K)) ($cx + $w * 0.16) ($Janela.B - $h * 0.02)
    }
    $px = ($Painel.L + $Painel.R) / 2.0; $py = ($Painel.T + $Painel.B) / 2.0
    $tam = [Math]::Max($Painel.R - $Painel.L, $Painel.B - $Painel.T)
    $meio = $tam * 0.9 + 6 * $K                       # meia-altura da faixa: um pouco mais que o ícone
    if ([Math]::Abs(($py - $cy) / [Math]::Max($h, 1)) -ge [Math]::Abs(($px - $cx) / [Math]::Max($w, 1))) {
        $d = [Math]::Abs($px - $cx) + $tam * 0.9      # faixa horizontal (aparelho deitado): do outro lado do centro até o botão do painel
        return New-Ret ($cx - $d) ($py - $meio) ($cx + $d) ($py + $meio)
    }
    $d = [Math]::Abs($py - $cy) + $tam * 0.9          # faixa vertical (aparelho em pé na moldura girada)
    New-Ret ($px - $meio) ($cy - $d) ($px + $meio) ($cy + $d)
}

# ---------------------------------------------------------------- Onde fica o balão
# $Alvo, $Area: retângulos. $Cartao: @{ W; H } do balão sem a seta. $Tipo: 'botao' | 'navegacao' | 'janela' (o alvo é a janela inteira: o balão
# fica no meio dela, sem seta). Devolve @{ X; Y; Lado; Seta }: o canto do cartão, o lado do cartão em que a seta nasce ('topo', 'base', 'esquerda',
# 'direita', 'nenhum') e a distância da seta, ao longo desse lado, a partir do começo dele (esquerda ou topo do cartão).
function Get-PosicaoDoBalao($Alvo, $Cartao, $Area, [double]$K, [string]$Tipo = 'botao') {
    $m = [int](8 * $K); $seta = [int](12 * $K); $raio = [int](24 * $K)    # margem da tela, comprimento da seta, folga do centro da seta até a quina (raio do canto 13 + meia base da seta 10 + 1)
    $w = $Cartao.W; $h = $Cartao.H
    $ax = ($Alvo.L + $Alvo.R) / 2.0; $ay = ($Alvo.T + $Alvo.B) / 2.0
    $limX = @(($Area.L + $m), ($Area.R - $m - $w)); $limY = @(($Area.T + $m), ($Area.B - $m - $h))
    function Prende([double]$v, $lim) { [int][Math]::Max($lim[0], [Math]::Min($v, [Math]::Max($lim[0], $lim[1]))) }

    if ($Tipo -eq 'janela') {
        return @{ X = (Prende ($ax - $w / 2.0) $limX); Y = (Prende ($ay - $h / 2.0) $limY); Lado = 'nenhum'; Seta = 0 }
    }
    $chave = $(if ($Tipo -ne 'navegacao') { 'botao' } elseif (($Alvo.B - $Alvo.T) -gt 1.5 * ($Alvo.R - $Alvo.L)) { 'lateral' } else { 'navegacao' })
    $prefs = $script:Preferencias[$chave]
    $melhor = $null
    foreach ($lado in $prefs) {
        switch ($lado) {
            'baixo'    { $y = $Alvo.B + $seta; $cabe = ($y + $h -le $Area.B - $m); $c = @{ X = (Prende ($ax - $w / 2.0) $limX); Y = [int]$y; Lado = 'topo' } }
            'cima'     { $y = $Alvo.T - $seta - $h; $cabe = ($y -ge $Area.T + $m); $c = @{ X = (Prende ($ax - $w / 2.0) $limX); Y = [int]$y; Lado = 'base' } }
            'direita'  { $x = $Alvo.R + $seta; $cabe = ($x + $w -le $Area.R - $m); $c = @{ X = [int]$x; Y = (Prende ($ay - $h / 2.0) $limY); Lado = 'esquerda' } }
            'esquerda' { $x = $Alvo.L - $seta - $w; $cabe = ($x -ge $Area.L + $m); $c = @{ X = [int]$x; Y = (Prende ($ay - $h / 2.0) $limY); Lado = 'direita' } }
        }
        if ($null -eq $melhor) { $melhor = $c }
        if ($cabe) { $melhor = $c; break }
    }
    # Nenhum lado cabe inteiro: fica no primeiro da lista, empurrado para dentro da tela.
    $melhor.X = Prende $melhor.X $limX; $melhor.Y = Prende $melhor.Y $limY
    if ($melhor.Lado -eq 'topo' -or $melhor.Lado -eq 'base') { $pos = $ax - $melhor.X; $comp = $w } else { $pos = $ay - $melhor.Y; $comp = $h }
    $melhor.Seta = [int][Math]::Max($raio, [Math]::Min($pos, $comp - $raio))
    $melhor
}
