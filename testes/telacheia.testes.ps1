# Testes da lógica da tela cheia (scripts\telacheia-logica.ps1). Sem emulador e sem janela.
#   Uso:  powershell -NoProfile -ExecutionPolicy Bypass -File testes\telacheia.testes.ps1
# Sai com código 0 se tudo passou, 1 se algum caso falhou. Não vai no instalador. Com o emulador de verdade: testes\toque.testes.ps1 -TelaCheia.

$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
. "$repo\scripts\config.ps1"
. "$repo\scripts\lib.ps1"
. "$repo\scripts\skins.ps1"
. "$repo\scripts\resolucao-logica.ps1"
. "$repo\scripts\telacheia-logica.ps1"

$script:Total = 0; $script:Falhas = 0
function Caso([string]$Nome, [scriptblock]$Corpo) {
    $script:Total++
    try { & $Corpo; Write-Host "  ok     $Nome" -ForegroundColor DarkGreen }
    catch { $script:Falhas++; Write-Host "  FALHOU $Nome`n         $($_.Exception.Message)" -ForegroundColor Red }
}
function Espera($Atual, $Esperado, [string]$O = 'valor') { if ("$Atual" -cne "$Esperado") { throw "$O`: esperava [$Esperado], veio [$Atual]" } }
function Perto([double]$Atual, [double]$Esperado, [string]$O, [double]$Folga = 1.5) { if ([Math]::Abs($Atual - $Esperado) -gt $Folga) { throw "$O`: esperava $Esperado, veio $Atual" } }
function Ret([int]$L, [int]$T, [int]$W, [int]$H) { @{ L = $L; T = $T; R = $L + $W; B = $T + $H } }

$raiz = Join-Path ([IO.Path]::GetTempPath()) "telacheia-testes-$PID"
$P = Get-Pastas $raiz; New-Item -ItemType Directory -Force $P.Home | Out-Null
$preta = Get-Skins @{ Raiz = "$repo\recursos" } | Where-Object { $_.Id -eq 'preta' }
$tablet = $Cfg.Avds | Where-Object { $_.Chave -eq 'Tablet' }; $celular = $Cfg.Avds | Where-Object { $_.Chave -eq 'Celular' }
$monitores = @{ '1920x1080' = (Ret 0 0 1920 1080); '1366x768' = (Ret 0 0 1366 768); '1920x1200, à direita de outro' = (Ret 1920 0 1920 1200); 'em pé, à esquerda' = (Ret -1080 -200 1080 1920) }

# A tela do Android na janela $J, em coordenadas do monitor.
function Tela($J, $M) { @{ L = $J.L + $M.E; T = $J.T + $M.T; R = $J.R - $M.D; B = $J.B - $M.B } }
# Encosta nas duas bordas de uma direção, está centrada na outra e tem a proporção do aparelho.
function Confere-Cheia($T, $Mon, [double]$Proporcao, [string]$O) {
    $w = $T.R - $T.L; $h = $T.B - $T.T; $mw = $Mon.R - $Mon.L; $mh = $Mon.B - $Mon.T
    Perto ($T.L - $Mon.L) ($Mon.R - $T.R) "$O`: centrada na horizontal" 2; Perto ($T.T - $Mon.T) ($Mon.B - $T.B) "$O`: centrada na vertical" 2
    if ([Math]::Min($mw - $w, $mh - $h) -gt 2) { throw "$O`: ${w}x$h não encosta em nenhuma borda de ${mw}x$mh" }
    if ($w -gt $mw + 2 -or $h -gt $mh + 2) { throw "$O`: ${w}x$h passa do monitor ${mw}x$mh" }
    Perto ($w / $h) $Proporcao "$O`: proporção" 0.01
}

try {
    Write-Host "`nOnde está a tela" -ForegroundColor Cyan
    foreach ($a in $Cfg.Avds) {
        Caso "$($a.Chave): as margens do layout são as da moldura, deitado e em pé, em toda resolução" {
            $m = Get-MargemSkin $preta $a.Chave; $w = $a.Largura + $m[0] + $m[2]; $h = $a.Altura + $m[1] + $m[3]
            foreach ($t in Get-TelasDoAparelho $a) {
                $g = Get-TelaNaMoldura (New-SkinDoEmulador $P $preta (Get-AvdNaTela $a $t)).Caminho; if (-not $g) { throw 'não leu o layout' }
                $f = $(if ($a.Largura -gt $a.Altura) { $g.Deitado } else { $g.EmPe })
                foreach ($c in @(@('E', ($m[0] / $w)), @('T', ($m[1] / $h)), @('D', ($m[2] / $w)), @('B', ($m[3] / $h)))) { Perto $f[$c[0]] $c[1] "$($t.Nome) $($c[0])" 0.002 }
                foreach ($q in $g.Deitado, $g.EmPe) { foreach ($c in 'E', 'T', 'D', 'B') { if ($q[$c] -lt 0 -or $q[$c] -gt 0.3) { throw "$($t.Nome): margem $c = $($q[$c])" } } }
            }
        }
    }
    Caso 'sem moldura, pasta que não existe ou layout quebrado: $null' {
        Espera (Get-TelaNaMoldura '') ''; Espera (Get-TelaNaMoldura "$raiz\nao-existe") ''
        New-Item -ItemType Directory -Force "$raiz\ruim" | Out-Null; [IO.File]::WriteAllText("$raiz\ruim\layout", 'parts { }'); Espera (Get-TelaNaMoldura "$raiz\ruim") ''
    }

    Write-Host "`nA janela em tela cheia" -ForegroundColor Cyan
    foreach ($a in $Cfg.Avds) {
        Caso "$($a.Chave) com moldura: a tela ocupa o monitor, deitado e em pé, em qualquer monitor" {
            $g = Get-TelaNaMoldura (New-SkinDoEmulador $P $preta $a).Caminho; $m = Get-MargemSkin $preta $a.Chave
            $w = 0.6 * ($a.Largura + $m[0] + $m[2]); $h = 0.6 * ($a.Altura + $m[1] + $m[3])
            foreach ($n in $monitores.Keys) { foreach ($girado in $false, $true) {
                $j = $(if ($girado) { Ret 100 50 $h $w } else { Ret 100 50 $w $h }); $prop = $(if ($girado) { $a.Altura / $a.Largura } else { $a.Largura / $a.Altura })
                $c = Get-JanelaCheia $j (Get-MargensDaTela $g $j $null) $monitores[$n]; $mc = Get-MargensDaTela $g $c $null
                Confere-Cheia (Tela $c $mc) $monitores[$n] $prop "$n girado=$girado"
                $r = Get-RecorteDaTela $c $mc; Perto ($r.R - $r.L) ($c.R - $c.L - $mc.E - $mc.D) 'largura do recorte'; Perto $r.L $mc.E 'esquerda do recorte'
                $de = Get-JanelaCheia $c $mc $monitores[$n]; foreach ($l in 'L', 'T', 'R', 'B') { Perto $de[$l] $c[$l] "de novo, $l" 2 }
            } }
        }
    }
    Caso 'sem moldura: a barra de título e as bordas não crescem e ficam para fora' {
        $j = Ret 200 100 976 639; $dentro = Ret 208 131 960 600; $mon = $monitores['1920x1080']
        $c = Get-JanelaCheia $j (Get-MargensDaTela $null $j $dentro) $mon
        Confere-Cheia (Tela $c @{ E = 8; T = 31; D = 8; B = 8 }) $mon 1.6 'sem moldura'
    }
    Caso 'o emulador não deu o tamanho pedido: só centra, sem mudar o tamanho' {
        $j = Ret 5 5 1056 696; $g = Get-TelaNaMoldura (New-SkinDoEmulador $P $preta $tablet).Caminho; $m = Get-MargensDaTela $g $j $null; $mon = $monitores['1920x1080']
        $c = Get-JanelaCheia $j $m $mon $false; Espera "$($c.R - $c.L)x$($c.B - $c.T)" '1056x696' 'tamanho'
        $t = Tela $c $m; Perto ($t.L - $mon.L) ($mon.R - $t.R) 'horizontal' 2; Perto ($t.T - $mon.T) ($mon.B - $t.B) 'vertical' 2
    }

    Caso 'conferência: pede enquanto o tamanho não bate, insiste se o emulador não redesenhou, e desiste depois de 4 pedidos' {
        $alvo = Ret 0 0 2054 955; $m = @{ E = 67; T = 45; D = 67; B = 45; Fixas = $false }; $certa = Ret 0 0 2053 955
        Espera (Get-PassoDaTelaCheia (Ret 0 0 856 398) $alvo $m $null 0) 'pedir' 'ao entrar'
        Espera (Get-PassoDaTelaCheia $certa $alvo $m (Ret 67 45 1922 865) 1) 'pronta' 'redesenhou'
        Espera (Get-PassoDaTelaCheia $certa $alvo $m (Ret 28 19 802 361) 1) 'insistir' 'conteúdo no tamanho antigo'
        Espera (Get-PassoDaTelaCheia $certa $alvo $m $null 1) 'pronta' 'sem saber o tamanho do desenho'
        Espera (Get-PassoDaTelaCheia (Ret 0 0 856 398) $alvo $m $null 4) 'pronta' 'já pediu demais'
    }

    Write-Host "`nA volta" -ForegroundColor Cyan
    Caso 'volta para onde estava' { $a = Ret 432 168 1056 696; $v = Get-JanelaDeVolta $a $false; Espera "$($v.L),$($v.T),$($v.R),$($v.B)" '432,168,1488,864' }
    Caso 'girou em tela cheia: volta virada, no mesmo centro' {
        $v = Get-JanelaDeVolta (Ret 432 168 1056 696) $true; Espera "$($v.R - $v.L)x$($v.B - $v.T)" '696x1056' 'tamanho'; Espera "$(($v.L + $v.R) / 2),$(($v.T + $v.B) / 2)" '960,516' 'centro'
    }

    Write-Host "`nA fileira de botões" -ForegroundColor Cyan
    $agora = Get-Date; $mon = $monitores['1920x1200, à direita de outro']
    function Aparece($Ate, $X, $Y, $Quando = $agora) { (Get-LimiteDosBotoes $Ate $Quando @{ X = $X; Y = $Y } $mon 40) -gt $Quando }
    Caso 'escondida: só aparece quando o mouse encosta no topo deste monitor' {
        $antes = $agora.AddSeconds(-5); Espera (Aparece $antes 2500 0) $true 'no topo'; Espera (Aparece $antes 2500 20) $false 'na faixa, sem encostar'; Espera (Aparece $antes 900 0) $false 'no topo do outro monitor'
    }
    Caso 'visível: fica enquanto o mouse está na faixa e some 1 segundo depois de sair' {
        $ate = Get-LimiteDosBotoes $agora.AddSeconds(-5) $agora @{ X = 2500; Y = 0 } $mon 40
        $ate = Get-LimiteDosBotoes $ate $agora.AddSeconds(0.9) @{ X = 2500; Y = 30 } $mon 40; Espera (Aparece $ate 2500 30 $agora.AddSeconds(1.8)) $true 'na faixa'
        Espera (Aparece $ate 2500 600 $agora.AddSeconds(1.8)) $true 'acabou de sair'; Espera (Aparece $ate 2500 600 $agora.AddSeconds(2)) $false 'saiu há mais de 1 segundo'
    }
    Caso 'o tempo a mais da entrada não encurta com o mouse no topo' { $longo = $agora.AddSeconds(4); Espera ((Get-LimiteDosBotoes $longo $agora @{ X = 2500; Y = 0 } $mon 40) -eq $longo) $true }
}
finally { Remove-Item $raiz -Recurse -Force -ErrorAction SilentlyContinue }

Write-Host ''
if ($script:Falhas) { Write-Host "$($script:Falhas) de $($script:Total) casos FALHARAM." -ForegroundColor Red; exit 1 }
Write-Host "Todos os $($script:Total) casos passaram." -ForegroundColor Green; exit 0
