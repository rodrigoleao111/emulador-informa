# Abre o emulador. Um aparelho por vez (mais leve para PCs fracos).
#   -Perfil Tablet|Celular   qual aparelho abrir
#   -Restaurar               apaga os dados do aparelho e volta ao estado de fábrica (pede confirmação)
#   -Compatibilidade         renderização por software, para PCs com placa de vídeo/driver problemático
#   -SemAtualizacao          não pergunta por versão nova (quem chama, como o painel, já cuidou disso)
#   -SemConfirmar            com -Restaurar, não pergunta de novo (o painel já pediu a confirmação)

param(
    [ValidateSet('Tablet', 'Celular')][string]$Perfil = 'Tablet',
    [switch]$Restaurar,
    [switch]$Compatibilidade,
    [switch]$SemAtualizacao,
    [switch]$SemConfirmar
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
. "$PSScriptRoot\config.ps1"
. "$PSScriptRoot\lib.ps1"

function Show-Msg([string]$Texto, [string]$Icone = 'Information', [string]$Botoes = 'OK') {
    [System.Windows.Forms.MessageBox]::Show($Texto, 'Emulador In Forma', $Botoes, $Icone)
}

$P = Get-Pastas (Split-Path $PSScriptRoot -Parent)
Initialize-Ambiente $P
New-Item -ItemType Directory -Force $P.Logs | Out-Null

try {
    if (-not (Test-Path $P.Emulator)) { throw 'O emulador não está instalado. Rode o instalador novamente.' }
    $avd = $Cfg.Avds | Where-Object { $_.Chave -eq $Perfil } | Select-Object -First 1

    # Logo depois de fechar a janela o emulator.exe ainda leva alguns segundos para sair (o qemu já foi embora). Se só
    # ele sobrou, espera um pouco em vez de reclamar que "já está aberto".
    $ativo = @(Get-EmuladorAtivo $P)
    if ($ativo.Count -gt 0 -and -not ($ativo | Where-Object { $_.ProcessName -like 'qemu*' })) {
        $ate = (Get-Date).AddSeconds(25)
        while (@(Get-EmuladorAtivo $P).Count -gt 0 -and (Get-Date) -lt $ate) { Start-Sleep -Seconds 1 }
    }
    if (Get-EmuladorAtivo $P) {
        Show-Msg 'O emulador já está aberto. Feche a janela dele antes de abrir outro aparelho.' | Out-Null
        exit 0
    }

    # Há versão nova do pacote? Pergunta antes de abrir (sem internet, sem release ou qualquer falha na checagem = segue em
    # silêncio; a checagem tem teto de poucos segundos). Se o usuário aceitar, o instalador novo assume e o emulador NÃO abre
    # agora: a última página do instalador oferece abri-lo.
    if (-not $SemAtualizacao) {
        try {
            $nova = Test-AtualizacaoDisponivel
            if ($nova -and (Invoke-PerguntaAtualizacao $P $nova $Perfil)) { exit 0 }
        } catch { }
    }

    $acel = Test-Aceleracao $P
    if (-not $acel.Ok) {
        throw "A aceleração por hardware não está disponível:`n$($acel.Texto)`n`nAtive a 'Plataforma de Hipervisor do Windows' e a virtualização na BIOS, e reinicie o computador."
    }

    $emuArgs = @('-avd', $avd.Nome, '-no-boot-anim', '-no-audio', '-no-metrics')
    if ($Compatibilidade) { $emuArgs += @('-gpu', 'swiftshader_indirect') } else { $emuArgs += @('-gpu', 'auto') }
    if ($Restaurar) {
        if (-not $SemConfirmar) {
            $r = Show-Msg "Restaurar apaga TUDO que foi feito neste aparelho (apps, dados, login) e volta ao estado de fábrica. Continuar?" 'Warning' 'YesNo'
            if ($r -ne 'Yes') { exit 0 }
        }
        $emuArgs += '-wipe-data'
        Remove-Item (Join-Path $P.Home "animacoes-$($avd.Nome).ok") -ErrorAction SilentlyContinue
    }

    $marca = Join-Path $P.Home "animacoes-$($avd.Nome).ok"
    $primeira = -not (Test-Path $marca)
    $nomeAparelho = if ($Perfil -eq 'Celular') { 'celular' } else { 'tablet' }

    # A janela do emulador fica preta até o Android iniciar. Esta tela explica o que está acontecendo e some quando o aparelho
    # está pronto. Ela é criada ANTES de abrir o emulador, para aparecer já no clique.
    $textoTela = if ($primeira) {
        'Primeira abertura deste aparelho: o Android está se preparando e pode levar alguns minutos. A janela do emulador fica preta nesse tempo, é normal. Nas próximas vezes é bem mais rápido.'
    } else { 'O Android está iniciando. Costuma levar menos de um minuto.' }
    $icone = Join-Path $P.Raiz "icones\$($Perfil.ToLower()).ico"
    $tela = New-TelaCarregando "Abrindo o $nomeAparelho..." $textoTela $icone

    try {
        $log = Join-Path $P.Logs 'emulador.log'
        Start-Process -FilePath $P.Emulator -ArgumentList $emuArgs -WindowStyle Hidden `
            -RedirectStandardOutput $log -RedirectStandardError (Join-Path $P.Logs 'emulador-erro.log')
        $inicioEmu = Get-Date

        # Espera o Android terminar de iniciar e, uma única vez por aparelho, desliga as animações
        # (a diferença na fluidez em PC fraco é grande e não muda nada do app) e desliga os apps do Google que ninguém usa aqui.
        # Isto é só conforto: nada aqui pode abrir caixa de erro nem travar o script. O adb escreve erros no stderr o tempo
        # todo ("device offline" logo depois do boot, pacote que não existe na imagem), e com 'Stop' cada um virava exceção
        # e caía no catch abaixo, cuja caixa de mensagem ficava esperando alguém clicar. Por isso o erro é ignorado e o
        # que importa é conferir o valor lido de volta. Sem a marca, a próxima abertura tenta de novo.
        $erroAntes = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        try {
            $limite = $inicioEmu.AddMinutes(8)
            $bootOk = $false; $animacoesOk = $false; $sumiu = 0
            while ((Get-Date) -lt $limite) {
                Wait-ComTela $tela 3
                [void](Set-IconeDaJanela $avd.Nome $icone)     # a janela só existe depois de alguns segundos; reaplica a cada volta
                if (-not $bootOk) {
                    # O emulador fechou sozinho nos primeiros segundos: não adianta esperar, e a pessoa precisa saber.
                    if (@(Get-EmuladorAtivo $P).Count -eq 0) {
                        $sumiu++
                        if ($sumiu -ge 3) {
                            if (((Get-Date) - $inicioEmu).TotalSeconds -lt 60) {
                                Close-TelaCarregando $tela
                                Show-Msg "O emulador fechou logo depois de abrir.`n`nOs registros estão em:`n$($P.Logs)" 'Warning' | Out-Null
                            }
                            break
                        }
                        continue
                    }
                    $sumiu = 0
                    $pronto = (& $P.Adb shell getprop sys.boot_completed 2>$null | Out-String).Trim()
                    if ($pronto -ne '1') { continue }
                    $bootOk = $true
                    [void](Set-LocalizacaoDoAparelho $P)     # GPS na In Forma (Recife Antigo), em toda abertura
                    if (-not $primeira) { Set-TelaCarregando $tela 'Quase pronto...' 'Abrindo a tela inicial.'; Wait-ComTela $tela 3; break }
                    Set-TelaCarregando $tela 'Quase pronto...' 'Deixando o aparelho mais leve (só na primeira abertura).'
                }
                foreach ($s in 'window_animation_scale', 'transition_animation_scale', 'animator_duration_scale') {
                    & $P.Adb shell settings put global $s 0 2>&1 | Out-Null
                    Update-TelaCarregando $tela
                }
                $lido = (& $P.Adb shell settings get global window_animation_scale 2>$null | Out-String).Trim()
                $animacoesOk = ($lido -eq '0' -or $lido -eq '0.0')
                if ($animacoesOk) {
                    # Nem todo pacote da lista existe em toda imagem (youtube.kids e chromecast faltam na de celular): melhor esforço.
                    foreach ($app in $Cfg.AppsDesligar) { & $P.Adb shell pm disable-user --user 0 $app 2>&1 | Out-Null; Update-TelaCarregando $tela }
                    New-Item -ItemType File -Force $marca | Out-Null
                    Set-TelaCarregando $tela 'Quase pronto...' 'Abrindo a tela inicial.'
                    Wait-ComTela $tela 3
                    break
                }
            }
        }
        catch { }
        finally { $ErrorActionPreference = $erroAntes }
    }
    finally {
        Close-TelaCarregando $tela
        [void](Set-IconeDaJanela $avd.Nome $icone)
    }
}
catch {
    Show-Msg $_.Exception.Message 'Error' | Out-Null
    exit 1
}
