# Atalho "Verificar atualizações": faz a mesma checagem que o Iniciar.ps1 faz ao abrir o emulador, mas por pedido do usuário,
# e responde também quando não há nada novo.

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
. "$PSScriptRoot\config.ps1"
. "$PSScriptRoot\lib.ps1"

$P = Get-Pastas (Split-Path $PSScriptRoot -Parent)
New-Item -ItemType Directory -Force $P.Logs | Out-Null
Initialize-Log $P 'atualizar'

try {
    if (Get-EmuladorAtivo $P) {
        [void](Show-CaixaTopo 'Feche a janela do emulador antes de atualizar.' 'Information')
        exit 0
    }
    $remota = Get-AtualizacaoRemota
    Write-Log "verificação pedida: remota=$(if ($remota) { $remota.Versao } else { 'indisponível' }) instalada=$($Cfg.Versao)"
    if (-not $remota) {
        [void](Show-CaixaTopo "Não consegui verificar atualizações agora (sem internet, ou ainda não há versão publicada).`n`nSua versão: $($Cfg.Versao)." 'Information')
    }
    elseif ($remota.Versao -gt [version]$Cfg.Versao) {
        [void](Invoke-PerguntaAtualizacao $P $remota)
    }
    else {
        [void](Show-CaixaTopo "Você já está na versão mais recente ($($Cfg.Versao))." 'Information')
    }
}
catch {
    Write-LogErro 'verificação de atualização' $_
    [void](Show-CaixaTopo $_.Exception.Message 'Error')
    exit 1
}
