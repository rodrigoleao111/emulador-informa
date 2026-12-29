# Lógica da troca de resolução do aparelho (o botão "1280x800" da barra): as opções de cada aparelho, a escolha guardada e o pedido ao
# Android. Sem janela nenhuma, e por isso tem testes (testes\resolucao.testes.ps1). Usado pelo Barra.ps1 (o botão) e pelo Iniciar.ps1 (que
# reaplica a escolha a cada abertura). A lista que aparece ao clicar é o resolucao-janela.ps1.
#
# Como funciona: `wm size` e `wm density` fazem o Android desenhar noutra resolução sem reiniciar. O painel do aparelho (1280x800 no tablet)
# e a janela não mudam: o Android ajusta a imagem dentro dele e converte o toque sozinho. Com outra proporção sobrariam bordas pretas, e
# por isso todas as opções têm a do aparelho.
#
# Escolha: home\telas.json  =>  { "Tablet": "1600x1000", "Celular": "720x1600" }. O Android também a guarda, mas no aparelho: o boot rápido
# pode voltar a um estado mais antigo que a última troca, e por isso quem manda é este arquivo.

function Get-NomeDaTela($Tela) { "$($Tela.Largura)x$($Tela.Altura)" }

# As opções do aparelho, da menor para a maior: as de $Cfg (Telas) mais a de fábrica, que é a medida do próprio aparelho.
function Get-TelasDoAparelho($Avd) {
    $todas = @(@{ Largura = $Avd.Largura; Altura = $Avd.Altura; Densidade = $Avd.Densidade; Rotulo = 'padrão'; Padrao = $true })
    foreach ($t in @($Avd.Telas)) { if ($t) { $todas += @{ Largura = $t.Largura; Altura = $t.Altura; Densidade = $t.Densidade; Rotulo = $t.Rotulo; Padrao = $false } } }
    foreach ($t in $todas) { $t.Nome = Get-NomeDaTela $t }
    @($todas | Sort-Object { $_.Largura * $_.Altura })
}

function Get-ArquivoDasTelas($P) { Join-Path $P.Home 'telas.json' }

# Todas as escolhas, por aparelho. Arquivo ausente ou quebrado = nenhuma escolha.
function Read-TelasEscolhidas($P) {
    $r = @{}
    try {
        $j = [IO.File]::ReadAllText((Get-ArquivoDasTelas $P), [Text.Encoding]::UTF8) | ConvertFrom-Json
        foreach ($c in $j.PSObject.Properties) { $r[$c.Name] = [string]$c.Value }
    } catch { }
    $r
}

# A opção escolhida para o aparelho. Sem escolha, ou com uma que deixou de existir na lista, vale a padrão.
function Get-TelaEscolhida($P, $Avd) {
    $telas = Get-TelasDoAparelho $Avd
    $nome = (Read-TelasEscolhidas $P)[$Avd.Chave]
    $t = $telas | Where-Object { $_.Nome -eq $nome } | Select-Object -First 1
    if (-not $t) { $t = $telas | Where-Object { $_.Padrao } | Select-Object -First 1 }
    $t
}

# Guarda a escolha do aparelho ($Nome vazio = esquece, e volta a valer a padrão). Devolve $true se gravou.
function Save-TelaEscolhida($P, $Avd, [string]$Nome) {
    try {
        $r = Read-TelasEscolhidas $P
        if ($Nome) { $r[$Avd.Chave] = $Nome } else { $r.Remove($Avd.Chave) }
        New-Item -ItemType Directory -Force $P.Home | Out-Null
        $arquivo = Get-ArquivoDasTelas $P
        [IO.File]::WriteAllText("$arquivo.tmp", ($r | ConvertTo-Json), (New-Object Text.UTF8Encoding $true))
        Move-Item -LiteralPath "$arquivo.tmp" -Destination $arquivo -Force
        $true
    } catch { $false }
}

# O que se manda ao shell do Android: troca e, no fim, lê de volta. O `wm size` quer a medida na posição natural do painel, que muda com a
# moldura (com ela o tablet é declarado em pé, 800x1280; sem ela, deitado), então quem decide a ordem é o próprio aparelho.
function Get-ComandoDaTela($Tela) {
    $ler = 'wm size; wm density'
    if ($Tela.Padrao) { return "wm size reset; wm density reset; $ler" }
    $maior = [Math]::Max($Tela.Largura, $Tela.Altura); $menor = [Math]::Min($Tela.Largura, $Tela.Altura)
    's=$(wm size | head -n 1); s=${s##* }; if [ ${s%x*} -gt ${s#*x} ]; then wm size ' + "${maior}x$menor; else wm size ${menor}x$maior; fi; wm density $($Tela.Densidade); $ler"
}

# Lê a resposta de `wm size; wm density`: @{ Medida; Virada; Densidade }, ou $null se não for uma resposta. Se há "Override", é ele que vale; se
# não, o "Physical". Virada = o "Override" está na posição contrária à do painel: trocar de moldura vira o painel, e a medida guardada na posição
# antiga deixa a tela pequena no meio da janela.
function Read-TelaDoAndroid([string]$Texto) {
    $medidas = [regex]::Matches($Texto, '(?m)^(Physical|Override) size:\s*(\d+)x(\d+)'); $densidades = [regex]::Matches($Texto, '(?m)^(Physical|Override) density:\s*(\d+)')
    if ($medidas.Count -eq 0 -or $densidades.Count -eq 0) { return $null }
    $m = $medidas[$medidas.Count - 1]; $d = $densidades[$densidades.Count - 1]
    $painel = $medidas[0]
    @{
        Medida = (@([int]$m.Groups[2].Value, [int]$m.Groups[3].Value) | Sort-Object) -join 'x'
        Virada = (([int]$painel.Groups[2].Value -gt [int]$painel.Groups[3].Value) -ne ([int]$m.Groups[2].Value -gt [int]$m.Groups[3].Value))
        Densidade = [int]$d.Groups[2].Value
    }
}
function Test-MesmaMedida($Lida, $Tela) { $Lida -and $Lida.Medida -eq ((@([int]$Tela.Largura, [int]$Tela.Altura) | Sort-Object) -join 'x') }

# A resposta mostra que a tela pedida está valendo, com a densidade dela?
function Test-TelaAplicada([string]$Texto, $Tela) {
    $l = Read-TelaDoAndroid $Texto
    [bool]((Test-MesmaMedida $l $Tela) -and -not $l.Virada -and $l.Densidade -eq [int]$Tela.Densidade)
}

# Na abertura (Iniciar.ps1): deixa o aparelho na tela escolhida. Se ele já está nela, não mexe. Devolve $true se ela ficou valendo.
# Quem decide se há o que trocar é só a medida: a densidade também é o "Tamanho da exibição" das configurações do Android, e o que a pessoa
# ajustou lá vale até ela escolher outra resolução no botão, mesmo trocando de moldura.
function Set-TelaDoAparelho($P, $Tela) {
    $l = Read-TelaDoAndroid (& $P.Adb shell 'wm size; wm density' 2>$null | Out-String)
    if (Test-MesmaMedida $l $Tela) {
        if (-not $l.Virada) { return $true }
        $Tela = $Tela.Clone(); $Tela.Densidade = $l.Densidade
    }
    $ok = Test-TelaAplicada (& $P.Adb shell (Get-ComandoDaTela $Tela) 2>$null | Out-String) $Tela
    Write-Log "resolução do aparelho: pedida=$($Tela.Nome) a $($Tela.Densidade) dpi ok=$ok" $(if ($ok) { 'INFO' } else { 'AVISO' })
    $ok
}

# No botão (Barra.ps1): começa a troca sem esperar por ela, porque o laço da barra não pode parar. Quem chama pergunta a cada volta com
# Step-TrocaDeTela, que devolve $null enquanto o Android não respondeu e depois @{ Ok; Mensagem }.
function Start-TrocaDeTela($P, $Tela, [int]$Segundos = 20) {
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $P.Adb; $psi.Arguments = "shell `"$(Get-ComandoDaTela $Tela)`""
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
    $proc = [Diagnostics.Process]::Start($psi)
    @{ Tela = $Tela; Processo = $proc; Saida = $proc.StandardOutput.ReadToEndAsync(); Erro = $proc.StandardError.ReadToEndAsync(); Limite = (Get-Date).AddSeconds($Segundos) }
}
function Step-TrocaDeTela($Troca) {
    if (-not ($Troca.Saida.IsCompleted -and $Troca.Erro.IsCompleted)) {
        if ((Get-Date) -lt $Troca.Limite) { return $null }
        try { $Troca.Processo.Kill() } catch { }
        $Troca.Processo.Dispose()
        return @{ Ok = $false; Mensagem = 'O aparelho não respondeu a tempo.' }
    }
    $Troca.Processo.Dispose()
    if (Test-TelaAplicada $Troca.Saida.Result $Troca.Tela) { return @{ Ok = $true; Mensagem = $Troca.Tela.Nome } }
    if ($Troca.Erro.Result -match 'no devices|device not found|offline|unauthorized') { return @{ Ok = $false; Mensagem = 'O emulador não está aberto ou ainda está iniciando.' } }
    @{ Ok = $false; Mensagem = 'O Android não aceitou a resolução.' }
}
