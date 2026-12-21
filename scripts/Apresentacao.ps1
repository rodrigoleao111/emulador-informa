# A apresentação do emulador: as boas-vindas na primeira instalação e as novidades a cada versão nova. Roda à parte, oculta, aberta pelo
# Iniciar.ps1 logo depois de abrir o emulador (o Iniciar não pode esperar por ela: a pessoa lê enquanto o Android liga).
#   -Raiz <pasta>     só para teste: usa outra pasta de instalação (com apresentacao\passos.json, icones\ e a home dela)
#   -Versao <x.y.z>   só para teste: finge outra versão instalada
#   -Rever            "Ver apresentação" do Painel: mostra as boas-vindas inteiras de novo, a pedido. NÃO lê nem grava o estado (quem já viu
#                     continua tendo visto, e um passeio pendente continua pendente).
#   -ComPasseio       só com -Rever: há um aparelho aberto, então a última página oferece o passeio pelos botões (o recado vai para o Barra.ps1)
#
# O que acontece, em ordem:
#   1. Só uma apresentação por vez no computador (mutex): uma segunda abertura sai em silêncio, sem gravar nada.
#   2. Monta o plano (apresentacao-logica.ps1). Sem nada a mostrar, sai (se a versão subiu e não há novidade visível, só grava a versão).
#   3. Grava o estado logo ao começar, não ao terminar: fechar a janela no meio não faz a apresentação voltar toda vez.
#      (Se a pessoa cancelar a ABERTURA do aparelho antes de ler, o Iniciar fecha esta janela e desfaz a gravação: Stop-Apresentacao.)
#   4. Sem janela a mostrar mas com passeio pendente (o emulador fechou no meio dele da vez passada): recomeça o passeio direto.
#   5. Com janela: mostra. Se a pessoa aceitar ver os botões, deixa o recado do passeio (passeio.sinal) para o Barra.ps1; qualquer outro
#      fim (pular, "agora não", fechar, ler tudo) dispensa o passeio, e ele não volta a ser oferecido.

param(
    [string]$Raiz = '',
    [string]$Versao = '',
    [switch]$Rever,
    [switch]$ComPasseio
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
# Antes de criar qualquer janela: "DPI aware" (senão o Windows estica a janela e o texto sai borrado a 125%) e um identificador próprio.
Add-Type -Namespace InForma -Name ApShell -MemberDefinition '
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [DllImport("shell32.dll")] public static extern void SetCurrentProcessExplicitAppUserModelID([MarshalAs(UnmanagedType.LPWStr)] string id);'
[void][InForma.ApShell]::SetProcessDPIAware()
try { [InForma.ApShell]::SetCurrentProcessExplicitAppUserModelID('InForma.Emulador.Apresentacao') } catch { }
[Windows.Forms.Application]::EnableVisualStyles()

. "$PSScriptRoot\config.ps1"
. "$PSScriptRoot\lib.ps1"
. "$PSScriptRoot\apresentacao-janela.ps1"

$P = Get-Pastas $(if ($Raiz) { $Raiz } else { Split-Path $PSScriptRoot -Parent })
Initialize-Log $P 'apresentacao'

$mutex = New-Object Threading.Mutex($false, 'Local\InFormaEmuladorApresentacao')
$temMutex = $false
try { $temMutex = $mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $temMutex = $true }
if (-not $temMutex) { Write-Log 'apresentação: já há outra aberta, saindo'; exit 0 }

try {
    $instalada = [version]$(if ($Versao) { $Versao } else { $Cfg.Versao })
    if ($Rever) {
        $plano = Get-PlanoDeRevisao $P $instalada ([bool]$ComPasseio)
        Write-Log "apresentação (a pedido): modo=$($plano.Modo) janelas=$(@($plano.Janelas).Count) baloes=$(@($plano.Baloes).Count) ($($plano.Motivo))"
        if ($plano.Modo -eq 'Nenhuma') { exit 0 }
        $r = Show-JanelaDaApresentacao $P $plano $instalada
        Write-Log "apresentação (a pedido): resultado=$($r.Resultado) página=$($r.Ultima + 1) de $($r.Paginas)"
        if ($r.Resultado -eq 'Passeio') {
            if (Write-SinalDoPasseio $P $plano) { Write-Log "apresentação (a pedido): passeio pedido ($(@($plano.Baloes).Count) balões)" }
            else { Write-Log 'apresentação (a pedido): não consegui deixar o recado do passeio' 'AVISO' }
        }
        exit 0
    }
    $plano = Get-PlanoDaApresentacao $P $instalada
    Write-Log "apresentação: modo=$($plano.Modo) janelas=$(@($plano.Janelas).Count) baloes=$(@($plano.Baloes).Count) ($($plano.Motivo))"

    if ($plano.Modo -eq 'Nenhuma') {
        if ($plano.GravarVersao) {
            if (Set-ApresentacaoIniciada $P $plano $instalada) { Write-Log "apresentação: nada novo para mostrar, versão $instalada gravada" }
            else { Write-Log 'apresentação: não consegui gravar a versão' 'AVISO' }
        }
        exit 0
    }

    if (-not (Set-ApresentacaoIniciada $P $plano $instalada)) { Write-Log 'apresentação: não consegui gravar o estado (segue assim mesmo)' 'AVISO' }

    if ($plano.Modo -eq 'Passeio') {
        [void](Write-SinalDoPasseio $P $plano)
        Write-Log "apresentação: passeio pendente retomado ($(@($plano.Baloes).Count) balões)"
        exit 0
    }

    $r = Show-JanelaDaApresentacao $P $plano $instalada
    Write-Log "apresentação: resultado=$($r.Resultado) página=$($r.Ultima + 1) de $($r.Paginas)"
    if ($r.Resultado -eq 'Passeio') {
        if (Write-SinalDoPasseio $P $plano) { Write-Log "apresentação: passeio pedido ($(@($plano.Baloes).Count) balões)" }
        else { Write-Log 'apresentação: não consegui deixar o recado do passeio' 'AVISO' }
    }
    else { [void](Set-PasseioConcluido $P) }
}
catch { Write-LogErro 'apresentação' $_ }
finally { try { $mutex.ReleaseMutex() } catch { }; $mutex.Dispose() }
