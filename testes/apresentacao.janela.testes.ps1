# Testes da janela da apresentação (scripts\apresentacao-janela.ps1): se o texto cabe em qualquer zoom e tela, se o teclado e os botões
# levam à página e ao resultado certos. Abre a janela de verdade (rápido, some sozinha), mas sem emulador e sem tocar na instalação.
#   Uso:  powershell -NoProfile -ExecutionPolicy Bypass -STA -File testes\apresentacao.janela.testes.ps1
# O caso do clique real move o mouse por um instante (e o devolve): não mexa nele durante a execução.
# Sai com código 0 se tudo passou, 1 se algum caso falhou. Não vai no instalador.

$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type -Namespace InForma -Name TesteWin -MemberDefinition '
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] public static extern void mouse_event(uint flags, uint dx, uint dy, uint data, UIntPtr extra);'
[void][InForma.TesteWin]::SetProcessDPIAware()
[Windows.Forms.Application]::EnableVisualStyles()

. "$repo\scripts\config.ps1"
. "$repo\scripts\lib.ps1"
. "$repo\scripts\apresentacao-logica.ps1"
. "$repo\scripts\apresentacao-janela.ps1"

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

$tmp = Join-Path ([IO.Path]::GetTempPath()) ("informa-teste-janela-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
$script:Conta = 0
function Nova-Pasta { $script:Conta++; $h = Join-Path $tmp "home$($script:Conta)"; New-Item -ItemType Directory -Force $h | Out-Null; @{ Raiz = (Join-Path $repo 'recursos'); Home = $h } }

# O conteúdo de verdade, na versão em que ele foi escrito: a maior entre a do config.ps1 e a maior "desde" do arquivo.
$passosReais = Get-PassosDaApresentacao (Nova-Pasta)
$maior = @(@($passosReais) | ForEach-Object { $_.Desde } | Sort-Object)[-1]
$inst = $(if ($maior -gt [version]$Cfg.Versao) { $maior } else { [version]$Cfg.Versao })
function Plano-Real([string]$Modo) {
    $P = Nova-Pasta
    if ($Modo -eq 'Novidades') { [void](Save-EstadoApresentacao $P ([version]'1.2.0') @()) }
    @{ P = $P; Plano = (Get-PlanoDaApresentacao $P $inst) }
}
function Passo([string]$Id, [string]$Tipo, [string]$Titulo, [string]$Texto, [int]$I) {
    @{ Indice = $I; Id = $Id; Desde = $inst; Tipo = $Tipo; Alvo = $(if ($Tipo -eq 'balao') { 'btn-girar' } else { '' }); Titulo = $Titulo; Texto = $Texto }
}
function Plano-Sintetico($Passos) { $P = Nova-Pasta; @{ P = $P; Plano = (Get-PlanoDaApresentacao $P $inst $Passos) } }

# Roda a janela de verdade; $Acoes recebe (form, estado) com a janela já na tela, e a janela é fechada no fim se o bloco não fechou.
$script:Acoes = $null; $script:ErroAcoes = $null
$script:AoMostrarTeste = {
    param($f, $ap)
    try { & $script:Acoes $f $ap } catch { $script:ErroAcoes = $_.Exception.Message }
    finally { if (-not $ap.Terminou) { $ap.Form.Close() } }
}
function Roda($Cenario, [scriptblock]$Acoes, [double]$Escala = 0) {
    $script:Acoes = $Acoes; $script:ErroAcoes = $null
    $op = @{ AoMostrar = $script:AoMostrarTeste }
    if ($Escala -gt 0) { $op.Escala = $Escala }
    $r = Show-JanelaDaApresentacao $Cenario.P $Cenario.Plano $inst $op
    if ($script:ErroAcoes) { throw "erro dentro da janela: $($script:ErroAcoes)" }
    $r
}
function Captura($Cenario, [double]$Escala) {
    $pasta = Join-Path $tmp ("cap" + [guid]::NewGuid().ToString('N').Substring(0, 6))
    $op = @{ CapturarEm = $pasta }; if ($Escala -gt 0) { $op.Escala = $Escala }
    Show-JanelaDaApresentacao $Cenario.P $Cenario.Plano $inst $op
}
function Tecla($f, [Windows.Forms.Keys]$K) {
    $ea = [Windows.Forms.KeyEventArgs]::new($K)
    [Windows.Forms.Control].GetMethod('OnKeyDown', [Reflection.BindingFlags]'NonPublic,Instance').Invoke($f, [object[]]@($ea)) | Out-Null
    [Windows.Forms.Application]::DoEvents()
}
# Os botões da janela não são selecionáveis (de propósito), e PerformClick não age em controle que não pode ser selecionado: dispara o OnClick.
function Clica($Controle) {
    [Windows.Forms.Control].GetMethod('OnClick', [Reflection.BindingFlags]'NonPublic,Instance').Invoke($Controle, [object[]]@([EventArgs]::Empty)) | Out-Null
    [Windows.Forms.Application]::DoEvents()
}
function ClicaReal($Controle) {
    $antes = [Windows.Forms.Cursor]::Position
    try {
        $c = $Controle.PointToScreen((New-Object Drawing.Point ([int]($Controle.Width / 2)), ([int]($Controle.Height / 2))))
        [Windows.Forms.Cursor]::Position = $c; Start-Sleep -Milliseconds 200
        [InForma.TesteWin]::mouse_event(0x0002, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 80
        [InForma.TesteWin]::mouse_event(0x0004, 0, 0, 0, [UIntPtr]::Zero)
        1..6 | ForEach-Object { Start-Sleep -Milliseconds 60; [Windows.Forms.Application]::DoEvents() }
    } finally { [Windows.Forms.Cursor]::Position = $antes }
}

try {
    $completa = Plano-Real 'Completa'; $novidades = Plano-Real 'Novidades'
    $nCompleta = @((Get-PaginasDaApresentacao $completa.Plano $inst).Paginas).Count

    Write-Host "`nO texto cabe (qualquer zoom)" -ForegroundColor Cyan
    foreach ($esc in 1.0, 1.25, 1.5, 1.75, 2.0) {
        foreach ($modo in 'Completa', 'Novidades') {
            Caso "conteúdo real, $modo, zoom $([int]($esc * 100))%: nenhum texto cortado" {
                $c = $(if ($modo -eq 'Completa') { $completa } else { $novidades })
                $r = Captura $c $esc
                Espera $r.Resultado 'Capturada' 'resultado'
                if ($r.Problemas.Count) { throw ($r.Problemas -join "`n         ") }
            }
        }
    }
    Caso 'texto no tamanho máximo do lint (título 48, texto 260): cabe' {
        $tit = ('Configurações do emulador ' * 3).Substring(0, 48).Trim()
        $txt = ('O aparelho guarda o estado ao fechar e a próxima abertura é bem mais rápida. ' * 4).Substring(0, 260).Trim()
        $c = Plano-Sintetico @((Passo 'a' 'janela' $tit $txt 0), (Passo 'b' 'janela' 'Curto' 'Curto.' 1), (Passo 'c' 'balao' 'Balão' 'Texto.' 2))
        foreach ($esc in 1.0, 1.5, 2.0) { $r = Captura $c $esc; if ($r.Problemas.Count) { throw "zoom ${esc}: " + ($r.Problemas -join '; ') } }
    }
    Caso 'resumo com 10 novidades (7 linhas) cabe' {
        $dez = @(1..10 | ForEach-Object { Passo "p$_" 'janela' "Novidade número $_ do emulador" 'Texto.' $_ })
        $P = Nova-Pasta; [void](Save-EstadoApresentacao $P ([version]'1.2.0') @())
        $c = @{ P = $P; Plano = (Get-PlanoDaApresentacao $P $inst $dez) }
        Espera $c.Plano.Modo 'Novidades' 'modo'
        foreach ($esc in 1.0, 2.0) { $r = Captura $c $esc; if ($r.Problemas.Count) { throw "zoom ${esc}: " + ($r.Problemas -join '; ') } }
    }
    Caso 'o detector de texto cortado funciona (título absurdo é acusado)' {
        $c = Plano-Sintetico @((Passo 'a' 'janela' (('WWWWW ' * 8).Trim()) 'Texto.' 0))
        $r = Captura $c 1.0
        if ($r.Problemas.Count -eq 0) { throw 'o detector não acusou um título de 3 linhas' }
    }

    Write-Host "`nA janela cabe na tela" -ForegroundColor Cyan
    # (largura, altura, zoom%) de telas comuns de notebook e desktop; desconta ~48 px da barra de tarefas e a barra de título que a emulação não escala.
    foreach ($tela in @(@(1366, 768, 100), @(1366, 768, 125), @(1366, 768, 150), @(1280, 720, 125), @(1280, 720, 150), @(1536, 864, 125), @(1920, 1080, 100), @(1920, 1080, 125), @(1920, 1080, 150), @(1920, 1080, 200))) {
        $w, $h, $z = $tela; $k = $z / 100.0
        Caso "tela ${w}x${h} a ${z}%" {
            $r = Captura $completa $k
            $larg = $r.Janela.Largura; $alt = $r.Janela.Altura + 31 * ($k - 1)
            if ($larg -gt $w) { throw "a janela tem $larg px de largura e a tela, $w" }
            if ($alt -gt $h - 48 * $k) { throw "a janela precisa de $([int]$alt) px de altura e a tela tem $([int]($h - 48 * $k)) livres" }
        }
    }

    Write-Host "`nTeclado" -ForegroundColor Cyan
    Caso 'Enter, seta para a direita e Espaço avançam; seta para a esquerda e Backspace voltam' {
        $script:V = @{}
        $r = Roda $completa {
            param($f, $ap)
            Tecla $f 'Return'; $script:V.a = $ap.Atual
            Tecla $f 'Right'; $script:V.b = $ap.Atual
            Tecla $f 'Left'; $script:V.c = $ap.Atual
            Tecla $f 'Back'; $script:V.d = $ap.Atual
            Tecla $f 'Left'; $script:V.e = $ap.Atual
            Tecla $f 'Space'; $script:V.f = $ap.Atual
        }
        Espera "$($script:V.a)$($script:V.b)$($script:V.c)$($script:V.d)$($script:V.e)$($script:V.f)" '121001' 'sequência de páginas'
        Espera $r.Resultado 'Fechada' 'fechada pelo teste'
    }
    Caso 'Esc pula' {
        $r = Roda $completa { param($f, $ap) Tecla $f 'Escape' }
        Espera $r.Resultado 'Pulada' 'resultado'
    }
    Caso 'Enter até o fim e na última (Mostrar os botões) devolve Passeio' {
        $r = Roda $completa { param($f, $ap) 1..($ap.Paginas.Count) | ForEach-Object { Tecla $f 'Return' } }
        Espera $r.Resultado 'Passeio' 'resultado'; Espera $r.Ultima ($nCompleta - 1) 'página em que terminou'
    }
    Caso 'uma tecla só age uma vez (Enter não avança duas páginas)' {
        $script:V = @{}
        [void](Roda $completa { param($f, $ap) Tecla $f 'Return'; $script:V.p = $ap.Atual })
        Espera $script:V.p 1 'página'
    }
    Caso 'Enter, Left e Esc em teclas que não são da janela: ignoradas (outra tecla não faz nada)' {
        $script:V = @{}
        [void](Roda $completa { param($f, $ap) Tecla $f 'A'; Tecla $f 'Tab'; $script:V.p = $ap.Atual })
        Espera $script:V.p 0 'página'
    }

    Write-Host "`nBotões" -ForegroundColor Cyan
    Caso 'primeira página: sem Voltar, com Pular e Próximo' {
        $script:V = @{}
        [void](Roda $completa { param($f, $ap) $script:V.volta = $ap.BtnVoltar.Visible; $script:V.pular = $ap.Pular.Visible; $script:V.prim = $ap.BtnPrim.Text; $script:V.sec = $ap.BtnSec.Visible })
        Espera "$($script:V.volta)|$($script:V.pular)|$($script:V.prim)|$($script:V.sec)" 'False|True|Próximo|False' 'botões'
    }
    Caso 'última página (com balões): Voltar, Agora não e Mostrar os botões; sem Pular' {
        $script:V = @{}
        [void](Roda $completa { param($f, $ap) 1..($ap.Paginas.Count - 1) | ForEach-Object { Tecla $f 'Right' }; $script:V.volta = $ap.BtnVoltar.Visible; $script:V.pular = $ap.Pular.Visible; $script:V.prim = $ap.BtnPrim.Text; $script:V.sec = $ap.BtnSec.Text; $script:V.secv = $ap.BtnSec.Visible })
        Espera "$($script:V.volta)|$($script:V.pular)|$($script:V.prim)|$($script:V.sec)|$($script:V.secv)" 'True|False|Mostrar os botões|Agora não|True' 'botões'
    }
    Caso 'Agora não: Concluida' {
        $r = Roda $completa { param($f, $ap) 1..($ap.Paginas.Count - 1) | ForEach-Object { Tecla $f 'Right' }; Clica $ap.BtnSec }
        Espera $r.Resultado 'Concluida' 'resultado'
    }
    Caso 'Pular: Pulada, na página em que estava' {
                $r = Roda $completa { param($f, $ap) Tecla $f 'Right'; Clica $ap.Pular }
        Espera $r.Resultado 'Pulada' 'resultado'; Espera $r.Ultima 1 'página'
    }
    Caso 'Voltar e Próximo pelos botões' {
        $script:V = @{}
        [void](Roda $completa { param($f, $ap) Clica $ap.BtnPrim; $script:V.a = $ap.Atual; Clica $ap.BtnPrim; $script:V.b = $ap.Atual; Clica $ap.BtnVoltar; $script:V.c = $ap.Atual })
        Espera "$($script:V.a)$($script:V.b)$($script:V.c)" '121' 'páginas'
    }
    Caso 'os botões não pegam o foco do teclado (CanSelect falso)' {
        $script:V = @{}
        [void](Roda $completa { param($f, $ap) $script:V.s = @($ap.BtnPrim.CanSelect, $ap.BtnSec.CanSelect, $ap.BtnVoltar.CanSelect) -join ',' })
        Espera $script:V.s 'False,False,False' 'CanSelect'
    }
    Caso 'sem balões: a última página oferece Concluir e devolve Concluida' {
        $c = Plano-Sintetico @((Passo 'a' 'janela' 'Um' 'Texto.' 0), (Passo 'b' 'janela' 'Dois' 'Texto.' 1))
        $script:V = @{}
        $r = Roda $c { param($f, $ap) Tecla $f 'Right'; $script:V.prim = $ap.BtnPrim.Text; $script:V.sec = $ap.BtnSec.Visible; Tecla $f 'Return' }
        Espera "$($script:V.prim)|$($script:V.sec)" 'Concluir|False' 'botões da última'
        Espera $r.Resultado 'Concluida' 'resultado'
    }
    Caso 'fechar pelo X: Fechada' {
        $r = Roda $completa { param($f, $ap) $f.Close() }
        Espera $r.Resultado 'Fechada' 'resultado'
    }
    Caso 'o botão principal e os outros não se sobrepõem em nenhum zoom' {
        foreach ($esc in 1.0, 1.5, 2.0) {
            $script:V = @{}
            [void](Roda $completa { param($f, $ap) 1..($ap.Paginas.Count - 1) | ForEach-Object { Tecla $f 'Right' }; $script:V.p = $ap.BtnPrim.Bounds; $script:V.s = $ap.BtnSec.Bounds; $script:V.v = $ap.BtnVoltar.Bounds; $script:V.l = $f.ClientSize.Width } $esc)
            if ($script:V.v.IntersectsWith($script:V.s) -or $script:V.s.IntersectsWith($script:V.p) -or $script:V.v.IntersectsWith($script:V.p)) { throw "botões sobrepostos no zoom ${esc}" }
            if ($script:V.v.Left -lt 0 -or $script:V.p.Right -gt $script:V.l) { throw "botão fora da janela no zoom ${esc}" }
        }
    }
    Caso 'clique real do mouse em Próximo e em Pular' {
        $script:V = @{}
        $r = Roda $completa {
            param($f, $ap)
            $f.Activate(); [Windows.Forms.Application]::DoEvents()
            ClicaReal $ap.BtnPrim; $script:V.a = $ap.Atual
            ClicaReal $ap.Pular
        }
        Espera $script:V.a 1 'página depois do clique em Próximo'; Espera $r.Resultado 'Pulada' 'resultado do clique em Pular'
    }

    Write-Host "`nO vídeo de uma página" -ForegroundColor Cyan
    # $PastaDoVideo vazia = a de verdade. Start-Process é trocado para o teste não abrir o navegador.
    $script:Abriu = @()
    function Start-Process([string]$Endereco) { $script:Abriu += $Endereco }
    function Plano-ComVideo { $c = Plano-Sintetico @((Passo 'a' 'janela' 'Um' 'Texto.' 0), (Passo 'b' 'janela' 'Dois' ('Texto ao lado da imagem. ' * 5) 1)); $c.Plano.Janelas[1].Video = 'botoes'; $c }
    function Roda-Video([hashtable]$Video, [string]$Pasta = '') {
        $script:V = @{}; $script:Abriu = @(); $script:PastaDoVideo = $Pasta; $script:OpVideo = $Video
        $r = Roda (Plano-ComVideo) {
            param($f, $ap)
            Tecla $f 'Right'; if ($script:PastaDoVideo) { $ap.PastaDosVideos = $script:PastaDoVideo }
            $ap.OpcoesDoVideo = $script:OpVideo; Clica $ap.Miniatura; $script:V.pagina = $ap.Atual; $script:V.fim = $script:Vd.Resultado; $script:V.livre = -not $ap.NoVideo
        }
    }
    Caso 'a imagem só aparece na página que tem vídeo, ao lado do texto, em qualquer zoom' {
        foreach ($esc in 1.0, 1.5, 2.0) {
            $script:V = @{}
            [void](Roda (Plano-ComVideo) { param($f, $ap) $script:V.a = $ap.Miniatura.Visible; Tecla $f 'Right'; $script:V.b = $ap.Miniatura.Visible; $script:V.m = $ap.Miniatura.Bounds; $script:V.t = $ap.Corpo.Bounds; $script:V.p = $ap.Pontos.Bounds; $script:V.i = $ap.Miniatura.Image.Size; Tecla $f 'Left'; $script:V.c = $ap.Miniatura.Visible; $script:V.l = $ap.Corpo.Width / $ap.K } $esc)
            Espera "$($script:V.a)|$($script:V.b)|$($script:V.c)" 'False|True|False' "à vista (zoom $esc)"
            if ($script:V.m.IntersectsWith($script:V.t) -or $script:V.m.IntersectsWith($script:V.p)) { throw "a imagem cobre o texto ou os pontinhos no zoom $esc" }
            Espera $script:V.i $script:V.m.Size 'tamanho da imagem'; Espera ([int]$script:V.l) 496 'largura do texto de volta'
        }
    }
    Caso 'o vídeo de verdade toca, com som, e a janela dele se fecha no fim, na mesma página' {
        Roda-Video @{ Mudo = $true; De = 36; AoMostrar = { param($vd) $script:V.med = "$($vd.Midia.NaturalVideoWidth)x$($vd.Midia.NaturalVideoHeight)"; $script:V.som = $vd.Midia.HasAudio; $script:V.dur = [int]$vd.Midia.NaturalDuration.TimeSpan.TotalSeconds } }
        Espera "$($script:V.fim)|$($script:V.med)|$($script:V.som)|$($script:V.dur)|$($script:V.pagina)|$($script:V.livre)" 'Terminou|1280x720|True|38|1|True' 'vídeo'
        Espera $script:Abriu.Count 0 'navegador'
    }
    Caso 'o clique pausa e continua; fechar no meio volta para a apresentação' {
        Roda-Video @{ Mudo = $true; AoMostrar = { param($vd) Switch-PausaDoVideo; $script:V.p1 = "$($vd.Pausado),$($vd.Simbolo.Visibility)"; Switch-PausaDoVideo; $script:V.p2 = "$($vd.Pausado),$($vd.Simbolo.Visibility)"; $vd.Janela.Close() } }
        Espera "$($script:V.p1)|$($script:V.p2)|$($script:V.fim)|$($script:V.pagina)" 'True,Visible|False,Collapsed|Fechado|1' 'pausa'; Espera $script:Abriu.Count 0 'navegador'
    }
    Caso 'vídeo que não toca (arquivo ausente ou estragado): abre o do site' {
        $pv = Join-Path $tmp 'video-ruim'; New-Item -ItemType Directory -Force $pv | Out-Null
        foreach ($caso in 'ausente', 'estragado') {
            if ($caso -eq 'estragado') { [IO.File]::WriteAllBytes("$pv\botoes.mp4", (New-Object byte[] 5000)) }
            Roda-Video @{ Mudo = $true } $pv
            Espera ($script:Abriu -join ',') "$($Cfg.SiteUrl)/videos/botoes.mp4" "endereço ($caso)"; Espera $script:V.livre $true 'a imagem continua clicável'
        }
    }
    Remove-Item Function:\Start-Process

    Write-Host "`nSem nada a mostrar" -ForegroundColor Cyan
    Caso 'plano Nenhuma: nenhuma janela, resultado Nenhuma' {
        $P = Nova-Pasta; [void](Save-EstadoApresentacao $P $inst @())
        $r = Show-JanelaDaApresentacao $P (Get-PlanoDaApresentacao $P $inst) $inst @{}
        Espera $r.Resultado 'Nenhuma' 'resultado'
    }
}
finally { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }

Write-Host ""
if ($script:Falhas) { Write-Host "$($script:Falhas) de $($script:Total) casos FALHARAM." -ForegroundColor Red; exit 1 }
Write-Host "Todos os $($script:Total) casos passaram." -ForegroundColor Green
exit 0
