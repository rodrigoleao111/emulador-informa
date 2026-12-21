# Painel do Emulador In Forma: a janela única de controle (atalho "Emulador In Forma" do menu Iniciar).
#   - dois cartões, Tablet e Celular, com o estado de cada um e um botão (Abrir, Fechar ou Trocar para este);
#   - Restaurar aparelho, Verificar atualizações, Aparência, Manutenção (liberar espaço, relatório de suporte) e o modo compatibilidade;
#   - uma faixa no topo quando há versão nova do pacote.
# O painel NÃO tem lógica de boot: chama o Iniciar.ps1. Depois que o emulador abre, ele se fecha sozinho (um PowerShell
# residente custaria ~70 MB de RAM num PC que já é fraco); reabrir o atalho mostra o estado na hora.

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
. "$PSScriptRoot\config.ps1"
. "$PSScriptRoot\lib.ps1"
. "$PSScriptRoot\skins.ps1"
. "$PSScriptRoot\manutencao.ps1"

# Uma janela só: se já há um painel aberto, este termina em silêncio.
$script:Mutex = New-Object Threading.Mutex($false, 'Local\InFormaEmuladorPainel')
if (-not $script:Mutex.WaitOne(0)) { exit 0 }

# O Windows agrupa os botões da barra de tarefas pelo executável (powershell.exe). Com um identificador próprio, o botão
# usa o ícone da janela e deixa de parecer "Windows PowerShell". Tem de vir antes de criar qualquer janela. O atalho do menu
# Iniciar carrega o mesmo identificador (AppUserModelID no instalador.iss), que é o que dá o nome certo ao botão.
Add-Type -Namespace InForma -Name Shell -MemberDefinition @'
[DllImport("shell32.dll", CharSet = CharSet.Unicode)] public static extern int SetCurrentProcessExplicitAppUserModelID(string id);
[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
[DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
[DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
'@
[void][InForma.Shell]::SetCurrentProcessExplicitAppUserModelID('InForma.Emulador.Painel')
# Sem isto o Windows estica a janela em telas com escala de 125% ou mais e o texto fica borrado.
[void][InForma.Shell]::SetProcessDPIAware()
[System.Windows.Forms.Application]::EnableVisualStyles()

# Controles desenhados à mão (cantos arredondados com suavização, que o WinForms não faz sozinho).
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
}
'@

$P = Get-Pastas (Split-Path $PSScriptRoot -Parent)
Initialize-Ambiente $P
New-Item -ItemType Directory -Force $P.Logs, $P.Home | Out-Null
Initialize-Log $P 'painel'
Write-Log 'painel aberto'

$script:Ocupado = $false
$script:Nova = $null          # versão nova encontrada pela checagem em segundo plano
$script:Cartoes = @{}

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

$f = New-Object System.Windows.Forms.Form
$f.Text = 'Emulador In Forma'
$f.AutoScaleMode = 'None'      # a escala por DPI é feita à mão (Set-EscalaDoFormulario), logo antes de mostrar
$f.FormBorderStyle = 'FixedSingle'; $f.MaximizeBox = $false
$f.StartPosition = 'CenterScreen'
$f.BackColor = $corFundo; $f.Font = $fonte
$f.ClientSize = New-Object Drawing.Size 580, 448

# Faixa de atualização (escondida até a checagem achar versão nova).
$faixa = New-Object System.Windows.Forms.Panel
$faixa.Dock = 'Top'; $faixa.Height = 56; $faixa.BackColor = (Cor 232 240 254); $faixa.Visible = $false
$lblFaixa = New-Rotulo '' $fonte (Cor 30 58 138) 28 0 400 56
$btnAtualizar = New-Botao 'Atualizar' 456 11 96 34 $true $faixa.BackColor
$faixa.Controls.AddRange(@($lblFaixa, $btnAtualizar))

$corpo = New-Object System.Windows.Forms.Panel
$corpo.Dock = 'Fill'; $corpo.BackColor = $corFundo
$f.Controls.Add($corpo)
$f.Controls.Add($faixa)      # adicionada depois: o Dock Top fica acima do corpo

$lblTitulo = New-Rotulo 'Emulador In Forma' $fonteGrande $corTexto 28 20 360 36
$lblSub = New-Rotulo 'Escolha o aparelho para apresentar ou testar o EqM Móvel.' $fonte $corCinza 28 56 440 24
$lblVersao = New-Rotulo "v$($Cfg.Versao)" $fontePequena $corCinza 452 26 100 24 'MiddleRight'
$corpo.Controls.AddRange(@($lblTitulo, $lblSub, $lblVersao))

function New-Cartao([string]$Chave, [string]$Nome, [string]$Icone, [int]$X) {
    $c = New-Object InForma.Card
    $c.SetBounds($X, 96, 252, 206); $c.BackColor = $corFundo
    $pb = New-Object System.Windows.Forms.PictureBox
    $pb.SetBounds(92, 16, 68, 68); $pb.SizeMode = 'Zoom'; $pb.BackColor = [Drawing.Color]::Transparent
    try { $pb.Image = Get-ImagemDoIcone $Icone 68 } catch { }
    $ln = New-Rotulo $Nome $fonteNome $corTexto 0 88 252 26 'MiddleCenter'
    $ls = New-Object InForma.StatusPill
    $ls.Font = $fonteStatus; $ls.BackColor = [Drawing.Color]::White; $ls.SetBounds(66, 118, 120, 26)
    $b = New-Botao 'Abrir' 28 156 196 38 $true ([Drawing.Color]::White)
    $b.Tag = $Chave
    $b.Add_Click({ param($s, $e) Invoke-AcaoDoCartao $s.Tag })
    $c.Controls.AddRange(@($pb, $ln, $ls, $b))
    $corpo.Controls.Add($c)
    $script:Cartoes[$Chave] = @{ Painel = $c; Status = $ls; Botao = $b }
}
New-Cartao 'Tablet' 'Tablet' (Join-Path $P.Raiz 'icones\tablet.ico') 28
New-Cartao 'Celular' 'Celular' (Join-Path $P.Raiz 'icones\celular.ico') 300

$linha = New-Object System.Windows.Forms.Panel
$linha.SetBounds(28, 322, 524, 1); $linha.BackColor = $corLinha
$btnRestaurar = New-Botao 'Restaurar aparelho' 28 338 166 38 $false $corFundo
$btnVerificar = New-Botao 'Verificar atualizações' 206 338 166 38 $false $corFundo
$btnAparencia = New-Botao 'Aparência' 386 338 166 38 $false $corFundo
$chkCompat = New-Object System.Windows.Forms.CheckBox
$chkCompat.Text = 'Modo compatibilidade'; $chkCompat.Font = $fonte; $chkCompat.ForeColor = $corTexto; $chkCompat.BackColor = $corFundo
$chkCompat.SetBounds(28, 390, 300, 26); $chkCompat.Checked = (Get-Preferencias $P).Compatibilidade
$lblCompat = New-Rotulo 'Use só se o emulador não abrir ou a tela ficar quebrada.' $fontePequena $corCinza 49 416 330 22
$btnManutencao = New-Botao 'Manutenção' 386 390 166 38 $false $corFundo
$corpo.Controls.AddRange(@($linha, $btnRestaurar, $btnVerificar, $btnAparencia, $chkCompat, $lblCompat, $btnManutencao))
. "$PSScriptRoot\aparencia.ps1"
. "$PSScriptRoot\tela-manutencao.ps1"

$menuRestaurar = New-Object System.Windows.Forms.ContextMenuStrip
$menuRestaurar.Font = $fonte
foreach ($k in 'Tablet', 'Celular') {
    $it = $menuRestaurar.Items.Add("Restaurar o $($k.ToLower()) ao estado de fábrica")
    $it.Tag = $k
    $it.Add_Click({ param($s, $e) Invoke-Restaurar $s.Tag })
}

# ---------------------------------------------------------------- estado
function Update-Painel {
    $aberto = Get-AparelhoAberto $P
    foreach ($k in $script:Cartoes.Keys) {
        $c = $script:Cartoes[$k]
        if ($script:Ocupado) { $c.Botao.Enabled = $false; continue }
        $c.Botao.Enabled = $true
        if ($aberto -eq $k) {
            $c.Status.Definir('Aberto', $corVerde); $c.Painel.DefinirBorda($corVerde)
            $c.Botao.Text = 'Fechar'
            $c.Botao.Fundo = [Drawing.Color]::White; $c.Botao.FundoHover = (Cor 242 244 247); $c.Botao.CorTexto = $corFechar; $c.Botao.Borda = (Cor 208 213 221)
        } else {
            $c.Status.Definir('Fechado', $corCinza); $c.Painel.DefinirBorda($corLinha)
            $c.Botao.Text = $(if ($aberto) { 'Trocar para este' } else { 'Abrir' })
            $c.Botao.Fundo = $corAzul; $c.Botao.FundoHover = $corAzulHov; $c.Botao.CorTexto = [Drawing.Color]::White; $c.Botao.Borda = [Drawing.Color]::Empty
        }
        $c.Botao.Invalidate()
    }
    $btnRestaurar.Enabled = $btnVerificar.Enabled = $btnAparencia.Enabled = $btnManutencao.Enabled = (-not $script:Ocupado)
}

function Set-Ocupado([bool]$Sim, [string]$Chave = '', [string]$Texto = '') {
    $script:Ocupado = $Sim
    if ($Sim -and $Chave) { $script:Cartoes[$Chave].Status.Definir($Texto, $corAzul) }
    foreach ($k in $script:Cartoes.Keys) { $script:Cartoes[$k].Botao.Enabled = (-not $Sim) }
    $btnRestaurar.Enabled = $btnVerificar.Enabled = $btnAparencia.Enabled = $btnManutencao.Enabled = (-not $Sim)
    $f.Cursor = $(if ($Sim) { 'AppStarting' } else { 'Default' })
    [System.Windows.Forms.Application]::DoEvents()
}

function Start-Iniciar([string]$Chave, [bool]$Restaurar) {
    $a = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', (Join-Path $PSScriptRoot 'Iniciar.ps1'), '-Perfil', $Chave, '-SemAtualizacao')
    if ($chkCompat.Checked) { $a += '-Compatibilidade' }
    if ($Restaurar) { $a += @('-Restaurar', '-SemConfirmar') }
    Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe') -ArgumentList $a -PassThru
}

# Abre o aparelho (fechando o outro, se for o caso). Quando o emulador aparece, o painel sai de cena: a tela de carregando
# do Iniciar.ps1 assume. Se o Iniciar terminar sem emulador (erro, recusa), o painel volta ao normal.
function Open-Aparelho([string]$Chave, [bool]$Restaurar = $false) {
    $aberto = Get-AparelhoAberto $P
    Write-Log "abrir pedido: aparelho=$Chave restaurar=$Restaurar aberto_agora=$aberto"
    if ($aberto) {
        Set-Ocupado $true $aberto 'Fechando...'
        Stop-Emulador $P { [System.Windows.Forms.Application]::DoEvents() }
    }
    Set-Ocupado $true $Chave 'Abrindo...'
    $proc = Start-Iniciar $Chave $Restaurar
    $limite = (Get-Date).AddMinutes(2)
    while (-not $proc.HasExited -and (Get-Date) -lt $limite) {
        Start-Sleep -Milliseconds 150
        [System.Windows.Forms.Application]::DoEvents()
        if ($f.IsDisposed) { return }
        if (Get-AparelhoAberto $P) { $f.Close(); return }
    }
    if (Get-AparelhoAberto $P) { $f.Close(); return }
    Set-Ocupado $false
    Update-Painel
}

function Invoke-AcaoDoCartao([string]$Chave) {
    if ($script:Ocupado) { return }
    if ((Get-AparelhoAberto $P) -eq $Chave) {
        Write-Log "fechar pedido: aparelho=$Chave"
        Set-Ocupado $true $Chave 'Fechando...'
        Stop-Emulador $P { [System.Windows.Forms.Application]::DoEvents() }
        Set-Ocupado $false
        Update-Painel
    } else {
        Open-Aparelho $Chave
    }
}

function Invoke-Restaurar([string]$Chave) {
    if ($script:Ocupado) { return }
    $r = [System.Windows.Forms.MessageBox]::Show($f, "Restaurar apaga TUDO que foi feito no $($Chave.ToLower()) (apps, dados, login) e volta ao estado de fábrica. Continuar?", 'Emulador In Forma', 'YesNo', 'Warning')
    if ($r -ne 'Yes') { return }
    Write-Log "restaurar confirmado: aparelho=$Chave" 'AVISO'
    Open-Aparelho $Chave $true
}

# ---------------------------------------------------------------- atualização
$btnAtualizar.Add_Click({
    if ($script:Ocupado -or -not $script:Nova) { return }
    $btnAtualizar.Enabled = $false; $lblFaixa.Text = 'Baixando a atualização...'
    [System.Windows.Forms.Application]::DoEvents()
    Write-Log "atualização pedida pela faixa: $($script:Nova.Versao)"
    try { Start-Atualizacao $P $script:Nova ''; $f.Close() }
    catch {
        Write-LogErro 'atualização pela faixa' $_
        $btnAtualizar.Enabled = $true; $lblFaixa.Text = "Versão $($script:Nova.Versao) disponível. Você está na $($Cfg.Versao)."
        [void][System.Windows.Forms.MessageBox]::Show($f, "Não consegui atualizar agora:`n$($_.Exception.Message)", 'Emulador In Forma', 'OK', 'Warning')
    }
})

$btnVerificar.Add_Click({
    if ($script:Ocupado) { return }
    Set-Ocupado $true
    $proc = Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe') -PassThru `
        -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', (Join-Path $PSScriptRoot 'Atualizar.ps1')
    while (-not $proc.HasExited) { Start-Sleep -Milliseconds 150; [System.Windows.Forms.Application]::DoEvents(); if ($f.IsDisposed) { return } }
    # Se a pessoa aceitou, o instalador novo já está rodando: o painel sai do caminho.
    if (Get-Process -Name 'Instalar-Emulador-InForma*' -ErrorAction SilentlyContinue) { $f.Close(); return }
    Set-Ocupado $false
    Update-Painel
})

# A checagem é feita em outro "runspace", para a janela aparecer na hora mesmo sem internet (o teto dela é de 4 s).
$script:Checagem = [powershell]::Create()
[void]$script:Checagem.AddScript({
    param($dir)
    $ErrorActionPreference = 'SilentlyContinue'
    . "$dir\config.ps1"; . "$dir\lib.ps1"
    Test-AtualizacaoDisponivel
}).AddArgument($PSScriptRoot)
$script:ChecagemAr = $script:Checagem.BeginInvoke()

# ---------------------------------------------------------------- relógio e eventos
$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 1500
$timer.Add_Tick({
    if ($script:Ocupado) { return }
    Update-Painel
    if ($script:ChecagemAr -and $script:ChecagemAr.IsCompleted) {
        $r = $null
        try { $r = $script:Checagem.EndInvoke($script:ChecagemAr) | Select-Object -First 1 } catch { }
        $script:Checagem.Dispose(); $script:ChecagemAr = $null
        if ($r -and $r.Versao) {
            $script:Nova = $r
            $lblFaixa.Text = "Versão $($r.Versao) disponível. Você está na $($Cfg.Versao)."
            if (-not $faixa.Visible) { $faixa.Visible = $true; $f.Height += $faixa.Height }
        }
    }
})

$chkCompat.Add_CheckedChanged({ $pref = Get-Preferencias $P; $pref.Compatibilidade = $chkCompat.Checked; Save-Preferencias $P $pref; Write-Log "modo compatibilidade: $($chkCompat.Checked)" })
$btnManutencao.Add_Click({
    if ($script:Ocupado) { return }
    Write-Log 'tela Manutenção aberta'
    Show-TelaManutencao $P $f
    Update-Painel
})
$btnAparencia.Add_Click({
    if ($script:Ocupado) { return }
    $aberto = Get-AparelhoAberto $P
    if (Show-TelaAparencia $P $f) {
        Write-Log "aparência salva: skin=$((Get-Preferencias $P).Skin)"
        if ($aberto) { [void][System.Windows.Forms.MessageBox]::Show($f, "Pronto. A nova aparência aparece na próxima vez que o aparelho for aberto: feche o $($aberto.ToLower()) e abra de novo.", 'Emulador In Forma', 'OK', 'Information') }
    }
})
$btnRestaurar.Add_Click({ $menuRestaurar.Show($btnRestaurar, (New-Object Drawing.Point 0, $btnRestaurar.Height)) })

$f.Add_Shown({
    # O atalho abre o PowerShell oculto/minimizado, e o Windows aplica esse estado à PRIMEIRA janela do processo: sem isto o painel
    # existe mas fica invisível (ou minimizado). Força a janela a aparecer e vir para a frente.
    $h = $f.Handle
    if ([InForma.Shell]::IsIconic($h)) { [void][InForma.Shell]::ShowWindow($h, 9) }
    elseif (-not [InForma.Shell]::IsWindowVisible($h)) { [void][InForma.Shell]::ShowWindow($h, 5) }
    [void][InForma.Shell]::SetForegroundWindow($h)
    [void](Set-IconeDoHandle $f.Handle (Join-Path $P.Raiz 'icones\tablet.ico'))
    Update-Painel
    $timer.Start()
})
$f.Add_FormClosed({ $timer.Stop() })

if (-not (Test-Path $P.Emulator)) {
    [void][System.Windows.Forms.MessageBox]::Show('O emulador não está instalado. Rode o instalador novamente.', 'Emulador In Forma', 'OK', 'Error')
    exit 1
}
Set-EscalaDoFormulario $f
try { [void]$f.ShowDialog() }
finally {
    $timer.Dispose()
    if ($script:ChecagemAr -and -not $script:ChecagemAr.IsCompleted) { try { $script:Checagem.Stop() } catch { } }
    $script:Mutex.ReleaseMutex()
}
