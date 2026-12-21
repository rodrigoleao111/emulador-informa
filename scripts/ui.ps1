# Visual comum das janelas do pacote (Painel, Aparência, Manutenção, Apresentação): os controles desenhados à mão (cantos arredondados
# com suavização, que o WinForms não faz sozinho), a paleta, as fontes e os criadores de rótulo e botão. Carregado com ponto.
# Pode ser carregado mais de uma vez: o tipo C# só é compilado na primeira. O processo que mostra a janela precisa ser "DPI aware"
# (SetProcessDPIAware) e ter chamado Application.EnableVisualStyles() antes de criar qualquer janela.

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
if (-not ('InForma.RoundButton' -as [type])) {
Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing -Language CSharp -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Text;
using System.Windows.Forms;

namespace InForma {
    public static class Ui {
        public static GraphicsPath Round(RectangleF r, float rad) {
            GraphicsPath p = new GraphicsPath();
            float d = rad * 2;
            if (d > r.Height) d = r.Height;
            if (d > r.Width) d = r.Width;
            if (d < 1) { p.AddRectangle(r); return p; }
            p.AddArc(r.X, r.Y, d, d, 180, 90);
            p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
            p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90);
            p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
            p.CloseFigure();
            return p;
        }
        public static Color Mix(Color a, Color b, float t) {
            return Color.FromArgb((int)(a.R + (b.R - a.R) * t), (int)(a.G + (b.G - a.G) * t), (int)(a.B + (b.B - a.B) * t));
        }
    }

    public class RoundButton : Button {
        public Color Fundo = Color.FromArgb(37, 99, 235);
        public Color FundoHover = Color.FromArgb(29, 78, 216);
        public Color CorTexto = Color.White;
        public Color Borda = Color.Empty;
        public float Raio = 10;
        bool sobre, apertado;
        public RoundButton() {
            SetStyle(ControlStyles.OptimizedDoubleBuffer | ControlStyles.AllPaintingInWmPaint | ControlStyles.UserPaint | ControlStyles.ResizeRedraw, true);
            FlatStyle = FlatStyle.Flat;
            FlatAppearance.BorderSize = 0;
            Cursor = Cursors.Hand;
        }
        protected override void OnMouseEnter(EventArgs e) { sobre = true; Invalidate(); base.OnMouseEnter(e); }
        protected override void OnMouseLeave(EventArgs e) { sobre = false; apertado = false; Invalidate(); base.OnMouseLeave(e); }
        protected override void OnMouseDown(MouseEventArgs e) { apertado = true; Invalidate(); base.OnMouseDown(e); }
        protected override void OnMouseUp(MouseEventArgs e) { apertado = false; Invalidate(); base.OnMouseUp(e); }
        protected override void OnEnabledChanged(EventArgs e) { Invalidate(); base.OnEnabledChanged(e); }
        protected override void OnPaint(PaintEventArgs e) {
            Graphics g = e.Graphics;
            g.Clear(BackColor);
            g.SmoothingMode = SmoothingMode.AntiAlias;
            float k = g.DpiX / 96f;
            Color fill = Fundo, txt = CorTexto;
            if (!Enabled) { fill = Ui.Mix(Fundo, BackColor, 0.6f); txt = Ui.Mix(CorTexto, BackColor, 0.5f); }
            else if (apertado) fill = Ui.Mix(FundoHover, Color.Black, 0.12f);
            else if (sobre) fill = FundoHover;
            RectangleF r = new RectangleF(0.5f, 0.5f, Width - 1.5f, Height - 1.5f);
            using (GraphicsPath p = Ui.Round(r, Raio * k)) {
                using (SolidBrush b = new SolidBrush(fill)) g.FillPath(b, p);
                if (Borda != Color.Empty) using (Pen pen = new Pen(Enabled ? Borda : Ui.Mix(Borda, BackColor, 0.5f), 1f)) g.DrawPath(pen, p);
            }
            if (Focused && ShowFocusCues) {
                RectangleF f = new RectangleF(2.5f * k, 2.5f * k, Width - 5f * k, Height - 5f * k);
                using (GraphicsPath p = Ui.Round(f, Math.Max(2f, Raio * k - 2 * k)))
                using (Pen pen = new Pen(Color.FromArgb(120, txt), 1f)) g.DrawPath(pen, p);
            }
            TextRenderer.DrawText(g, Text, Font, ClientRectangle, txt,
                TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.SingleLine | TextFormatFlags.NoPadding | TextFormatFlags.EndEllipsis);
        }
    }

    public class Card : Panel {
        public Color Borda = Color.FromArgb(228, 231, 236);
        public Color Fundo = Color.White;
        public float Raio = 14;
        public Card() {
            SetStyle(ControlStyles.OptimizedDoubleBuffer | ControlStyles.AllPaintingInWmPaint | ControlStyles.UserPaint | ControlStyles.ResizeRedraw, true);
        }
        public void DefinirBorda(Color c) { Borda = c; Invalidate(); }
        protected override void OnPaint(PaintEventArgs e) {
            Graphics g = e.Graphics;
            g.Clear(Parent != null ? Parent.BackColor : BackColor);
            g.SmoothingMode = SmoothingMode.AntiAlias;
            float k = g.DpiX / 96f;
            RectangleF r = new RectangleF(0.5f, 0.5f, Width - 1.5f, Height - 1.5f);
            using (GraphicsPath p = Ui.Round(r, Raio * k)) {
                using (SolidBrush b = new SolidBrush(Fundo)) g.FillPath(b, p);
                using (Pen pen = new Pen(Borda, 1.5f)) g.DrawPath(pen, p);
            }
        }
    }

    public class StatusPill : Control {
        public Color Cor = Color.Gray;
        public string Texto = "";
        public StatusPill() {
            SetStyle(ControlStyles.OptimizedDoubleBuffer | ControlStyles.AllPaintingInWmPaint | ControlStyles.UserPaint | ControlStyles.ResizeRedraw, true);
        }
        public void Definir(string texto, Color cor) { Texto = texto; Cor = cor; Invalidate(); }
        protected override void OnPaint(PaintEventArgs e) {
            Graphics g = e.Graphics;
            g.Clear(BackColor);
            g.SmoothingMode = SmoothingMode.AntiAlias;
            float k = g.DpiX / 96f;
            RectangleF r = new RectangleF(0.5f, 0.5f, Width - 1.5f, Height - 1.5f);
            using (GraphicsPath p = Ui.Round(r, Height / 2f))
            using (SolidBrush b = new SolidBrush(Ui.Mix(Cor, Color.White, 0.88f))) g.FillPath(b, p);
            Size ts = TextRenderer.MeasureText(g, Texto, Font, new Size(int.MaxValue, int.MaxValue), TextFormatFlags.NoPadding | TextFormatFlags.SingleLine);
            float dot = 8f * k, gap = 7f * k;
            float x = (Width - (dot + gap + ts.Width)) / 2f;
            using (SolidBrush b = new SolidBrush(Cor)) g.FillEllipse(b, x, (Height - dot) / 2f, dot, dot);
            Rectangle tr = new Rectangle((int)(x + dot + gap), 0, ts.Width + 2, Height);
            TextRenderer.DrawText(g, Texto, Font, tr, Ui.Mix(Cor, Color.Black, 0.25f),
                TextFormatFlags.VerticalCenter | TextFormatFlags.Left | TextFormatFlags.SingleLine | TextFormatFlags.NoPadding);
        }
    }

    // Os pontinhos de "página N de M": o atual é uma pílula azul mais comprida.
    public class PageDots : Control {
        public int Total = 1, Atual = 0;
        public Color Cor = Color.FromArgb(37, 99, 235), Apagado = Color.FromArgb(208, 213, 221);
        public PageDots() {
            SetStyle(ControlStyles.OptimizedDoubleBuffer | ControlStyles.AllPaintingInWmPaint | ControlStyles.UserPaint | ControlStyles.ResizeRedraw, true);
        }
        public void Definir(int atual, int total) { Atual = atual; Total = total; Invalidate(); }
        protected override void OnPaint(PaintEventArgs e) {
            Graphics g = e.Graphics;
            g.Clear(BackColor);
            g.SmoothingMode = SmoothingMode.AntiAlias;
            float k = g.DpiX / 96f;
            float d = 8f * k, longo = 22f * k, vao = 8f * k;
            float total = Total > 0 ? (Total - 1) * (d + vao) + longo : 0;
            float x = (Width - total) / 2f, y = (Height - d) / 2f;
            for (int i = 0; i < Total; i++) {
                float w = (i == Atual) ? longo : d;
                using (GraphicsPath p = Ui.Round(new RectangleF(x, y, w, d), d / 2f))
                using (SolidBrush b = new SolidBrush(i == Atual ? Cor : Apagado)) g.FillPath(b, p);
                x += w + vao;
            }
        }
    }
}
'@
}

# ---------------------------------------------------------------- aparência
function Cor([int]$r, [int]$g, [int]$b) { [Drawing.Color]::FromArgb($r, $g, $b) }
$corFundo   = Cor 244 246 250
$corTexto   = Cor 16 24 40
$corCinza   = Cor 102 112 133
$corLinha   = Cor 228 231 236
$corAzul    = Cor 37 99 235
$corAzulHov = Cor 29 78 216
$corVerde   = Cor 21 128 61
$corFechar  = Cor 71 84 103

$fonte        = New-Object Drawing.Font 'Segoe UI', 10.5
$fonteGrande  = New-Object Drawing.Font 'Segoe UI Semibold', 18
$fonteNome    = New-Object Drawing.Font 'Segoe UI Semibold', 13
$fonteBotao   = New-Object Drawing.Font 'Segoe UI Semibold', 10.5
$fonteStatus  = New-Object Drawing.Font 'Segoe UI Semibold', 9.5
$fontePequena = New-Object Drawing.Font 'Segoe UI', 9.5

function New-Rotulo([string]$Texto, [Drawing.Font]$Fonte, [Drawing.Color]$Cor, [int]$X, [int]$Y, [int]$Larg, [int]$Alt, [string]$Alinha = 'MiddleLeft') {
    $l = New-Object System.Windows.Forms.Label
    $l.Text = $Texto; $l.Font = $Fonte; $l.ForeColor = $Cor; $l.BackColor = [Drawing.Color]::Transparent
    $l.TextAlign = $Alinha; $l.SetBounds($X, $Y, $Larg, $Alt)
    $l
}

function New-Botao([string]$Texto, [int]$X, [int]$Y, [int]$Larg, [int]$Alt, [bool]$Primario, [Drawing.Color]$CorDeFundo) {
    $b = New-Object InForma.RoundButton
    $b.Text = $Texto; $b.Font = $fonteBotao; $b.SetBounds($X, $Y, $Larg, $Alt); $b.BackColor = $CorDeFundo
    if ($Primario) { $b.Fundo = $corAzul; $b.FundoHover = $corAzulHov; $b.CorTexto = [Drawing.Color]::White }
    else { $b.Fundo = [Drawing.Color]::White; $b.FundoHover = (Cor 242 244 247); $b.CorTexto = (Cor 52 64 84); $b.Borda = (Cor 208 213 221) }
    $b
}
