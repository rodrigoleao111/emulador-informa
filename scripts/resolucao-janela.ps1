# A lista de resoluções que abre embaixo do botão da barra. Carregado com ponto pelo Barra.ps1 no primeiro clique (e pelos testes): quem nunca
# troca a resolução não paga a compilação.
#
# ListaDeTelas: Definir(nomes, rótulos, atual), Size já sai pronto; Abrir(x, y). A escolha sai pelo evento Escolhida, com o índice em Indice.
# Ao contrário dos botões, esta janela pega o foco: é isso que a faz fechar sozinha quando se clica fora, e deixa usar as setas, Enter e Esc.

if (-not ('InForma.ListaDeTelas' -as [type])) {
Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing -Language CSharp -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Runtime.InteropServices;
using System.Windows.Forms;

namespace InForma {
    public class ListaDeTelas : Form {
        [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr h, int attr, ref int v, int size);
        public event EventHandler Escolhida;
        public int Indice = -1;             // a opção clicada
        string[] nomes = new string[0], rotulos = new string[0];
        int atual = -1, sobre = -1;
        float k = 1f;
        Font fTitulo, fNome, fRotulo;
        const string Titulo = "Resolução do aparelho";
        string rodape = "O app aberto pode recarregar a tela.";
        static readonly Color Azul = Color.FromArgb(37, 99, 235), Tinta = Color.FromArgb(16, 24, 40), Cinza = Color.FromArgb(102, 112, 133), Linha = Color.FromArgb(228, 231, 236), Realce = Color.FromArgb(242, 244, 247);

        public ListaDeTelas() {
            FormBorderStyle = FormBorderStyle.None; ShowInTaskbar = false; StartPosition = FormStartPosition.Manual; TopMost = true; KeyPreview = true;
            BackColor = Color.White; Text = Titulo;
            SetStyle(ControlStyles.OptimizedDoubleBuffer | ControlStyles.AllPaintingInWmPaint | ControlStyles.UserPaint, true);
            using (Graphics g = CreateGraphics()) k = g.DpiX / 96f;
            Fontes();
        }
        void Fontes() {
            fTitulo = new Font("Segoe UI", 11.5f * k, FontStyle.Bold, GraphicsUnit.Pixel);
            fNome = new Font("Segoe UI", 13.5f * k, FontStyle.Bold, GraphicsUnit.Pixel);
            fRotulo = new Font("Segoe UI", 12f * k, FontStyle.Regular, GraphicsUnit.Pixel);
        }
        public float Escala { get { return k; } set { k = value; Fontes(); Medir(); } }
        int Topo { get { return (int)(34 * k); } }
        int Passo { get { return (int)(34 * k); } }
        // Uma segunda linha no rodapé.
        public void Avisar(string linha) { rodape += "\n" + linha; Medir(); }
        void Medir() { Size = new Size((int)(232 * k), Topo + nomes.Length * Passo + (int)((rodape.IndexOf('\n') < 0 ? 34 : 50) * k)); }

        public void Definir(string[] osNomes, string[] osRotulos, int oAtual) { nomes = osNomes; rotulos = osRotulos; atual = oAtual; sobre = -1; Medir(); Invalidate(); }
        public void Abrir(int x, int y) { Indice = -1; sobre = atual; Location = new Point(x, y); Show(); Activate(); }

        protected override CreateParams CreateParams {
            get { CreateParams p = base.CreateParams; p.ClassStyle |= 0x00020000; p.ExStyle |= 0x00000080; return p; }        // DROPSHADOW; TOOLWINDOW
        }
        protected override void OnHandleCreated(EventArgs e) {
            base.OnHandleCreated(e);
            int redondo = 2;                                                    // cantos arredondados do Windows 11; o 10 ignora
            try { DwmSetWindowAttribute(Handle, 33, ref redondo, 4); } catch { }
        }
        protected override void OnDeactivate(EventArgs e) { base.OnDeactivate(e); Hide(); }

        // A opção no ponto (x, y) da janela, ou -1.
        public int Acerto(int x, int y) {
            if (x < 0 || x >= Width || y < Topo) return -1;
            int i = (y - Topo) / Passo;
            return i < nomes.Length ? i : -1;
        }
        void Escolher(int i) {
            if (i < 0) return;
            Indice = i; Hide();
            if (Escolhida != null) Escolhida(this, EventArgs.Empty);
        }
        void Realcar(int i) { if (i != sobre) { sobre = i; Cursor = i < 0 ? Cursors.Default : Cursors.Hand; Invalidate(); } }
        protected override void OnMouseMove(MouseEventArgs e) { Realcar(Acerto(e.X, e.Y)); base.OnMouseMove(e); }
        protected override void OnMouseLeave(EventArgs e) { Realcar(-1); base.OnMouseLeave(e); }
        protected override void OnMouseUp(MouseEventArgs e) { base.OnMouseUp(e); if (e.Button == MouseButtons.Left) Escolher(Acerto(e.X, e.Y)); }
        protected override bool ProcessCmdKey(ref Message msg, Keys tecla) {
            if (nomes.Length > 0 && tecla == Keys.Down) { Realcar((sobre + 1) % nomes.Length); return true; }
            if (nomes.Length > 0 && tecla == Keys.Up) { Realcar((Math.Max(sobre, 0) + nomes.Length - 1) % nomes.Length); return true; }
            if (tecla == Keys.Enter) { Escolher(sobre); return true; }
            if (tecla == Keys.Escape) { Hide(); return true; }
            return base.ProcessCmdKey(ref msg, tecla);
        }

        protected override void OnPaint(PaintEventArgs e) {
            Graphics g = e.Graphics; g.Clear(Color.White); g.SmoothingMode = SmoothingMode.AntiAlias;
            TextFormatFlags esq = TextFormatFlags.VerticalCenter | TextFormatFlags.Left | TextFormatFlags.SingleLine | TextFormatFlags.NoPadding;
            TextFormatFlags dir = TextFormatFlags.VerticalCenter | TextFormatFlags.Right | TextFormatFlags.SingleLine | TextFormatFlags.NoPadding;
            TextFormatFlags linhas = TextFormatFlags.Left | TextFormatFlags.NoPadding;
            int m = (int)(14 * k);
            TextRenderer.DrawText(g, Titulo, fTitulo, new Rectangle(m, (int)(4 * k), Width - 2 * m, Topo - (int)(4 * k)), Cinza, esq);
            for (int i = 0; i < nomes.Length; i++) {
                Rectangle r = new Rectangle(0, Topo + i * Passo, Width, Passo);
                if (i == sobre) using (SolidBrush b = new SolidBrush(Realce)) g.FillRectangle(b, r);
                if (i == atual) using (Pen p = new Pen(Azul, 2f * k)) {         // o visto da opção que está valendo
                    p.StartCap = p.EndCap = LineCap.Round; p.LineJoin = LineJoin.Round;
                    float cx = m + 5 * k, cy = r.Top + r.Height / 2f;
                    g.DrawLines(p, new PointF[] { new PointF(cx - 4.6f * k, cy + 0.2f * k), new PointF(cx - 1.4f * k, cy + 3.4f * k), new PointF(cx + 5f * k, cy - 3.6f * k) });
                }
                int x = m + (int)(20 * k);
                TextRenderer.DrawText(g, nomes[i], fNome, new Rectangle(x, r.Top, Width - x - m, r.Height), i == atual ? Azul : Tinta, esq);
                TextRenderer.DrawText(g, rotulos[i], fRotulo, new Rectangle(x, r.Top, Width - x - m, r.Height), Cinza, dir);
            }
            int fim = Topo + nomes.Length * Passo + (int)(4 * k);
            using (Pen p = new Pen(Linha, 1f)) { g.DrawLine(p, m, fim, Width - m, fim); g.DrawRectangle(p, 0, 0, Width - 1, Height - 1); }
            TextRenderer.DrawText(g, rodape, fRotulo, new Rectangle(m, fim + (int)(7 * k), Width - 2 * m, Height - fim - (int)(7 * k)), Cinza, linhas);
        }
        protected override void Dispose(bool descartar) { if (descartar) { fTitulo.Dispose(); fNome.Dispose(); fRotulo.Dispose(); } base.Dispose(descartar); }
    }
}
'@
}
