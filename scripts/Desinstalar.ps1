# Chamado pelo desinstalador: encerra o emulador e o adb que pertencem a esta instalação,
# para que a pasta possa ser apagada. Não mexe em processos de outras instalações do Android.

param([Parameter(Mandatory)][string]$Pasta)

Get-Process -ErrorAction SilentlyContinue |
    Where-Object { $_.Path -and $_.Path.StartsWith($Pasta, [StringComparison]::OrdinalIgnoreCase) } |
    Stop-Process -Force -ErrorAction SilentlyContinue
# O Barra.ps1 (acompanhante que esconde a barra lateral do emulador) e o Apresentacao.ps1 (a janela de boas-vindas) rodam no powershell.exe do Windows, fora da pasta: acham-se pela linha de comando.
Get-CimInstance Win32_Process -Filter "Name = 'powershell.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.CommandLine -and $_.CommandLine.IndexOf($Pasta, [StringComparison]::OrdinalIgnoreCase) -ge 0 -and ($_.CommandLine -like '*Barra.ps1*' -or $_.CommandLine -like '*Apresentacao.ps1*') } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
Start-Sleep -Seconds 2
