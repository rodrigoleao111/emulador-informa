# Testes do Apresentacao.ps1 como o Iniciar.ps1 o usa: um processo à parte, com a janela de verdade, numa "instalação" de mentira em pasta
# temporária (a instalação real nunca é tocada). Cobre o que a lógica e a janela sozinhas não mostram: o estado gravado ao abrir, o recado do
# passeio, o mutex, o desfazer do cancelamento e a tela de carregando no canto.
#   Uso:  powershell -NoProfile -ExecutionPolicy Bypass -STA -File testes\apresentacao.processo.testes.ps1
# As janelas aparecem na tela por alguns segundos (são guiadas por mensagens do Windows, sem mexer no mouse nem no teclado).
# Sai com código 0 se tudo passou, 1 se algum caso falhou. Não vai no instalador.

$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type -Namespace InForma -Name ProcTeste -MemberDefinition '
    public delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, System.Text.StringBuilder s, int n);
    [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    public static string Achar(uint pid, out IntPtr janela) {
        IntPtr achada = IntPtr.Zero; string titulo = null;
        EnumWindows((h, l) => {
            uint p; GetWindowThreadProcessId(h, out p);
            if (p == pid && IsWindowVisible(h)) {
                var sb = new System.Text.StringBuilder(256); GetWindowText(h, sb, 256);
                if (sb.ToString().StartsWith("Emulador In Forma")) { achada = h; titulo = sb.ToString(); return false; }
            }
            return true;
        }, IntPtr.Zero);
        janela = achada; return titulo;
    }'
[void][InForma.ProcTeste]::SetProcessDPIAware()
[Windows.Forms.Application]::EnableVisualStyles()

. "$repo\scripts\config.ps1"
. "$repo\scripts\lib.ps1"
. "$repo\scripts\apresentacao-logica.ps1"

$script:Total = 0; $script:Falhas = 0
function Caso([string]$Nome, [scriptblock]$Corpo) {
    $script:Total++
    try { & $Corpo; Write-Host "  ok     $Nome" -ForegroundColor DarkGreen }
    catch { $script:Falhas++; Write-Host "  FALHOU $Nome`n         $($_.Exception.Message)" -ForegroundColor Red }
    finally { Stop-Vivos }
}
# Um caso que falha no meio deixaria a janela (e o mutex) para os seguintes: ao fim de cada caso, tudo que ele abriu é encerrado.
function Stop-Vivos {
    foreach ($p in @($script:Vivos)) { try { if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force; [void]$p.WaitForExit(3000) } } catch { } }
    $script:Vivos.Clear()
}
function Espera($Atual, $Esperado, [string]$O = 'valor') {
    $a = if ($Atual -is [array]) { $Atual -join ',' } else { "$Atual" }
    $e = if ($Esperado -is [array]) { $Esperado -join ',' } else { "$Esperado" }
    if ($a -ne $e) { throw "$O`: esperava [$e], veio [$a]" }
}

$tmp = Join-Path ([IO.Path]::GetTempPath()) ("informa-teste-processo-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
$script:Conta = 0; $script:Vivos = New-Object Collections.ArrayList
$psExe = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
$versao = '1.4.1'

# Uma instalação de mentira: o passos.json real (ou um próprio), os ícones e uma home vazia.
function Nova-Instalacao([string]$PassosJson = '') {
    $script:Conta++; $raiz = Join-Path $tmp "inst$($script:Conta)"
    New-Item -ItemType Directory -Force (Join-Path $raiz 'apresentacao'), (Join-Path $raiz 'home'), (Join-Path $raiz 'logs') | Out-Null
    Copy-Item -Recurse "$repo\recursos\icones" (Join-Path $raiz 'icones')
    if ($PassosJson) { [IO.File]::WriteAllText((Join-Path $raiz 'apresentacao\passos.json'), $PassosJson, (New-Object Text.UTF8Encoding $true)) }
    else { Copy-Item "$repo\recursos\apresentacao\passos.json" (Join-Path $raiz 'apresentacao\passos.json') }
    Get-Pastas $raiz
}
function Inicia($P, [string[]]$Extras = @()) {
    $proc = Start-Process -FilePath $psExe -WindowStyle Hidden -PassThru -ArgumentList (@('-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', "`"$repo\scripts\Apresentacao.ps1`"", '-Raiz', "`"$($P.Raiz)`"", '-Versao', $versao) + $Extras)
    [void]$script:Vivos.Add($proc); $proc
}
# Espera a janela da apresentação do processo e devolve @{ H; Titulo } (ou $null se não apareceu).
function Espera-Janela($Proc, [int]$Segundos = 25) {
    $ate = (Get-Date).AddSeconds($Segundos)
    while ((Get-Date) -lt $ate -and -not $Proc.HasExited) {
        $h = [IntPtr]::Zero; $t = [InForma.ProcTeste]::Achar([uint32]$Proc.Id, [ref]$h)
        if ($t) { Start-Sleep -Milliseconds 700; return @{ H = $h; Titulo = $t } }
        Start-Sleep -Milliseconds 200
    }
    $null
}
function Tecla($J, [int]$Vk) { [void][InForma.ProcTeste]::PostMessage($J.H, 0x0100, [IntPtr]$Vk, [IntPtr]::Zero); Start-Sleep -Milliseconds 250 }
function Espera-Fim($Proc, [int]$Segundos = 20) { [void]$Proc.WaitForExit($Segundos * 1000); if (-not $Proc.HasExited) { throw 'o processo da apresentação não terminou' } }
function Ids-Do-Sinal($P) { @(((Get-Content -LiteralPath (Get-ArquivoDoSinal $P) -Raw -Encoding UTF8) | ConvertFrom-Json).Baloes) }
$VK_RETURN = 0x0D; $VK_ESCAPE = 0x1B
$passosReais = Get-PassosDaApresentacao @{ Raiz = "$repo\recursos"; Home = $tmp }     # (a função devolve a lista embrulhada: a atribuição desembrulha)
$idsBaloes = @($passosReais | Where-Object { $_.Tipo -eq 'balao' } | ForEach-Object { $_.Id })
$paginas = @($passosReais | Where-Object { $_.Tipo -eq 'janela' }).Count      # páginas das boas-vindas, sem a final, que oferece o passeio
if ($idsBaloes.Count -lt 2) { throw 'o passos.json real tem menos de 2 balões: o teste não faz sentido' }

try {
    Write-Host "`nO processo da apresentação" -ForegroundColor Cyan

    Caso 'instalação nova: abre as boas-vindas e grava o estado ao COMEÇAR (antes de a pessoa fazer qualquer coisa)' {
        $P = Nova-Instalacao; $pr = Inicia $P
        $j = Espera-Janela $pr
        if (-not $j) { throw 'a janela não apareceu' }
        Espera $j.Titulo 'Emulador In Forma: Boas-vindas' 'título'
        $e = Get-EstadoApresentacao $P
        Espera $e.Existe $true 'estado gravado ao abrir'; Espera $e.Versao $versao 'versão gravada'; Espera $e.Pendentes $idsBaloes 'balões pendentes'
        Tecla $j $VK_ESCAPE; Espera-Fim $pr
    }
    Caso 'ler até o fim e aceitar: deixa o recado com os balões e o passeio segue pendente' {
        $P = Nova-Instalacao; $pr = Inicia $P
        $j = Espera-Janela $pr; if (-not $j) { throw 'a janela não apareceu' }
        1..($paginas + 1) | ForEach-Object { Tecla $j $VK_RETURN }
        Espera-Fim $pr
        Espera (Test-Path (Get-ArquivoDoSinal $P)) $true 'recado do passeio'
        Espera (Ids-Do-Sinal $P) $idsBaloes 'balões do recado'
        Espera (Get-EstadoApresentacao $P).Pendentes $idsBaloes 'pendentes até o passeio terminar'
    }
    Caso 'Esc (pular): sem recado e o passeio deixa de estar pendente' {
        $P = Nova-Instalacao; $pr = Inicia $P
        $j = Espera-Janela $pr; if (-not $j) { throw 'a janela não apareceu' }
        Tecla $j $VK_ESCAPE; Espera-Fim $pr
        Espera (Test-Path (Get-ArquivoDoSinal $P)) $false 'recado'
        $e = Get-EstadoApresentacao $P; Espera $e.Versao $versao 'versão'; Espera @($e.Pendentes).Count 0 'pendentes'
    }
    Caso 'fechar pelo X: sem recado e o passeio deixa de estar pendente' {
        $P = Nova-Instalacao; $pr = Inicia $P
        $j = Espera-Janela $pr; if (-not $j) { throw 'a janela não apareceu' }
        [void][InForma.ProcTeste]::PostMessage($j.H, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero); Espera-Fim $pr
        Espera (Test-Path (Get-ArquivoDoSinal $P)) $false 'recado'; Espera @((Get-EstadoApresentacao $P).Pendentes).Count 0 'pendentes'
    }
    Caso 'Ver apresentação (-Rever) com aparelho aberto: abre as boas-vindas MESMO já vistas e não mexe no estado' {
        $P = Nova-Instalacao; [void](Save-EstadoApresentacao $P ([version]$versao) @($idsBaloes[0]))
        $antes = [IO.File]::ReadAllText((Get-ArquivoDeEstado $P))
        $pr = Inicia $P @('-Rever', '-ComPasseio')
        $j = Espera-Janela $pr; if (-not $j) { throw 'a janela não apareceu' }
        Espera $j.Titulo 'Emulador In Forma: Boas-vindas' 'título'
        Espera ([IO.File]::ReadAllText((Get-ArquivoDeEstado $P))) $antes 'estado ao abrir'
        1..($paginas + 1) | ForEach-Object { Tecla $j $VK_RETURN }
        Espera-Fim $pr
        Espera (Ids-Do-Sinal $P) $idsBaloes 'balões do recado (todos, não só o pendente)'
        Espera ([IO.File]::ReadAllText((Get-ArquivoDeEstado $P))) $antes 'estado depois'
    }
    Caso 'Ver apresentação (-Rever) pulada com Esc: nenhum recado e o estado intacto (inclusive o passeio pendente)' {
        $P = Nova-Instalacao; [void](Save-EstadoApresentacao $P ([version]$versao) @($idsBaloes[0]))
        $antes = [IO.File]::ReadAllText((Get-ArquivoDeEstado $P))
        $pr = Inicia $P @('-Rever', '-ComPasseio')
        $j = Espera-Janela $pr; if (-not $j) { throw 'a janela não apareceu' }
        Tecla $j $VK_ESCAPE; Espera-Fim $pr
        Espera (Test-Path (Get-ArquivoDoSinal $P)) $false 'recado'
        Espera ([IO.File]::ReadAllText((Get-ArquivoDeEstado $P))) $antes 'estado'
    }
    Caso 'Ver apresentação (-Rever) sem aparelho aberto: sem oferecer o passeio e sem recado, mesmo lendo até o fim' {
        $P = Nova-Instalacao
        $pr = Inicia $P @('-Rever')
        $j = Espera-Janela $pr; if (-not $j) { throw 'a janela não apareceu' }
        1..$paginas | ForEach-Object { Tecla $j $VK_RETURN }
        Espera-Fim $pr
        Espera (Test-Path (Get-ArquivoDoSinal $P)) $false 'recado'
        Espera (Get-EstadoApresentacao $P).Existe $false 'estado criado sem querer'
    }
    Caso 'Ver apresentação (-Rever) respeita o mutex: com outra aberta, sai sem janela' {
        $P = Nova-Instalacao; $um = Inicia $P
        $j = Espera-Janela $um; if (-not $j) { throw 'a primeira janela não apareceu' }
        $dois = Inicia $P @('-Rever', '-ComPasseio'); Espera-Fim $dois
        Tecla $j $VK_ESCAPE; Espera-Fim $um
    }
    Caso 'depois de vista, a apresentação não volta: sai sem janela e sem recado' {
        $P = Nova-Instalacao; [void](Save-EstadoApresentacao $P ([version]$versao) @())
        $pr = Inicia $P; Espera-Fim $pr
        Espera ($null -eq (Espera-Janela $pr 1)) $true 'nenhuma janela'
        Espera (Test-Path (Get-ArquivoDoSinal $P)) $false 'recado'
    }
    Caso 'versão nova: abre só as Novidades' {
        $P = Nova-Instalacao; [void](Save-EstadoApresentacao $P ([version]'1.2.0') @()); $pr = Inicia $P
        $j = Espera-Janela $pr; if (-not $j) { throw 'a janela não apareceu' }
        Espera $j.Titulo 'Emulador In Forma: Novidades' 'título'
        Espera (Get-EstadoApresentacao $P).Versao $versao 'versão gravada'
        Tecla $j $VK_ESCAPE; Espera-Fim $pr
    }
    Caso 'da 1.4.0 para a 1.4.1: resumo e a página da tela inicial; sem balão novo, não há passeio' {
        $P = Nova-Instalacao; [void](Save-EstadoApresentacao $P ([version]'1.4.0') @()); $pr = Inicia $P
        $j = Espera-Janela $pr; if (-not $j) { throw 'a janela não apareceu' }
        Espera $j.Titulo 'Emulador In Forma: Novidades' 'título'
        1..2 | ForEach-Object { Tecla $j $VK_RETURN }
        Espera-Fim $pr
        Espera (Test-Path (Get-ArquivoDoSinal $P)) $false 'recado'
        Espera (Get-EstadoApresentacao $P).Versao '1.4.1' 'versão gravada'
    }
    Caso 'da 1.3.0 para a 1.4.1: resumo, as três páginas novas e a final; o passeio mostra só o botão de carga' {
        $P = Nova-Instalacao; [void](Save-EstadoApresentacao $P ([version]'1.3.0') @()); $pr = Inicia $P
        $j = Espera-Janela $pr; if (-not $j) { throw 'a janela não apareceu' }
        Espera $j.Titulo 'Emulador In Forma: Novidades' 'título'
        1..5 | ForEach-Object { Tecla $j $VK_RETURN }
        Espera-Fim $pr
        Espera (Ids-Do-Sinal $P) 'aplicar-carga' 'balões do recado'
        Espera (Get-EstadoApresentacao $P).Versao '1.4.1' 'versão gravada'
    }
    Caso 'passeio pendente de antes (o emulador fechou no meio): retoma direto, sem janela' {
        $P = Nova-Instalacao; [void](Save-EstadoApresentacao $P ([version]$versao) @($idsBaloes[0], $idsBaloes[1])); $pr = Inicia $P
        Espera-Fim $pr
        Espera (Ids-Do-Sinal $P) @($idsBaloes[0], $idsBaloes[1]) 'balões do recado'
    }
    Caso 'versão subiu sem novidade visível: grava a versão em silêncio, sem janela' {
        $so = '{"esquema":1,"passos":[{"id":"antigo","desde":"1.0.0","tipo":"janela","titulo":"Antigo","texto":"Texto."}]}'
        $P = Nova-Instalacao $so; [void](Save-EstadoApresentacao $P ([version]'1.2.0') @()); $pr = Inicia $P
        Espera-Fim $pr
        Espera (Get-EstadoApresentacao $P).Versao $versao 'versão gravada em silêncio'
        Espera (Test-Path (Get-ArquivoDoSinal $P)) $false 'recado'
    }
    Caso 'duas aberturas ao mesmo tempo: só uma janela, e a segunda não grava nada' {
        $P = Nova-Instalacao; $a = Inicia $P
        $ja = Espera-Janela $a; if (-not $ja) { throw 'a janela não apareceu' }
        $antes = [IO.File]::ReadAllText((Get-ArquivoDeEstado $P))
        $b = Inicia $P; Espera-Fim $b
        Espera ($a.HasExited) $false 'a primeira continua aberta'
        Espera ([IO.File]::ReadAllText((Get-ArquivoDeEstado $P))) $antes 'estado intacto'
        Tecla $ja $VK_ESCAPE; Espera-Fim $a
    }
    Caso 'conteúdo ausente: sai sem erro e sem janela' {
        $P = Nova-Instalacao; Remove-Item (Join-Path $P.Raiz 'apresentacao\passos.json'); $pr = Inicia $P
        Espera-Fim $pr; Espera $pr.ExitCode 0 'saída'
    }

    Write-Host "`nCancelar a abertura do aparelho" -ForegroundColor Cyan
    Caso 'cancelar com a apresentação aberta: fecha a janela e desfaz o estado (volta a ser "nunca viu")' {
        $P = Nova-Instalacao; $antes = Get-CopiaDoEstado $P
        $pr = Inicia $P; $j = Espera-Janela $pr; if (-not $j) { throw 'a janela não apareceu' }
        Espera (Get-EstadoApresentacao $P).Existe $true 'gravou ao abrir'
        Espera (Stop-Apresentacao $P $pr $antes) $true 'desfez'
        Espera $pr.HasExited $true 'processo encerrado'
        Espera (Get-EstadoApresentacao $P).Existe $false 'estado desfeito'
        Espera (Test-Path (Get-ArquivoDoSinal $P)) $false 'recado'
    }
    Caso 'cancelar quando já havia estado: volta exatamente ao anterior' {
        $P = Nova-Instalacao; [void](Save-EstadoApresentacao $P ([version]'1.2.0') @())
        $antes = Get-CopiaDoEstado $P; $textoAntes = [IO.File]::ReadAllText((Get-ArquivoDeEstado $P))
        $pr = Inicia $P; $j = Espera-Janela $pr; if (-not $j) { throw 'a janela não apareceu' }
        [void](Stop-Apresentacao $P $pr $antes)
        Espera ([IO.File]::ReadAllText((Get-ArquivoDeEstado $P))) $textoAntes 'estado'
    }
    Caso 'cancelar depois de a pessoa terminar de ler: não mexe em nada' {
        $P = Nova-Instalacao; $antes = Get-CopiaDoEstado $P
        $pr = Inicia $P; $j = Espera-Janela $pr; if (-not $j) { throw 'a janela não apareceu' }
        Tecla $j $VK_ESCAPE; Espera-Fim $pr
        $depois = [IO.File]::ReadAllText((Get-ArquivoDeEstado $P))
        Espera (Stop-Apresentacao $P $pr $antes) $false 'não desfaz'
        Espera ([IO.File]::ReadAllText((Get-ArquivoDeEstado $P))) $depois 'estado'
    }
    Caso 'sem processo (a apresentação nem abriu): não faz nada' {
        $P = Nova-Instalacao
        Espera (Stop-Apresentacao $P $null $null) $false 'resultado'
    }

    Write-Host "`nTela de carregando no canto" -ForegroundColor Cyan
    foreach ($canto in $true, $false) {
        Caso "New-TelaCarregando -Canto:$canto" {
            $t = New-TelaCarregando 'Teste' 'Detalhe' '' -Canto:$canto
            try {
                [Windows.Forms.Application]::DoEvents()
                $area = [Windows.Forms.Screen]::FromPoint([Windows.Forms.Cursor]::Position).WorkingArea; $b = $t.Form.Bounds
                if ($canto) {
                    if ($b.Right -gt $area.Right -or $b.Bottom -gt $area.Bottom -or $b.Left -lt $area.Left -or $b.Top -lt $area.Top) { throw "fora da área útil: $b contra $area" }
                    if ([Math]::Abs($area.Right - $b.Right - 16) -gt 2 -or [Math]::Abs($area.Bottom - $b.Bottom - 16) -gt 2) { throw "não está no canto: $b contra $area" }
                } else {
                    $cx = $b.Left + $b.Width / 2; $cy = $b.Top + $b.Height / 2
                    if ([Math]::Abs($cx - ($area.Left + $area.Width / 2)) -gt 3 -or [Math]::Abs($cy - ($area.Top + $area.Height / 2)) -gt 3) { throw "não está centralizada: $b contra $area" }
                }
            } finally { Close-TelaCarregando $t }
        }
    }
}
finally {
    foreach ($p in $script:Vivos) { try { if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force } } catch { } }
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host ""
if ($script:Falhas) { Write-Host "$($script:Falhas) de $($script:Total) casos FALHARAM." -ForegroundColor Red; exit 1 }
Write-Host "Todos os $($script:Total) casos passaram." -ForegroundColor Green
exit 0
