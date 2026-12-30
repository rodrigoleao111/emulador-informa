# Teste do toque no emulador de verdade: em cada resolução, com o aparelho deitado e em pé, o toque cai onde se clica? E o aparelho está
# mesmo sem o furo da câmera?
#   Uso:  powershell -NoProfile -ExecutionPolicy Bypass -STA -File testes\toque.testes.ps1 -Raiz <pasta da instalação> [-Telas 1600x1000,...] [-TelaCheia] [-Saida <pasta>]
#
# Precisa do emulador aberto (só um) e MEXE NO MOUSE: não use o computador enquanto ele roda (de um minuto a um minuto e meio com tudo; -Telas roda só algumas). Abre as Configurações do
# Android, para ter fundo claro, e no fim devolve a resolução, o tamanho da exibição, a orientação e o ajuste de desenvolvedor que encontrou.
#
# Como: troca a resolução pelo botão da barra e pela lista, com o mouse, e confere que o Android trocou e que a escolha foi guardada. Depois
# liga a "localização do ponteiro" do Android, que desenha uma cruz onde ele recebeu o toque; aperta o botão do mouse de verdade em
# cinco pontos da janela e, com ele apertado, confere duas coisas:
#   - na janela: a cruz passa por baixo do ponteiro (fotografa a janela; não depende de conta nenhuma);
#   - no Android: a posição recebida é a do ponto clicado, na resolução escolhida (procura a cruz no print).
# Com -TelaCheia faz tudo isso em tela cheia: entra pelo botão, confere que outro programa passa à frente e que o emulador volta a cobrir a barra
# de tarefas, confere em cada caso que a moldura (sem ela, a tela do Android) ocupa o monitor, clica nos botões de ação da moldura, e no fim sai
# pelo botão (com o mouse no topo, para ele aparecer) e confere que a janela voltou para onde estava.
# O limite é de 4 px da janela: até 3 são do próprio emulador, que desenha a tela um nada mais larga que o espaço dela (também na resolução
# padrão). Esse desvio cresce com a janela (em pé, 3,0 px com 1083 px de altura e 4,0 com 1320), por isso na foto da janela em tela cheia o
# limite é 5; no Android continua 4. Sai com código 0 se tudo passou, 1 se algum caso falhou. Não vai no instalador.
param(
    [Parameter(Mandatory)][string]$Raiz,
    [string[]]$Telas = @(),
    [switch]$TelaCheia,
    [string]$Saida = '',
    [switch]$Detalhes
)
$ErrorActionPreference = 'Stop'
if ($Detalhes) { $VerbosePreference = 'Continue' }
$repo = Split-Path $PSScriptRoot -Parent
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
. "$repo\scripts\config.ps1"
. "$repo\scripts\lib.ps1"
. "$repo\scripts\resolucao-logica.ps1"
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices; using System.Text;
public static class Toque {
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
    delegate bool CB(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] static extern bool EnumWindows(CB cb, IntPtr l);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] static extern bool GetClientRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] static extern bool ClientToScreen(IntPtr h, ref Point p);
    // A área de dentro da janela (sem a barra de título e as bordas), em coordenadas da tela.
    public static RECT Dentro(IntPtr h) { RECT r; GetClientRect(h, out r); Point p = new Point(0, 0); ClientToScreen(h, ref p); r.R += p.X; r.B += p.Y; r.L = p.X; r.T = p.Y; return r; }
    [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr c);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] static extern void mouse_event(uint f, int x, int y, uint d, IntPtr e);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr a, int x, int y, int cx, int cy, uint f);
    [DllImport("user32.dll")] static extern IntPtr WindowFromPoint(Point p);
    // A janela (a de fora) que está naquele ponto da tela.
    public static IntPtr Em(int x, int y) { return GetAncestor(WindowFromPoint(new Point(x, y)), 2); }
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] static extern void keybd_event(byte k, byte s, uint f, IntPtr e);
    // Passa a janela para o primeiro plano. O Windows só deixa quem recebeu a última entrada: daí a tecla antes, uma que não existe.
    public static void Ativar(IntPtr h) { keybd_event(0xE8, 0, 0, IntPtr.Zero); keybd_event(0xE8, 0, 2, IntPtr.Zero); SetForegroundWindow(h); }
    [DllImport("user32.dll")] static extern IntPtr GetAncestor(IntPtr h, uint f);
    public static string Titulo(IntPtr h) { StringBuilder s = new StringBuilder(256); GetWindowText(h, s, 256); return s.ToString(); }
    public static IntPtr Janela(string avd) {
        IntPtr r = IntPtr.Zero;
        EnumWindows(delegate (IntPtr h, IntPtr l) { StringBuilder s = new StringBuilder(256); GetWindowText(h, s, 256); if (IsWindowVisible(h) && s.ToString().StartsWith("Android Emulator - " + avd + ":")) r = h; return true; }, IntPtr.Zero);
        return r;
    }
    [DllImport("user32.dll")] static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
    public static void Mover(IntPtr h, int x, int y) { SetWindowPos(h, IntPtr.Zero, x, y, 0, 0, 0x0015); }      // NOSIZE | NOZORDER | NOACTIVATE
    public static void Fechar(IntPtr h) { PostMessage(h, 0x0010, IntPtr.Zero, IntPtr.Zero); }
    // Uma janela visível qualquer, pelo título exato (o botão de resolução tem como título a resolução que mostra).
    public static IntPtr PorTitulo(string titulo) {
        IntPtr r = IntPtr.Zero;
        EnumWindows(delegate (IntPtr h, IntPtr l) { StringBuilder s = new StringBuilder(256); GetWindowText(h, s, 256); if (IsWindowVisible(h) && s.ToString() == titulo) r = h; return true; }, IntPtr.Zero);
        return r;
    }
    public static void NaFrente(IntPtr h, bool sim) { SetWindowPos(h, (IntPtr)(sim ? -1 : -2), 0, 0, 0, 0, 0x0013); }
    public static bool EstaSob(IntPtr h, int x, int y) { return GetAncestor(WindowFromPoint(new Point(x, y)), 2) == h; }
    public static void Botao(bool apertar) { mouse_event(apertar ? 2u : 4u, 0, 0, 0, IntPtr.Zero); }

    // Onde estão as linhas da cruz do Android (azul escuro, RGB 0,0,192) dentro da área: a coluna e a linha com mais pixels dessa cor. O
    // redimensionamento da janela clareia a linha, então conta o quanto o pixel puxa para o azul. -1 = não achei (menos de um quarto do lado).
    public static double[] Cruz(Bitmap b, Rectangle a) {
        BitmapData d = b.LockBits(new Rectangle(0, 0, b.Width, b.Height), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
        byte[] p = new byte[d.Stride * b.Height]; Marshal.Copy(d.Scan0, p, 0, p.Length); b.UnlockBits(d);
        double[] col = new double[b.Width], lin = new double[b.Height];
        for (int y = a.Top; y < a.Bottom; y++) for (int x = a.Left; x < a.Right; x++) {
            int i = y * d.Stride + x * 4; double v = Math.Min(1.0, (p[i] - Math.Max(p[i + 1], p[i + 2])) / 130.0);
            if (v > 0.12) { col[x] += v; lin[y] += v; }
        }
        return new double[] { Pico(col, a.Height / 4.0), Pico(lin, a.Width / 4.0) };
    }
    // O centro do pico: só ele e os vizinhos imediatos, que são a mesma linha espalhada pelo redimensionamento.
    static double Pico(double[] v, double minimo) {
        int m = 0; for (int i = 1; i < v.Length; i++) if (v[i] > v[m]) m = i;
        double s = 0, t = 0; for (int i = Math.Max(0, m - 1); i <= Math.Min(v.Length - 1, m + 1); i++) { s += v[i]; t += v[i] * i; }
        return s < minimo ? -1 : t / s;
    }
}
'@
# Ciente da escala de CADA monitor (-4): só assim a janela, o mouse e a foto da tela falam em pixels de verdade num segundo monitor com outra escala.
if (-not [Toque]::SetProcessDpiAwarenessContext([IntPtr](-4))) { throw 'Não consegui a escala por monitor: rode num PowerShell novo, com -File.' }

$script:Total = 0; $script:Falhas = 0
function Resultado([bool]$Ok, [string]$Nome, [string]$Detalhe) {
    $script:Total++; if (-not $Ok) { $script:Falhas++ }
    Write-Host "  $(if ($Ok) { 'ok    ' } else { 'FALHOU' }) $Nome  $Detalhe" -ForegroundColor $(if ($Ok) { 'DarkGreen' } else { 'Red' })
}
function Adb { $ErrorActionPreference = 'Continue'; & $P.Adb @args 2>$null }

$P = Get-Pastas (Resolve-Path $Raiz).Path
Initialize-Ambiente $P
$avd = $null; $janela = [IntPtr]::Zero
foreach ($a in $Cfg.Avds) { $h = [Toque]::Janela($a.Nome); if ($h -ne [IntPtr]::Zero) { $avd = $a; $janela = $h } }
if (-not $avd) { throw 'Nenhum emulador do pacote está aberto.' }
$opcoes = @(Get-TelasDoAparelho $avd); if ($Telas) { $nomes = @($Telas -split ','); $opcoes = @($opcoes | Where-Object { $nomes -contains $_.Nome }) }
if ($Saida) { New-Item -ItemType Directory -Force $Saida | Out-Null }

# Onde fica a tela dentro da janela: do layout que o skins.ps1 gerou (sem moldura, a janela tem barra de título e a tela é a área de dentro).
$skin = ''; $ini = [IO.File]::ReadAllText((Join-Path $P.Avd "$($avd.Nome).avd\config.ini"))
if ($ini -match '(?m)^skin\.path\s*=\s*(\S.*?)\s*$') { $skin = Join-Path $Matches[1] 'layout' }
$lay = $(if ($skin -and (Test-Path -LiteralPath $skin)) { [IO.File]::ReadAllText($skin) } else { '' })
function Get-AreaDaTela([bool]$Deitado, $Rj) {
    $wj = $Rj.R - $Rj.L; $hj = $Rj.B - $Rj.T
    if (-not $lay) { $d = [Toque]::Dentro($janela); return @{ X = [double]($d.L - $Rj.L); Y = [double]($d.T - $Rj.T); W = [double]($d.R - $d.L); H = [double]($d.B - $d.T) } }
    $d = [regex]::Match($lay, 'display \{\s*width\s+(\d+)\s*height\s+(\d+)'); $pw = [int]$d.Groups[1].Value; $ph = [int]$d.Groups[2].Value
    $bloco = $lay.Substring($lay.IndexOf('layouts {')); $nome = $(if ($Deitado) { 'landscape' } else { 'portrait' })
    $m = [regex]::Match($bloco, "(?s)$nome \{\s*width\s+(\d+)\s*height\s+(\d+).*?part2 \{\s*name\s+device\s*x\s+(\d+)\s*y\s+(\d+)")
    $e = $wj / [double]$m.Groups[1].Value; $x = [int]$m.Groups[3].Value; $y = [int]$m.Groups[4].Value
    # deitado, a posição do layout é a do canto de baixo à esquerda da tela girada (rotation 3)
    if ($Deitado) { @{ X = $x * $e; Y = ($y - $pw) * $e; W = $ph * $e; H = $pw * $e } } else { @{ X = $x * $e; Y = $y * $e; W = $pw * $e; H = $ph * $e } }
}
function Get-Print { $f = Join-Path ([IO.Path]::GetTempPath()) "toque-$PID.png"; cmd.exe /c "`"$($P.Adb)`" exec-out screencap -p > `"$f`"" | Out-Null      # pelo cmd: o PowerShell estraga saída binária
    $i = [Drawing.Image]::FromFile($f); $b = New-Object Drawing.Bitmap $i; $i.Dispose(); $b }
function Get-FotoDaJanela($Rj) { $b = New-Object Drawing.Bitmap ($Rj.R - $Rj.L), ($Rj.B - $Rj.T); $g = [Drawing.Graphics]::FromImage($b); $g.CopyFromScreen($Rj.L, $Rj.T, 0, 0, $b.Size); $g.Dispose(); $b }

function Wait-Janela([string]$Titulo, [int]$Segundos) { $ate = (Get-Date).AddSeconds($Segundos); do { $h = [Toque]::PorTitulo($Titulo); if ($h -ne [IntPtr]::Zero) { return $h }; Start-Sleep -Milliseconds 100 } while ((Get-Date) -lt $ate); [IntPtr]::Zero }
# Clica na janela, na fração (fx, fy) dela.
function Send-Clique([IntPtr]$H, [double]$Fx, [double]$Fy) {
    $r = New-Object Toque+RECT; [void][Toque]::GetWindowRect($H, [ref]$r); $x = [int]($r.L + $Fx * ($r.R - $r.L)); $y = [int]($r.T + $Fy * ($r.B - $r.T))
    [void][Toque]::SetCursorPos($x, $y); Start-Sleep -Milliseconds 150
    if (-not [Toque]::EstaSob($H, $x, $y)) { throw "outra janela cobre o ponto $x,$y" }
    [Toque]::Botao($true); Start-Sleep -Milliseconds 60; [Toque]::Botao($false)
}
# Põe as Configurações do Android na frente e espera por elas: a tela inicial do celular não gira, e com ela na frente a posição que o Android
# informa pode não ser a do aparelho, e o giro seguinte sai errado.
function Open-Configuracoes {
    Adb shell 'am start -a android.settings.SETTINGS' | Out-Null; $ate = (Get-Date).AddSeconds(8)
    while ("$(Adb shell 'dumpsys window | grep mCurrentFocus')" -notmatch 'android\.settings' -and (Get-Date) -lt $ate) { Start-Sleep -Milliseconds 200 }
    Start-Sleep -Milliseconds 1500
}
# Em tela cheia os botões só aparecem com o mouse no topo do monitor.
function Show-Botoes { if ($TelaCheia) { $m = [Windows.Forms.Screen]::FromHandle($janela).Bounds; [void][Toque]::SetCursorPos($m.Left + [int]($m.Width / 3), $m.Top); Start-Sleep -Milliseconds 700 } }
# Escolhe a resolução pelo botão da barra. Lança erro com o motivo se algo não aconteceu.
function Select-Tela($Tela) {
    Show-Botoes; $lista = @(Get-TelasDoAparelho $avd); $botao = [IntPtr]::Zero
    foreach ($t in $lista) { $h = [Toque]::PorTitulo($t.Nome); if ($h -ne [IntPtr]::Zero) { $botao = $h; $mostra = $t.Nome } }
    if ($botao -eq [IntPtr]::Zero) { throw 'o botão de resolução não está na tela' }
    $l = Read-TelaDoAndroid (Adb shell 'wm size; wm density' | Out-String)
    # já nela: basta a medida, porque a densidade pode ter sido ajustada à mão
    if ($mostra -eq $Tela.Nome) { if (-not (Test-MesmaMedida $l $Tela) -or $l.Virada) { throw 'o Android não está na resolução do botão' } }
    else {
        Send-Clique $botao 0.5 0.5
        $j = Wait-Janela 'Resolução do aparelho' 6; if ($j -eq [IntPtr]::Zero) { throw 'a lista não abriu' }
        $i = [array]::IndexOf(@($lista | ForEach-Object { $_.Nome }), $Tela.Nome)
        $rl = New-Object Toque+RECT; [void][Toque]::GetWindowRect($j, [ref]$rl)       # a lista tem 232 px de largura a 100%, título e linhas de 34
        Send-Clique $j 0.5 ((34 * $i + 51) * ($rl.R - $rl.L) / 232 / ($rl.B - $rl.T))
        if ((Wait-Janela $Tela.Nome 15) -eq [IntPtr]::Zero) { throw 'o botão não passou a mostrar a resolução escolhida' }
        if (-not (Test-TelaAplicada (Adb shell 'wm size; wm density' | Out-String) $Tela)) { throw 'o Android não está na resolução e na densidade escolhidas' }
    }
    if ((Get-TelaEscolhida $P $avd).Nome -ne $Tela.Nome) { throw 'a escolha não foi guardada' }
}

# Em tela cheia: outro programa neste monitor passa à frente, e um clique no emulador o faz cobrir de novo o monitor, até a barra de tarefas, com o
# botão de sair por cima. Antes o mouse para no botão até a dica aparecer: com ela criada, o botão ficava preso atrás do fundo preto.
function Test-OutroPrograma($Fundo) {
    $m = [Windows.Forms.Screen]::FromHandle($janela).Bounds; $f = New-Object Windows.Forms.Form; $f.StartPosition = 'Manual'; $f.SetBounds($m.Left + 40, $m.Top + [int]($m.Height / 3), 300, 200)
    function Pausa([int]$Ms) { $ate = (Get-Date).AddMilliseconds($Ms); while ((Get-Date) -lt $ate) { [Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 15 } }
    try {
        $botao = [Toque]::PorTitulo('Tela cheia'); $r = New-Object Toque+RECT; [void][Toque]::GetWindowRect($botao, [ref]$r); $bx = [int](($r.L + $r.R) / 2); $by = [int](($r.T + $r.B) / 2)
        Show-Botoes; [void][Toque]::SetCursorPos($bx, $by); Pausa 900
        $f.Show(); [Toque]::Ativar($f.Handle); Pausa 900
        $passou = ([Toque]::Em($f.Left + 150, $f.Top + 100) -eq $f.Handle)
        # no alto do que está à vista: é a moldura ou, sem ela, a barra de status do Android
        $r = New-Object Toque+RECT; [void][Toque]::GetWindowRect($janela, [ref]$r); Send-Clique $janela 0.5 (([Math]::Max($r.T, $m.Top) + 6 - $r.T) / ($r.B - $r.T)); Pausa 900
        $embaixo = [Toque]::Em($m.Left + [int]($m.Width / 2), $m.Bottom - 15); $voltou = ($embaixo -eq $janela -or $embaixo -eq $Fundo)
        Show-Botoes; $sair = ([Toque]::Em($bx, $by) -eq $botao)
        Resultado ($passou -and $voltou -and $sair) 'outro programa passa à frente, e o emulador volta a cobrir a barra de tarefas' "passou=$passou voltou=$voltou botão de sair à vista=$sair"
    } finally { $f.Dispose() }
}
# Em tela cheia: as configurações do emulador (engrenagem) aparecem na frente dele. O emulador as abre no outro monitor, se há dois: vão para este.
function Test-Engrenagem {
    $m = [Windows.Forms.Screen]::FromHandle($janela).Bounds; $r = New-Object Toque+RECT; [void][Toque]::GetWindowRect([Toque]::PorTitulo('Tela cheia'), [ref]$r); $k = ($r.R - $r.L) / 26.0
    Show-Botoes; [void][Toque]::SetCursorPos([int]($r.L - 19 * $k), [int](($r.T + $r.B) / 2)); Start-Sleep -Milliseconds 150      # o botão à esquerda do de tela cheia
    [Toque]::Botao($true); Start-Sleep -Milliseconds 60; [Toque]::Botao($false)
    $n = [regex]::Match([Toque]::Titulo($janela), ':\d+$').Value; $c = Wait-Janela "Extended Controls - $($avd.Nome)$n" 8
    if ($c -eq [IntPtr]::Zero) { Resultado $false 'a engrenagem abre as configurações na frente' 'a janela não abriu'; return }
    [Toque]::Mover($c, $m.Left + 300, $m.Top + 100); Start-Sleep -Milliseconds 300; [Toque]::Ativar($c); Start-Sleep -Milliseconds 900
    $rc = New-Object Toque+RECT; [void][Toque]::GetWindowRect($c, [ref]$rc); $frente = ([Toque]::Em([int](($rc.L + $rc.R) / 2), [int](($rc.T + $rc.B) / 2)) -eq $c)
    [Toque]::Fechar($c); Start-Sleep -Milliseconds 900; [Toque]::Ativar($janela); Start-Sleep -Milliseconds 500
    Resultado $frente 'a engrenagem abre as configurações na frente' "à vista=$frente"
}
# Os botões de ação da moldura, com o mouse de verdade: a tecla de cada um chega ao Android (getevent), e o do painel tem a área clicável por cima.
function Test-BotoesDaMoldura([bool]$Lado) {
    $dir = Split-Path $skin -Parent; $i = [Drawing.Image]::FromFile((Join-Path $dir 'botao.png')); $tam = $i.Width; $i.Dispose()
    $saiu = Join-Path ([IO.Path]::GetTempPath()) "toque-$PID.txt"; $ruim = @(); $r = New-Object Toque+RECT
    foreach ($b in @(@('back', 'KEY_BACK'), @('home', 'KEY_HOME'), @('app-switch', 'KEY_APPSELECT'))) {
        # cada um sai das Configurações: abre de novo e espera a janela virar
        Open-Configuracoes; $ate = (Get-Date).AddSeconds(6)
        do { Start-Sleep -Milliseconds 300; [void][Toque]::GetWindowRect($janela, [ref]$r) } while ((($r.R - $r.L) -gt ($r.B - $r.T)) -ne $Lado -and (Get-Date) -lt $ate)
        [void][Toque]::GetWindowRect($janela, [ref]$r); $deitado = (($r.R - $r.L) -gt ($r.B - $r.T))
        $pos = $(if ($deitado) { 'landscape' } else { 'portrait' }); $m = [regex]::Match($lay, "(?s)\b$pos \{\s*background.*?\b$($b[0]) \{\s*image\s+\S+\s*x\s+(\d+)\s*y\s+(\d+)")
        $larg = [int][regex]::Match($lay.Substring($lay.IndexOf('layouts {')), "$pos \{\s*width\s+(\d+)").Groups[1].Value; $e = ($r.R - $r.L) / [double]$larg
        $escuta = Start-Process $P.Adb -ArgumentList 'shell "timeout 2 getevent -lq"' -RedirectStandardOutput $saiu -NoNewWindow -PassThru; Start-Sleep -Milliseconds 600
        try { Send-Clique $janela (([int]$m.Groups[1].Value + $tam / 2) * $e / ($r.R - $r.L)) (([int]$m.Groups[2].Value + $tam / 2) * $e / ($r.B - $r.T)) } catch { $ruim += "$($b[0]): $($_.Exception.Message)" }
        [void]$escuta.WaitForExit(5000); if ("$(Get-Content $saiu -Raw)" -notmatch "$($b[1])\s+DOWN") { $ruim += "$($b[0]) não chegou ao Android" }
    }
    Remove-Item $saiu -ErrorAction SilentlyContinue; Open-Configuracoes
    $geo = Join-Path $dir 'painel.json'
    if (Test-Path $geo) {
        [void][Toque]::GetWindowRect($janela, [ref]$r); $g = Get-Content $geo -Raw -Encoding UTF8 | ConvertFrom-Json; $g = $(if (($r.R - $r.L) -gt ($r.B - $r.T)) { $g.paisagem } else { $g.retrato }); $e = ($r.R - $r.L) / [double]$g.larg
        $h = [Toque]::Em([int]($r.L + ($g.x + $g.tam / 2) * $e), [int]($r.T + ($g.y + $g.tam / 2) * $e)); $ra = New-Object Toque+RECT; [void][Toque]::GetWindowRect($h, [ref]$ra)
        if ([Math]::Abs(($ra.R - $ra.L) - $g.tam * $e) -gt 3) { $ruim += "painel sem a área clicável ($($ra.R - $ra.L)x$($ra.B - $ra.T) no ponto)" }
    }
    Resultado (-not $ruim) "botões da moldura $(if ($Lado) { 'deitado' } else { 'em pé' })" $(if ($ruim) { $ruim -join '; ' } else { 'voltar, início, recentes e painel' })
}

$pontos = @(@(0.5, 0.5), @(0.15, 0.25), @(0.85, 0.25), @(0.15, 0.8), @(0.85, 0.8))
$telaAntes = Get-TelaEscolhida $P $avd; $densAntes = (Read-TelaDoAndroid (Adb shell 'wm size; wm density' | Out-String)).Densidade; $rotAntes = 0; $mouseAntes = [Windows.Forms.Cursor]::Position
Write-Host "`n$($avd.Chave): $($opcoes.Count) resoluções, deitado e em pé, $($pontos.Count) pontos" -ForegroundColor Cyan
try {
    $ligados = @(Adb shell cmd overlay list --user 0 | Where-Object { $_ -match '^\[x\].*emulation' })
    $recorte = (Adb shell dumpsys display | Out-String) -match 'cutout DisplayCutout'
    Resultado ($ligados.Count -eq 0 -and -not $recorte) 'sem o furo da câmera' "overlays ligados=$($ligados.Count) recorte=$recorte"
    Adb shell 'settings put system pointer_location 1' | Out-Null; Open-Configuracoes; $rotAntes = Get-RotacaoDoAparelho $P
    [Toque]::NaFrente($janela, $true)
    if ($TelaCheia) {
        $rAntes = New-Object Toque+RECT; [void][Toque]::GetWindowRect($janela, [ref]$rAntes)
        Send-Clique ([Toque]::PorTitulo('Tela cheia')) 0.5 0.5; Start-Sleep -Milliseconds 1500
        $fundo = [Toque]::PorTitulo('Fundo da tela cheia'); $rf = New-Object Toque+RECT; [void][Toque]::GetWindowRect($fundo, [ref]$rf); $m = [Windows.Forms.Screen]::FromHandle($janela).Bounds
        Resultado ("$($rf.L),$($rf.T),$($rf.R),$($rf.B)" -eq "$($m.Left),$($m.Top),$($m.Right),$($m.Bottom)") 'entrou em tela cheia pelo botão, com o monitor inteiro coberto' "fundo $($rf.R - $rf.L)x$($rf.B - $rf.T), monitor $($m.Width)x$($m.Height)"
        Test-OutroPrograma $fundo; Test-Engrenagem
    }
    foreach ($lado in 'Horizontal', 'Vertical') {
        $r = Set-OrientacaoDoAparelho $P $lado; if (-not $r.Ok) { Resultado $false "girar para $lado" $r.Mensagem; continue }
        Start-Sleep -Milliseconds 1500
        foreach ($t in $opcoes) {
            try { Select-Tela $t } catch { Resultado $false "$($t.Nome) $lado" $_.Exception.Message; continue }
            Start-Sleep -Milliseconds 1200
            $rj = New-Object Toque+RECT; [void][Toque]::GetWindowRect($janela, [ref]$rj)
            # pela forma da janela: sem moldura o painel do tablet é declarado deitado, e os nomes das posições se invertem
            $deitado = (($rj.R - $rj.L) -gt ($rj.B - $rj.T)); $ar = Get-AreaDaTela $deitado $rj
            $maior = [Math]::Max($t.Largura, $t.Altura); $menor = [Math]::Min($t.Largura, $t.Altura)
            $w = $(if ($deitado) { $maior } else { $menor }); $h = $(if ($deitado) { $menor } else { $maior })
            $e = [Math]::Min($ar.W / $w, $ar.H / $h); $ox = $rj.L + $ar.X + ($ar.W - $w * $e) / 2; $oy = $rj.T + $ar.Y + ($ar.H - $h * $e) / 2      # com as faixas pretas
            $piorAndroid = 0.0; $piorJanela = 0.0; $ruim = ''; $repetidos = @()
            if ($TelaCheia) {
                # o que ocupa o monitor: a janela, com a moldura inteira, ou a tela do Android, sem moldura
                $q = $(if ($lay) { @{ X = $rj.L; Y = $rj.T; W = $rj.R - $rj.L; H = $rj.B - $rj.T } } else { @{ X = $ox; Y = $oy; W = $w * $e; H = $h * $e } })
                $m = [Windows.Forms.Screen]::FromHandle($janela).Bounds; $fl = $m.Width - $q.W; $fa = $m.Height - $q.H        # o que sobra de cada lado, somado
                $fora = [Math]::Max([Math]::Abs($q.X - $m.Left - $fl / 2), [Math]::Abs($q.Y - $m.Top - $fa / 2))
                if ([Math]::Min($fl, $fa) -gt 4 -or [Math]::Min($fl, $fa) -lt -4 -or $fora -gt 3) { $ruim = '{0:N0}x{1:N0} em {2:N0},{3:N0} não ocupa o monitor de {4}x{5}' -f $q.W, $q.H, ($q.X - $m.Left), ($q.Y - $m.Top), $m.Width, $m.Height }
            }
            $fila = New-Object Collections.Queue; foreach ($pt in $pontos) { $fila.Enqueue($pt) }
            while ($fila.Count) {
                $pt = $fila.Dequeue()
                $mx = [int]($ox + $pt[0] * $w * $e); $my = [int]($oy + $pt[1] * $h * $e)
                [void][Toque]::SetCursorPos($mx, $my); Start-Sleep -Milliseconds 60
                if (-not [Toque]::EstaSob($janela, $mx, $my)) { $ruim = "outra janela cobre o ponto $mx,$my"; break }
                [Toque]::Botao($true); Start-Sleep -Milliseconds 250
                try { $foto = Get-FotoDaJanela $rj; $print = Get-Print; $onde = [Windows.Forms.Cursor]::Position }
                finally { [void][Toque]::SetCursorPos($mx, $my - 40); Start-Sleep -Milliseconds 40; [Toque]::Botao($false) }      # sai arrastando, para não abrir nada
                $area = New-Object Drawing.Rectangle ([int]($ox - $rj.L) + 2), ([int]($oy - $rj.T) + 2), ([int]($w * $e) - 4), ([int]($h * $e) - 4)
                $cj = [Toque]::Cruz($foto, $area); $ca = [Toque]::Cruz($print, (New-Object Drawing.Rectangle 0, 0, $print.Width, $print.Height))
                if ("$($print.Width)x$($print.Height)" -ne "${w}x$h") { $ruim = "o print saiu $($print.Width)x$($print.Height)" }
                if ($Saida -and $pt[0] -eq 0.15 -and $pt[1] -eq 0.25) { $foto.Save((Join-Path $Saida "$($avd.Chave)-$($t.Nome)-$lado.png")) }
                $foto.Dispose(); $print.Dispose()
                # Faltou a cruz (o Android ainda montava a tela, ou a foto saiu antes de o emulador a desenhar): repete o ponto uma vez, e conta no resultado.
                # O mesmo se alguém (ou um programa que mexe o ponteiro sozinho) tirou o mouse do lugar no meio da medição.
                $mexeu = ($onde.X -ne $mx -or $onde.Y -ne $my)
                if (($mexeu -or $cj[0] -lt 0 -or $ca[0] -lt 0) -and $repetidos -notcontains "$pt") { $repetidos += "$pt"; $fila.Enqueue($pt); Start-Sleep -Milliseconds 500; continue }
                if ($mexeu) { $ruim = "o mouse foi mexido durante o teste (de $mx,$my para $($onde.X),$($onde.Y))"; continue }
                if ($cj[0] -lt 0 -or $cj[1] -lt 0 -or $ca[0] -lt 0 -or $ca[1] -lt 0) { $ruim = "a cruz não apareceu no ponto $($pt -join ';') (janela $($cj -join ';') Android $($ca -join ';'))"; continue }
                Write-Verbose ('{0} {1} ponto {2}: janela {3:N1};{4:N1} Android {5:N1};{6:N1}' -f $t.Nome, $lado, ($pt -join ';'), ($cj[0] + $rj.L - $mx), ($cj[1] + $rj.T - $my), ($e * ($ca[0] - ($mx - $ox) / $e)), ($e * ($ca[1] - ($my - $oy) / $e)))
                $piorJanela = [Math]::Max($piorJanela, [Math]::Max([Math]::Abs($cj[0] + $rj.L - $mx), [Math]::Abs($cj[1] + $rj.T - $my)))
                # em pixels da janela, para valer o mesmo limite em toda resolução
                $piorAndroid = [Math]::Max($piorAndroid, $e * [Math]::Max([Math]::Abs($ca[0] - ($mx - $ox) / $e), [Math]::Abs($ca[1] - ($my - $oy) / $e)))
            }
            Resultado (-not $ruim -and $piorJanela -le $(if ($TelaCheia) { 5 } else { 4 }) -and $piorAndroid -le 4) ('{0,-9} {1,-7}' -f $t.Nome, $(if ($deitado) { 'deitado' } else { 'em pé' })) $(if ($ruim) { $ruim } else { 'maior desvio: {0:N1} px na janela, {1:N1} px no Android{2}' -f $piorJanela, $piorAndroid, $(if ($repetidos) { " ($($repetidos.Count) ponto repetido)" }) })
        }
        if ($TelaCheia -and $lay) { Test-BotoesDaMoldura ($lado -eq 'Horizontal') }
    }
}
finally {
    [Toque]::Botao($false)
    if ($TelaCheia -and [Toque]::PorTitulo('Fundo da tela cheia') -ne [IntPtr]::Zero) {
        if ($rotAntes -in 0, 90) { [void](Set-OrientacaoDoAparelho $P $(if ($rotAntes -eq 0) { 'Vertical' } else { 'Horizontal' })); Start-Sleep -Milliseconds 1500 }
        try {
            Show-Botoes; Send-Clique ([Toque]::PorTitulo('Tela cheia')) 0.5 0.5; Start-Sleep -Milliseconds 2500
            $r = New-Object Toque+RECT; [void][Toque]::GetWindowRect($janela, [ref]$r); $d = @('L', 'T', 'R', 'B' | ForEach-Object { [Math]::Abs($r.$_ - $rAntes.$_) } | Measure-Object -Maximum).Maximum
            Resultado ([Toque]::PorTitulo('Fundo da tela cheia') -eq [IntPtr]::Zero -and $d -le 6) 'saiu pelo botão, e a janela voltou' "$($r.R - $r.L)x$($r.B - $r.T), a no máximo $d px de onde estava"
        } catch { Resultado $false 'sair da tela cheia' $_.Exception.Message }
        $TelaCheia = $false
    }
    Adb shell 'settings delete system pointer_location; input keyevent HOME' | Out-Null
    try { [Toque]::NaFrente($janela, $true); Select-Tela $telaAntes; if ($densAntes -ne $telaAntes.Densidade) { Adb shell "wm density $densAntes" | Out-Null } } catch { Write-Warning "não voltei à resolução de antes: $($_.Exception.Message)" } finally { [Toque]::NaFrente($janela, $false) }
    if ($rotAntes -in 0, 90) { [void](Set-OrientacaoDoAparelho $P $(if ($rotAntes -eq 0) { 'Vertical' } else { 'Horizontal' })) }
    [void][Toque]::SetCursorPos($mouseAntes.X, $mouseAntes.Y); Remove-Item (Join-Path ([IO.Path]::GetTempPath()) "toque-$PID.png") -ErrorAction SilentlyContinue
}
Write-Host ''
if ($script:Falhas) { Write-Host "$($script:Falhas) de $($script:Total) casos FALHARAM." -ForegroundColor Red; exit 1 }
Write-Host "Todos os $($script:Total) casos passaram." -ForegroundColor Green; exit 0
