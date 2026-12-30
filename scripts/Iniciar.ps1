# Abre o emulador. Um aparelho por vez (mais leve para PCs fracos).
#   -Perfil Tablet|Celular   qual aparelho abrir
#   -Restaurar               apaga os dados do aparelho e volta ao estado de fábrica (pede confirmação)
#   -BootCompleto            liga o Android do zero só desta vez ("cold boot"): ignora o boot rápido guardado, sem apagar apps nem dados
#   -Compatibilidade         renderização por software, para PCs com placa de vídeo/driver problemático
#   -SemAtualizacao          não pergunta por versão nova (quem chama, como o painel, já cuidou disso)
#   -SemConfirmar            com -Restaurar, não pergunta de novo (o painel já pediu a confirmação)
#   -Skin <id>               moldura do aparelho (pasta em skins\); sem isso usa a escolhida na tela Aparência

param(
    [ValidateSet('Tablet', 'Celular')][string]$Perfil = 'Tablet',
    [switch]$Restaurar,
    [switch]$BootCompleto,
    [switch]$Compatibilidade,
    [switch]$SemAtualizacao,
    [switch]$SemConfirmar,
    [string]$Skin = ''
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
. "$PSScriptRoot\config.ps1"
. "$PSScriptRoot\lib.ps1"
. "$PSScriptRoot\skins.ps1"
. "$PSScriptRoot\apresentacao-logica.ps1"
. "$PSScriptRoot\resolucao-logica.ps1"

function Show-Msg([string]$Texto, [string]$Icone = 'Information', [string]$Botoes = 'OK') {
    [System.Windows.Forms.MessageBox]::Show($Texto, 'Emulador In Forma', $Botoes, $Icone)
}

$P = Get-Pastas (Split-Path $PSScriptRoot -Parent)
Initialize-Ambiente $P
New-Item -ItemType Directory -Force $P.Logs | Out-Null
Initialize-Log $P 'iniciar'
Write-Log "abertura pedida: aparelho=$Perfil restaurar=$($Restaurar.IsPresent) boot_completo=$($BootCompleto.IsPresent) compatibilidade=$($Compatibilidade.IsPresent) skin='$Skin'"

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
        Write-Log 'abertura recusada: o emulador já está aberto' 'AVISO'
        Show-Msg 'O emulador já está aberto. Feche a janela dele antes de abrir outro aparelho.' | Out-Null
        exit 0
    }

    # Há versão nova do pacote? Pergunta antes de abrir (sem internet, sem release ou qualquer falha na checagem = segue em
    # silêncio; a checagem tem teto de poucos segundos). Se o usuário aceitar, o instalador novo assume e o emulador NÃO abre
    # agora: a última página do instalador oferece abri-lo.
    if (-not $SemAtualizacao) {
        try {
            $nova = Test-AtualizacaoDisponivel
            if ($nova) { Write-Log "atualização disponível: $($nova.Versao)" }
            if ($nova -and (Invoke-PerguntaAtualizacao $P $nova $Perfil)) { Write-Log 'atualização aceita: o instalador novo assumiu'; exit 0 }
        } catch { Write-LogErro 'checagem de atualização' $_ }
    }

    $acel = Test-Aceleracao $P
    if (-not $acel.Ok) {
        Write-Log "aceleração indisponível: $(($acel.Texto -replace '\s+', ' '))" 'ERRO'
        throw "A aceleração por hardware não está disponível:`n$($acel.Texto)`n`nAtive a 'Plataforma de Hipervisor do Windows' e a virtualização na BIOS, e reinicie o computador."
    }

    # Antes de mexer no config.ini: quem desiste de restaurar não perde nada.
    if ($Restaurar -and -not $SemConfirmar) {
        $r = Show-Msg "Restaurar apaga TUDO que foi feito neste aparelho (apps, dados, login) e volta ao estado de fábrica. Continuar?" 'Warning' 'YesNo'
        if ($r -ne 'Yes') { exit 0 }
    }

    # O aparelho abre já na resolução escolhida no botão da barra (o texto fica nítido); restaurado, volta à de fábrica.
    $avdTela = $(if ($Restaurar) { $avd } else { Get-AvdNaTela $avd (Get-TelaEscolhida $P $avd) })

    # Moldura (skin): gravada no config.ini do aparelho antes de abrir, porque o emulador só a lê ao iniciar. Qualquer problema
    # com ela (pasta apagada, skin.json quebrado, imagem faltando) cai em "sem moldura": a skin nunca impede o aparelho de abrir.
    $pref = Get-Preferencias $P
    if (-not $Skin) { $Skin = $pref.Skin }
    try {
        $gerada = New-SkinDoEmulador $P (Get-SkinEscolhida $P $Skin) $avdTela
        Set-SkinNoAvd $P $avdTela $gerada
        # O boot rápido às vezes é gravado com a medida da tela trocada, e aí todo toque cai deslocado: confere antes de abrir por ele.
        if ($gerada -and $pref.BootRapido -and -not $BootCompleto -and -not $Restaurar) { [void](Repair-MedidaDoBootRapido $P $avdTela) }
    } catch {
        Write-Log "moldura '$Skin' ignorada, abrindo sem moldura: $($_.Exception.Message)" 'AVISO'
        $gerada = $null
        try { Set-SkinNoAvd $P $avdTela $null } catch { }
    }
    $ladoDaJanela = Get-LadoDaJanela $gerada $avdTela

    $emuArgs = @('-avd', $avd.Nome, '-no-boot-anim', '-no-audio', '-no-metrics')
    $mapa = Get-MapaDeTeclas $P                  # acentos do teclado do PC
    if ($mapa) { $emuArgs += @('-charmap', $mapa) }
    # Boot rápido desligado (tela Manutenção): boot completo toda vez e nenhum snapshot gravado (economiza ~2,5 GB por aparelho).
    if (-not $pref.BootRapido) { $emuArgs += '-no-snapshot' }
    elseif ($BootCompleto) { $emuArgs += '-no-snapshot-load' }      # não lê o boot rápido guardado, mas ao fechar grava um novo
    if ($Compatibilidade) { $emuArgs += @('-gpu', 'swiftshader_indirect') } else { $emuArgs += @('-gpu', 'auto') }
    if ($Restaurar) {
        $emuArgs += '-wipe-data'
        Remove-Item (Join-Path $P.Home "animacoes-$($avd.Nome).ok"), (Join-Path $P.Home "fundo-$($avd.Nome).ok"), (Join-Path $P.Home "widgets-$($avd.Nome).ok"), (Join-Path $P.Home "idioma-$($avd.Nome).ok"), (Join-Path $P.Home "teclado-$($avd.Nome).ok"), (Join-Path $P.Home "animacao-apps-$($avd.Nome).ok") -ErrorAction SilentlyContinue
        [void](Save-TelaEscolhida $P $avd '')        # a resolução também volta à padrão
    }

    $marca = Join-Path $P.Home "animacoes-$($avd.Nome).ok"
    $marcaFundo = Join-Path $P.Home "fundo-$($avd.Nome).ok"
    $marcaWidgets = Join-Path $P.Home "widgets-$($avd.Nome).ok"
    $marcaIdioma = Join-Path $P.Home "idioma-$($avd.Nome).ok"
    $marcaTeclado = Join-Path $P.Home "teclado-$($avd.Nome).ok"
    $marcaAnimacaoApps = Join-Path $P.Home "animacao-apps-$($avd.Nome).ok"
    $primeira = -not (Test-Path $marca)
    $nomeAparelho = if ($Perfil -eq 'Celular') { 'celular' } else { 'tablet' }

    # Há apresentação a mostrar (boas-vindas, novidades da versão, ou um passeio que ficou pela metade)? Decide antes de criar a tela de
    # carregando, porque com a janela de apresentação aberta a tela vai para o canto, e não para o centro, onde as duas se cobririam.
    # Qualquer falha aqui só tira a apresentação: ela nunca impede o aparelho de abrir.
    $planoAp = $null
    try {
        $planoAp = Get-PlanoDaApresentacao $P ([version]$Cfg.Versao)
        Write-Log "apresentação: modo=$($planoAp.Modo) ($($planoAp.Motivo))"
    } catch { Write-LogErro 'plano da apresentação' $_ }
    $abreApresentacao = [bool]($planoAp -and ($planoAp.Modo -ne 'Nenhuma' -or $planoAp.GravarVersao))
    $comJanelaAp = [bool]($planoAp -and ($planoAp.Modo -eq 'Completa' -or $planoAp.Modo -eq 'Novidades'))

    # A janela do emulador fica preta até o Android iniciar. Esta tela explica o que está acontecendo e some quando o aparelho
    # está pronto. Ela é criada ANTES de abrir o emulador, para aparecer já no clique.
    $textoTela = if ($primeira) {
        'Primeira abertura deste aparelho: o Android está se preparando e pode levar alguns minutos. A janela do emulador fica preta nesse tempo, é normal. Nas próximas vezes é bem mais rápido.'
    } elseif ($BootCompleto -or ($pref.BootRapido -and -not (Test-Path (Join-Path $P.Avd "$($avd.Nome).avd\snapshots\default_boot")))) {     # sem boot rápido guardado: trocou de resolução ou de moldura
        'O Android está fazendo o boot completo, como um aparelho que estava desligado. Os apps e os dados continuam nele. Costuma levar pouco mais de um minuto.'
    } else { 'O Android está iniciando. Costuma levar menos de um minuto.' }
    $icone = Join-Path $P.Raiz "icones\$($Perfil.ToLower()).ico"
    # Enquanto a tela de carregando existe, o aparelho ainda está sendo preparado: o Barra.ps1 só começa o passeio pelos botões depois disto sumir.
    $marcaIniciando = Join-Path $P.Home 'iniciando.flag'
    try { [IO.File]::WriteAllText($marcaIniciando, (Get-Date).ToString('s')) } catch { }
    $tela = New-TelaCarregando "Abrindo o $nomeAparelho..." $textoTela $icone -Cancelavel -Canto:$comJanelaAp
    # O "x" da tela: fecha o emulador e encerra esta abertura. Depois do boot, pelo console (guarda o estado do aparelho). ANTES do boot
    # terminar, à força: pelo console o emulador gravaria o snapshot de um Android pela metade, e a abertura seguinte carregaria esse
    # estado e ficaria com o adb "offline" para sempre (foi o que aconteceu nos testes). $estado é compartilhado de propósito: o
    # fechamento (closure) guarda uma cópia das variáveis comuns, mas a mesma tabela.
    $estado = @{ Boot = $false; Apresentacao = $null; EstadoAntes = $null }
    $tela.AoCancelar = {
        Write-Log "cancelado pelo usuário (x): boot_completo=$($estado.Boot)"
        # A apresentação ainda aberta (a pessoa não leu) fecha junto, e o que ela gravou ao abrir é desfeito.
        if (Stop-Apresentacao $P $estado.Apresentacao $estado.EstadoAntes) { Write-Log 'apresentação fechada junto (e o estado dela desfeito)' }
        Set-TelaCarregando $tela 'Encerrando...' 'Fechando o emulador.'
        if ($estado.Boot) { Stop-Emulador $P { Update-TelaCarregando $tela } }
        else { Get-EmuladorAtivo $P | Stop-Process -Force -ErrorAction SilentlyContinue }
        Close-TelaCarregando $tela
        exit 0
    }.GetNewClosure()

    try {
        $log = Join-Path $P.Logs 'emulador.log'
        $logErro = Join-Path $P.Logs 'emulador-erro.log'
        # O Start-Process sobrescreve a saída: sem isto, a evidência de uma falha sumia na abertura seguinte. Guarda as 3 últimas.
        Move-LogRotativo $log 3; Move-LogRotativo $logErro 3
        Write-Log "emulador iniciado: $($emuArgs -join ' ')"
        Start-Process -FilePath $P.Emulator -ArgumentList $emuArgs -WindowStyle Hidden `
            -RedirectStandardOutput $log -RedirectStandardError $logErro
        $inicioEmu = Get-Date

        # O Barra.ps1 roda à parte, oculto, e termina sozinho quando o emulador fecha (este script não pode ficar vivo: quem o chamou
        # espera por ele). Ele cuida de três coisas: a barra lateral do emulador sempre escondida, o botão do painel na moldura (a skin
        # gerada traz a posição dele em painel.json) e a fileira de botões acima da janela (fechar, configurações, resolução, print, girar e carga).
        $skinDir = $(if ($gerada) { $gerada.Caminho } else { '' })
        try {
            Start-Process -FilePath (Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe') -WindowStyle Hidden `
                -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', "`"$PSScriptRoot\Barra.ps1`"",
                    '-SkinDir', "`"$skinDir`"", '-Perfil', $Perfil)
        } catch { Write-Log "Barra.ps1 não iniciou: $($_.Exception.Message)" 'AVISO' }

        # A apresentação também roda à parte e oculta: a janela de boas-vindas (ou de novidades) abre agora, enquanto o Android liga, e
        # quem a lê não espera por nada. A cópia do estado serve para desfazer se a pessoa cancelar a abertura antes de ler.
        if ($abreApresentacao) {
            try {
                $estado.EstadoAntes = Get-CopiaDoEstado $P
                Remove-SinalDoPasseio $P
                $estado.Apresentacao = Start-Process -FilePath (Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe') -WindowStyle Hidden -PassThru `
                    -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', "`"$PSScriptRoot\Apresentacao.ps1`"")
                Write-Log "apresentação aberta: modo=$($planoAp.Modo) pid=$($estado.Apresentacao.Id)"
            } catch { Write-Log "Apresentacao.ps1 não iniciou: $($_.Exception.Message)" 'AVISO' }
        }

        # Espera o Android terminar de iniciar e, uma única vez por aparelho, desliga as animações de janela e de troca de tela
        # (a diferença na fluidez em PC fraco é grande; as de dentro dos apps ficam ligadas) e os apps do Google que ninguém usa aqui.
        # Isto é só conforto: nada aqui pode abrir caixa de erro nem travar o script. O adb escreve erros no stderr o tempo
        # todo ("device offline" logo depois do boot, pacote que não existe na imagem), e com 'Stop' cada um virava exceção
        # e caía no catch abaixo, cuja caixa de mensagem ficava esperando alguém clicar. Por isso o erro é ignorado e o
        # que importa é conferir o valor lido de volta. Sem a marca, a próxima abertura tenta de novo.
        $erroAntes = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        try {
            $limite = $inicioEmu.AddMinutes(8)
            $bootOk = $false; $animacoesOk = $false; $sumiu = 0; $centralizada = 0
            while ((Get-Date) -lt $limite) {
                Wait-ComTela $tela 3
                [void](Set-IconeDaJanela $avd.Nome $icone)     # a janela só existe depois de alguns segundos; reaplica a cada volta
                # Centraliza na tela: duas vezes, porque o tamanho da janela ainda pode mudar logo depois que ela aparece.
                if ($centralizada -lt 2 -and (Set-JanelaCentralizada $avd.Nome $ladoDaJanela.Lado $ladoDaJanela.Minimo)) { $centralizada++ }
                if (-not $bootOk) {
                    # O emulador fechou sozinho nos primeiros segundos: não adianta esperar, e a pessoa precisa saber.
                    if (@(Get-EmuladorAtivo $P).Count -eq 0) {
                        $sumiu++
                        if ($sumiu -ge 3) {
                            Write-Log "o emulador fechou sozinho: segundos=$([int]((Get-Date) - $inicioEmu).TotalSeconds)" 'ERRO'
                            if (((Get-Date) - $inicioEmu).TotalSeconds -lt 60) {
                                [void](Stop-Apresentacao $P $estado.Apresentacao $estado.EstadoAntes)   # a pessoa não chegou a ver o aparelho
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
                    $bootOk = $true; $estado.Boot = $true
                    Write-Log "boot completo: aparelho=$Perfil segundos=$([int]((Get-Date) - $inicioEmu).TotalSeconds) primeira=$primeira boot_rapido=$($pref.BootRapido)"
                    [void](Set-LocalizacaoDoAparelho $P)     # GPS na In Forma (Recife Antigo), em toda abertura
                    # Sem o furo da câmera do Android (e sem os cantos arredondados da tela).
                    if (-not (Set-TelaSemRecorte $P)) { Write-Log 'furo da câmera NÃO removido (tenta de novo na próxima abertura)' 'AVISO' }
                    [void](Set-TelaDoAparelho $P (Get-TelaEscolhida $P $avd))     # a resolução escolhida no botão da barra; depois do recorte, que mexe na densidade
                    # Papel de parede da In Forma, uma vez por aparelho (depois a pessoa pode trocar à vontade). A marca só é gravada
                    # se o Android confirmou; sem ela, a próxima abertura tenta de novo. "Restaurar aparelho" apaga a marca.
                    if (-not (Test-Path $marcaFundo)) {
                        Set-TelaCarregando $tela 'Quase pronto...' 'Colocando o papel de parede da In Forma.'
                        if (Set-FundoDeTela $P $Perfil) { New-Item -ItemType File -Force $marcaFundo | Out-Null; Write-Log 'papel de parede aplicado' }
                        else { Write-Log 'papel de parede NÃO aplicado (tenta de novo na próxima abertura)' 'AVISO' }
                    }
                    # Tela inicial sem widgets, também uma vez por aparelho (desativa e reativa os apps donos dos widgets).
                    if (-not (Test-Path $marcaWidgets)) {
                        Set-TelaCarregando $tela 'Quase pronto...' 'Limpando a tela inicial do Android (só na primeira abertura).'
                        if (Set-TelaInicialLimpa $P) { New-Item -ItemType File -Force $marcaWidgets | Out-Null; Write-Log 'tela inicial limpa (sem widgets)' }
                        else { Write-Log 'widgets NÃO removidos (tenta de novo na próxima abertura)' 'AVISO' }
                    }
                    # Idioma do Android em português, também uma vez por aparelho. Fica depois dos widgets porque a troca de idioma recria o launcher.
                    if (-not (Test-Path $marcaIdioma)) {
                        Set-TelaCarregando $tela 'Quase pronto...' 'Colocando o Android em português (só na primeira abertura).'
                        if (Set-IdiomaDoAparelho $P) { New-Item -ItemType File -Force $marcaIdioma | Out-Null }
                        else { Write-Log 'idioma NÃO aplicado (tenta de novo na próxima abertura)' 'AVISO' }
                    }
                    # Digitação pelo teclado do PC: acentos, sem teclado na tela e sem a caneta do Gboard. Uma vez por aparelho (quem
                    # mudar isso no Android não vê desfeito). Fica depois do idioma porque o Android guarda o layout do teclado por idioma.
                    if (-not (Test-Path $marcaTeclado)) {
                        Set-TelaCarregando $tela 'Quase pronto...' 'Preparando a digitação pelo teclado do PC.'
                        if (Set-DigitacaoPeloPC $P) { New-Item -ItemType File -Force $marcaTeclado | Out-Null; Write-Log 'digitação pelo teclado do PC (acentos, sem teclado na tela e sem caneta)' }
                        else { Write-Log 'digitação pelo teclado do PC NÃO preparada (tenta de novo na próxima abertura)' 'AVISO' }
                    }
                    # Animações dentro dos apps ligadas, uma vez por aparelho. É um passo à parte do ajuste de janelas, logo abaixo, para
                    # chegar também a quem já usava o pacote (até a 1.4.3 elas eram desligadas na primeira abertura).
                    if (-not (Test-Path $marcaAnimacaoApps)) {
                        if (Set-AnimacaoDosApps $P) { New-Item -ItemType File -Force $marcaAnimacaoApps | Out-Null; Write-Log 'animações dos apps ligadas' }
                        else { Write-Log 'animações dos apps NÃO ligadas (tenta de novo na próxima abertura)' 'AVISO' }
                    }
                    if (-not $primeira) { Set-TelaCarregando $tela 'Quase pronto...' 'Abrindo a tela inicial.'; Wait-ComTela $tela 3; break }
                    Set-TelaCarregando $tela 'Quase pronto...' 'Deixando o aparelho mais leve (só na primeira abertura).'
                }
                foreach ($s in 'window_animation_scale', 'transition_animation_scale') {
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
        catch { Write-LogErro 'preparo do aparelho' $_ }
        finally { $ErrorActionPreference = $erroAntes }
        if ($limite -and -not $bootOk -and (Get-Date) -ge $limite) { Write-Log 'o Android não terminou de iniciar no limite de 8 minutos' 'ERRO' }
    }
    finally {
        Close-TelaCarregando $tela
        Remove-Item -LiteralPath $marcaIniciando -Force -ErrorAction SilentlyContinue
        [void](Set-IconeDaJanela $avd.Nome $icone)
    }
    Write-Log 'abertura encerrada'
}
catch {
    if ($marcaIniciando) { Remove-Item -LiteralPath $marcaIniciando -Force -ErrorAction SilentlyContinue }
    Write-LogErro 'abertura' $_
    Show-Msg $_.Exception.Message 'Error' | Out-Null
    exit 1
}
