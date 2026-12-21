# As janelas do passeio pelos botões: o balão (cartão com seta, título, texto e os botões Voltar, Próximo e Pular) e o anel que destaca o alvo.
# Carregado com ponto pelo Barra.ps1 (e pelos testes). Segue o jeito dos botões da barra: janelas "em camadas" (transparência por pixel, borda e
# sombra suaves) que não roubam o foco e ficam na frente do emulador; o balão desenha tudo sozinho e trata o mouse por conta própria.
#
# BalaoPasseio: preencher Titulo/Texto/Contador/TextoPrimario/TemVoltar, chamar Preparar() (devolve o tamanho do cartão, sem seta e sem sombra), decidir
# onde ele fica (passeio-logica.ps1) e chamar Colocar(x, y, lado, seta). Os cliques saem pelos eventos Proximo, Voltar e Pular.
# AnelPasseio: Definir(retângulo do alvo, éAJanela) e Show(); pulsa sozinho e deixa o mouse passar (o botão por baixo segue clicável).

if (-not ('InForma.BalaoPasseio' -as [type])) {
Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing -Language CSharp -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;
using System.Runtime.InteropServices;
using System.Windows.Forms;

namespace InForma {
    public class CamadaPasseio : Form {
        [StructLayout(LayoutKind.Sequential)] struct TAM { public int cx, cy; }
        [StructLayout(LayoutKind.Sequential)] struct PONTO { public int x, y; }
        [StructLayout(LayoutKind.Sequential, Pack = 1)] struct MISTURA { public byte Op, Flags, Alfa, Formato; }
        [DllImport("user32.dll")] static extern bool UpdateLayeredWindow(IntPtr h, IntPtr hdcDst, ref PONTO pptDst, ref TAM psize, IntPtr hdcSrc, ref PONTO pptSrc, int crKey, ref MISTURA pblend, int flags);
        [DllImport("user32.dll")] static extern IntPtr GetDC(IntPtr h);
        [DllImport("user32.dll")] static extern int ReleaseDC(IntPtr h, IntPtr dc);
        [DllImport("gdi32.dll")] static extern IntPtr CreateCompatibleDC(IntPtr dc);
        [DllImport("gdi32.dll")] static extern bool DeleteDC(IntPtr dc);
        [DllImport("gdi32.dll")] static extern IntPtr SelectObject(IntPtr dc, IntPtr o);
        [DllImport("gdi32.dll")] static extern bool DeleteObject(IntPtr o);

        protected float k = 1f;
        protected int posX, posY;
        bool atravessa;

        public CamadaPasseio(bool cliqueAtravessa) {
            atravessa = cliqueAtravessa;
            FormBorderStyle = FormBorderStyle.None; ShowInTaskbar = false; StartPosition = FormStartPosition.Manual; TabStop = false;
            BackColor = Color.White;
            using (Graphics g = CreateGraphics()) { k = g.DpiX / 96f; }
        }
        public float Escala { get { return k; } set { k = value; } }
        protected override bool ShowWithoutActivation { get { return true; } }
        protected override CreateParams CreateParams {
            get {
                CreateParams p = base.CreateParams;
                p.Style |= unchecked((int)0x80000000);                                     // POPUP
                p.ExStyle |= 0x08000000 | 0x00000080 | 0x00080000;                         // NOACTIVATE | TOOLWINDOW | LAYERED
                if (atravessa) p.ExStyle |= 0x00000020;                                    // TRANSPARENT: o mouse passa direto
                return p;
            }
        }
        protected override void OnPaint(PaintEventArgs e) { }
        protected override void OnPaintBackground(PaintEventArgs e) { }

        // Entrega o bitmap ao Windows na posição (x, y) da tela; a janela passa a ter o tamanho do bitmap.
        protected void Aplicar(Bitmap bmp, int x, int y) {
            posX = x; posY = y;
            if (!IsHandleCreated) return;
            IntPtr tela = IntPtr.Zero, mem = IntPtr.Zero, hbmp = IntPtr.Zero, antigo = IntPtr.Zero;
            try {
                tela = GetDC(IntPtr.Zero); mem = CreateCompatibleDC(tela);
                hbmp = bmp.GetHbitmap(Color.FromArgb(0)); antigo = SelectObject(mem, hbmp);
                TAM tam = new TAM(); tam.cx = bmp.Width; tam.cy = bmp.Height;
                PONTO destino = new PONTO(); destino.x = x; destino.y = y;
                PONTO origem = new PONTO();
                MISTURA mistura = new MISTURA(); mistura.Op = 0; mistura.Flags = 0; mistura.Alfa = 255; mistura.Formato = 1;
                UpdateLayeredWindow(Handle, tela, ref destino, ref tam, mem, ref origem, 0, ref mistura, 2);
            } catch { }
            finally {
                if (mem != IntPtr.Zero && antigo != IntPtr.Zero) SelectObject(mem, antigo);
                if (hbmp != IntPtr.Zero) DeleteObject(hbmp);
                if (mem != IntPtr.Zero) DeleteDC(mem);
                if (tela != IntPtr.Zero) ReleaseDC(IntPtr.Zero, tela);
            }
        }

        protected static GraphicsPath Arredondado(float x, float y, float w, float h, float r) {
            GraphicsPath c = new GraphicsPath(); float d = Math.Max(r, 0.5f) * 2f;
            c.AddArc(x, y, d, d, 180, 90); c.AddArc(x + w - d, y, d, d, 270, 90);
            c.AddArc(x + w - d, y + h - d, d, d, 0, 90); c.AddArc(x, y + h - d, d, d, 90, 90);
            c.CloseFigure(); return c;
        }
    }

    // O cartão do passeio. As medidas ficam todas em "k" (a escala da tela), e o bitmap leva uma margem (m) em volta para a sombra e a seta.
    public class BalaoPasseio : CamadaPasseio {
        public string Titulo = "", Texto = "", Contador = "", TextoPrimario = "Próximo";
        public bool TemVoltar;
        public event EventHandler Proximo, Voltar, Pular;

        static readonly Color Azul = Color.FromArgb(37, 99, 235), AzulHover = Color.FromArgb(29, 78, 216);
        static readonly Color Tinta = Color.FromArgb(16, 24, 40), Corpo = Color.FromArgb(52, 64, 84), Cinza = Color.FromArgb(102, 112, 133), Linha = Color.FromArgb(208, 213, 221);

        int W, H;                                   // o cartão, sem seta e sem sombra
        int yContador, yTitulo, yTexto, hTitulo, hTexto;
        Rectangle rPrim, rVolt, rPular;             // em coordenadas do cartão
        string lado = "nenhum"; int seta; string sobre = "";
        Font fContador, fTitulo, fTexto, fBotao, fPular, fPularSob;
        StringFormat sf;

        public BalaoPasseio() : base(false) {
            Cursor = Cursors.Default;
            sf = new StringFormat(StringFormat.GenericTypographic); sf.Trimming = StringTrimming.None;
        }
        int Margem { get { return (int)(16 * k); } }
        static Font Fonte(float px, FontStyle e, float k) { return new Font("Segoe UI", px * k, e, GraphicsUnit.Pixel); }

        // Mede o texto e arma o cartão. Devolve o tamanho dele (largura fixa; altura pelo texto).
        public Size Preparar() {
            DisporFontes();
            fContador = Fonte(11.5f, FontStyle.Bold, k); fTitulo = Fonte(15f, FontStyle.Bold, k); fTexto = Fonte(13f, FontStyle.Regular, k);
            fBotao = Fonte(13f, FontStyle.Bold, k); fPular = Fonte(12.5f, FontStyle.Regular, k); fPularSob = Fonte(12.5f, FontStyle.Underline, k);
            int p = (int)(18 * k); W = (int)(340 * k); int iw = W - 2 * p;
            int wPrim, wVolt = (int)(78 * k), bh = (int)(34 * k);
            using (Bitmap b = new Bitmap(1, 1)) using (Graphics g = Graphics.FromImage(b)) {
                g.TextRenderingHint = TextRenderingHint.AntiAlias;
                hTitulo = (int)Math.Ceiling(g.MeasureString(Titulo, fTitulo, iw, sf).Height) + 2;
                hTexto = (int)Math.Ceiling(g.MeasureString(Texto, fTexto, iw, sf).Height) + 2;
                wPrim = Math.Max((int)(92 * k), (int)Math.Ceiling(g.MeasureString(TextoPrimario, fBotao, 1000, sf).Width) + (int)(36 * k));
            }
            int y = p;
            yContador = y; y += (int)(20 * k);
            yTitulo = y; y += hTitulo + (int)(6 * k);
            yTexto = y; y += hTexto + (int)(18 * k);
            int yb = y; y += bh + p; H = y;
            rPrim = new Rectangle(W - p - wPrim, yb, wPrim, bh);
            rVolt = TemVoltar ? new Rectangle(rPrim.Left - (int)(8 * k) - wVolt, yb, wVolt, bh) : Rectangle.Empty;
            rPular = new Rectangle(p, yb, (int)(64 * k), bh);
            return new Size(W, H);
        }

        // Põe o cartão com o canto em (x, y) da tela, com a seta (se houver) no lado dado ('topo', 'base', 'esquerda', 'direita', 'nenhum').
        public void Colocar(int x, int y, string ladoDaSeta, int distanciaDaSeta) {
            lado = ladoDaSeta; seta = distanciaDaSeta;
            Aplicar(Renderizar(), x - Margem, y - Margem);
        }
        void Redesenhar() { if (IsHandleCreated) Aplicar(Renderizar(), posX, posY); }

        void DisporFontes() {
            foreach (Font f in new Font[] { fContador, fTitulo, fTexto, fBotao, fPular, fPularSob }) if (f != null) f.Dispose();
            fContador = fTitulo = fTexto = fBotao = fPular = fPularSob = null;
        }
        protected override void Dispose(bool descartar) { if (descartar) { DisporFontes(); sf.Dispose(); } base.Dispose(descartar); }

        GraphicsPath Contorno(float x, float y, float w, float h) {
            float r = 13 * k, aw = 20 * k, ah = 12 * k;
            GraphicsPath c = new GraphicsPath(); float d = 2 * r;
            c.StartFigure();
            if (lado == "topo") { c.AddLine(x + r, y, x + seta - aw / 2, y); c.AddLine(x + seta - aw / 2, y, x + seta, y - ah); c.AddLine(x + seta, y - ah, x + seta + aw / 2, y); }
            c.AddLine(x + (lado == "topo" ? seta + aw / 2 : r), y, x + w - r, y);
            c.AddArc(x + w - d, y, d, d, 270, 90);
            if (lado == "direita") { c.AddLine(x + w, y + r, x + w, y + seta - aw / 2); c.AddLine(x + w, y + seta - aw / 2, x + w + ah, y + seta); c.AddLine(x + w + ah, y + seta, x + w, y + seta + aw / 2); }
            c.AddLine(x + w, y + (lado == "direita" ? seta + aw / 2 : r), x + w, y + h - r);
            c.AddArc(x + w - d, y + h - d, d, d, 0, 90);
            if (lado == "base") { c.AddLine(x + w - r, y + h, x + seta + aw / 2, y + h); c.AddLine(x + seta + aw / 2, y + h, x + seta, y + h + ah); c.AddLine(x + seta, y + h + ah, x + seta - aw / 2, y + h); }
            c.AddLine(x + (lado == "base" ? seta - aw / 2 : w - r), y + h, x + r, y + h);
            c.AddArc(x, y + h - d, d, d, 90, 90);
            if (lado == "esquerda") { c.AddLine(x, y + h - r, x, y + seta + aw / 2); c.AddLine(x, y + seta + aw / 2, x - ah, y + seta); c.AddLine(x - ah, y + seta, x, y + seta - aw / 2); }
            c.AddLine(x, y + (lado == "esquerda" ? seta - aw / 2 : r), x, y + r);
            c.AddArc(x, y, d, d, 180, 90);
            c.CloseFigure();
            return c;
        }

        // O desenho completo (com a margem transparente em volta). Público para os testes olharem sem precisar de tela.
        public Bitmap Renderizar() {
            int m = Margem;
            Bitmap bmp = new Bitmap(W + 2 * m, H + 2 * m, PixelFormat.Format32bppPArgb);
            using (Graphics g = Graphics.FromImage(bmp)) {
                g.Clear(Color.Transparent);
                g.SmoothingMode = SmoothingMode.AntiAlias; g.PixelOffsetMode = PixelOffsetMode.HighQuality;
                g.TextRenderingHint = TextRenderingHint.AntiAlias;
                // sombra: camadas largas e fracas, um pouco para baixo
                for (int i = 7; i >= 1; i--) {
                    using (GraphicsPath s = Arredondado(m - i * k * 0.9f, m - i * k * 0.9f + 3 * k, W + 2 * i * k * 0.9f, H + 2 * i * k * 0.9f, 13 * k + i * k * 0.9f))
                    using (SolidBrush b = new SolidBrush(Color.FromArgb(6, 16, 24, 40))) g.FillPath(b, s);
                }
                using (GraphicsPath c = Contorno(m, m, W, H)) {
                    using (SolidBrush b = new SolidBrush(Color.White)) g.FillPath(b, c);
                    using (Pen p = new Pen(Linha, Math.Max(1f, k))) g.DrawPath(p, c);
                }
                int p0 = (int)(18 * k), iw = W - 2 * p0;
                using (SolidBrush b = new SolidBrush(Azul)) g.DrawString(Contador, fContador, b, new RectangleF(m + p0, m + yContador, iw, 20 * k), sf);
                using (SolidBrush b = new SolidBrush(Tinta)) g.DrawString(Titulo, fTitulo, b, new RectangleF(m + p0, m + yTitulo, iw, hTitulo), sf);
                using (SolidBrush b = new SolidBrush(Corpo)) g.DrawString(Texto, fTexto, b, new RectangleF(m + p0, m + yTexto, iw, hTexto), sf);
                using (StringFormat centro = new StringFormat(StringFormat.GenericTypographic)) {
                    centro.Alignment = StringAlignment.Center; centro.LineAlignment = StringAlignment.Center;
                    // Pular: texto simples, sublinhado ao passar o mouse
                    using (SolidBrush b = new SolidBrush(sobre == "pular" ? Tinta : Cinza)) {
                        StringFormat esq = new StringFormat(StringFormat.GenericTypographic); esq.LineAlignment = StringAlignment.Center;
                        g.DrawString("Pular", sobre == "pular" ? fPularSob : fPular, b, new RectangleF(m + rPular.Left, m + rPular.Top, rPular.Width, rPular.Height), esq); esq.Dispose();
                    }
                    if (TemVoltar) {
                        Rectangle r = rVolt; r.Offset(m, m);
                        using (GraphicsPath c = Arredondado(r.X, r.Y, r.Width, r.Height, 8 * k)) {
                            using (SolidBrush b = new SolidBrush(sobre == "voltar" ? Color.FromArgb(242, 244, 247) : Color.White)) g.FillPath(b, c);
                            using (Pen p = new Pen(Linha, Math.Max(1f, k))) g.DrawPath(p, c);
                        }
                        using (SolidBrush b = new SolidBrush(Tinta)) g.DrawString("Voltar", fBotao, b, new RectangleF(r.X, r.Y, r.Width, r.Height), centro);
                    }
                    Rectangle q = rPrim; q.Offset(m, m);
                    using (GraphicsPath c = Arredondado(q.X, q.Y, q.Width, q.Height, 8 * k))
                    using (SolidBrush b = new SolidBrush(sobre == "proximo" ? AzulHover : Azul)) g.FillPath(b, c);
                    using (SolidBrush b = new SolidBrush(Color.White)) g.DrawString(TextoPrimario, fBotao, b, new RectangleF(q.X, q.Y, q.Width, q.Height), centro);
                }
            }
            return bmp;
        }

        // O que há no ponto (x, y), em coordenadas do cartão: "proximo", "voltar", "pular" ou "".
        public string Acerto(int x, int y) {
            Point p = new Point(x, y);
            if (rPrim.Contains(p)) return "proximo";
            if (TemVoltar && rVolt.Contains(p)) return "voltar";
            if (rPular.Contains(p)) return "pular";
            return "";
        }
        void Disparar(string o) {
            EventHandler h = o == "proximo" ? Proximo : o == "voltar" ? Voltar : o == "pular" ? Pular : null;
            if (h != null) h(this, EventArgs.Empty);
        }
        // Para os testes: um clique inteiro no ponto (coordenadas do cartão).
        public void Clicar(int x, int y) { Disparar(Acerto(x, y)); }

        protected override void OnMouseMove(MouseEventArgs e) {
            string o = Acerto(e.X - Margem, e.Y - Margem);
            if (o != sobre) { sobre = o; Cursor = o == "" ? Cursors.Default : Cursors.Hand; Redesenhar(); }
            base.OnMouseMove(e);
        }
        protected override void OnMouseLeave(EventArgs e) { if (sobre != "") { sobre = ""; Cursor = Cursors.Default; Redesenhar(); } base.OnMouseLeave(e); }
        protected override void OnMouseUp(MouseEventArgs e) {
            if (e.Button == MouseButtons.Left) { string o = Acerto(e.X - Margem, e.Y - Margem); if (o != "") Disparar(o); }
            base.OnMouseUp(e);
        }
    }

    // O anel que destaca o alvo: um contorno azul que pulsa, com um brilho em volta. Deixa o mouse passar.
    public class AnelPasseio : CamadaPasseio {
        Rectangle alvo = Rectangle.Empty; bool janela; double fase;
        System.Windows.Forms.Timer relogio = new System.Windows.Forms.Timer();
        static readonly Color Azul = Color.FromArgb(37, 99, 235);

        public AnelPasseio() : base(true) {
            relogio.Interval = 60;
            relogio.Tick += delegate { fase += 0.3; Desenhar(); };
        }
        protected override void Dispose(bool descartar) { if (descartar) relogio.Dispose(); base.Dispose(descartar); }
        protected override void OnVisibleChanged(EventArgs e) {
            base.OnVisibleChanged(e);
            if (Visible) { Desenhar(); relogio.Start(); } else relogio.Stop();
        }
        protected override void OnHandleCreated(EventArgs e) { base.OnHandleCreated(e); Desenhar(); }

        // Onde fica o alvo (na tela). aJanela: o alvo é a janela inteira do emulador (anel mais folgado e de canto mais redondo).
        public void Definir(Rectangle r, bool aJanela) {
            if (r == alvo && aJanela == janela) return;
            alvo = r; janela = aJanela; Desenhar();
        }
        public Bitmap Renderizar(out Point origem) {
            int pad = (int)((janela ? 3 : 6) * k), brilho = (int)(10 * k);
            int ex = pad + brilho;
            Bitmap bmp = new Bitmap(alvo.Width + 2 * ex, alvo.Height + 2 * ex, PixelFormat.Format32bppPArgb);
            origem = new Point(alvo.X - ex, alvo.Y - ex);
            double pulso = 0.62 + 0.38 * Math.Sin(fase);
            using (Graphics g = Graphics.FromImage(bmp)) {
                g.Clear(Color.Transparent); g.SmoothingMode = SmoothingMode.AntiAlias; g.PixelOffsetMode = PixelOffsetMode.HighQuality;
                float raio = janela ? 22 * k : 11 * k;
                using (GraphicsPath c = Arredondado(brilho, brilho, alvo.Width + 2 * pad, alvo.Height + 2 * pad, raio)) {
                    for (int i = 5; i >= 1; i--) using (Pen p = new Pen(Color.FromArgb((int)(pulso * 22), Azul), 2.5f * k + i * 3f * k)) { p.LineJoin = LineJoin.Round; g.DrawPath(p, c); }
                    using (Pen p = new Pen(Color.FromArgb((int)(60 + 195 * pulso), Azul), 2.6f * k)) { p.LineJoin = LineJoin.Round; g.DrawPath(p, c); }
                }
            }
            return bmp;
        }
        void Desenhar() {
            if (!IsHandleCreated || alvo.IsEmpty) return;
            Point o; using (Bitmap bmp = Renderizar(out o)) Aplicar(bmp, o.X, o.Y);
        }
    }
}
'@
}
