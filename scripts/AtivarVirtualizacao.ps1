# Liga o recurso "Plataforma de Hipervisor do Windows" (WHPX), que o emulador usa para acelerar.
# Precisa de administrador: o instalador e o Instalar.ps1 chamam este script pedindo elevação (UAC).
# Depois de ligar, o Windows exige reiniciar o computador.

try {
    Enable-WindowsOptionalFeature -Online -FeatureName HypervisorPlatform -All -NoRestart -ErrorAction Stop | Out-Null
    exit 0
} catch {
    exit 1
}
