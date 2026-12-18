# Chamado pelo desinstalador: encerra o emulador e o adb que pertencem a esta instalação,
# para que a pasta possa ser apagada. Não mexe em processos de outras instalações do Android.

param([Parameter(Mandatory)][string]$Pasta)

Get-Process -ErrorAction SilentlyContinue |
    Where-Object { $_.Path -and $_.Path.StartsWith($Pasta, [StringComparison]::OrdinalIgnoreCase) } |
    Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 2
