# Testes da troca de resolução (scripts\resolucao-logica.ps1) e do que ela e o conserto do furo da câmera exigem do resto do pacote. Sem emulador.
#   Uso:  powershell -NoProfile -ExecutionPolicy Bypass -File testes\resolucao.testes.ps1
# Sai com código 0 se tudo passou, 1 se algum caso falhou. Não vai no instalador.

$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
. "$repo\scripts\config.ps1"
. "$repo\scripts\lib.ps1"
. "$repo\scripts\resolucao-logica.ps1"
. "$repo\scripts\skins.ps1"

$script:Total = 0; $script:Falhas = 0
function Caso([string]$Nome, [scriptblock]$Corpo) {
    $script:Total++
    try { & $Corpo; Write-Host "  ok     $Nome" -ForegroundColor DarkGreen }
    catch { $script:Falhas++; Write-Host "  FALHOU $Nome`n         $($_.Exception.Message)" -ForegroundColor Red }
}
function Espera($Atual, $Esperado, [string]$O = 'valor') { if ("$Atual" -cne "$Esperado") { throw "$O`: esperava [$Esperado], veio [$Atual]" } }

$tablet = $Cfg.Avds | Where-Object { $_.Chave -eq 'Tablet' }; $celular = $Cfg.Avds | Where-Object { $_.Chave -eq 'Celular' }
function Tela($Avd, [string]$Nome) { Get-TelasDoAparelho $Avd | Where-Object { $_.Nome -eq $Nome } }

$script:Pasta = Join-Path ([IO.Path]::GetTempPath()) "resolucao-testes-$PID"
function Novo-P { if (Test-Path $script:Pasta) { Remove-Item $script:Pasta -Recurse -Force }; @{ Home = $script:Pasta; Adb = 'adb-que-nao-existe' } }

# Aparelho de mentira: entende o que o Get-ComandoDaTela manda. $Natural é a medida do painel na posição natural; $Aceita = $false ignora a troca.
function Novo-Aparelho([string]$Natural, [int]$Dpi, [bool]$Aceita = $true) {
    $script:Ap = @{ Natural = $Natural; Dpi = $Dpi; Tam = ''; Dens = ''; Aceita = $Aceita; Trocas = 0 }
    @{ Home = $script:Pasta; Adb = {
        $c = $args[1]; $a = $script:Ap
        if ($c -ne 'wm size; wm density') {
            $a.Trocas++
            if ($a.Aceita) {
                if ($c -notmatch 'then t=(\d+x\d+); else t=(\d+x\d+); fi; if \[ \$s = \$t \]; then wm size reset; else wm size \$t; fi; .*if \[ \$d = (\d+) \]; then wm density reset; else wm density (\d+); fi;') { throw "comando que o aparelho de mentira não entende: $c" }
                $l, $h = $a.Natural -split 'x'; $t = $(if ([int]$l -gt [int]$h) { $Matches[1] } else { $Matches[2] })
                $a.Tam = $(if ($t -eq $a.Natural) { '' } else { $t }); $a.Dens = $(if ([int]$Matches[3] -eq $a.Dpi) { '' } else { $Matches[4] })
            }
        }
        "Physical size: $($a.Natural)"; if ($a.Tam) { "Override size: $($a.Tam)" }
        "Physical density: $($a.Dpi)"; if ($a.Dens) { "Override density: $($a.Dens)" }
    } }
}

Write-Host "`nAs opções" -ForegroundColor Cyan
Caso 'tablet: 960x600, 1280x800, 1600x1000 e 1920x1200, da menor para a maior' { Espera ((Get-TelasDoAparelho $tablet | ForEach-Object { $_.Nome }) -join ' ') '960x600 1280x800 1600x1000 1920x1200' }
Caso 'celular: 540x1200, 720x1600, 900x2000 e 1080x2400, da menor para a maior' { Espera ((Get-TelasDoAparelho $celular | ForEach-Object { $_.Nome }) -join ' ') '540x1200 720x1600 900x2000 1080x2400' }
foreach ($a in $Cfg.Avds) {
    Caso "$($a.Chave): há uma padrão só, e ela é a medida do aparelho" {
        $p = @(Get-TelasDoAparelho $a | Where-Object { $_.Padrao }); Espera $p.Count 1 'quantas'
        Espera "$($p[0].Nome) $($p[0].Densidade)" "$($a.Largura)x$($a.Altura) $($a.Densidade)" 'padrão'
    }
    Caso "$($a.Chave): nenhuma medida repetida (o botão mostra só a medida)" { $n = @(Get-TelasDoAparelho $a | ForEach-Object { $_.Nome }); Espera (@($n | Sort-Object -Unique).Count) $n.Count 'nomes diferentes' }
    Caso "$($a.Chave): toda opção tem o formato do aparelho e um rótulo" {
        foreach ($t in Get-TelasDoAparelho $a) { Espera ($t.Largura -gt $t.Altura) ($a.Largura -gt $a.Altura) "$($t.Nome) deitada"; if (-not $t.Rotulo) { throw "$($t.Nome) sem rótulo" } }
    }
}
foreach ($a in $Cfg.Avds) {
    Caso "$($a.Chave): toda opção preenche a tela, sem borda preta (tem a mesma proporção do aparelho)" {
        foreach ($t in Get-TelasDoAparelho $a) { if ($t.Largura * $a.Altura -ne $t.Altura * $a.Largura) { throw "$($t.Nome) deixa borda numa tela de $($a.Largura)x$($a.Altura)" } }
    }
}
Caso 'tablet: o lado menor tem sempre 600 dp ou mais (os apps ficam no layout de tablet)' {
    foreach ($t in Get-TelasDoAparelho $tablet) { $dp = $t.Altura * 160 / $t.Densidade; if ($dp -lt 600) { throw "$($t.Nome) a $($t.Densidade) dpi tem $dp dp" } }
}
Caso 'celular: o lado menor tem sempre menos de 600 dp (os apps ficam no layout de celular)' {
    foreach ($t in Get-TelasDoAparelho $celular) { $dp = $t.Largura * 160 / $t.Densidade; if ($dp -ge 600) { throw "$($t.Nome) a $($t.Densidade) dpi tem $dp dp" } }
}
# O tamanho aparente: quantos pontos do painel (que não muda) cada dp ocupa. É o que a pessoa vê encolher ou crescer na janela.
function Aparente($Avd, $T) { [Math]::Min($Avd.Largura / $T.Largura, $Avd.Altura / $T.Altura) * $T.Densidade / 160 }
foreach ($a in $Cfg.Avds) {
    Caso "$($a.Chave): quanto maior a resolução, menores os textos e botões, e em Full HD eles têm 75% do padrão" {
        $padrao = $a.Densidade / 160; $anterior = 99
        foreach ($t in Get-TelasDoAparelho $a) {
            $v = Aparente $a $t; if ($v -gt $anterior + 0.01) { throw "$($t.Nome) ficou maior que a opção anterior" }; $anterior = $v
            if ($t.Rotulo -like 'Full HD*') { Espera ([Math]::Round($v / $padrao, 2)) 0.75 $t.Nome }
        }
    }
}

Write-Host "`nA escolha guardada" -ForegroundColor Cyan
Caso 'sem escolha vale a padrão' { $P = Novo-P; Espera (Get-TelaEscolhida $P $tablet).Nome '1280x800'; Espera (Get-TelaEscolhida $P $celular).Nome '720x1600' }
Caso 'a escolha volta na próxima leitura, e a do tablet não muda a do celular' {
    $P = Novo-P; Espera (Save-TelaEscolhida $P $tablet '1600x1000') $true 'gravou'
    Espera (Get-TelaEscolhida $P $tablet).Nome '1600x1000' 'tablet'; Espera (Get-TelaEscolhida $P $celular).Nome '720x1600' 'celular'
    [void](Save-TelaEscolhida $P $celular '1080x2400')
    Espera (Get-TelaEscolhida $P $tablet).Nome '1600x1000' 'tablet depois'; Espera (Get-TelaEscolhida $P $celular).Nome '1080x2400' 'celular depois'
}
Caso 'esquecer a escolha (Restaurar) volta à padrão só daquele aparelho' {
    $P = Novo-P; [void](Save-TelaEscolhida $P $tablet '960x600'); [void](Save-TelaEscolhida $P $celular '540x1200'); [void](Save-TelaEscolhida $P $tablet '')
    Espera (Get-TelaEscolhida $P $tablet).Nome '1280x800' 'tablet'; Espera (Get-TelaEscolhida $P $celular).Nome '540x1200' 'celular'
}
Caso 'esquecer sem nunca ter escolhido não dá erro' { $P = Novo-P; Espera (Save-TelaEscolhida $P $tablet '') $true; Espera (Get-TelaEscolhida $P $tablet).Nome '1280x800' }
Caso 'opção que saiu da lista numa versão nova: vale a padrão' { $P = Novo-P; [void](Save-TelaEscolhida $P $tablet '3840x2160'); Espera (Get-TelaEscolhida $P $tablet).Nome '1280x800' }
Caso 'arquivo quebrado ou vazio: vale a padrão, e a próxima escolha o conserta' {
    foreach ($lixo in '', '{ "Tablet": ', '[]', 'null') {
        $P = Novo-P; New-Item -ItemType Directory -Force $P.Home | Out-Null; [IO.File]::WriteAllText((Get-ArquivoDasTelas $P), $lixo)
        Espera (Get-TelaEscolhida $P $tablet).Nome '1280x800' "com [$lixo]"
        [void](Save-TelaEscolhida $P $tablet '960x600'); Espera (Get-TelaEscolhida $P $tablet).Nome '960x600' "gravada sobre [$lixo]"
    }
}

Write-Host "`nA resposta do Android" -ForegroundColor Cyan
Caso 'sem override vale a física, em pé ou deitada' {
    foreach ($m in '800x1280', '1280x800') { Espera (Test-TelaAplicada "Physical size: $m`r`nPhysical density: 213`r`n" (Tela $tablet '1280x800')) $true $m }
}
Caso 'com override é ele que vale, e não a física' {
    $r = "Physical size: 800x1280`r`nOverride size: 1000x1600`r`nPhysical density: 213`r`nOverride density: 240`r`n"
    Espera (Test-TelaAplicada $r (Tela $tablet '1600x1000')) $true 'a pedida'; Espera (Test-TelaAplicada $r (Tela $tablet '1280x800')) $false 'a física'
}
Caso 'trocar de moldura vira o painel: a medida guardada na posição antiga não serve' {
    Espera (Test-TelaAplicada "Physical size: 1280x800`nOverride size: 1000x1600`nPhysical density: 213`nOverride density: 240`n" (Tela $tablet '1600x1000')) $false 'sem moldura, guardada em pé'
    Espera (Test-TelaAplicada "Physical size: 800x1280`nOverride size: 1600x1000`nPhysical density: 213`nOverride density: 240`n" (Tela $tablet '1600x1000')) $false 'com moldura, guardada deitada'
    Espera (Test-TelaAplicada "Physical size: 1280x800`nOverride size: 1600x1000`nPhysical density: 213`nOverride density: 240`n" (Tela $tablet '1600x1000')) $true 'sem moldura, deitada'
}
Caso 'medida certa com a densidade errada não serve' { Espera (Test-TelaAplicada "Physical size: 800x1280`nOverride size: 1000x1600`nPhysical density: 213`n" (Tela $tablet '1600x1000')) $false }
Caso 'resposta vazia ou de erro não serve' { foreach ($r in '', 'cmd: Can''t find service: window', 'Physical size: 800x1280') { Espera (Test-TelaAplicada $r (Tela $tablet '1280x800')) $false "[$r]" } }

Write-Host "`nNa abertura" -ForegroundColor Cyan
foreach ($c in @(@{ A = $tablet; N = '800x1280'; Q = 'tablet com moldura' }, @{ A = $tablet; N = '1280x800'; Q = 'tablet sem moldura' }, @{ A = $celular; N = '720x1600'; Q = 'celular' })) {
    Caso "$($c.Q): todas as opções ficam valendo, e a padrão tira o override" {
        $P = Novo-Aparelho $c.N $c.A.Densidade; $l, $h = $c.N -split 'x'
        foreach ($t in Get-TelasDoAparelho $c.A) {
            Espera (Set-TelaDoAparelho $P $t) $true $t.Nome
            if (-not $t.Padrao) { $tl, $th = $script:Ap.Tam -split 'x'; Espera ([int]$tl -gt [int]$th) ([int]$l -gt [int]$h) "$($t.Nome): mesma posição do painel" }
        }
        Espera (Set-TelaDoAparelho $P (Get-TelasDoAparelho $c.A | Where-Object { $_.Padrao })) $true 'volta à padrão'; Espera "$($script:Ap.Tam)$($script:Ap.Dens)" '' 'override'
    }
}
Caso 'aparelho que já está na tela escolhida: nada é trocado (os apps não recarregam)' {
    $P = Novo-Aparelho '800x1280' 213; $t = Tela $tablet '1920x1200'
    [void](Set-TelaDoAparelho $P $t); Espera $script:Ap.Trocas 1 'primeira'; [void](Set-TelaDoAparelho $P $t); Espera $script:Ap.Trocas 1 'segunda'
}
Caso 'o tamanho da exibição mudado à mão nas configurações do Android fica' {
    $P = Novo-Aparelho '800x1280' 213; $script:Ap.Dens = '180'
    Espera (Set-TelaDoAparelho $P (Tela $tablet '1280x800')) $true 'padrão'; Espera "$($script:Ap.Trocas) $($script:Ap.Dens)" '0 180' 'padrão: trocas e densidade'
    $P = Novo-Aparelho '800x1280' 213; $script:Ap.Tam = '1000x1600'; $script:Ap.Dens = '200'
    Espera (Set-TelaDoAparelho $P (Tela $tablet '1600x1000')) $true 'maior'; Espera "$($script:Ap.Trocas) $($script:Ap.Dens)" '0 200' 'maior: trocas e densidade'
}
Caso 'trocar de moldura vira a medida e mantém o tamanho da exibição mudado à mão' {
    $P = Novo-Aparelho '1280x800' 213; $script:Ap.Tam = '1000x1600'; $script:Ap.Dens = '200'
    Espera (Set-TelaDoAparelho $P (Tela $tablet '1600x1000')) $true; Espera "$($script:Ap.Tam) $($script:Ap.Dens)" '1600x1000 200' 'medida e densidade'
}
Caso 'aparelho numa outra resolução (boot rápido antigo): voltam a medida e a densidade da escolha' {
    $P = Novo-Aparelho '800x1280' 213; $script:Ap.Tam = '600x960'; $script:Ap.Dens = '150'
    Espera (Set-TelaDoAparelho $P (Tela $tablet '1600x1000')) $true; Espera "$($script:Ap.Tam) $($script:Ap.Dens)" '1000x1600 240' 'medida e densidade'
}
Caso 'tirar o furo da câmera mantém o tamanho da exibição mudado à mão' {
    foreach ($c in @(@{ Antes = '300'; Depois = '300' }, @{ Antes = ''; Depois = '' })) {
        $script:Rec = @{ Ligado = $true; Dens = $c.Antes; Mudou = 0 }
        $P = @{ Adb = {
            $r = $script:Rec; $l = $args -join ' '
            if ($l -match 'overlay list') { "[$(if ($r.Ligado) { 'x' } else { ' ' })] com.android.systemui.emulation.pixel_7" }
            elseif ($l -match 'overlay disable') { $r.Ligado = $false }
            elseif ($l -match 'wm density reset') { $r.Dens = '' }
            elseif ($l -match 'wm density (\d+)') { if ($r.Dens -ne $Matches[1]) { $r.Mudou++ }; $r.Dens = $Matches[1] }
            else { 'Physical density: 320'; if ($r.Dens) { "Override density: $($r.Dens)" } }
        } }
        Espera (Set-TelaSemRecorte $P) $true 'tirou'; Espera $script:Rec.Dens $c.Depois "densidade, partindo de [$($c.Antes)]"; if (-not $script:Rec.Mudou) { throw 'a densidade não mexeu: o SystemUI não releria o recorte' }
    }
}
Caso 'Android que não aceita a troca: devolve falso' { Espera (Set-TelaDoAparelho (Novo-Aparelho '800x1280' 213 $false) (Tela $tablet '960x600')) $false }

Caso 'aparelho aberto numa resolução escolhida: nela não há nada a trocar, e as outras valem, inclusive a de fábrica' {
    foreach ($a in $Cfg.Avds) { foreach ($painel in Get-TelasDoAparelho $a) {
        $P = Novo-Aparelho "$([Math]::Min($painel.Largura, $painel.Altura))x$([Math]::Max($painel.Largura, $painel.Altura))" $painel.Densidade
        Espera (Set-TelaDoAparelho $P $painel) $true "$($painel.Nome) nela mesma"; Espera $script:Ap.Trocas 0 "$($painel.Nome): trocas"
        foreach ($t in Get-TelasDoAparelho $a) { Espera (Set-TelaDoAparelho $P $t) $true "de $($painel.Nome) para $($t.Nome)" }
        Espera (Set-TelaDoAparelho $P $painel) $true "volta a $($painel.Nome)"; Espera "$($script:Ap.Tam)$($script:Ap.Dens)" '' "override de volta a $($painel.Nome)"
    } }
}

Write-Host "`nO aparelho aberto na resolução escolhida" -ForegroundColor Cyan
Caso 'o tablet abre na medida escolhida, sem mexer no de $Cfg' {
    foreach ($t in Get-TelasDoAparelho $tablet) { $n = Get-AvdNaTela $tablet $t; Espera "$($n.Largura)x$($n.Altura) $($n.Densidade) $($n.Nome) $($n.Chave)" "$($t.Nome) $($t.Densidade) $($tablet.Nome) Tablet" $t.Nome }
    Espera "$($tablet.Largura)x$($tablet.Altura) $($tablet.Densidade)" '1280x800 213' 'o de $Cfg'
}
Caso 'o celular abre sempre com o painel de fábrica (nas maiores a redução para a janela passaria do que o emulador faz bem)' {
    foreach ($t in Get-TelasDoAparelho $celular) { $n = Get-AvdNaTela $celular $t; Espera "$($n.Largura)x$($n.Altura) $($n.Densidade)" '720x1600 320' $t.Nome; Espera (Get-LadoDaJanela $null $n).Lado 0 'janela' }
}
foreach ($a in @($tablet)) {
    Caso "$($a.Chave): a moldura é a mesma em toda resolução, só ampliada, com a tela e os botões dentro dela" {
        $skin = Get-Skins @{ Raiz = "$repo\recursos" } | Where-Object { $_.Id -eq 'azul-informa' } | Select-Object -First 1; if (-not $skin) { throw 'não achei a skin azul-informa' }
        $b = New-MolduraDaSkin $skin $a; $b.Bitmap.Dispose()
        foreach ($t in Get-TelasDoAparelho $a) {
            $k = $t.Largura / $a.Largura; $r = New-MolduraDaSkin $skin (Get-AvdNaTela $a $t)
            try {
                Espera "$($r.TelaL)x$($r.TelaA)" $t.Nome 'tela'
                foreach ($par in @(@($r.TelaX, $b.TelaX), @($r.TelaY, $b.TelaY), @($r.Botoes[1].X, $b.Botoes[1].X), @($r.Botoes[1].Y, $b.Botoes[1].Y), @($r.Botoes[1].Tam, $b.Botoes[1].Tam))) { if ([Math]::Abs($par[0] - $par[1] * $k) -gt 1) { throw "$($t.Nome): $($par[0]) não é $($par[1]) x $k" } }
                if ($r.TelaX + $r.TelaL -gt $r.Bitmap.Width -or $r.TelaY + $r.TelaA -gt $r.Bitmap.Height) { throw "$($t.Nome): a tela sai da moldura" }
                Espera $r.Botoes.Count $b.Botoes.Count 'botões'; Espera $r.Bitmap.GetPixel(0, 0).A 0 'canto transparente'; Espera $r.Bitmap.GetPixel([int]($r.Bitmap.Width / 2), 1).A 255 'borda opaca'
            } finally { $r.Bitmap.Dispose() }
        }
    }
}

Caso 'tablet: a janela abre do mesmo tamanho em toda resolução, com e sem moldura, e nunca mostra menos de 62,5% dela' {
    $P = Get-Pastas (Novo-P).Home; New-Item -ItemType Directory -Force $P.Home | Out-Null; $skin = Get-Skins @{ Raiz = "$repo\recursos" } | Where-Object { $_.Id -eq 'preta' }
    Espera (Get-LadoDaJanela $null $tablet).Lado 0 'de fábrica quem decide é o emulador'; $m = Get-MargemSkin $skin 'Tablet'; $comMoldura = 0.75 * ($tablet.Largura + $m[0] + $m[2])
    foreach ($t in @(Get-TelasDoAparelho $tablet | Where-Object { -not $_.Padrao })) {
        $n = Get-AvdNaTela $tablet $t; $l = Get-LadoDaJanela $null $n; Espera "$($l.Lado) $($l.Minimo)" "960 $(0.625 * $t.Largura)" "$($t.Nome) sem moldura"
        $l = Get-LadoDaJanela (New-SkinDoEmulador $P $skin $n) $n; if ([Math]::Abs($l.Lado - $comMoldura) -gt 1) { throw "$($t.Nome) com moldura: $($l.Lado), e não $comMoldura" }
        if ([Math]::Abs($l.Minimo - 0.625 * $comMoldura / 0.75 * $t.Largura / $tablet.Largura) -gt 1) { throw "$($t.Nome) com moldura: mínimo $($l.Minimo)" }
    }
}

Write-Host "`nNo botão (sem esperar)" -ForegroundColor Cyan
# O "adb" aqui é um .cmd que responde o que o caso pedir.
function Novo-Adb([string]$Linhas) {
    $P = Novo-P; New-Item -ItemType Directory -Force $P.Home | Out-Null; $P.Adb = Join-Path $P.Home 'adb.cmd'
    [IO.File]::WriteAllText($P.Adb, "@echo off`r`n$Linhas`r`n", [Text.Encoding]::ASCII); $P
}
function Espera-Troca($Troca) { $ate = (Get-Date).AddSeconds(15); do { $r = Step-TrocaDeTela $Troca; if ($r) { return $r }; Start-Sleep -Milliseconds 50 } while ((Get-Date) -lt $ate); throw 'nunca terminou' }
Caso 'troca que deu certo' {
    $P = Novo-Adb "echo Physical size: 800x1280`r`necho Override size: 600x960`r`necho Physical density: 213`r`necho Override density: 160"
    $r = Espera-Troca (Start-TrocaDeTela $P (Tela $tablet '960x600')); Espera "$($r.Ok) $($r.Mensagem)" 'True 960x600'
}
Caso 'emulador fechado: falha com o motivo' {
    $r = Espera-Troca (Start-TrocaDeTela (Novo-Adb 'echo adb.exe: no devices/emulators found 1>&2') (Tela $tablet '960x600')); Espera $r.Ok $false; if ($r.Mensagem -notmatch 'não está aberto') { throw $r.Mensagem }
}
Caso 'Android que ficou como estava: falha' { Espera (Espera-Troca (Start-TrocaDeTela (Novo-Adb "echo Physical size: 800x1280`r`necho Physical density: 213") (Tela $tablet '960x600'))).Ok $false }
Caso 'aparelho que não responde: não prende o laço e desiste no limite' {
    $t = Start-TrocaDeTela (Novo-Adb 'ping -n 4 127.0.0.1 >nul') (Tela $tablet '960x600') 1
    $s = [Diagnostics.Stopwatch]::StartNew(); $r = Step-TrocaDeTela $t; if ($r) { throw 'respondeu antes da hora' }; if ($s.ElapsedMilliseconds -gt 200) { throw "a consulta levou $($s.ElapsedMilliseconds) ms" }
    $r = Espera-Troca $t; Espera $r.Ok $false; if ($r.Mensagem -notmatch 'não respondeu') { throw $r.Mensagem }
    Start-Sleep -Seconds 3          # o ping do .cmd termina sozinho; sem isto a pasta temporária não sai
}

Write-Host "`nNo resto do pacote" -ForegroundColor Cyan
$iniciar = [IO.File]::ReadAllText("$repo\scripts\Iniciar.ps1"); $instalar = [IO.File]::ReadAllText("$repo\scripts\Instalar.ps1")
Caso 'a escolha é reaplicada em toda abertura, depois do recorte (que mexe na densidade)' {
    $corte = $iniciar.IndexOf('(Set-TelaSemRecorte $P)'); $tela = $iniciar.IndexOf('Set-TelaDoAparelho $P (Get-TelaEscolhida $P $avd)'); $fim = $iniciar.IndexOf('if (-not $primeira) { Set-TelaCarregando')
    if ($corte -lt 0 -or $tela -lt $corte -or $fim -lt $tela) { throw "recorte=$corte tela=$tela fim=$fim" }
}
Caso 'a abertura monta moldura, medida e conserto do boot rápido com a resolução escolhida; Restaurar, com a de fábrica' {
    foreach ($s in 'New-SkinDoEmulador $P (Get-SkinEscolhida $P $Skin) $avdTela', 'Set-SkinNoAvd $P $avdTela $gerada', 'Repair-MedidaDoBootRapido $P $avdTela', 'Set-SkinNoAvd $P $avdTela $null') { if (-not $iniciar.Contains($s)) { throw "falta: $s" } }
    $pergunta = $iniciar.IndexOf('Restaurar apaga TUDO'); $monta = $iniciar.IndexOf('$avdTela = '); if ($pergunta -lt 0 -or $monta -lt $pergunta) { throw 'quem cancela o Restaurar perderia o boot rápido' }
    if ($iniciar -notmatch '\$avdTela = \$\(if \(\$Restaurar\) \{ \$avd \}') { throw 'o Restaurar não volta à de fábrica' }
}
Caso 'Restaurar esquece a escolha' {
    $wipe = $iniciar.IndexOf("'-wipe-data'"); $apaga = $iniciar.IndexOf("Save-TelaEscolhida `$P `$avd ''"); $marca = $iniciar.IndexOf('$marca = Join-Path')
    if ($wipe -lt 0 -or $apaga -lt $wipe -or $apaga -gt $marca) { throw "wipe=$wipe apaga=$apaga marca=$marca" }
}
Caso 'a barra recebe qual aparelho abriu' { if (-not $iniciar.Contains("'-Perfil', `$Perfil)")) { throw 'o Iniciar.ps1 não passa o -Perfil ao Barra.ps1' } }
Caso 'nenhum aparelho tem nome de Pixel com furo (o emulador ligaria o furo sozinho depois do boot)' {
    foreach ($a in $Cfg.Avds) { if ($a.Dispositivo -match '^pixel_(?!tablet$)') { throw "$($a.Chave) usa $($a.Dispositivo)" } }
}
Caso 'a instalação grava o nome também nos aparelhos que já existem' { if ($instalar -notmatch "'hw\.device\.name'\s+= \`$a\.Dispositivo") { throw 'o Instalar.ps1 não grava hw.device.name' } }

if (Test-Path $script:Pasta) { Remove-Item $script:Pasta -Recurse -Force -ErrorAction SilentlyContinue }
Write-Host ''
if ($script:Falhas) { Write-Host "$($script:Falhas) de $($script:Total) casos FALHARAM." -ForegroundColor Red; exit 1 }
Write-Host "Todos os $($script:Total) casos passaram." -ForegroundColor Green; exit 0
