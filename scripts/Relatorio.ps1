# Gera o relatório de suporte (.zip na Área de Trabalho) e grava o caminho em logs\relatorio-resultado.txt, que o painel lê.
# Roda à parte, oculto, porque leva uns 10 a 20 segundos (teste de aceleração e de rede) e o painel não pode congelar.
# Sem parâmetros de propósito: um caminho com acento passado por linha de comando chega estragado ao PowerShell 5.1; os caminhos
# saem da própria localização deste script.

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\config.ps1"
. "$PSScriptRoot\lib.ps1"
. "$PSScriptRoot\manutencao.ps1"

$P = Get-Pastas (Split-Path $PSScriptRoot -Parent)
Initialize-Ambiente $P
New-Item -ItemType Directory -Force $P.Logs | Out-Null
Initialize-Log $P 'relatorio'
$arqResultado = Join-Path $P.Logs 'relatorio-resultado.txt'
Remove-Item $arqResultado -ErrorAction SilentlyContinue

try {
    $zip = New-RelatorioDeSuporte $P (Get-PastaDoRelatorio)
    Write-ArquivoAtomico $arqResultado ("OK`r`n$zip`r`n")
}
catch {
    Write-LogErro 'relatório de suporte' $_
    Write-ArquivoAtomico $arqResultado ("ERRO`r`n$($_.Exception.Message -replace '[\r\n]+', ' ')`r`n")
    exit 1
}
