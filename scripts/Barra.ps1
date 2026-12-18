# Esconde a barra lateral do emulador (a coluna de ícones com ligar, volume, câmera, rotação, voltar, início...) e deixa um botão
# pequeno e discreto na barra de título da janela para mostrá-la de novo quando precisar. Roda oculto, é iniciado pelo
# Iniciar.ps1 junto com o emulador (se a opção "Esconder a barra lateral" estiver ligada) e termina sozinho quando o
# emulador fecha.
#
# Por que por fora: o emulador não tem opção para esconder a barra. Ela é uma janela separada (classe Qt "...ToolSaveBits",
# título "Emulator"), colada ao lado da janela principal; escondê-la e mostrá-la com ShowWindow funciona e o emulador não a
# traz de volta sozinho, mas ele pode reposicioná-la ou mostrá-la ao girar o aparelho. Por isso este script confere a cada
# ~120 ms (custo desprezível) e a esconde de novo se for o caso.
#
# O botão fica logo acima da janela do emulador na ordem de empilhamento (na frente dele, atrás dos outros programas) e some
# quando ela é minimizada. Não rouba o foco (WS_EX_NOACTIVATE), então clicar nele não tira o teclado do emulador.
#
# Segundo serviço: o quarto botão da barra ◁ ○ □ ▦ da moldura abre o painel. Botões de skin só enviam teclas ao Android, então a
# moldura só DESENHA o ícone e este script põe por cima dele uma área clicável quase invisível (janela com 2% de opacidade),
# na posição que o skins.ps1 gravou em painel.json (um retângulo por orientação), acompanhando o tamanho e a posição da janela.
#
#   -SkinDir <pasta>     pasta da skin gerada (com o painel.json); vazio = sem botão do painel
#   -EsconderBarra 0|1   0 = não mexe na barra lateral nem mostra o botão dela (só o botão do painel)

param(
    [string]$SkinDir = '',
    [int]$EsconderBarra = 1
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
. "$PSScriptRoot\config.ps1"
. "$PSScriptRoot\lib.ps1"

# Uma barra só por emulador: se já há um acompanhante rodando (emulador anterior ainda fechando), espera ele sair.
$script:Mutex = New-Object Threading.Mutex($false, 'Local\InFormaEmuladorBarra')
if (-not $script:Mutex.WaitOne(8000)) { exit 0 }

Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing -Language CSharp -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Runtime.InteropServices;
using System.Text;
using System.Windows.Forms;

namespace InForma {
    public static class Janelas {
        delegate bool CB(IntPtr h, IntPtr l);
        [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
        [DllImport("user32.dll")] static extern bool EnumWindows(CB cb, IntPtr l);
        [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
        [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
        [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
        [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
        [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
        [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint flags);
        [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
        [DllImport("user32.dll", EntryPoint = "SetWindowLongPtrW")] static extern IntPtr SetWindowLongPtr(IntPtr h, int i, IntPtr v);
        [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr h, int attr, out RECT r, int size);

        public static IntPtr Principal, Barra;

        // Acha, entre as janelas dos processos do emulador, a principal ("Android Emulator - <aparelho>:<porta>") e a barra
        // lateral (classe ...ToolSaveBits, título exato "Emulator"). Janelas escondidas também contam: a barra escondida por nós.
        public static void Procurar(int[] pids) {
            IntPtr principal = IntPtr.Zero, barra = IntPtr.Zero; int alturaBarra = 0;
            EnumWindows(delegate (IntPtr h, IntPtr l) {
                uint pid; GetWindowThreadProcessId(h, out pid);
                if (Array.IndexOf(pids, (int)pid) < 0) return true;
                StringBuilder cls = new StringBuilder(128); GetClassName(h, cls, 128);
                StringBuilder tit = new StringBuilder(256); GetWindowText(h, tit, 256);
                string c = cls.ToString(), t = tit.ToString();
                if (c.EndsWith("ToolSaveBits") && t == "Emulator") {
                    // Há mais de uma janela assim (uma é uma faixa baixa e larga). A barra é a alta e estreita.
                    RECT r; GetWindowRect(h, out r);
                    int altura = r.B - r.T, largura = r.R - r.L;
                    if (altura > largura && altura > alturaBarra) { barra = h; alturaBarra = altura; }
                }
                else if (c.EndsWith("QWindowIcon") && t.StartsWith("Android Emulator") && IsWindowVisible(h)) principal = h;
                return true;
            }, IntPtr.Zero);
            Principal = principal; Barra = barra;
        }

        public static RECT Retangulo(IntPtr h) { RECT r; GetWindowRect(h, out r); return r; }

        // Onde ficam os botões de minimizar/maximizar/fechar da barra de título, em relação ao canto da janela (pixels).
        public static bool BotoesDeTitulo(IntPtr h, out RECT r) { return DwmGetWindowAttribute(h, 5, out r, Marshal.SizeOf(typeof(RECT))) == 0; }

        [DllImport("user32.dll")] static extern IntPtr GetWindow(IntPtr h, uint cmd);

        // Põe "janela" logo acima de "alvo" na ordem de empilhamento: na frente do emulador, mas atrás de qualquer programa que
        // esteja na frente dele. (Tornar o botão "dono" do emulador faria isso sozinho, mas então o Windows deixava de entregar
        // os cliques do mouse ao botão; por isso a ordem é refeita a cada volta.)
        public static void ColocarAcima(IntPtr janela, IntPtr alvo) {
            IntPtr acima = GetWindow(alvo, 3);                 // GW_HWNDPREV: a janela imediatamente na frente de "alvo"
            if (acima == janela) return;                       // já está logo acima
            // SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE
            SetWindowPos(janela, acima == IntPtr.Zero ? IntPtr.Zero : acima, 0, 0, 0, 0, 0x0013);
        }
    }

    // Área clicável quase invisível, posta sobre o ícone desenhado na moldura. Clicar abre o painel.
    public class AreaClique : Form {
        ToolTip dica = new ToolTip();
        public AreaClique() {
            FormBorderStyle = FormBorderStyle.None; ShowInTaskbar = false; StartPosition = FormStartPosition.Manual;
            BackColor = Color.White; Cursor = Cursors.Hand; TabStop = false; Opacity = 0.02;
            dica.InitialDelay = 300;
        }
        public void Rotular(string texto) { dica.SetToolTip(this, texto); }
        protected override bool ShowWithoutActivation { get { return true; } }
        protected override CreateParams CreateParams {
            get { CreateParams p = base.CreateParams; p.Style |= unchecked((int)0x80000000); p.ExStyle |= 0x08000000 | 0x00000080; return p; }
        }
        protected override void OnMouseEnter(EventArgs e) { Opacity = 0.2; base.OnMouseEnter(e); }    // brilho discreto ao passar o mouse
        protected override void OnMouseLeave(EventArgs e) { Opacity = 0.02; base.OnMouseLeave(e); }
    }

    // O botãozinho: um círculo com o ícone de menu, de tamanho FIXO (o rótulo aparece como dica ao passar o mouse). Um botão que
    // mudava de tamanho no "hover" perdia o clique: a janela se movia debaixo do ponteiro.
    public class BotaoBarra : Form {
        public bool Ativo;              // barra visível agora (o ícone fica azulado)
        bool sobre;
        float k = 1f;
        ToolTip dica = new ToolTip();
        public int Lado { get { return (int)(26 * k); } }

        public BotaoBarra() {
            FormBorderStyle = FormBorderStyle.None; ShowInTaskbar = false; StartPosition = FormStartPosition.Manual;
            BackColor = Color.White; Cursor = Cursors.Hand; TabStop = false;
            SetStyle(ControlStyles.OptimizedDoubleBuffer | ControlStyles.AllPaintingInWmPaint | ControlStyles.UserPaint | ControlStyles.ResizeRedraw, true);
            Opacity = 0.78;
            using (Graphics g = CreateGraphics()) { k = g.DpiX / 96f; }
            Size = new Size(Lado, Lado);
            using (GraphicsPath p = new GraphicsPath()) { p.AddEllipse(0, 0, Lado - 1, Lado - 1); Region = new Region(p); }
            dica.InitialDelay = 300;
        }
        public void Rotular(string texto) { dica.SetToolTip(this, texto); }
        protected override bool ShowWithoutActivation { get { return true; } }
        protected override CreateParams CreateParams {
            get { CreateParams p = base.CreateParams; p.Style |= unchecked((int)0x80000000); p.ExStyle |= 0x08000000 | 0x00000080; return p; }   // POPUP; NOACTIVATE | TOOLWINDOW
        }
        public void Atualizar() { Invalidate(); }
        protected override void OnMouseEnter(EventArgs e) { sobre = true; Opacity = 1.0; Invalidate(); base.OnMouseEnter(e); }
        protected override void OnMouseLeave(EventArgs e) { sobre = false; Opacity = 0.78; Invalidate(); base.OnMouseLeave(e); }
        protected override void OnPaint(PaintEventArgs e) {
            Graphics g = e.Graphics; g.SmoothingMode = SmoothingMode.AntiAlias;
            g.Clear(Color.White);
            Color traco = Ativo ? Color.FromArgb(37, 99, 235) : (sobre ? Color.FromArgb(52, 64, 84) : Color.FromArgb(102, 112, 133));
            using (Pen borda = new Pen(Color.FromArgb(208, 213, 221), 1f)) g.DrawEllipse(borda, 0.5f, 0.5f, Lado - 2, Lado - 2);
            using (Pen pena = new Pen(traco, 1.6f * k)) {
                pena.StartCap = LineCap.Round; pena.EndCap = LineCap.Round;
                float cx = Lado / 2f, w = 5.5f * k, dy = 3.6f * k, cy = Lado / 2f;
                g.DrawLine(pena, cx - w, cy - dy, cx + w, cy - dy); g.DrawLine(pena, cx - w, cy, cx + w, cy); g.DrawLine(pena, cx - w, cy + dy, cx + w, cy + dy);
            }
        }
    }
}
'@
[void][InForma.Janelas]::SetProcessDPIAware()

$P = Get-Pastas (Split-Path $PSScriptRoot -Parent)
Initialize-Ambiente $P

# Os processos do emulador desta instalação. O Iniciar.ps1 nos chama logo depois de abrir o emulador, então espera-se um pouco.
function Get-ProcessosDoEmulador {
    @(Get-Process -Name 'qemu-system-x86_64*', 'emulator*' -ErrorAction SilentlyContinue |
        Where-Object { $_.Path -and $_.Path.StartsWith($P.Raiz, [StringComparison]::OrdinalIgnoreCase) })
}
$procs = @()
$ate = (Get-Date).AddSeconds(40)
while ((Get-Date) -lt $ate -and $procs.Count -eq 0) { $procs = Get-ProcessosDoEmulador; if ($procs.Count -eq 0) { Start-Sleep -Milliseconds 500 } }
if ($procs.Count -eq 0) { exit 0 }

# Posição do botão do painel na moldura (gravada pelo skins.ps1): { retrato: {larg,alt,x,y,tam}, paisagem: {...} }
$geo = $null
if ($SkinDir -and (Test-Path (Join-Path $SkinDir 'painel.json'))) {
    try { $geo = Get-Content (Join-Path $SkinDir 'painel.json') -Raw -Encoding UTF8 | ConvertFrom-Json } catch { $geo = $null }
}
if ($EsconderBarra -eq 0 -and -not $geo) { exit 0 }       # nada a fazer
$script:Esconder = ($EsconderBarra -ne 0)

$script:Oculta = $true                      # estado desejado da barra
$script:OffX = 4; $script:OffY = 0          # onde a barra fica em relação ao canto de cima/direita da janela principal (padrão do emulador; é substituído pelo valor visto)
$script:Visto = $false
$script:Parado = 0

$btn = New-Object InForma.BotaoBarra
$btn.Rotular('Mostrar barra lateral')
$btn.Add_Click({
    $script:Oculta = -not $script:Oculta
    $b = [InForma.Janelas]::Barra
    if ($b -ne [IntPtr]::Zero -and -not $script:Oculta) {
        # a janela principal pode ter sido movida com a barra escondida: devolve a barra ao lado dela antes de mostrar
        $m = [InForma.Janelas]::Retangulo([InForma.Janelas]::Principal)
        [void][InForma.Janelas]::SetWindowPos($b, [IntPtr]::Zero, $m.R + $script:OffX, $m.T + $script:OffY, 0, 0, 0x0215)   # NOSIZE | NOZORDER | NOACTIVATE | SHOWWINDOW
        [void][InForma.Janelas]::ShowWindow($b, 4)
    }
    $btn.Rotular($(if ($script:Oculta) { 'Mostrar barra lateral' } else { 'Ocultar barra lateral' }))
    $btn.Ativo = -not $script:Oculta
    $btn.Atualizar()
})
$btn.Handle | Out-Null     # cria a janela (sem mostrar)

$ov = New-Object InForma.AreaClique
$ov.Rotular('Abrir o painel do emulador')
$ov.Add_Click({
    try {
        Start-Process -FilePath (Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe') -WindowStyle Hidden `
            -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', "`"$PSScriptRoot\Painel.ps1`"")
    } catch { }
})
$ov.Handle | Out-Null

try {
    while ($true) {
        Start-Sleep -Milliseconds 120
        [System.Windows.Forms.Application]::DoEvents()

        # Terminou? (todos os processos do emulador saíram; olha de novo a lista de tempos em tempos, porque o qemu pode reiniciar)
        if (@($procs | Where-Object { -not $_.HasExited }).Count -eq 0) {
            $procs = Get-ProcessosDoEmulador
            if ($procs.Count -eq 0) { break }
        }
        [InForma.Janelas]::Procurar(@($procs | Where-Object { -not $_.HasExited } | ForEach-Object { $_.Id }))
        $principal = [InForma.Janelas]::Principal; $barra = [InForma.Janelas]::Barra

        # a barra: lembra onde ela fica e, se é para estar escondida, esconde
        if ($barra -ne [IntPtr]::Zero -and $principal -ne [IntPtr]::Zero) {
            $visivel = [InForma.Janelas]::IsWindowVisible($barra)
            if ($visivel -and -not $script:Visto) {
                $rb = [InForma.Janelas]::Retangulo($barra); $rm = [InForma.Janelas]::Retangulo($principal)
                $script:OffX = $rb.L - $rm.R; $script:OffY = $rb.T - $rm.T; $script:Visto = $true
            }
            if ($script:Esconder -and $visivel -and $script:Oculta) { [void][InForma.Janelas]::ShowWindow($barra, 0) }
        }

        # o botão: só aparece com a janela principal visível e não minimizada
        if ($principal -eq [IntPtr]::Zero -or [InForma.Janelas]::IsIconic($principal)) {
            if ($btn.Visible) { $btn.Hide() }
            if ($ov.Visible) { $ov.Hide() }
            continue
        }
        $rm = [InForma.Janelas]::Retangulo($principal)

        # a área clicável do botão do painel: segue a janela (posição e escala) e a orientação do aparelho
        if ($geo) {
            $larg = $rm.R - $rm.L; $alt = $rm.B - $rm.T
            $g = $(if ($larg -gt $alt) { $geo.paisagem } else { $geo.retrato })
            if ($g -and $g.larg -gt 0) {
                $esc = $larg / [double]$g.larg
                $ox = $rm.L + [int][Math]::Round($g.x * $esc); $oy = $rm.T + [int][Math]::Round($g.y * $esc); $ot = [int][Math]::Round($g.tam * $esc)
                if ($ov.Left -ne $ox -or $ov.Top -ne $oy -or $ov.Width -ne $ot) { $ov.SetBounds($ox, $oy, $ot, $ot) }
                if (-not $ov.Visible) { $ov.Show() }
                [InForma.Janelas]::ColocarAcima($ov.Handle, $principal)
            }
        }
        if (-not $script:Esconder) { continue }

        $cap = New-Object InForma.Janelas+RECT
        if ([InForma.Janelas]::BotoesDeTitulo($principal, [ref]$cap) -and $cap.R -gt $cap.L) {
            $ancora = $rm.L + $cap.L - [int]($btn.Lado * 0.35)
            $y = $rm.T + $cap.T + [int](($cap.B - $cap.T - $btn.Lado) / 2)
        } else {
            # Janela sem barra de título (com moldura): o botão fica ACIMA da janela, alinhado à direita, para não cobrir a moldura
            # nem a tela. Sem espaço em cima (janela encostada no topo do monitor), cai para dentro da moldura.
            $k = $btn.Lado / 26.0
            $area = [System.Windows.Forms.Screen]::FromHandle($principal).WorkingArea
            $ancora = $rm.R - [int](24 * $k)
            $y = $rm.T - $btn.Lado - [int](4 * $k)
            if ($y -lt $area.Top) { $y = $rm.T + [int](15 * $k); $ancora = $rm.R - [int](64 * $k) }
        }
        $x = $ancora - $btn.Width
        if ($btn.Left -ne $x -or $btn.Top -ne $y) { $btn.SetBounds($x, $y, $btn.Width, $btn.Height) }
        if (-not $btn.Visible) { $btn.Show() }
        [InForma.Janelas]::ColocarAcima($btn.Handle, $principal)
    }
}
finally {
    $ov.Dispose()
    $btn.Dispose()
    try { $script:Mutex.ReleaseMutex() } catch { }
}
