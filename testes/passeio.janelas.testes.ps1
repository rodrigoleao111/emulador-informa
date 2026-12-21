# Testes das janelas do passeio (scripts\passeio-janelas.ps1): o balão e o anel. Olham o desenho (bitmap) e as áreas de clique sem precisar
# de emulador nem de mostrar nada na tela.
#   Uso:  powershell -NoProfile -ExecutionPolicy Bypass -STA -File testes\passeio.janelas.testes.ps1
# Sai com código 0 se tudo passou, 1 se algum caso falhou. Não vai no instalador.

$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
. "$repo\scripts\config.ps1"
. "$repo\scripts\apresentacao-logica.ps1"
. "$repo\scripts\passeio-logica.ps1"
. "$repo\scripts\passeio-janelas.ps1"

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

function Novo-Balao([double]$K, [string]$Titulo = 'Título', [string]$Texto = 'Um texto curto.', [bool]$Voltar = $true, [string]$Primario = 'Próximo') {
    $b = New-Object InForma.BalaoPasseio; $b.Escala = $K
    $b.Titulo = $Titulo; $b.Texto = $Texto; $b.Contador = '2 de 6'; $b.TemVoltar = $Voltar; $b.TextoPrimario = $Primario
    $b
}
# A caixa (em pixels do bitmap) dos pixels do azul do botão principal. Só a parte de baixo: o contador ("2 de 6") lá em cima também é azul.
function Caixa-Azul($Bmp) {
    $x0 = 99999; $y0 = 99999; $x1 = -1; $y1 = -1
    for ($y = [int]($Bmp.Height * 0.6); $y -lt $Bmp.Height; $y++) { for ($x = 0; $x -lt $Bmp.Width; $x++) {
        $c = $Bmp.GetPixel($x, $y)
        if ($c.A -eq 255 -and [Math]::Abs($c.R - 37) -lt 6 -and [Math]::Abs($c.G - 99) -lt 6 -and [Math]::Abs($c.B - 235) -lt 6) {
            if ($x -lt $x0) { $x0 = $x }; if ($y -lt $y0) { $y0 = $y }; if ($x -gt $x1) { $x1 = $x }; if ($y -gt $y1) { $y1 = $y } } } }
    @{ L = $x0; T = $y0; R = $x1; B = $y1 }
}
$textoMax = ('O aparelho guarda o estado ao fechar e a próxima abertura é bem mais rápida. ' * 4).Substring(0, 260).Trim()

try {
    Write-Host "`nO balão: tamanho e desenho" -ForegroundColor Cyan
    foreach ($k in 1.0, 1.25, 1.5, 2.0) {
        Caso "escala ${k}: o cartão cresce na proporção e o texto máximo (260) cabe" {
            $b = Novo-Balao $k 'Configurações do emulador' $textoMax
            try {
                $t = $b.Preparar()
                Perto $t.Width (340 * $k) 2 'largura'
                $curto = Novo-Balao $k; $tc = $curto.Preparar(); $curto.Dispose()
                if ($t.Height -le $tc.Height) { throw 'o texto longo não aumentou o cartão' }
                $b.Colocar(0, 0, 'topo', [int](60 * $k))
                $bmp = $b.Renderizar()
                try { Espera ($bmp.Height -eq $t.Height + 2 * [int](16 * $k)) $true 'bitmap = cartão + margens' } finally { $bmp.Dispose() }
            } finally { $b.Dispose() }
        }
    }
    Caso 'a margem em volta é transparente e o cartão é opaco (canto fora, meio dentro)' {
        $b = Novo-Balao 1.0; try {
            $t = $b.Preparar(); $b.Colocar(0, 0, 'nenhum', 0); $bmp = $b.Renderizar()
            try {
                Espera $bmp.GetPixel(0, 0).A 0 'canto do bitmap'
                Espera $bmp.GetPixel([int]($bmp.Width / 2), [int]($bmp.Height / 2)).A 255 'meio do cartão'
            } finally { $bmp.Dispose() }
        } finally { $b.Dispose() }
    }
    foreach ($lado in 'topo', 'base', 'esquerda', 'direita') {
        Caso "seta no lado '$lado': há ponta opaca para fora do cartão e só neste lado" {
            $b = Novo-Balao 1.0; try {
                $t = $b.Preparar(); $b.Colocar(0, 0, $lado, 100); $bmp = $b.Renderizar(); $m = 16
                try {
                    # a 8 px para fora de cada lado, na posição da seta, há pixel opaco só no lado da seta
                    $pontos = @{ topo = @(($m + 100), ($m - 8)); base = @(($m + 100), ($m + $t.Height + 8)); esquerda = @(($m - 8), ($m + 100)); direita = @(($m + $t.Width + 8), ($m + 100)) }
                    foreach ($l in $pontos.Keys) {
                        $a = $bmp.GetPixel($pontos[$l][0], $pontos[$l][1]).A
                        if ($l -eq $lado) { if ($a -lt 200) { throw "sem seta em '$l' (alfa $a)" } }
                        elseif ($a -gt 40) { throw "seta onde não devia: '$l' (alfa $a)" }
                    }
                } finally { $bmp.Dispose() }
            } finally { $b.Dispose() }
        }
    }
    Caso 'sem seta ("nenhum"): nenhum lado tem ponta' {
        $b = Novo-Balao 1.0; try {
            $t = $b.Preparar(); $b.Colocar(0, 0, 'nenhum', 0); $bmp = $b.Renderizar()
            try { foreach ($p in @(@(116, 8), @(116, ($t.Height + 24)), @(8, 116), @(($t.Width + 24), 116))) { if ($bmp.GetPixel($p[0], $p[1]).A -gt 40) { throw "ponta em $($p -join ',')" } } } finally { $bmp.Dispose() }
        } finally { $b.Dispose() }
    }

    Write-Host "`nO balão: cliques" -ForegroundColor Cyan
    foreach ($k in 1.0, 1.5) {
        Caso "escala ${k}: Próximo, Voltar e Pular respondem onde estão desenhados, e só lá" {
            $b = Novo-Balao $k; try {
                $t = $b.Preparar(); $b.Colocar(0, 0, 'nenhum', 0); $bmp = $b.Renderizar(); $m = [int](16 * $k)
                try {
                    $az = Caixa-Azul $bmp
                    if ($az.R -lt 0) { throw 'não achei o botão azul no desenho' }
                    $cx = [int](($az.L + $az.R) / 2) - $m; $cy = [int](($az.T + $az.B) / 2) - $m
                    Espera $b.Acerto($cx, $cy) 'proximo' 'centro do Próximo'
                    Espera $b.Acerto($cx, $cy - [int](40 * $k)) '' 'acima do Próximo (no texto)'
                    # Voltar fica à esquerda do principal, na mesma linha
                    Espera $b.Acerto($az.L - $m - [int](40 * $k), $cy) 'voltar' 'centro do Voltar'
                    # Pular: no canto esquerdo da mesma linha
                    Espera $b.Acerto([int](18 * $k + 12 * $k), $cy) 'pular' 'Pular'
                    Espera $b.Acerto([int](112 * $k), $cy) '' 'vão entre Pular e Voltar'
                } finally { $bmp.Dispose() }
            } finally { $b.Dispose() }
        }
    }
    Caso 'sem Voltar (primeiro passo): a área dele não responde' {
        $b = Novo-Balao 1.0 'T' 'x' $false; try {
            [void]$b.Preparar(); $b.Colocar(0, 0, 'nenhum', 0); $bmp = $b.Renderizar()
            try { $az = Caixa-Azul $bmp; $cy = [int](($az.T + $az.B) / 2) - 16; Espera $b.Acerto($az.L - 16 - 40, $cy) '' 'onde seria o Voltar' } finally { $bmp.Dispose() }
        } finally { $b.Dispose() }
    }
    Caso 'os eventos: cada clique dispara um só evento, o certo' {
        $b = Novo-Balao 1.0; try {
            $script:Ev = New-Object Collections.ArrayList
            $b.Add_Proximo({ [void]$script:Ev.Add('proximo') }); $b.Add_Voltar({ [void]$script:Ev.Add('voltar') }); $b.Add_Pular({ [void]$script:Ev.Add('pular') })
            [void]$b.Preparar(); $b.Colocar(0, 0, 'nenhum', 0); $bmp = $b.Renderizar()
            try {
                $az = Caixa-Azul $bmp; $cy = [int](($az.T + $az.B) / 2) - 16
                $b.Clicar([int](($az.L + $az.R) / 2) - 16, $cy)
                $b.Clicar($az.L - 16 - 40, $cy)
                $b.Clicar(30, $cy)
                $b.Clicar(150, 20)             # no texto: nada
                Espera @($script:Ev) 'proximo,voltar,pular' 'eventos'
            } finally { $bmp.Dispose() }
        } finally { $b.Dispose() }
    }
    Caso 'o botão principal acompanha o texto (Concluir mede e cabe)' {
        $b = Novo-Balao 1.0 'T' 'x' $true 'Concluir'; try {
            $t = $b.Preparar(); $b.Colocar(0, 0, 'nenhum', 0); $bmp = $b.Renderizar()
            try { $az = Caixa-Azul $bmp; if ($az.R - $az.L -lt 80) { throw "botão estreito: $($az.R - $az.L)" }; if ($az.R - 16 -gt $t.Width) { throw 'botão passou do cartão' } } finally { $bmp.Dispose() }
        } finally { $b.Dispose() }
    }

    Write-Host "`nO balão com o passos.json de verdade" -ForegroundColor Cyan
    $todos = Get-PassosDaApresentacao @{ Raiz = "$repo\recursos"; Home = $env:TEMP }
    $baloes = @($todos | Where-Object { $_.Tipo -eq 'balao' })
    foreach ($k in 1.0, 1.5, 2.0) {
        Caso "escala ${k}: os $($baloes.Count) balões renderizam com título, texto e botões dentro do cartão" {
            $b = New-Object InForma.BalaoPasseio; $b.Escala = $k
            try {
                for ($i = 0; $i -lt $baloes.Count; $i++) {
                    $b.Titulo = $baloes[$i].Titulo; $b.Texto = $baloes[$i].Texto; $b.Contador = "$($i + 1) de $($baloes.Count)"; $b.TemVoltar = ($i -gt 0)
                    $b.TextoPrimario = $(if ($i -eq $baloes.Count - 1) { 'Concluir' } else { 'Próximo' })
                    $t = $b.Preparar(); $b.Colocar(0, 0, 'topo', [int](60 * $k)); $bmp = $b.Renderizar()
                    try {
                        $az = Caixa-Azul $bmp; $m = [int](16 * $k)
                        if ($az.R -lt 0) { throw "balão $($baloes[$i].Id): sem botão azul" }
                        if ($az.B -gt $m + $t.Height - 4 -or $az.R -gt $m + $t.Width) { throw "balão $($baloes[$i].Id): botão fora do cartão" }
                    } finally { $bmp.Dispose() }
                }
            } finally { $b.Dispose() }
        }
    }

    Write-Host "`nO anel" -ForegroundColor Cyan
    Caso 'o anel contorna o alvo, o miolo é transparente e fica longe das bordas do bitmap' {
        $a = New-Object InForma.AnelPasseio; $a.Escala = 1.0
        try {
            $a.Definir((New-Object Drawing.Rectangle 500, 300, 40, 40), $false)
            $origem = New-Object Drawing.Point; $bmp = $a.Renderizar([ref]$origem)
            try {
                # o alvo, dentro do bitmap, começa em (-origem + 500, ...)
                $ax = 500 - $origem.X; $ay = 300 - $origem.Y
                Espera $bmp.GetPixel($ax + 20, $ay + 20).A 0 'miolo do anel (o botão aparece por baixo)'
                $ring = 0; for ($x = 0; $x -lt $bmp.Width; $x++) { if ($bmp.GetPixel($x, $ay + 20).A -gt 100) { $ring++ } }
                if ($ring -lt 2) { throw 'não há contorno na linha do meio' }
                Espera $bmp.GetPixel(0, 0).A 0 'canto do bitmap'
                if ($origem.X -ge 500 -or $origem.Y -ge 300) { throw 'o bitmap não envolve o alvo' }
            } finally { $bmp.Dispose() }
        } finally { $a.Dispose() }
    }
    Caso 'o anel deixa o mouse passar (WS_EX_TRANSPARENT) e o balão não' {
        $a = New-Object InForma.AnelPasseio; $b = New-Object InForma.BalaoPasseio
        try {
            $ex = { param($f) $f.GetType().GetProperty('CreateParams', [Reflection.BindingFlags]'NonPublic,Instance').GetValue($f).ExStyle }
            if (((& $ex $a) -band 0x20) -eq 0) { throw 'o anel intercepta o mouse' }
            if (((& $ex $b) -band 0x20) -ne 0) { throw 'o balão deixa o mouse passar' }
            if (((& $ex $b) -band 0x08000000) -eq 0) { throw 'o balão rouba o foco (falta NOACTIVATE)' }
        } finally { $a.Dispose(); $b.Dispose() }
    }
}
finally { }

Write-Host ""
if ($script:Falhas) { Write-Host "$($script:Falhas) de $($script:Total) casos FALHARAM." -ForegroundColor Red; exit 1 }
Write-Host "Todos os $($script:Total) casos passaram." -ForegroundColor Green
exit 0
