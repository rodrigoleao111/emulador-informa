# Testes da lógica do passeio (scripts\passeio-logica.ps1): ler o recado, andar entre os passos e decidir onde o balão fica. Sem janela, sem emulador.
#   Uso:  powershell -NoProfile -ExecutionPolicy Bypass -File testes\passeio.testes.ps1
# Sai com código 0 se tudo passou, 1 se algum caso falhou. Não vai no instalador.

$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
. "$repo\scripts\config.ps1"
. "$repo\scripts\apresentacao-logica.ps1"
. "$repo\scripts\passeio-logica.ps1"

$script:Total = 0; $script:Falhas = 0
function Caso([string]$Nome, [scriptblock]$Corpo) {
    $script:Total++
    try { & $Corpo; Write-Host "  ok     $Nome" -ForegroundColor DarkGreen }
    catch { $script:Falhas++; Write-Host "  FALHOU $Nome`n         $($_.Exception.Message)" -ForegroundColor Red }
}
function Espera($Atual, $Esperado, [string]$O = 'valor') {
    $a = if ($Atual -is [array]) { $Atual -join ',' } else { "$Atual" }
    $e = if ($Esperado -is [array]) { $Esperado -join ',' } else { "$Esperado" }
    if ($a -ne $e) { throw "$O`: esperava [$e], veio [$a]" }
}
function Perto($Atual, $Esperado, [double]$Tol, [string]$O = 'valor') { if ([Math]::Abs($Atual - $Esperado) -gt $Tol) { throw "$O`: esperava ~$Esperado (±$Tol), veio $Atual" } }

$tmp = Join-Path ([IO.Path]::GetTempPath()) ("informa-teste-passeio-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
$script:Conta = 0
function Nova-Instalacao([string]$PassosJson = '') {
    $script:Conta++; $raiz = Join-Path $tmp "i$($script:Conta)"
    New-Item -ItemType Directory -Force (Join-Path $raiz 'home'), (Join-Path $raiz 'apresentacao') | Out-Null
    if ($PassosJson) { [IO.File]::WriteAllText((Join-Path $raiz 'apresentacao\passos.json'), $PassosJson, (New-Object Text.UTF8Encoding $true)) }
    @{ Raiz = $raiz; Home = (Join-Path $raiz 'home') }
}
function Grava-Sinal($P, [string]$Json) { [IO.File]::WriteAllText((Get-ArquivoDoSinal $P), $Json, (New-Object Text.UTF8Encoding $true)) }
function Ret($l, $t, $r, $b) { @{ L = $l; T = $t; R = $r; B = $b } }

$json = '{"esquema":1,"passos":[
 {"id":"a","desde":"1.3.0","tipo":"balao","alvo":"btn-girar","titulo":"A","texto":"a"},
 {"id":"b","desde":"1.3.0","tipo":"balao","alvo":"btn-print","titulo":"B","texto":"b"},
 {"id":"c","desde":"1.3.0","tipo":"janela","titulo":"C","texto":"c"},
 {"id":"d","desde":"1.3.0","tipo":"balao","alvo":"alvo-que-nao-existe","titulo":"D","texto":"d"},
 {"id":"e","desde":"1.3.0","tipo":"balao","alvo":"janela-emulador","titulo":"E","texto":"e"}]}'

try {
    Write-Host "`nO recado do passeio" -ForegroundColor Cyan
    Caso 'recado válido: devolve os ids e apaga o arquivo (consome)' {
        $P = Nova-Instalacao; [void](Write-SinalDoPasseio $P @{ Baloes = @(@{ Id = 'x' }, @{ Id = 'y' }) })
        Espera (Read-SinalDoPasseio $P).Ids 'x,y' 'ids'
        Espera (Test-Path (Get-ArquivoDoSinal $P)) $false 'arquivo apagado'
        Espera ($null -eq (Read-SinalDoPasseio $P)) $true 'segunda leitura'
    }
    Caso 'sem recado: nulo' { Espera ($null -eq (Read-SinalDoPasseio (Nova-Instalacao))) $true 'resultado' }
    Caso 'recado quebrado: nulo e o arquivo é apagado (não fica travando)' {
        $P = Nova-Instalacao; Grava-Sinal $P '{ isto não é json'
        Espera ($null -eq (Read-SinalDoPasseio $P)) $true 'resultado'; Espera (Test-Path (Get-ArquivoDoSinal $P)) $false 'apagado'
    }
    Caso 'recado velho (de uma sessão que acabou): descartado' {
        $P = Nova-Instalacao; Grava-Sinal $P ('{"Baloes":["a"],"Hora":"' + (Get-Date).AddMinutes(-31).ToString('s') + '"}')
        Espera ($null -eq (Read-SinalDoPasseio $P)) $true 'resultado'; Espera (Test-Path (Get-ArquivoDoSinal $P)) $false 'apagado'
    }
    Caso 'recado sem balões ou sem hora: descartado' {
        $P = Nova-Instalacao; Grava-Sinal $P '{"Baloes":[],"Hora":"2099-01-01T00:00:00"}'
        Espera ($null -eq (Read-SinalDoPasseio $P)) $true 'sem balões'
        Grava-Sinal $P '{"Baloes":["a"]}'; Espera ($null -eq (Read-SinalDoPasseio $P)) $true 'sem hora'
    }
    Caso 'recado de um único balão (JSON entrega texto, não lista)' {
        $P = Nova-Instalacao; Grava-Sinal $P ('{"Baloes":"a","Hora":"' + (Get-Date).ToString('s') + '"}')
        Espera (Read-SinalDoPasseio $P).Ids 'a' 'ids'
    }

    Write-Host "`nOs passos do recado" -ForegroundColor Cyan
    Caso 'segue a ordem do recado, só balões de alvo conhecido' {
        $P = Nova-Instalacao $json
        Espera (@(Get-BaloesDoRecado $P @('b', 'a', 'c', 'd', 'e', 'nao-existe')) | ForEach-Object { $_.Id }) 'b,a,e' 'ids'
    }
    Caso 'id repetido entra uma vez só' {
        $P = Nova-Instalacao $json
        Espera (@(Get-BaloesDoRecado $P @('a', 'a', 'b')) | ForEach-Object { $_.Id }) 'a,b' 'ids'
    }
    Caso 'sem passos.json: lista vazia, sem erro' {
        $P = Nova-Instalacao; Espera @(Get-BaloesDoRecado $P @('a')).Count 0 'quantidade'
    }
    Caso 'o passos.json de verdade: todos os balões dele viram passos' {
        $P = @{ Raiz = "$repo\recursos"; Home = $tmp }
        $todos = Get-PassosDaApresentacao $P
        $ids = @($todos | Where-Object { $_.Tipo -eq 'balao' } | ForEach-Object { $_.Id })
        Espera @(Get-BaloesDoRecado $P $ids).Count $ids.Count 'quantidade'
    }

    Write-Host "`nAndar pelo passeio" -ForegroundColor Cyan
    function Passos3 { @(@{ Id = 'a' }, @{ Id = 'b' }, @{ Id = 'c' }) }
    Caso 'Próximo percorre e o último conclui' {
        $p = New-Passeio (Passos3)
        Espera (Get-PassoDoPasseio $p).Id 'a' 'primeiro'
        [void](Step-Passeio $p 'Proximo'); Espera (Get-PassoDoPasseio $p).Id 'b' 'segundo'
        Espera (Get-TextoDoBotaoPrincipal $p) 'Próximo' 'botão no meio'
        [void](Step-Passeio $p 'Proximo'); Espera (Get-TextoDoBotaoPrincipal $p) 'Concluir' 'botão no último'
        [void](Step-Passeio $p 'Proximo'); Espera $p.Fim 'Concluido' 'fim'; Espera ($null -eq (Get-PassoDoPasseio $p)) $true 'sem passo atual'
    }
    Caso 'Voltar anda para trás e para no primeiro' {
        $p = New-Passeio (Passos3); [void](Step-Passeio $p 'Proximo'); [void](Step-Passeio $p 'Voltar'); [void](Step-Passeio $p 'Voltar')
        Espera $p.Indice 0 'índice'; Espera $p.Fim '' 'sem fim'
    }
    Caso 'Pular dispensa o passeio' {
        $p = New-Passeio (Passos3); [void](Step-Passeio $p 'Proximo'); [void](Step-Passeio $p 'Pular')
        Espera $p.Fim 'Pulado' 'fim'
    }
    Caso 'depois do fim nada mais anda' {
        $p = New-Passeio (Passos3); [void](Step-Passeio $p 'Pular'); [void](Step-Passeio $p 'Proximo'); [void](Step-Passeio $p 'Voltar')
        Espera $p.Fim 'Pulado' 'fim'; Espera $p.Indice 0 'índice'
    }
    Caso 'passeio sem passos já nasce concluído' { Espera (New-Passeio @()).Fim 'Concluido' 'fim' }
    Caso 'Remove-Passo: tira o do meio e mantém o índice no seguinte' {
        $p = New-Passeio (Passos3); [void](Step-Passeio $p 'Proximo'); [void](Remove-PassoDoPasseio $p)
        Espera ($p.Passos | ForEach-Object { $_.Id }) 'a,c' 'restantes'; Espera (Get-PassoDoPasseio $p).Id 'c' 'atual'
    }
    Caso 'Remove-Passo no último: o índice recua para o novo último, e o botão vira Concluir' {
        $p = New-Passeio (Passos3); [void](Step-Passeio $p 'Proximo'); [void](Step-Passeio $p 'Proximo'); [void](Remove-PassoDoPasseio $p)
        Espera (Get-PassoDoPasseio $p).Id 'b' 'atual'; Espera (Get-TextoDoBotaoPrincipal $p) 'Concluir' 'botão'; Espera $p.Fim '' 'ainda corre'
    }
    Caso 'Remove-Passo do único: conclui' {
        $p = New-Passeio @(@{ Id = 'a' }); [void](Remove-PassoDoPasseio $p); Espera $p.Fim 'Concluido' 'fim'
    }

    Write-Host "`nOnde fica a faixa de navegação" -ForegroundColor Cyan
    $jan = Ret 1000 200 1800 700    # 800 x 500, centro em (1400, 450)
    Caso 'com moldura, aparelho deitado: faixa horizontal embaixo, simétrica em torno do centro' {
        $painel = Ret 1470 650 1500 680          # o quarto ícone, à direita do centro, na faixa de baixo
        $r = Get-RetanguloDaNavegacao $jan $painel 1.0
        Perto (($r.L + $r.R) / 2.0) 1400 1 'centro X'; if ($r.R - $r.L -lt 100) { throw 'faixa estreita demais' }
        if ($r.L -ge 1400 -or $r.R -le 1485) { throw "a faixa não cobre do centro ao ícone do painel: $($r.L)..$($r.R)" }
        Perto (($r.T + $r.B) / 2.0) 665 1 'centro Y'
    }
    Caso 'com moldura, aparelho em pé na moldura girada: faixa vertical na lateral' {
        $painel = Ret 1730 560 1760 590          # na lateral direita, abaixo do centro
        $r = Get-RetanguloDaNavegacao $jan $painel 1.0
        Perto (($r.T + $r.B) / 2.0) 450 1 'centro Y'; if ($r.B - $r.T -lt 100) { throw 'faixa baixa demais' }
        Perto (($r.L + $r.R) / 2.0) 1745 1 'centro X'
    }
    Caso 'sem moldura: a faixa fica na beira de baixo, no meio, dentro da janela' {
        $r = Get-RetanguloDaNavegacao $jan $null 1.0
        Perto (($r.L + $r.R) / 2.0) 1400 1 'centro X'; if ($r.B -gt $jan.B -or $r.T -lt $jan.T + 300) { throw "fora do lugar: $($r.T)..$($r.B)" }
    }

    Write-Host "`nOnde fica o balão" -ForegroundColor Cyan
    $tela = Ret 0 0 1920 1080; $cartao = @{ W = 320; H = 150 }
    Caso 'botão acima da janela: o balão desce, com a seta no topo apontando para o centro do botão' {
        $alvo = Ret 1000 100 1026 126
        $p = Get-PosicaoDoBalao $alvo $cartao $tela 1.0 'botao'
        Espera $p.Lado 'topo' 'lado'; Espera $p.Y 138 'Y (abaixo do botão + seta)'
        Perto ($p.X + $p.Seta) 1013 1 'seta no centro do botão'
    }
    Caso 'botão perto da borda direita: o balão é empurrado para dentro e a seta continua no botão' {
        $alvo = Ret 1880 100 1906 126
        $p = Get-PosicaoDoBalao $alvo $cartao $tela 1.0 'botao'
        if ($p.X + 320 -gt 1920 - 8) { throw "saiu da tela: $($p.X)" }
        Perto ($p.X + $p.Seta) 1893 15 'seta ainda no botão'
    }
    Caso 'sem espaço embaixo do botão: sobe, ou vai para o lado' {
        $alvo = Ret 1000 1040 1026 1066
        $p = Get-PosicaoDoBalao $alvo $cartao $tela 1.0 'botao'
        if ($p.Lado -eq 'topo') { throw 'ficou embaixo, fora da tela' }
        if ($p.Y + 150 -gt 1080 - 8 -or $p.Y -lt 8) { throw "Y fora da tela: $($p.Y)" }
    }
    Caso 'faixa de navegação embaixo: o balão sobe, com a seta na base' {
        $alvo = Ret 1300 640 1500 690
        $p = Get-PosicaoDoBalao $alvo $cartao $tela 1.0 'navegacao'
        Espera $p.Lado 'base' 'lado'; Espera $p.Y (640 - 12 - 150) 'Y'
        Perto ($p.X + $p.Seta) 1400 1 'seta no meio da faixa'
    }
    Caso 'faixa vertical na lateral direita (sem espaço à direita): o balão vai para a esquerda' {
        $alvo = Ret 1895 300 1915 700
        $p = Get-PosicaoDoBalao $alvo $cartao $tela 1.0 'navegacao'
        Espera $p.Lado 'direita' 'lado (a seta nasce na direita do cartão)'
        if ($p.X + 320 + 12 -gt 1895 + 1) { throw "o balão cobre o alvo: termina em $($p.X + 320)" }
    }
    Caso 'janela inteira como alvo: balão no meio, sem seta' {
        $p = Get-PosicaoDoBalao $jan $cartao $tela 1.0 'janela'
        Espera $p.Lado 'nenhum' 'lado'; Perto ($p.X + 160) 1400 1 'centro X'; Perto ($p.Y + 75) 450 1 'centro Y'
    }
    Caso 'nunca sai da área útil, em qualquer posição do alvo (varredura)' {
        $ruins = 0
        foreach ($x in 0, 200, 960, 1700, 1894) { foreach ($y in 0, 150, 540, 1000, 1054) {
            foreach ($t in 'botao', 'navegacao') {
                $p = Get-PosicaoDoBalao (Ret $x $y ($x + 26) ($y + 26)) $cartao $tela 1.0 $t
                if ($p.X -lt 0 -or $p.Y -lt 0 -or $p.X + 320 -gt 1920 -or $p.Y + 150 -gt 1080) { $ruins++ }
            } } }
        Espera $ruins 0 'posições fora da tela'
    }
    Caso 'escala 150%: as folgas crescem (a seta tem 18 px)' {
        $p = Get-PosicaoDoBalao (Ret 1000 100 1039 139) @{ W = 480; H = 225 } $tela 1.5 'botao'
        Espera $p.Y (139 + 18) 'Y'
    }
    Caso 'quina da janela com espaço embaixo: o balão desce, com a seta apontando para a quina' {
        $quina = Ret 1560 800 1600 840
        $p = Get-PosicaoDoBalao $quina $cartao $tela 1.0 'botao'
        Espera $p.Lado 'topo' 'lado'; Espera $p.Y (840 + 12) 'Y'; Perto ($p.X + $p.Seta) 1580 1 'seta na quina'
    }
    Caso 'quina da janela encostada no fim da tela: o balão vai para o lado esquerdo, dentro da tela, com a seta na quina' {
        $quina = Ret 1860 1040 1900 1080
        $p = Get-PosicaoDoBalao $quina $cartao $tela 1.0 'botao'
        Espera $p.Lado 'direita' 'lado (a seta sai pela direita do cartão)'
        if ($p.X + 320 -gt 1860 -or $p.Y + 150 -gt 1080 -or $p.Y -lt 0) { throw "balão fora do lugar: $($p.X),$($p.Y)" }
        $ponta = $p.Y + $p.Seta; if ($ponta -lt 1040 -or $ponta -gt 1080) { throw "a seta aponta para y=$ponta, fora da quina (1040..1080)" }
    }
    Caso 'os balões do passos.json de verdade seguem o caminho da tela, e os da moldura vêm juntos' {
        $reais = Get-PassosDaApresentacao @{ Raiz = "$repo\recursos"; Home = $tmp }
        $alvos = @($reais | Where-Object { $_.Tipo -eq 'balao' } | ForEach-Object { $_.Alvo })
        Espera $alvos 'btn-carga,btn-girar,btn-print,btn-tela,btn-config,btn-cheia,btn-fechar,moldura-navegacao,moldura-painel,canto-da-janela,janela-emulador' 'ordem dos alvos'
    }
}
finally { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }

Write-Host ""
if ($script:Falhas) { Write-Host "$($script:Falhas) de $($script:Total) casos FALHARAM." -ForegroundColor Red; exit 1 }
Write-Host "Todos os $($script:Total) casos passaram." -ForegroundColor Green
exit 0
