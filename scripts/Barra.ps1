# Mantém SEMPRE escondida a barra lateral do emulador (a coluna de ícones com ligar, volume, câmera, rotação, voltar, início...) e põe,
# acima da janela, uma fileira de botões pequenos e discretos que fazem o que a pessoa mais usa dela e mais um pouco. Roda oculto, é
# iniciado pelo Iniciar.ps1 junto com o emulador, em toda abertura, e termina sozinho quando o emulador fecha.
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
# Terceiro serviço: o botão de câmera copia um print da tela do aparelho para a área de
# transferência (Copy-PrintDoAparelho, em lib.ps1). O botão fica verde com um visto quando deu certo e vermelho com um X quando não
# (o motivo aparece ao passar o mouse).
#
# Quarto serviço: à esquerda do botão de câmera, o botão de girar põe o aparelho em pé (vertical) ou deitado (Set-OrientacaoDoAparelho, em
# lib.ps1). O ícone mostra o destino: aparelho em pé quando está deitado, e deitado quando está em pé. Depois de qualquer giro (por este
# botão ou pelo da barra lateral do emulador) a janela é conferida: em pé ela fica bem mais alta e pode passar da borda do monitor, então,
# se não couber na área útil (com o espaço dos botões em cima), é reduzida na mesma proporção e puxada para dentro.
#
# Quinto serviço: o passeio pelos botões. Quando a apresentação (Apresentacao.ps1) deixa o recado home\passeio.sinal (a pessoa aceitou ver os
# botões), e o Iniciar.ps1 já terminou de preparar o aparelho, este script mostra um balão por vez apontando para o botão de verdade, com um
# anel que pulsa em volta dele (passeio-logica.ps1 decide os passos e a posição; passeio-janelas.ps1 desenha). Ao concluir ou pular, o
# passeio deixa de estar pendente; se o emulador fechar no meio, ele fica pendente e recomeça na próxima abertura.
#
# Sexto serviço: a tela cheia (telacheia-logica.ps1). O emulador não tem esse modo: a janela dele é ampliada até a tela do Android ocupar o monitor, a
# moldura é recortada e uma janela preta cobre o resto. Os botões somem e voltam quando o mouse encosta no topo do monitor.
#
# Os botões, da direita para a esquerda: fechar o emulador (X), tela cheia, configurações (engrenagem: abre as "Extended Controls", o botão "..." da
# barra lateral, que continua escondida: o clique é mandado à janela dela por mensagem), resolução (mostra a de agora e abre a lista para
# trocar: resolucao-logica.ps1 e resolucao-janela.ps1), print, girar e aplicar carga no EqM Móvel (abre o Carga.ps1, que faz tudo num
# processo à parte).
#
#   -SkinDir <pasta>          pasta da skin gerada (com o painel.json); vazio = sem botão do painel
#   -Perfil Tablet|Celular    o aparelho que está abrindo (decide as resoluções oferecidas)

param(
    [string]$SkinDir = '',
    [ValidateSet('Tablet', 'Celular')][string]$Perfil = 'Tablet'
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
. "$PSScriptRoot\config.ps1"
. "$PSScriptRoot\lib.ps1"
. "$PSScriptRoot\apresentacao-logica.ps1"
. "$PSScriptRoot\passeio-logica.ps1"
. "$PSScriptRoot\resolucao-logica.ps1"
. "$PSScriptRoot\telacheia-logica.ps1"

# Uma barra só por emulador: se já há um acompanhante rodando (emulador anterior ainda fechando), espera ele sair.
$script:Mutex = New-Object Threading.Mutex($false, 'Local\InFormaEmuladorBarra')
if (-not $script:Mutex.WaitOne(8000)) { exit 0 }

Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing -Language CSharp -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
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
        [DllImport("user32.dll")] static extern bool PrintWindow(IntPtr h, IntPtr dc, uint flags);
        [DllImport("user32.dll")] public static extern IntPtr PostMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);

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

        // Lê a cor da moldura da janela (a que o emulador desenha, que muda com a skin): fotografa só a janela com PrintWindow (não a
        // tela) e devolve a cor do pixel em (xs[i], y), em pixels a partir do canto da janela. 0 = não conseguiu. Pixel preto puro é o que
        // o PrintWindow dá onde a janela é transparente (os cantos arredondados): esse ponto é ignorado.
        public static int[] CoresDaMoldura(IntPtr h, int[] xs, int y) {
            int[] r = new int[xs.Length];
            try {
                RECT j; GetWindowRect(h, out j); int w = j.R - j.L, a = j.B - j.T;
                if (w < 50 || a < 50) return r;
                using (Bitmap bmp = new Bitmap(w, a))
                using (Graphics g = Graphics.FromImage(bmp)) {
                    IntPtr dc = g.GetHdc();
                    try { PrintWindow(h, dc, 2); } finally { g.ReleaseHdc(dc); }
                    for (int i = 0; i < xs.Length; i++) {
                        int x = Math.Max(0, Math.Min(w - 1, xs[i])), yy = Math.Max(0, Math.Min(a - 1, y));
                        Color c = bmp.GetPixel(x, yy);
                        if (c.R + c.G + c.B > 0) r[i] = c.ToArgb();
                    }
                }
            } catch { }
            return r;
        }

        [DllImport("user32.dll")] static extern IntPtr GetWindow(IntPtr h, uint cmd);
        [DllImport("user32.dll", EntryPoint = "GetWindowLongPtrW")] static extern IntPtr GetWindowLongPtr(IntPtr h, int i);
        static bool NoTopo(IntPtr h) { return (GetWindowLongPtr(h, -20).ToInt64() & 8) != 0; }      // WS_EX_TOPMOST: na frente até da barra de tarefas

        // Põe "janela" logo acima de "alvo" na ordem de empilhamento: na frente do emulador, mas atrás de qualquer programa que
        // esteja na frente dele. (Tornar o botão "dono" do emulador faria isso sozinho, mas então o Windows deixava de entregar
        // os cliques do mouse ao botão; por isso a ordem é refeita a cada volta.)
        public static void ColocarAcima(IntPtr janela, IntPtr alvo) {
            IntPtr acima = GetWindow(alvo, 3);                 // GW_HWNDPREV: a janela imediatamente na frente de "alvo"
            if (acima == janela) return;                       // já está logo acima
            // SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE | SWP_NOOWNERZORDER. O último por causa da tela cheia: uma janela que foi para trás e tem
            // outra dela ainda marcada como "sempre na frente" (a dica de um botão, as auxiliares do emulador) não volta para a frente sem ele: o
            // Windows entende que não há o que mudar.
            // Sem ninguém na frente de "alvo", o lugar é o começo do grupo dele (em tela cheia, o das que ficam sempre na frente).
            if (acima == IntPtr.Zero) acima = (IntPtr)(NoTopo(alvo) ? -1 : NoTopo(janela) ? -2 : 0);
            SetWindowPos(janela, acima, 0, 0, 0, 0, 0x0213);
        }

        // ---- tela cheia
        [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
        [DllImport("user32.dll")] static extern bool GetClientRect(IntPtr h, out RECT r);
        [DllImport("user32.dll")] static extern bool ClientToScreen(IntPtr h, ref Point p);
        [DllImport("user32.dll")] static extern int SetWindowRgn(IntPtr h, IntPtr regiao, bool redesenhar);
        [DllImport("user32.dll")] static extern int GetWindowRgnBox(IntPtr h, out RECT r);
        [DllImport("gdi32.dll")] static extern IntPtr CreateRectRgn(int l, int t, int r, int b);

        // A área de dentro da janela (sem a barra de título e as bordas), em coordenadas do monitor.
        public static RECT Dentro(IntPtr h) { RECT r; GetClientRect(h, out r); Point p = new Point(0, 0); ClientToScreen(h, ref p); r.L += p.X; r.R += p.X; r.T += p.Y; r.B += p.Y; return r; }

        // As medidas "reais": em pixels de verdade, e não nas coordenadas que o Windows nos converte quando os monitores têm escalas diferentes. A
        // janela em tela cheia passa das bordas do monitor, e a conversão é feita canto a canto: o que cai no monitor vizinho sairia na escala dele,
        // e a janela, de outro tamanho. O recorte também é sempre em pixels de verdade.
        [StructLayout(LayoutKind.Sequential)] struct MONITORINFO { public int Tam; public RECT Tudo, Util; public uint Flags; }
        [DllImport("user32.dll")] static extern IntPtr SetThreadDpiAwarenessContext(IntPtr c);
        [DllImport("user32.dll")] static extern IntPtr MonitorFromWindow(IntPtr h, uint flags);
        [DllImport("user32.dll")] static extern bool GetMonitorInfo(IntPtr m, ref MONITORINFO i);
        static readonly IntPtr PorMonitor = (IntPtr)(-4);                       // PER_MONITOR_AWARE_V2
        public static RECT RetanguloReal(IntPtr h) { IntPtr a = SetThreadDpiAwarenessContext(PorMonitor); try { return Retangulo(h); } finally { SetThreadDpiAwarenessContext(a); } }
        public static RECT DentroReal(IntPtr h) { IntPtr a = SetThreadDpiAwarenessContext(PorMonitor); try { return Dentro(h); } finally { SetThreadDpiAwarenessContext(a); } }
        public static RECT MonitorReal(IntPtr h) {
            IntPtr a = SetThreadDpiAwarenessContext(PorMonitor);
            try { MONITORINFO i = new MONITORINFO(); i.Tam = Marshal.SizeOf(typeof(MONITORINFO)); GetMonitorInfo(MonitorFromWindow(h, 2), ref i); return i.Tudo; } finally { SetThreadDpiAwarenessContext(a); }
        }
        public static void MoverReal(IntPtr h, IntPtr atras, int l, int t, int r, int b, uint flags) {
            IntPtr a = SetThreadDpiAwarenessContext(PorMonitor);
            try { SetWindowPos(h, atras, l, t, r - l, b - t, flags); } finally { SetThreadDpiAwarenessContext(a); }
        }

        // Mostra só o retângulo (l, t, r, b) da janela, em pixels de verdade. O emulador refaz o recorte dele (o contorno da moldura) quando a janela muda, então quem
        // chama repete isto a cada volta, e só há o que fazer se o recorte de agora não é este.
        public static void Recortar(IntPtr h, int l, int t, int r, int b) {
            RECT a; if (GetWindowRgnBox(h, out a) == 2 && a.L == l && a.T == t && a.R == r && a.B == b) return;      // SIMPLEREGION
            SetWindowRgn(h, CreateRectRgn(l, t, r, b), true);
        }
        public static void TirarRecorte(IntPtr h) { SetWindowRgn(h, IntPtr.Zero, true); }

        // A janela em uso, se ela está no monitor de "h" e não é ele nem nossa ("eu"); senão, zero. As configurações do emulador (engrenagem) contam
        // como outro programa: a janela é do mesmo processo, mas independente, e ficaria escondida atrás do aparelho.
        [DllImport("user32.dll")] static extern IntPtr GetAncestor(IntPtr h, uint f);
        public static IntPtr OutroPrograma(IntPtr h, int eu) {
            IntPtr f = GetForegroundWindow(); if (f == IntPtr.Zero || GetAncestor(f, 3) == h) return IntPtr.Zero;      // GA_ROOTOWNER: o aparelho ou um aviso dele
            uint pid; GetWindowThreadProcessId(f, out pid);
            if ((int)pid == eu || Screen.FromHandle(f).DeviceName != Screen.FromHandle(h).DeviceName) return IntPtr.Zero;
            return f;
        }
        // A janela filha em que o emulador desenha o Android, em pixels de verdade; vazia se não achou.
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindWindowEx(IntPtr pai, IntPtr depois, string classe, string titulo);
        public static RECT Desenho(IntPtr h) { IntPtr f = FindWindowEx(h, IntPtr.Zero, "subWin", null); return f == IntPtr.Zero ? new RECT() : RetanguloReal(f); }
        // "h" está na frente de "fundo"?
        public static bool NaFrenteDe(IntPtr h, IntPtr fundo) { for (IntPtr j = GetWindow(fundo, 3); j != IntPtr.Zero; j = GetWindow(j, 3)) if (j == h) return true; return false; }
        // Na frente de tudo (atras = zero) ou logo atrás de outra janela; o fundo preto vai junto, por baixo. Com NOOWNERZORDER, como no ColocarAcima.
        public static void Empilhar(IntPtr h, FundoPreto fundo, IntPtr atras) {
            SetWindowPos(h, atras == IntPtr.Zero ? (IntPtr)(-1) : atras, 0, 0, 0, 0, 0x0213);
            fundo.Solto = true;
            try { SetWindowPos(fundo.Handle, h, 0, 0, 0, 0, 0x0013); } finally { fundo.Solto = false; }
        }
    }

    // O preto em volta do aparelho em tela cheia. Só o Empilhar o muda de lugar na pilha de janelas: nos testes ele apareceu de repente na frente do
    // emulador, e o clique no botão de sair se perdia. Toda mudança passa antes por WM_WINDOWPOSCHANGING, e aqui é recusada.
    public class FundoPreto : Form {
        [StructLayout(LayoutKind.Sequential)] struct WINDOWPOS { public IntPtr h, atras; public int x, y, cx, cy; public uint flags; }
        public bool Solto;
        protected override void WndProc(ref Message m) {
            if (m.Msg == 0x0046 && !Solto) {
                WINDOWPOS p = (WINDOWPOS)Marshal.PtrToStructure(m.LParam, typeof(WINDOWPOS));
                if ((p.flags & 0x0004) == 0) { p.flags |= 0x0004; Marshal.StructureToPtr(p, m.LParam, false); }      // SWP_NOZORDER
            }
            base.WndProc(ref m);
        }
        public FundoPreto() { FormBorderStyle = FormBorderStyle.None; ShowInTaskbar = false; StartPosition = FormStartPosition.Manual; BackColor = Color.Black; Text = "Fundo da tela cheia"; }
        protected override bool ShowWithoutActivation { get { return true; } }
        protected override CreateParams CreateParams {
            get { CreateParams p = base.CreateParams; p.Style |= unchecked((int)0x80000000); p.ExStyle |= 0x08000000 | 0x00000080; return p; }
        }
    }

    // Área clicável quase invisível, posta sobre o ícone desenhado na moldura. Clicar abre o painel.
    public class AreaClique : Form {
        Dica dica;
        public AreaClique() {
            FormBorderStyle = FormBorderStyle.None; ShowInTaskbar = false; StartPosition = FormStartPosition.Manual;
            BackColor = Color.White; Cursor = Cursors.Hand; TabStop = false; Opacity = 0.02;
        }
        public void Rotular(string texto) { if (dica == null) dica = new Dica(this); dica.Texto = texto; }
        protected override bool ShowWithoutActivation { get { return true; } }
        protected override CreateParams CreateParams {
            get { CreateParams p = base.CreateParams; p.Style |= unchecked((int)0x80000000); p.ExStyle |= 0x08000000 | 0x00000080; return p; }
        }
        protected override void OnMouseEnter(EventArgs e) { Opacity = 0.2; base.OnMouseEnter(e); }    // brilho discreto ao passar o mouse
        protected override void OnMouseLeave(EventArgs e) { Opacity = 0.02; base.OnMouseLeave(e); }
    }

    // O balão com a explicação, quando o mouse para em cima de um botão. O automático do ToolTip (SetToolTip) nunca aparecia aqui, nem com
    // ShowAlways: estas janelas não são ativadas. Por isso o tempo é contado e o balão é mostrado à mão, logo abaixo do botão.
    public class Dica {
        public string Texto = "";
        readonly ToolTip balao = new ToolTip();
        readonly System.Windows.Forms.Timer espera = new System.Windows.Forms.Timer();
        public Dica(Form dono) {
            espera.Interval = 450;
            espera.Tick += delegate { espera.Stop(); try { balao.Show(Texto, dono, 0, dono.Height + 6, 8000); } catch { } };
            dono.MouseEnter += delegate { espera.Stop(); espera.Start(); };
            dono.MouseLeave += delegate { espera.Stop(); balao.Hide(dono); };
            dono.MouseDown += delegate { espera.Stop(); balao.Hide(dono); };
            dono.Disposed += delegate { espera.Dispose(); balao.Dispose(); };
        }
    }

    // O botãozinho: um círculo com o ícone de menu, de tamanho FIXO (o rótulo aparece como dica ao passar o mouse). Um botão que
    // mudava de tamanho no "hover" perdia o clique: a janela se movia debaixo do ponteiro.
    public class BotaoBarra : Form {
        [StructLayout(LayoutKind.Sequential)] struct TAM { public int cx, cy; }
        [StructLayout(LayoutKind.Sequential)] struct PONTO { public int x, y; }
        [StructLayout(LayoutKind.Sequential, Pack = 1)] struct MISTURA { public byte Op, Flags, Alfa, Formato; }
        [DllImport("user32.dll")] static extern bool UpdateLayeredWindow(IntPtr h, IntPtr hdcDst, IntPtr pptDst, ref TAM psize, IntPtr hdcSrc, ref PONTO pptSrc, int crKey, ref MISTURA pblend, int flags);
        [DllImport("user32.dll")] static extern IntPtr GetDC(IntPtr h);
        [DllImport("user32.dll")] static extern int ReleaseDC(IntPtr h, IntPtr dc);
        [DllImport("gdi32.dll")] static extern IntPtr CreateCompatibleDC(IntPtr dc);
        [DllImport("gdi32.dll")] static extern bool DeleteDC(IntPtr dc);
        [DllImport("gdi32.dll")] static extern IntPtr SelectObject(IntPtr dc, IntPtr o);
        [DllImport("gdi32.dll")] static extern bool DeleteObject(IntPtr o);
        public int Tipo;                // 0 = engrenagem (configurações), 1 = câmera (copiar o print), 2 = girar o aparelho, 3 = X (fechar), 4 = aplicar carga, 5 = resolução (texto), 6 = tela cheia
        int resultado;                  // 0 = normal, 1 = deu certo (visto verde), 2 = falhou (X vermelho); volta sozinho ao normal
        System.Windows.Forms.Timer relogio = new System.Windows.Forms.Timer();
        bool sobre;
        float k = 1f;
        Dica dica;
        public int Lado { get { return (int)(26 * k); } }
        // (Tipo 5) o botão de texto. A largura é fixa, para "1080x2400": com ela mudando, os botões ao lado sairiam de baixo do ponteiro.
        public void DefinirTexto(string t) { Text = t; Size = new Size((int)(72 * k), Lado); Redesenhar(); }
        static GraphicsPath Arredondado(float x, float y, float w, float h, float r) {
            GraphicsPath c = new GraphicsPath(); float d = r * 2f;
            c.AddArc(x, y, d, d, 180, 90); c.AddArc(x + w - d, y, d, d, 270, 90);
            c.AddArc(x + w - d, y + h - d, d, d, 0, 90); c.AddArc(x, y + h - d, d, d, 90, 90);
            c.CloseFigure(); return c;
        }
        // A cor da moldura da janela (o fundo do botão é ela; o ícone é branco ou preto, o que contrastar mais). Chega do script.
        Color moldura = Color.FromArgb(17, 20, 24);
        bool vertical;                  // (Tipo 2) o aparelho está em pé agora: o ícone mostra o aparelho deitado, que é para onde o botão leva
        bool cheia;                     // (Tipo 6) está em tela cheia agora: as setas do ícone apontam para dentro
        public void DefinirCheia(bool v) { if (v != cheia) { cheia = v; Redesenhar(); } }
        public void DefinirVertical(bool v) { if (v != vertical) { vertical = v; Redesenhar(); } }
        public void Moldura(int argb) {
            if (argb == 0) return;
            Color c = Color.FromArgb(255, Color.FromArgb(argb));
            if (c.ToArgb() != moldura.ToArgb()) { moldura = c; Redesenhar(); }
        }
        static double Luz(Color c) {     // luminância relativa (WCAG)
            Func<int, double> f = delegate (int v) { double x = v / 255.0; return x <= 0.03928 ? x / 12.92 : Math.Pow((x + 0.055) / 1.055, 2.4); };
            return 0.2126 * f(c.R) + 0.7152 * f(c.G) + 0.0722 * f(c.B);
        }
        static Color Misturar(Color a, Color b, double t) {
            return Color.FromArgb((int)(a.R + (b.R - a.R) * t), (int)(a.G + (b.G - a.G) * t), (int)(a.B + (b.B - a.B) * t));
        }

        public BotaoBarra() {
            FormBorderStyle = FormBorderStyle.None; ShowInTaskbar = false; StartPosition = FormStartPosition.Manual;
            BackColor = Color.White; Cursor = Cursors.Hand; TabStop = false;
            SetStyle(ControlStyles.OptimizedDoubleBuffer | ControlStyles.AllPaintingInWmPaint | ControlStyles.UserPaint | ControlStyles.ResizeRedraw, true);
            using (Graphics g = CreateGraphics()) { k = g.DpiX / 96f; }
            Size = new Size(Lado, Lado);
            relogio.Interval = 1600;
            relogio.Tick += delegate { relogio.Stop(); resultado = 0; Redesenhar(); };
        }
        public void Rotular(string texto) { if (dica == null) dica = new Dica(this); dica.Texto = texto; }
        // Mostra por um instante se a ação do botão deu certo ou não.
        public void Piscar(bool ok) { resultado = ok ? 1 : 2; Redesenhar(); relogio.Stop(); relogio.Start(); }
        protected override void Dispose(bool descartar) { if (descartar) relogio.Dispose(); base.Dispose(descartar); }
        protected override bool ShowWithoutActivation { get { return true; } }
        protected override CreateParams CreateParams {
            get { CreateParams p = base.CreateParams; p.Style |= unchecked((int)0x80000000); p.ExStyle |= 0x08000000 | 0x00000080 | 0x00080000; return p; }   // POPUP; NOACTIVATE | TOOLWINDOW | LAYERED (transparência por pixel: borda suave)
        }
        public void Atualizar() { Redesenhar(); }
        protected override void OnMouseEnter(EventArgs e) { sobre = true; Redesenhar(); base.OnMouseEnter(e); }
        protected override void OnMouseLeave(EventArgs e) { sobre = false; Redesenhar(); base.OnMouseLeave(e); }
        // Janela com transparência por pixel (WS_EX_LAYERED): o botão é desenhado num bitmap ARGB e entregue ao Windows, então a borda
        // arredondada tem suavização. Com um recorte (Region) a borda saía serrilhada, em qualquer raio.
        protected override void OnHandleCreated(EventArgs e) { base.OnHandleCreated(e); Redesenhar(); }
        protected override void OnVisibleChanged(EventArgs e) { base.OnVisibleChanged(e); if (Visible) Redesenhar(); }
        protected override void OnPaint(PaintEventArgs e) { }
        protected override void OnPaintBackground(PaintEventArgs e) { }
        void Redesenhar() {
            if (!IsHandleCreated) return;
            IntPtr tela = IntPtr.Zero, mem = IntPtr.Zero, hbmp = IntPtr.Zero, antigo = IntPtr.Zero;
            try {
                using (Bitmap bmp = new Bitmap(Width, Lado, PixelFormat.Format32bppPArgb)) {
                    using (Graphics g = Graphics.FromImage(bmp)) { g.Clear(Color.Transparent); Pintar(g); }
                    tela = GetDC(IntPtr.Zero); mem = CreateCompatibleDC(tela);
                    hbmp = bmp.GetHbitmap(Color.FromArgb(0)); antigo = SelectObject(mem, hbmp);
                    TAM tam = new TAM(); tam.cx = Width; tam.cy = Lado;
                    PONTO origem = new PONTO();
                    MISTURA mistura = new MISTURA(); mistura.Op = 0; mistura.Flags = 0; mistura.Alfa = 255; mistura.Formato = 1;   // AC_SRC_OVER, alfa por pixel
                    UpdateLayeredWindow(Handle, tela, IntPtr.Zero, ref tam, mem, ref origem, 0, ref mistura, 2);
                }
            } catch { }
            finally {
                if (mem != IntPtr.Zero && antigo != IntPtr.Zero) SelectObject(mem, antigo);
                if (hbmp != IntPtr.Zero) DeleteObject(hbmp);
                if (mem != IntPtr.Zero) DeleteDC(mem);
                if (tela != IntPtr.Zero) ReleaseDC(IntPtr.Zero, tela);
            }
        }
        void Pintar(Graphics g) {
            g.SmoothingMode = SmoothingMode.AntiAlias; g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            bool escuro = Luz(moldura) <= 0.179;                       // abaixo disso o branco contrasta mais que o preto
            Color tinta = escuro ? Color.White : Color.Black;
            Color fundo = moldura;
            bool fechar = (Tipo == 3);                                  // o X fica vermelho com o mouse em cima, como o de qualquer janela
            if (sobre) fundo = fechar ? Misturar(moldura, Color.FromArgb(214, 48, 49), 0.88) : Misturar(moldura, tinta, 0.16);
            using (GraphicsPath forma = Arredondado(0f, 0f, Width, Lado, 8f * k)) using (SolidBrush pincel = new SolidBrush(fundo)) g.FillPath(pincel, forma);
            Color icone = Color.FromArgb(sobre ? 255 : 205, fechar && sobre ? Color.White : tinta);
            Color acerto = escuro ? Color.FromArgb(74, 222, 128) : Color.FromArgb(21, 128, 61), erro = escuro ? Color.FromArgb(248, 113, 113) : Color.FromArgb(185, 28, 28);
            float cx = Width / 2f, cy = Lado / 2f;
            if (resultado != 0) {
                using (Pen pr = new Pen(resultado == 1 ? acerto : erro, 2f * k)) {
                    pr.StartCap = LineCap.Round; pr.EndCap = LineCap.Round; pr.LineJoin = LineJoin.Round;
                    if (resultado == 1) g.DrawLines(pr, new PointF[] { new PointF(cx - 4.6f * k, cy + 0.2f * k), new PointF(cx - 1.4f * k, cy + 3.4f * k), new PointF(cx + 5f * k, cy - 3.6f * k) });
                    else { g.DrawLine(pr, cx - 3.8f * k, cy - 3.8f * k, cx + 3.8f * k, cy + 3.8f * k); g.DrawLine(pr, cx - 3.8f * k, cy + 3.8f * k, cx + 3.8f * k, cy - 3.8f * k); }
                }
                return;
            }
            if (Tipo == 5) {
                g.TextRenderingHint = System.Drawing.Text.TextRenderingHint.AntiAliasGridFit;
                using (Font f = new Font("Segoe UI", 11.5f * k, FontStyle.Bold, GraphicsUnit.Pixel)) using (SolidBrush b = new SolidBrush(icone)) using (StringFormat s = new StringFormat(StringFormat.GenericTypographic)) {
                    s.Alignment = StringAlignment.Center; s.LineAlignment = StringAlignment.Center;
                    g.DrawString(Text, f, b, new RectangleF(0f, 0f, Width, Lado), s);
                }
                return;
            }
            using (Pen pena = new Pen(icone, 1.5f * k)) {
                pena.StartCap = LineCap.Round; pena.EndCap = LineCap.Round; pena.LineJoin = LineJoin.Round;
                if (Tipo == 2) {
                    // o aparelho no formato de destino (deitado se agora está em pé, e vice-versa), com um risquinho no lado da base, e uma seta de giro
                    float rw = (vertical ? 12.4f : 8f) * k, rh = (vertical ? 8f : 12.4f) * k;
                    using (GraphicsPath corpo = Arredondado(cx - rw / 2f, cy - rh / 2f, rw, rh, 1.8f * k)) g.DrawPath(pena, corpo);
                    if (vertical) g.DrawLine(pena, cx + rw / 2f - 2.6f * k, cy - 1f * k, cx + rw / 2f - 2.6f * k, cy + 1f * k);
                    else g.DrawLine(pena, cx - 1f * k, cy + rh / 2f - 2.6f * k, cx + 1f * k, cy + rh / 2f - 2.6f * k);
                    float ra = 9.2f * k, ini = -75f, varrido = 80f;      // arco no lado direito, longe do aparelho e do canto arredondado
                    g.DrawArc(pena, cx - ra, cy - ra, 2 * ra, 2 * ra, ini, varrido);
                    double th = (ini + varrido) * Math.PI / 180.0;
                    PointF ponta = new PointF(cx + ra * (float)Math.Cos(th), cy + ra * (float)Math.Sin(th));
                    PointF dir = new PointF(-(float)Math.Sin(th), (float)Math.Cos(th)), nor = new PointF((float)Math.Cos(th), (float)Math.Sin(th));
                    float cab = 2.4f * k, lar = 1.9f * k;
                    g.DrawLines(pena, new PointF[] { new PointF(ponta.X - cab * dir.X + lar * nor.X, ponta.Y - cab * dir.Y + lar * nor.Y), ponta,
                                                      new PointF(ponta.X - cab * dir.X - lar * nor.X, ponta.Y - cab * dir.Y - lar * nor.Y) });
                } else if (Tipo == 1) {
                    // câmera: corpo de cantos arredondados, a saliência do visor em cima e a lente
                    float x0 = cx - 6.6f * k, y0 = cy - 3.6f * k, larg = 13.2f * k, alt = 9.6f * k;
                    using (GraphicsPath corpo = Arredondado(x0, y0, larg, alt, 2.4f * k)) g.DrawPath(pena, corpo);
                    g.DrawLines(pena, new PointF[] { new PointF(cx - 2.6f * k, y0), new PointF(cx - 1.6f * k, y0 - 2f * k), new PointF(cx + 1.6f * k, y0 - 2f * k), new PointF(cx + 2.6f * k, y0) });
                    g.DrawEllipse(pena, cx - 2.5f * k, cy + 1.2f * k - 2.5f * k, 5f * k, 5f * k);
                } else if (Tipo == 4) {
                    // carga: uma pasta com folhas e, no canto, um quadro com a seta para baixo. Desenhado numa grade de 512 e reduzido; o traço é
                    // mais fino que o dos outros ícones, que têm menos detalhe.
                    float e = 19f * k / 512f;
                    GraphicsState antes = g.Save();
                    g.TranslateTransform(cx - 256 * e, cy - 256 * e); g.ScaleTransform(e, e);
                    pena.Width = 1.05f * k / e;
                    using (GraphicsPath fundos = new GraphicsPath()) {          // a folha de trás
                        fundos.AddLine(138, 50, 138, 24); fundos.AddArc(138, 8, 32, 32, 180, 90); fundos.AddArc(384, 8, 32, 32, 270, 90); fundos.AddLine(416, 24, 416, 130);
                        g.DrawPath(pena, fundos);
                    }
                    using (GraphicsPath folha = new GraphicsPath()) {           // a da frente
                        folha.AddLine(64, 208, 64, 66); folha.AddArc(64, 50, 32, 32, 180, 90); folha.AddArc(310, 50, 32, 32, 270, 90); folha.AddLine(342, 66, 342, 160);
                        g.DrawPath(pena, folha);
                    }
                    g.DrawLine(pena, 104, 106, 304, 106); g.DrawLine(pena, 104, 160, 224, 160);
                    using (GraphicsPath pasta = new GraphicsPath()) {
                        pasta.AddLine(232, 480, 64, 480); pasta.AddArc(30, 412, 68, 68, 90, 90); pasta.AddArc(30, 215, 68, 68, 180, 90);
                        pasta.AddBezier(222, 215, 262, 212, 246, 166, 288, 164); pasta.AddArc(398, 164, 52, 52, 270, 90); pasta.AddLine(450, 190, 450, 284);
                        g.DrawPath(pena, pasta);
                    }
                    using (GraphicsPath etiqueta = Arredondado(75, 287, 133, 41, 12)) g.DrawPath(pena, etiqueta);
                    using (GraphicsPath quadro = Arredondado(264, 288, 216, 216, 44)) g.DrawPath(pena, quadro);
                    using (SolidBrush cheio = new SolidBrush(icone))
                        g.FillPolygon(cheio, new PointF[] { new PointF(342, 316), new PointF(398, 316), new PointF(398, 382), new PointF(442, 382), new PointF(370, 470), new PointF(298, 382), new PointF(342, 382) });
                    g.Restore(antes);
                } else if (Tipo == 6) {
                    // os quatro cantos de uma tela: para fora (entrar) ou virados para dentro (sair)
                    float d = 5.6f * k, s = 3.4f * k;
                    foreach (int sx in new int[] { -1, 1 }) foreach (int sy in new int[] { -1, 1 }) {
                        float q = cheia ? d - s : d, v = cheia ? s : -s;
                        g.DrawLines(pena, new PointF[] { new PointF(cx + sx * (q + v), cy + sy * q), new PointF(cx + sx * q, cy + sy * q), new PointF(cx + sx * q, cy + sy * (q + v)) });
                    }
                } else if (Tipo == 3) {
                    float d = 4.3f * k;
                    g.DrawLine(pena, cx - d, cy - d, cx + d, cy + d); g.DrawLine(pena, cx - d, cy + d, cx + d, cy - d);
                } else {
                    // engrenagem: contorno com oito dentes trapezoidais e o furo no meio
                    float ri = 4.7f * k, ro = 6.7f * k;
                    PointF[] dentes = new PointF[32];
                    for (int t = 0; t < 8; t++) {
                        double c = t * Math.PI / 4;
                        double[] ang = { c - 0.30, c - 0.20, c + 0.20, c + 0.30 }; float[] raio = { ri, ro, ro, ri };
                        for (int q = 0; q < 4; q++) dentes[t * 4 + q] = new PointF(cx + raio[q] * (float)Math.Cos(ang[q]), cy + raio[q] * (float)Math.Sin(ang[q]));
                    }
                    g.DrawPolygon(pena, dentes);
                    g.DrawEllipse(pena, cx - 2.1f * k, cy - 2.1f * k, 4.2f * k, 4.2f * k);
                }
            }
        }
    }
}
'@
[void][InForma.Janelas]::SetProcessDPIAware()

$P = Get-Pastas (Split-Path $PSScriptRoot -Parent)
Initialize-Ambiente $P
Initialize-Log $P 'barra'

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
$script:Parado = 0
$script:Volta = 0

# Abre as configurações do emulador ("Extended Controls"): é o botão "..." no pé da barra lateral, que fica escondida. O emulador não tem
# comando para isso, então o clique vai por mensagem à janela da barra (uma janela escondida recebe a mensagem do mesmo jeito) no ponto
# do botão: no meio e a 26 px do fim (na escala da tela). A barra segue escondida.
function Open-ConfiguracoesDoEmulador([double]$Esc) {
    $barra = [InForma.Janelas]::Barra
    if ($barra -eq [IntPtr]::Zero) { return $false }
    $m = [InForma.Janelas]::Retangulo($barra)
    $cx = [int](($m.R - $m.L) / 2); $cy = ($m.B - $m.T) - [int](26 * $Esc)
    $lp = [IntPtr](($cy -shl 16) -bor $cx)
    [void][InForma.Janelas]::PostMessage($barra, 0x0201, [IntPtr]1, $lp)
    Start-Sleep -Milliseconds 80
    [void][InForma.Janelas]::PostMessage($barra, 0x0202, [IntPtr]0, $lp)
    return $true
}

# A engrenagem: as configurações do emulador.
$btn = New-Object InForma.BotaoBarra
$btn.Tipo = 0
$btn.Rotular('Configurações do emulador')
$btn.Add_Click({
    $ok = $false
    try { $ok = Open-ConfiguracoesDoEmulador ($btn.Lado / 26.0) } catch { }
    Write-Log "configurações do emulador: clique enviado=$ok"
    if (-not $ok) { $btn.Rotular('Não consegui abrir: a janela do emulador ainda não está pronta.'); $btn.Piscar($false) }
})
$btn.Handle | Out-Null     # cria a janela (sem mostrar)

# O X: fecha o emulador pelo console (guarda o estado do aparelho, como o fechar da janela). Não espera: o laço abaixo termina sozinho
# quando os processos saem.
$btnFechar = New-Object InForma.BotaoBarra
$btnFechar.Tipo = 3
$btnFechar.Rotular('Fechar o emulador')
$btnFechar.Add_Click({
    Write-Log 'fechar o emulador pelo botão X'
    $antes = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try { & $P.Adb emu kill 2>&1 | Out-Null } catch { Write-Log "fechar falhou: $($_.Exception.Message)" 'AVISO' } finally { $ErrorActionPreference = $antes }
})
$btnFechar.Handle | Out-Null

# O botão de tela cheia. O clique só marca o pedido; quem entra e sai é o laço (Update-TelaCheia).
$script:Moldura = Get-TelaNaMoldura $SkinDir
$script:Cheia = $null; $script:PediuCheia = $false
$btnCheia = New-Object InForma.BotaoBarra
$btnCheia.Tipo = 6
$btnCheia.Text = 'Tela cheia'
$btnCheia.Rotular('Tela cheia')
$btnCheia.Add_Click({
    if (-not $script:Cheia -and (Test-IniciandoAparelho)) { $btnCheia.Rotular('O aparelho ainda está iniciando. Tente de novo daqui a pouco.'); $btnCheia.Piscar($false); return }
    if ($script:Passeio) { return }              # os balões apontam para os botões, que em tela cheia somem
    $script:PediuCheia = $true
})
$btnCheia.Handle | Out-Null

# O botão de câmera: copia o print do aparelho para a área de transferência. Uma tela a cada clique; o resultado aparece no próprio botão.
$script:DicaPrint = 'Copiar um print da tela para a área de transferência'
$btnPrint = New-Object InForma.BotaoBarra
$btnPrint.Tipo = 1
$btnPrint.Rotular($script:DicaPrint)
$btnPrint.Add_Click({
    $r = Copy-PrintDoAparelho $P
    $btnPrint.Rotular($(if ($r.Ok) { $script:DicaPrint } else { "Não copiou: $($r.Mensagem)" }))
    $btnPrint.Piscar($r.Ok)
    Write-Log "print da tela: ok=$($r.Ok) $($r.Mensagem)" $(if ($r.Ok) { 'INFO' } else { 'AVISO' })
})
$btnPrint.Handle | Out-Null

# O botão de girar: o aparelho em pé (vertical) ou deitado. A janela gira junto, então o botão só cuida de falhas (o X); o ícone e a dica
# seguem a orientação da janela, que o laço abaixo confere.
$script:Vertical = $false
$script:DicaDeitado = 'Girar o aparelho para horizontal (deitado)'
$script:DicaEmPe = 'Girar o aparelho para vertical (em pé)'
$btnGirar = New-Object InForma.BotaoBarra
$btnGirar.Tipo = 2
$btnGirar.Rotular($script:DicaEmPe)
$btnGirar.Add_Click({
    $r = Set-OrientacaoDoAparelho $P $(if ($script:Vertical) { 'Horizontal' } else { 'Vertical' })
    if (-not $r.Ok) {
        $btnGirar.Rotular("Não girou: $($r.Mensagem)")
        $btnGirar.Piscar($false)
        Write-Log "girar aparelho falhou: $($r.Mensagem)" 'AVISO'
    }
})
$btnGirar.Handle | Out-Null

# O botão de resolução: mostra a que está valendo e abre a lista das outras (resolucao-janela.ps1). A escolha só é marcada aqui; quem troca é o
# laço, sem esperar pelo Android (Update-TrocaDeTela).
$script:Aparelho = $Cfg.Avds | Where-Object { $_.Chave -eq $Perfil } | Select-Object -First 1
$script:Telas = @(Get-TelasDoAparelho $script:Aparelho)
$script:TelaAtual = Get-TelaEscolhida $P $script:Aparelho
$script:Lista = $null; $script:TelaPedida = $null; $script:Troca = $null
$btnTela = New-Object InForma.BotaoBarra
$btnTela.Tipo = 5
function Set-RotuloDaTela { $btnTela.DefinirTexto($script:TelaAtual.Nome); $btnTela.Rotular("Resolução do aparelho: $($script:TelaAtual.Nome)`nClique para trocar") }
Set-RotuloDaTela
$btnTela.Add_Click({
    if ($script:Troca) { return }
    if ($script:Lista -and $script:Lista.Visible) { $script:Lista.Hide(); return }
    if (Test-IniciandoAparelho) { $btnTela.Rotular('O aparelho ainda está iniciando. Tente de novo daqui a pouco.'); $btnTela.Piscar($false); return }
    try {
        if (-not $script:Lista) {
            . "$PSScriptRoot\resolucao-janela.ps1"
            $script:Lista = New-Object InForma.ListaDeTelas
            if (Test-PainelAcompanhaTela $script:Aparelho) { $script:Lista.Avisar('Texto nítido ao reabrir o emulador.') }
            $script:Lista.Add_Escolhida({ $script:TelaPedida = $script:Telas[$script:Lista.Indice] })
        }
        $nomes = [string[]]@($script:Telas | ForEach-Object { $_.Nome })
        $script:Lista.Definir($nomes, [string[]]@($script:Telas | ForEach-Object { $_.Rotulo }), [array]::IndexOf($nomes, $script:TelaAtual.Nome))
        $wa = [System.Windows.Forms.Screen]::FromHandle($btnTela.Handle).WorkingArea
        $px = [Math]::Max($wa.Left, [Math]::Min($btnTela.Right - $script:Lista.Width, $wa.Right - $script:Lista.Width))
        $script:Lista.Abrir($px, $btnTela.Bottom + [int](6 * $btnTela.Lado / 26.0))
    } catch { Write-LogErro 'lista de resoluções' $_; $btnTela.Piscar($false) }
})
$btnTela.Handle | Out-Null

# Chamado a cada volta do laço: começa a troca pedida na lista e, quando o Android responde, guarda a escolha.
function Update-TrocaDeTela {
    if ($script:Troca) {
        $r = Step-TrocaDeTela $script:Troca
        if (-not $r) { return }
        if ($r.Ok) { $script:TelaAtual = $script:Troca.Tela; [void](Save-TelaEscolhida $P $script:Aparelho $script:TelaAtual.Nome) }
        Set-RotuloDaTela
        if (-not $r.Ok) { $btnTela.Rotular("Não trocou: $($r.Mensagem)") }
        $btnTela.Piscar($r.Ok)
        Write-Log "resolução pelo botão: pedida=$($script:Troca.Tela.Nome) ok=$($r.Ok) $($r.Mensagem)" $(if ($r.Ok) { 'INFO' } else { 'AVISO' })
        $script:Troca = $null
    }
    elseif ($script:TelaPedida) {
        $t = $script:TelaPedida; $script:TelaPedida = $null
        if ($t.Nome -eq $script:TelaAtual.Nome) { return }
        $btnTela.DefinirTexto('...')
        $script:Troca = Start-TrocaDeTela $P $t
    }
}

# O botão de carga: aplica um backup ou banco pronto no EqM Móvel instalado no aparelho. Tudo acontece no Carga.ps1, à parte: perguntas, cópia
# e erros são dele, e este laço não pode parar para esperar.
$btnCarga = New-Object InForma.BotaoBarra
$btnCarga.Tipo = 4
$btnCarga.Rotular("Aplicar uma carga no EqM Móvel`nEscolha um backup (.zip) ou um banco (.db) com a pasta Anexos")
$btnCarga.Add_Click({
    try {
        Start-Process -FilePath (Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe') -WindowStyle Hidden `
            -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-STA', '-WindowStyle', 'Hidden', '-File', "`"$PSScriptRoot\Carga.ps1`"")
    } catch { Write-Log "Carga.ps1 não iniciou: $($_.Exception.Message)" 'AVISO'; $btnCarga.Piscar($false) }
})
$btnCarga.Handle | Out-Null

$ov = New-Object InForma.AreaClique
$ov.Rotular('Abrir o painel do emulador')
$ov.Add_Click({
    try {
        Start-Process -FilePath (Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe') -WindowStyle Hidden `
            -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', "`"$PSScriptRoot\Painel.ps1`"")
    } catch { }
})
$ov.Handle | Out-Null

# Faz a janela caber na área útil do monitor onde ela está (sem a barra de tarefas), deixando em cima o espaço dos botões. Só reduz (nunca
# amplia) e mantém a proporção, que o emulador exige; depois puxa a janela para dentro dos quatro lados. $Area é só para teste.
function Set-JanelaNaTela($Janela, [double]$Esc, $Area = $null) {
    $rm = [InForma.Janelas]::Retangulo($Janela)
    if (-not $Area) { $Area = [System.Windows.Forms.Screen]::FromHandle($Janela).WorkingArea }
    $margem = [int](4 * $Esc); $topo = [int](40 * $Esc)           # o botão fica acima da janela: ~26 px + folga
    $w = $rm.R - $rm.L; $h = $rm.B - $rm.T
    $r = [Math]::Min(1.0, [Math]::Min(($Area.Width - 2 * $margem) / [double]$w, ($Area.Height - $topo - $margem) / [double]$h))
    if ($r -lt 0.999) {
        [void][InForma.Janelas]::SetWindowPos($Janela, [IntPtr]::Zero, 0, 0, [int][Math]::Floor($w * $r), [int][Math]::Floor($h * $r), 0x0016)   # NOMOVE | NOZORDER | NOACTIVATE
        Start-Sleep -Milliseconds 500
        $rm = [InForma.Janelas]::Retangulo($Janela); $w = $rm.R - $rm.L; $h = $rm.B - $rm.T
    }
    $x = [Math]::Max($Area.Left + $margem, [Math]::Min($rm.L, $Area.Right - $w - $margem))
    $y = [Math]::Max($Area.Top + $topo, [Math]::Min($rm.T, $Area.Bottom - $h - $margem))
    if ($x -ne $rm.L -or $y -ne $rm.T) { [void][InForma.Janelas]::SetWindowPos($Janela, [IntPtr]::Zero, $x, $y, 0, 0, 0x0015) }              # NOSIZE | NOZORDER | NOACTIVATE
    Write-Log "janela ajustada ao monitor: ${w}x$h (escala $([Math]::Round($r, 2))) em $x,$y; área $($Area.Width)x$($Area.Height)"
}

# ---------------------------------------------------------------- A tela cheia
function ConvertTo-Ret($R) { @{ L = $R.L; T = $R.T; R = $R.R; B = $R.B } }
function Get-MargensAgora($Janela, $Rm) { Get-MargensDaTela $script:Moldura $Rm $(if (-not $script:Moldura) { ConvertTo-Ret ([InForma.Janelas]::DentroReal($Janela)) }) }

# Põe a janela no tamanho e no lugar da tela cheia. É chamada ao entrar e quando o aparelho gira, e de novo 0,8 s depois de cada pedido, para
# conferir: o emulador leva uns 0,6 s para redesenhar o aparelho e acertar a proporção da janela.
function Set-JanelaCheia($Janela) {
    $rm = ConvertTo-Ret ([InForma.Janelas]::RetanguloReal($Janela)); $c = $script:Cheia; $marg = Get-MargensAgora $Janela $rm
    $j = Get-JanelaCheia $rm $marg $c.Real
    $d = ConvertTo-Ret ([InForma.Janelas]::Desenho($Janela)); $modo = 0x0014                          # NOZORDER | NOACTIVATE
    $passo = Get-PassoDaTelaCheia $rm $j $marg $(if ($d.R -gt $d.L) { $d }) $c.Vezes
    if ($passo -eq 'pronta') { $j = Get-JanelaCheia $rm $marg $c.Real $false; $modo = 0x0015 }       # só centra: NOSIZE
    else {
        if ($passo -eq 'insistir') { $j.R -= 16; $j.B -= [int](16 * ($j.B - $j.T) / ($j.R - $j.L)) }  # a conferência seguinte volta ao tamanho certo
        $c.Vezes++; $script:AjustarEm = (Get-Date).AddMilliseconds(800)
    }
    if ($modo -eq 0x0014 -or $j.L -ne $rm.L -or $j.T -ne $rm.T) { [InForma.Janelas]::MoverReal($Janela, [IntPtr]::Zero, $j.L, $j.T, $j.R, $j.B, $modo) }
}

function Enter-TelaCheia($Janela) {
    $m = [System.Windows.Forms.Screen]::FromHandle($Janela).Bounds
    # Criada antes de ir para o monitor: se já nasce num com outra escala, o Windows não converte a medida e ela não o cobre inteiro.
    $fundo = New-Object InForma.FundoPreto; [void]$fundo.Handle; $fundo.SetBounds($m.X, $m.Y, $m.Width, $m.Height); $fundo.Show()
    # Os botões ficam uns segundos à vista, para a pessoa ver onde está o de sair.
    # Antes e Real em pixels de verdade, para a janela do emulador; Monitor nas nossas coordenadas, para os botões e o mouse.
    $script:Cheia = @{ Antes = (ConvertTo-Ret ([InForma.Janelas]::RetanguloReal($Janela))); Real = (ConvertTo-Ret ([InForma.Janelas]::MonitorReal($Janela))); Monitor = @{ L = $m.Left; T = $m.Top; R = $m.Right; B = $m.Bottom }; Fundo = $fundo; Vezes = 0; Atras = $null; Ate = (Get-Date).AddSeconds(4) }
    $btnCheia.DefinirCheia($true); $btnCheia.Rotular("Sair da tela cheia`nPara ver estes botões, leve o mouse ao topo da tela")
    Set-JanelaCheia $Janela
    [void][InForma.Janelas]::SetForegroundWindow($Janela)
    Write-Log "tela cheia: entrou, monitor $($m.Width)x$($m.Height)"
}

function Exit-TelaCheia($Janela) {
    $c = $script:Cheia; $script:Cheia = $null
    try {
        $rm = [InForma.Janelas]::RetanguloReal($Janela); $v = Get-JanelaDeVolta $c.Antes (($rm.B - $rm.T) -gt ($rm.R - $rm.L))
        if (-not $script:Moldura) { [InForma.Janelas]::TirarRecorte($Janela) }
        [InForma.Janelas]::MoverReal($Janela, [IntPtr](-2), $v.L, $v.T, $v.R, $v.B, 0x0010)       # NOTOPMOST; NOACTIVATE
        $script:AjustarEm = (Get-Date).AddMilliseconds(800)
    } finally { $c.Fundo.Dispose(); $btnCheia.DefinirCheia($false); $btnCheia.Rotular('Tela cheia') }
    Write-Log 'tela cheia: saiu'
}

# Chamado a cada volta do laço com a janela do emulador visível. Entra e sai quando pedido e, em tela cheia, mantém o recorte (sem moldura) e a pilha: na
# frente de tudo enquanto o emulador está em uso ou a pessoa trabalha no outro monitor, e atrás do programa que ela abrir neste (Alt+Tab, menu Iniciar).
function Update-TelaCheia($Janela) {
    if ($script:PediuCheia) {
        $script:PediuCheia = $false
        if ($script:Cheia) { Exit-TelaCheia $Janela } else { Enter-TelaCheia $Janela }
    }
    if (-not $script:Cheia) { return }
    $c = $script:Cheia
    if (-not $script:Moldura) {
        $rm = ConvertTo-Ret ([InForma.Janelas]::RetanguloReal($Janela)); $r = Get-RecorteDaTela $rm (Get-MargensAgora $Janela $rm)
        [InForma.Janelas]::Recortar($Janela, $r.L, $r.T, $r.R, $r.B)
    }
    if (-not $c.Fundo.Visible) { $c.Fundo.Show(); $c.Atras = $null }
    $atras = [InForma.Janelas]::OutroPrograma($Janela, $PID)
    if ($atras -ne $c.Atras -or -not [InForma.Janelas]::NaFrenteDe($Janela, $c.Fundo.Handle)) { [InForma.Janelas]::Empilhar($Janela, $c.Fundo, $atras); $c.Atras = $atras }
    # com a lista aberta ou uma troca de resolução andando, eles ficam até a pessoa ver o resultado no botão
    if (($script:Lista -and $script:Lista.Visible) -or $script:TelaPedida -or $script:Troca) { $c.Ate = (Get-Date).AddSeconds(2) }
    $c.Ate = Get-LimiteDosBotoes $c.Ate (Get-Date) ([System.Windows.Forms.Cursor]::Position) $c.Monitor ([int](2 * $btnCheia.Lado))
}

# ---------------------------------------------------------------- O passeio pelos botões
$script:Passeio = $null; $script:Balao = $null; $script:Anel = $null; $script:Cartao = $null
$script:ProximoSinal = Get-Date; $script:PassoMostrado = ''; $script:UltimaPosicao = ''

# O Iniciar.ps1 deixa home\iniciando.flag enquanto prepara o aparelho (tela de carregando aberta). O passeio espera ela sumir, para os balões
# não aparecerem por cima de um Android ainda ligando. Uma marca com mais de 10 minutos é de uma abertura que morreu: não vale.
function Test-IniciandoAparelho {
    $f = Join-Path $P.Home 'iniciando.flag'
    try { (Test-Path -LiteralPath $f) -and (((Get-Date) - (Get-Item -LiteralPath $f).LastWriteTime).TotalMinutes -lt 10) } catch { $false }
}
function Get-RetDoControle($C) { @{ L = $C.Left; T = $C.Top; R = $C.Left + $C.Width; B = $C.Top + $C.Height } }

# O retângulo (na tela) e o tipo do alvo de um passo; $null se ele não existe agora (o passo é então descartado).
function Get-AlvoDoPasseio([string]$Alvo, $Rm, [double]$K) {
    $botoes = @{ 'btn-carga' = $btnCarga; 'btn-girar' = $btnGirar; 'btn-print' = $btnPrint; 'btn-tela' = $btnTela; 'btn-config' = $btn; 'btn-cheia' = $btnCheia; 'btn-fechar' = $btnFechar }
    if ($botoes.ContainsKey($Alvo)) { $c = $botoes[$Alvo]; if ($c.Visible) { return @{ Ret = (Get-RetDoControle $c); Tipo = 'botao' } } else { return $null } }
    $janela = @{ L = $Rm.L; T = $Rm.T; R = $Rm.R; B = $Rm.B }
    if ($Alvo -eq 'janela-emulador') { return @{ Ret = $janela; Tipo = 'janela' } }
    # Os balões da moldura só existem com moldura: sem ela (skin "sem moldura") não há botão do painel nem faixa de navegação desenhada,
    # e apontar para a parte de baixo da tela do Android não explicaria nada. O passo é descartado.
    if ($Alvo -eq 'moldura-painel') { if ($ov.Visible) { return @{ Ret = (Get-RetDoControle $ov); Tipo = 'botao' } } else { return $null } }
    if ($Alvo -eq 'moldura-navegacao') {
        if (-not $ov.Visible) { return $null }
        return @{ Ret = (Get-RetanguloDaNavegacao $janela (Get-RetDoControle $ov) $K); Tipo = 'navegacao' }
    }
    # A quina de baixo, à direita: onde se segura para redimensionar a janela do emulador.
    if ($Alvo -eq 'canto-da-janela') {
        $lado = [int](40 * $K)
        return @{ Ret = @{ L = $Rm.R - $lado; T = $Rm.B - $lado; R = $Rm.R; B = $Rm.B }; Tipo = 'botao' }
    }
    $null
}

# Os cliques do balão só marcam a ação; quem fecha e descarta as janelas é a volta seguinte do laço (não se descarta uma janela de dentro do evento dela).
function Invoke-AcaoDoPasseio([string]$Acao) { if ($script:Passeio) { [void](Step-Passeio $script:Passeio $Acao); $script:PassoMostrado = '' } }

function Start-Passeio {
    $s = Read-SinalDoPasseio $P
    if (-not $s) { return }
    $baloes = @(Get-BaloesDoRecado $P $s.Ids)
    if ($baloes.Count -eq 0) { Write-Log 'passeio: o recado não tem nenhum passo válido, dispensado' 'AVISO'; [void](Set-PasseioConcluido $P); return }
    try {
        . "$PSScriptRoot\passeio-janelas.ps1"      # só compila quando há passeio: quem nunca o faz não paga o tempo
        $script:Balao = New-Object InForma.BalaoPasseio
        $script:Anel = New-Object InForma.AnelPasseio
        $script:Balao.Add_Proximo({ Invoke-AcaoDoPasseio 'Proximo' })
        $script:Balao.Add_Voltar({ Invoke-AcaoDoPasseio 'Voltar' })
        $script:Balao.Add_Pular({ Invoke-AcaoDoPasseio 'Pular' })
    } catch {
        Write-LogErro 'passeio: não consegui criar as janelas' $_
        $script:Balao = $null; $script:Anel = $null; return
    }
    $script:Passeio = New-Passeio $baloes; $script:PassoMostrado = ''; $script:UltimaPosicao = ''
    Write-Log "passeio: começou com $($baloes.Count) passos"
}

function Hide-Passeio { foreach ($z in @($script:Balao, $script:Anel)) { if ($z -and $z.Visible) { $z.Hide() } } }

# $Como: 'Concluido' | 'Pulado' (a pessoa terminou ou dispensou: não volta mais) | 'Interrompido' (o emulador fechou: fica pendente).
function Stop-Passeio([string]$Como) {
    Write-Log "passeio: $Como"
    if ($Como -ne 'Interrompido') { [void](Set-PasseioConcluido $P) }
    foreach ($z in @($script:Balao, $script:Anel)) { if ($z) { try { $z.Hide(); $z.Dispose() } catch { } } }
    $script:Balao = $null; $script:Anel = $null; $script:Passeio = $null
}

# Chamado a cada volta do laço com a janela do emulador visível e os botões já no lugar.
function Update-Passeio($Principal, $Rm, [double]$K) {
    if ($script:Passeio) {
        if ($script:Passeio.Fim) { Stop-Passeio $script:Passeio.Fim; return }
    } else {
        if ((Get-Date) -lt $script:ProximoSinal) { return }
        $script:ProximoSinal = (Get-Date).AddSeconds(1)
        if (-not (Test-Path -LiteralPath (Get-ArquivoDoSinal $P))) { return }
        if (Test-IniciandoAparelho) { return }
        if ($script:Cheia) { $script:PediuCheia = $true; return }        # sai da tela cheia, e o passeio começa numa volta seguinte
        Start-Passeio
        if (-not $script:Passeio) { return }
    }
    $passo = Get-PassoDoPasseio $script:Passeio
    $alvo = Get-AlvoDoPasseio $passo.Alvo $Rm $K
    if (-not $alvo) {
        Write-Log "passeio: o alvo '$($passo.Alvo)' não existe agora, passo descartado" 'AVISO'
        [void](Remove-PassoDoPasseio $script:Passeio); $script:PassoMostrado = ''; return
    }
    $n = $script:Passeio.Passos.Count; $i = $script:Passeio.Indice
    if ("$i/$n" -ne $script:PassoMostrado) {
        $b = $script:Balao
        $b.Titulo = $passo.Titulo; $b.Texto = $passo.Texto; $b.Contador = "$($i + 1) de $n"; $b.TemVoltar = ($i -gt 0)
        $b.TextoPrimario = Get-TextoDoBotaoPrincipal $script:Passeio
        $script:Cartao = $b.Preparar(); $script:PassoMostrado = "$i/$n"; $script:UltimaPosicao = ''
        Write-Log "passeio: passo $($i + 1) de $n ($($passo.Id))"
    }
    $wa = [System.Windows.Forms.Screen]::FromHandle($Principal).WorkingArea
    $area = @{ L = $wa.Left; T = $wa.Top; R = $wa.Right; B = $wa.Bottom }
    $pos = Get-PosicaoDoBalao $alvo.Ret @{ W = $script:Cartao.Width; H = $script:Cartao.Height } $area $K $alvo.Tipo
    $assinatura = "$($pos.X),$($pos.Y),$($pos.Lado),$($pos.Seta)"
    if ($assinatura -ne $script:UltimaPosicao) { $script:Balao.Colocar($pos.X, $pos.Y, $pos.Lado, $pos.Seta); $script:UltimaPosicao = $assinatura }
    $r = $alvo.Ret
    $script:Anel.Definir((New-Object Drawing.Rectangle $r.L, $r.T, ($r.R - $r.L), ($r.B - $r.T)), ($alvo.Tipo -eq 'janela'))
    if (-not $script:Anel.Visible) { $script:Anel.Show() }
    if (-not $script:Balao.Visible) { $script:Balao.Show() }
    # Ordem na pilha: balão, anel e só então os botões (a cada chamada a janela vai para logo acima da principal, então o primeiro fica no topo).
    foreach ($z in @($script:Balao, $script:Anel, $btnFechar, $btnCheia, $btn, $btnTela, $btnPrint, $btnGirar, $btnCarga)) { if ($z.Visible) { [InForma.Janelas]::ColocarAcima($z.Handle, $Principal) } }
}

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

        # a barra lateral fica sempre escondida (o emulador a mostra de novo ao abrir, ao girar o aparelho...)
        if ($barra -ne [IntPtr]::Zero -and $principal -ne [IntPtr]::Zero -and [InForma.Janelas]::IsWindowVisible($barra)) { [void][InForma.Janelas]::ShowWindow($barra, 0) }

        # o botão: só aparece com a janela principal visível e não minimizada
        if ($principal -eq [IntPtr]::Zero -or [InForma.Janelas]::IsIconic($principal)) {
            foreach ($bb in @($btn, $btnFechar, $btnCheia)) { if ($bb.Visible) { $bb.Hide() } }
            if ($script:Cheia -and $script:Cheia.Fundo.Visible) { $script:Cheia.Fundo.Hide() }
            if ($btnTela.Visible) { $btnTela.Hide() }
            if ($script:Lista -and $script:Lista.Visible) { $script:Lista.Hide() }
            if ($btnPrint.Visible) { $btnPrint.Hide() }
            if ($btnGirar.Visible) { $btnGirar.Hide() }
            if ($btnCarga.Visible) { $btnCarga.Hide() }
            if ($ov.Visible) { $ov.Hide() }
            Hide-Passeio
            continue
        }
        try { Update-TelaCheia $principal } catch { Write-LogErro 'tela cheia' $_; if ($script:Cheia) { try { Exit-TelaCheia $principal } catch { } }; $btnCheia.Piscar($false) }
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
        $cap = New-Object InForma.Janelas+RECT
        $k = $btn.Lado / 26.0
        if ($script:Cheia) { $ancora = $script:Cheia.Monitor.R - [int](12 * $k); $y = $script:Cheia.Monitor.T + [int](8 * $k) }
        elseif ([InForma.Janelas]::BotoesDeTitulo($principal, [ref]$cap) -and $cap.R -gt $cap.L) {
            $ancora = $rm.L + $cap.L - [int]($btn.Lado * 0.35)
            $y = $rm.T + $cap.T + [int](($cap.B - $cap.T - $btn.Lado) / 2)
        } else {
            # Janela sem barra de título (com moldura): o botão fica ACIMA da janela, alinhado à direita, para não cobrir a moldura
            # nem a tela. Sem espaço em cima (janela encostada no topo do monitor), cai para dentro da moldura.
            $area = [System.Windows.Forms.Screen]::FromHandle($principal).WorkingArea
            $ancora = $rm.R - [int](24 * $k)
            $y = $rm.T - $btn.Lado - [int](4 * $k)
            if ($y -lt $area.Top) { $y = $rm.T + [int](15 * $k); $ancora = $rm.R - [int](64 * $k) }
        }
        # da direita para a esquerda: X, tela cheia, engrenagem, resolução, print, girar, carga. Em tela cheia o X sai: quem quer só voltar ao
        # normal clicaria nele, no canto, e fecharia o emulador.
        $x = $ancora
        $escondidos = $(if (-not $script:Cheia) { @() } elseif ($script:Cheia.Ate -gt (Get-Date)) { @($btnFechar) } else { @($btnFechar, $btnCheia, $btn, $btnTela, $btnPrint, $btnGirar, $btnCarga) })
        foreach ($bb in $escondidos) { if ($bb.Visible) { $bb.Hide() } }
        foreach ($bb in @($btnFechar, $btnCheia, $btn, $btnTela, $btnPrint, $btnGirar, $btnCarga)) {
            if ($escondidos -contains $bb) { continue }
            $x -= $bb.Width
            if ($bb.Left -ne $x -or $bb.Top -ne $y) { $bb.SetBounds($x, $y, $bb.Width, $bb.Height) }
            if (-not $bb.Visible) { $bb.Show() }
            [InForma.Janelas]::ColocarAcima($bb.Handle, $principal)
            $x -= [int](6 * $k)
        }
        try { Update-TrocaDeTela } catch { Write-LogErro 'troca de resolução' $_; $script:Troca = $null; Set-RotuloDaTela; $btnTela.Piscar($false) }
        try { Update-Passeio $principal $rm $k } catch { Write-LogErro 'passeio' $_; if ($script:Passeio) { Stop-Passeio 'Interrompido' } }
        # a orientação de agora é a da janela (mais larga que alta = deitado): o ícone e a dica mostram para onde o botão leva
        $emPe = (($rm.B - $rm.T) -gt ($rm.R - $rm.L))
        # mudou a orientação (por qualquer botão): confere se a janela ainda cabe no monitor, quando o emulador terminar de redimensioná-la
        if ($null -ne $script:EmPeAnterior -and $emPe -ne $script:EmPeAnterior) { $script:AjustarEm = (Get-Date).AddMilliseconds(800); if ($script:Cheia) { $script:Cheia.Vezes = 0 } }
        $script:EmPeAnterior = $emPe
        if ($script:AjustarEm -and (Get-Date) -gt $script:AjustarEm) {
            $script:AjustarEm = $null
            try { if ($script:Cheia) { Set-JanelaCheia $principal } else { Set-JanelaNaTela $principal $k } } catch { Write-Log "ajuste da janela falhou: $($_.Exception.Message)" 'AVISO' }
            continue
        }
        if ($emPe -ne $script:Vertical -or $script:VerticalDica -ne $emPe) {
            $script:Vertical = $emPe; $script:VerticalDica = $emPe
            $btnGirar.DefinirVertical($emPe)
            $btnGirar.Rotular($(if ($emPe) { $script:DicaDeitado } else { $script:DicaEmPe }))
        }

        # a cor da moldura por trás de cada botão (o fundo do botão é ela). A cor da moldura tem degradê e muda com a skin, e olhar a
        # janela custa uns milissegundos, então: na primeira volta e depois a cada ~1 s. O ponto é no topo da janela, na coluna do botão.
        if ($script:Volta % 8 -eq 0 -and -not $script:Cheia) {
            $larg = $rm.R - $rm.L
            $todos = @($btnPrint, $btn, $btnCheia, $btnTela, $btnGirar, $btnFechar, $btnCarga)
            $xs = [int[]]@($todos | ForEach-Object { [Math]::Max(0, [Math]::Min($larg - 1, ($_.Left + [int]($_.Width / 2)) - $rm.L)) })
            $cores = [InForma.Janelas]::CoresDaMoldura($principal, $xs, [int](10 * $k))
            for ($n = 0; $n -lt $todos.Count; $n++) { $todos[$n].Moldura($cores[$n]) }
        }
        $script:Volta++
    }
}
finally {
    if ($script:Passeio) { Stop-Passeio 'Interrompido' }      # o emulador fechou no meio: o passeio segue pendente
    if ($script:Cheia) { $script:Cheia.Fundo.Dispose() }
    $ov.Dispose()
    $btnFechar.Dispose()
    $btnCheia.Dispose()
    $btnGirar.Dispose()
    if ($script:Lista) { $script:Lista.Dispose() }
    $btnTela.Dispose()
    $btnCarga.Dispose()
    $btnPrint.Dispose()
    $btn.Dispose()
    try { $script:Mutex.ReleaseMutex() } catch { }
}
