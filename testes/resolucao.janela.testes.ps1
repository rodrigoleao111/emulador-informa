# Testes do botão de resolução (BotaoBarra, em scripts\Barra.ps1) e da lista que ele abre (scripts\resolucao-janela.ps1): desenho e áreas de
# clique em várias escalas. Nada aparece na tela.
#   Uso:  powershell -NoProfile -ExecutionPolicy Bypass -STA -File testes\resolucao.janela.testes.ps1 [-Saida <pasta>]
# Com -Saida, grava os desenhos em PNG para conferir a olho. Sai com código 0 se tudo passou, 1 se algum caso falhou. Não vai no instalador.
param([string]$Saida = '')

$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
. "$repo\scripts\config.ps1"
. "$repo\scripts\resolucao-logica.ps1"
. "$repo\scripts\resolucao-janela.ps1"
# O Barra.ps1 não dá para carregar (ele é o programa): compila só o C# de dentro dele.
$barra = [IO.File]::ReadAllText("$repo\scripts\Barra.ps1")
Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing -Language CSharp -TypeDefinition ([regex]::Match($barra, "(?s)-TypeDefinition @'\r?\n(.+?)\r?\n'@").Groups[1].Value)
if ($Saida) { New-Item -ItemType Directory -Force $Saida | Out-Null }

$script:Total = 0; $script:Falhas = 0
function Caso([string]$Nome, [scriptblock]$Corpo) {
    $script:Total++
    try { & $Corpo; Write-Host "  ok     $Nome" -ForegroundColor DarkGreen }
    catch { $script:Falhas++; Write-Host "  FALHOU $Nome`n         $($_.Exception.Message)" -ForegroundColor Red }
}
function Espera($Atual, $Esperado, [string]$O = 'valor') { if ("$Atual" -cne "$Esperado") { throw "$O`: esperava [$Esperado], veio [$Atual]" } }

function Nova-Lista($Avd, [float]$K, [int]$Atual) {
    $t = @(Get-TelasDoAparelho $Avd); $l = New-Object InForma.ListaDeTelas; $l.Escala = $K
    $l.Definir([string[]]@($t | ForEach-Object { $_.Nome }), [string[]]@($t | ForEach-Object { $_.Rotulo }), $Atual); $l
}
function Desenho($Controle) { $b = New-Object Drawing.Bitmap $Controle.Width, $Controle.Height; $Controle.DrawToBitmap($b, (New-Object Drawing.Rectangle 0, 0, $b.Width, $b.Height)); $b }
function Test-TemCor($Bmp, [int]$Topo, [int]$Base, [scriptblock]$Cor) {
    for ($y = $Topo; $y -lt $Base; $y++) { for ($x = 2; $x -lt $Bmp.Width - 2; $x++) { if (& $Cor $Bmp.GetPixel($x, $y)) { return $true } } }
    $false
}
$azul = { param($c) $c.R -eq 37 -and $c.G -eq 99 -and $c.B -eq 235 }        # o azul exato: a suavização das letras também gera azulados
Add-Type -Namespace T -Name Msg -MemberDefinition '[DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr h, uint m, IntPtr w, IntPtr l);'
function Clicar($Lista, [int]$X, [int]$Y) { [void][T.Msg]::SendMessage($Lista.Handle, 0x0202, [IntPtr]0, [IntPtr](($Y -shl 16) -bor $X)) }

Write-Host "`nA lista" -ForegroundColor Cyan
foreach ($k in 1.0, 1.25, 1.5, 2.0) {
    foreach ($a in $Cfg.Avds) {
        Caso "$($a.Chave) em escala ${k}: o visto azul está só na opção atual" {
            $l = Nova-Lista $a $k 1; $b = Desenho $l
            try {
                $topo = [int][Math]::Floor(34 * $k); $passo = $topo
                for ($i = 0; $i -lt 4; $i++) { Espera (Test-TemCor $b ($topo + $i * $passo + 1) ($topo + ($i + 1) * $passo - 1) $azul) ($i -eq 1) "linha $i" }
                if ($Saida) { $b.Save((Join-Path $Saida "lista-$($a.Chave)-$k.png")) }
            } finally { $b.Dispose(); $l.Dispose() }
        }
    }
    Caso "escala ${k}: as linhas do rodapé cabem na largura da lista, e a do tablet a deixa mais alta" {
        $dica = [regex]::Match([IO.File]::ReadAllText("$repo\scripts\Barra.ps1"), "\.Avisar\('([^']+)'\)").Groups[1].Value; if (-not $dica) { throw 'não achei a dica no Barra.ps1' }
        $l = New-Object InForma.ListaDeTelas; $f = New-Object Drawing.Font 'Segoe UI', ([single](12 * $k)), ([Drawing.FontStyle]::Regular), ([Drawing.GraphicsUnit]::Pixel)
        try {
            $l.Escala = $k; $antes = $l.Height; $l.Avisar($dica); if ($l.Height -le $antes) { throw 'a lista não cresceu' }
            foreach ($s in 'O app aberto pode recarregar a tela.', $dica) { $w = [Windows.Forms.TextRenderer]::MeasureText($s, $f, (New-Object Drawing.Size 9999, 100), [Windows.Forms.TextFormatFlags]::NoPadding).Width; if ($w -gt $l.Width - 2 * [int](14 * $k)) { throw "[$s] tem $w px, e cabem $($l.Width - 2 * [int](14 * $k))" } }
        } finally { $f.Dispose(); $l.Dispose() }
    }
    Caso "escala ${k}: cada linha responde pela sua opção, e o título e o rodapé por nenhuma" {
        $l = Nova-Lista $Cfg.Avds[0] $k 0
        try {
            $passo = [int][Math]::Floor(34 * $k); $x = [int]($l.Width / 2)
            Espera $l.Acerto($x, $passo - 1) -1 'título'
            for ($i = 0; $i -lt 4; $i++) { Espera $l.Acerto($x, $passo + $i * $passo) $i "começo da linha $i"; Espera $l.Acerto($x, $passo + ($i + 1) * $passo - 1) $i "fim da linha $i" }
            Espera $l.Acerto($x, $passo * 5) -1 'rodapé'; Espera $l.Acerto(-1, $passo + 5) -1 'fora, à esquerda'; Espera $l.Acerto($l.Width, $passo + 5) -1 'fora, à direita'
        } finally { $l.Dispose() }
    }
}
Caso 'o clique devolve a opção clicada; no título, nada' {
    $l = Nova-Lista $Cfg.Avds[0] 1.0 1; $script:Veio = @(); $l.Add_Escolhida({ $script:Veio += $l.Indice })
    try { Clicar $l 100 10; Clicar $l 100 (34 + 2 * 34 + 10); Clicar $l 100 (34 + 5); Espera ($script:Veio -join ' ') '2 0' } finally { $l.Dispose() }
}

Write-Host "`nO botão" -ForegroundColor Cyan
Caso 'a largura não muda com o texto (os botões ao lado não saem do lugar)' {
    $b = New-Object InForma.BotaoBarra; $b.Tipo = 5
    try { $l = @(foreach ($t in '960x600', '...', '1080x2400') { $b.DefinirTexto($t); $b.Width }); Espera (@($l | Sort-Object -Unique).Count) 1 'larguras diferentes'; if ($l[0] -le $b.Height) { throw "largura $($l[0])" } } finally { $b.Dispose() }
}
Caso 'os outros botões seguem quadrados' { $b = New-Object InForma.BotaoBarra; try { Espera $b.Width $b.Height } finally { $b.Dispose() } }
Caso 'toda medida cabe no botão com folga' {
    $f = New-Object Drawing.Font 'Segoe UI', 11.5, ([Drawing.FontStyle]::Bold), ([Drawing.GraphicsUnit]::Pixel); $g = [Drawing.Graphics]::FromHwnd([IntPtr]::Zero)
    try {
        foreach ($a in $Cfg.Avds) { foreach ($t in Get-TelasDoAparelho $a) { $w = $g.MeasureString($t.Nome, $f, 1000, [Drawing.StringFormat]::GenericTypographic).Width; if ($w -gt 72 - 8) { throw "$($t.Nome) mede $w de 72" } } }
    } finally { $g.Dispose(); $f.Dispose() }
}

Write-Host ''
if ($script:Falhas) { Write-Host "$($script:Falhas) de $($script:Total) casos FALHARAM." -ForegroundColor Red; exit 1 }
Write-Host "Todos os $($script:Total) casos passaram." -ForegroundColor Green; exit 0
