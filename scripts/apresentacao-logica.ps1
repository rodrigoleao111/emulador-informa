# Lógica da apresentação do emulador: decide O QUE mostrar (boas-vindas, passeio pelos botões, novidades da versão) e guarda o que a
# pessoa já viu. Não tem janela nenhuma: as telas (Apresentacao.ps1) e os balões (Barra.ps1) só executam o plano que sai daqui, e é por
# isso que esta parte tem testes (testes\apresentacao.testes.ps1). Não depende do lib.ps1 nem do config.ps1.
#
# Conteúdo: <instalação>\apresentacao\passos.json (a fonte, no repositório, é recursos\apresentacao\passos.json). Cada passo tem
#   id, desde (a versão em que entrou), tipo ('janela' = tela da apresentação; 'balao' = balão apontando para um alvo), alvo
#   (só no balão), titulo e texto. A ordem do arquivo é a ordem em que aparecem.
# Estado:   <instalação>\home\apresentacao.json  =>  { "UltimaVersaoVista": "1.3.0", "BaloesPendentes": ["id", ...] }
#   Uma vez por instalação, não por aparelho: abrir o tablet e depois o celular não repete nada. É gravado quando a apresentação
#   COMEÇA (e não quando termina): se a pessoa fechar tudo no meio, não vai ser incomodada de novo. Só o passeio pelos botões tem
#   pendência (BaloesPendentes), que fica até ser concluído ou pulado: se o emulador fechar no meio do passeio, ele recomeça.
#
# Modos do plano:
#   Completa   instalação nova: todos os passos, janelas e depois balões;
#   Novidades  versão nova: só os passos com "desde" depois da última versão vista (e até a instalada);
#   Passeio    nada de novo, mas sobrou passeio pendente;
#   Nenhuma    nada a mostrar.
#
# Regra de ouro: NADA aqui pode impedir o emulador de abrir. Arquivo ausente, quebrado ou com lixo nunca lança exceção: o conteúdo
# ruim vira "nenhuma apresentação" e o estado ruim vira "como se nunca tivesse visto".

# Última versão publicada antes de a apresentação existir: quem já usava o pacote (tem a marca de primeira abertura de algum aparelho)
# e atualiza sem ter estado gravado é tratado como quem viu até aqui, e recebe só as Novidades.
$script:VersaoLegada = [version]'1.2.0'

$script:TiposDePasso = @('janela', 'balao')
# Os alvos que os balões sabem apontar (Barra.ps1). Passo novo com alvo fora desta lista é erro de conteúdo.
$script:AlvosDaApresentacao = @('btn-carga', 'btn-girar', 'btn-print', 'btn-config', 'btn-fechar', 'moldura-navegacao', 'moldura-painel', 'canto-da-janela', 'janela-emulador')
$script:LimiteTitulo = 48
$script:LimiteTexto = 260
$script:LimiteItensDoResumo = 7     # linhas do resumo das novidades

function Get-ArquivoDePassos($P) { Join-Path $P.Raiz 'apresentacao\passos.json' }
function Get-ArquivoDeEstado($P) { Join-Path $P.Home 'apresentacao.json' }
# O recado da apresentação para o Barra.ps1: "a pessoa aceitou ver os botões" (fase do passeio). Tem a lista de balões a mostrar.
# Deixado pelo instalador numa ATUALIZAÇÃO: a versão que estava instalada antes. Só vale enquanto não há estado (apresentacao.json).
function Get-ArquivoDaVersaoAnterior($P) { Join-Path $P.Home 'versao-anterior.txt' }
function Get-ArquivoDoSinal($P) { Join-Path $P.Home 'passeio.sinal' }

function ConvertTo-VersaoSegura($Texto) {
    try { [version][string]$Texto } catch { $null }
}

# Lê os passos. Devolve $null se o arquivo não existe ou não é um JSON válido; uma lista (talvez vazia) caso contrário.
# Cada passo: @{ Indice; Id; Desde ([version] ou $null se ilegível); Tipo; Alvo; Titulo; Texto }.
function Get-PassosDaApresentacao($P) {
    try {
        $j = [IO.File]::ReadAllText((Get-ArquivoDePassos $P), [Text.Encoding]::UTF8) | ConvertFrom-Json
        $lista = New-Object Collections.ArrayList
        $i = 0
        foreach ($p in @($j.passos)) {
            if ($null -eq $p) { continue }
            [void]$lista.Add(@{
                Indice = $i++; Id = [string]$p.id; Desde = (ConvertTo-VersaoSegura $p.desde); Tipo = [string]$p.tipo
                Alvo = [string]$p.alvo; Titulo = [string]$p.titulo; Texto = [string]$p.texto
            })
        }
        , @($lista.ToArray())
    } catch { $null }
}

# Confere o conteúdo e devolve @{ Erros; Avisos }. Erro = o conteúdo não pode ir para o release; aviso = confira.
function Test-ConteudoDaApresentacao($Passos, [version]$Instalada) {
    $erros = New-Object Collections.ArrayList; $avisos = New-Object Collections.ArrayList
    if ($null -eq $Passos) { [void]$erros.Add('passos.json ausente ou ilegível'); return @{ Erros = @($erros); Avisos = @() } }
    if (@($Passos).Count -eq 0) { [void]$erros.Add('passos.json não tem nenhum passo') }
    $vistos = @{}
    foreach ($p in @($Passos)) {
        $q = if ($p.Id) { "passo '$($p.Id)'" } else { "passo nº $($p.Indice + 1)" }
        if (-not $p.Id) { [void]$erros.Add("$q`: falta o id") }
        elseif ($p.Id -notmatch '^[a-z0-9]+(-[a-z0-9]+)*$') { [void]$erros.Add("$q`: o id deve ser minúsculo, com números e hífens") }
        elseif ($vistos.ContainsKey($p.Id)) { [void]$erros.Add("$q`: id repetido") }
        else { $vistos[$p.Id] = $true }
        if (-not $p.Desde) { [void]$erros.Add("$q`: 'desde' ausente ou não é uma versão (use, por exemplo, 1.3.0)") }
        elseif ($Instalada -and $p.Desde -gt $Instalada) { [void]$erros.Add("$q`: 'desde' $($p.Desde) é maior que a versão do pacote ($Instalada)") }
        if ($script:TiposDePasso -notcontains $p.Tipo) { [void]$erros.Add("$q`: tipo '$($p.Tipo)' inválido (use: $($script:TiposDePasso -join ', '))") }
        elseif ($p.Tipo -eq 'balao') {
            if (-not $p.Alvo) { [void]$erros.Add("$q`: balão sem alvo") }
            elseif ($script:AlvosDaApresentacao -notcontains $p.Alvo) { [void]$erros.Add("$q`: alvo '$($p.Alvo)' desconhecido (use: $($script:AlvosDaApresentacao -join ', '))") }
        }
        elseif ($p.Alvo) { [void]$erros.Add("$q`: janela não tem alvo") }
        if (-not $p.Titulo.Trim()) { [void]$erros.Add("$q`: falta o título") }
        elseif ($p.Titulo.Length -gt $script:LimiteTitulo) { [void]$erros.Add("$q`: título com $($p.Titulo.Length) caracteres (limite $($script:LimiteTitulo))") }
        if (-not $p.Texto.Trim()) { [void]$erros.Add("$q`: falta o texto") }
        elseif ($p.Texto.Length -gt $script:LimiteTexto) { [void]$erros.Add("$q`: texto com $($p.Texto.Length) caracteres (limite $($script:LimiteTexto))") }
        if ($p.Titulo -match '[\r\n]' -or $p.Texto -match '[\r\n]') { [void]$erros.Add("$q`: título e texto ficam numa linha só (o texto quebra sozinho na janela)") }
    }
    if ($Instalada -and @($Passos | Where-Object { $_.Desde -eq $Instalada }).Count -eq 0) {
        [void]$avisos.Add("nenhum passo com 'desde' ${Instalada}: quem atualizar para esta versão não verá nenhuma novidade (certo, se ela não tem novidade visível)")
    }
    @{ Erros = @($erros); Avisos = @($avisos) }
}

# O estado guardado. Existe = $false quando o arquivo não existe, está quebrado ou a versão não é legível (tratado como "nunca viu").
function Get-EstadoApresentacao($P) {
    $e = @{ Existe = $false; Versao = $null; Pendentes = @() }
    try {
        $j = [IO.File]::ReadAllText((Get-ArquivoDeEstado $P), [Text.Encoding]::UTF8) | ConvertFrom-Json
        $v = ConvertTo-VersaoSegura $j.UltimaVersaoVista
        if ($v) {
            $e.Existe = $true; $e.Versao = $v
            $e.Pendentes = @(@($j.BaloesPendentes) | Where-Object { $_ } | ForEach-Object { [string]$_ })
        }
    } catch { }
    $e
}

# Grava o estado (atômico: nunca deixa o arquivo pela metade). Devolve $true se gravou.
function Save-EstadoApresentacao($P, [version]$Versao, $Pendentes = @()) {
    try {
        New-Item -ItemType Directory -Force $P.Home | Out-Null
        $arquivo = Get-ArquivoDeEstado $P
        $json = [ordered]@{ UltimaVersaoVista = $Versao.ToString(); BaloesPendentes = @($Pendentes | Where-Object { $_ }) } | ConvertTo-Json
        [IO.File]::WriteAllText("$arquivo.tmp", $json, (New-Object Text.UTF8Encoding $true))
        Move-Item -LiteralPath "$arquivo.tmp" -Destination $arquivo -Force
        $true
    } catch { $false }
}

# Quem já usava o pacote antes da apresentação: alguma marca de primeira abertura de aparelho (Iniciar.ps1 grava animacoes-<aparelho>.ok).
function Test-InstalacaoAnterior($P) {
    try { @(Get-ChildItem -LiteralPath $P.Home -Filter 'animacoes-*.ok' -ErrorAction Stop).Count -gt 0 } catch { $false }
}

# A versão que o instalador anotou ao atualizar (ou $null: instalação nova, arquivo ausente ou ilegível).
function Get-VersaoAnteriorDoInstalador($P) {
    try { ConvertTo-VersaoSegura ([IO.File]::ReadAllText((Get-ArquivoDaVersaoAnterior $P)).Trim()) } catch { $null }
}

# Janelas e lista de novidades: por "desde" e, dentro da mesma versão, pela ordem do arquivo; na Completa vale só a ordem do arquivo.
# Os balões não usam isto: o passeio anda pela tela (botões, navegação, janela), então vale sempre a ordem do arquivo (inclusive ao retomar um passeio pendente).
function Sort-PassosDaApresentacao($Lista, [bool]$PorVersao) {
    $l = @($Lista)
    if ($l.Count -le 1) { return , $l }
    if ($PorVersao) { , @($l | Sort-Object @{ Expression = { $_.Desde } }, @{ Expression = { $_.Indice } }) }
    else { , @($l | Sort-Object @{ Expression = { $_.Indice } }) }
}

# O plano: @{ Modo; Janelas; Baloes; Base; GravarVersao; Motivo }.
#   GravarVersao: não há nada a mostrar mas a versão subiu: quem chama grava a versão em silêncio (Set-ApresentacaoIniciada).
#   Novos: os passos que são novidade (Janelas e Baloes podem trazer, além deles, balões de um passeio pendente de antes).
# $Passos só serve para teste; normalmente vem do passos.json.
function Get-PlanoDaApresentacao($P, [version]$Instalada, $Passos = $null) {
    $plano = @{ Modo = 'Nenhuma'; Janelas = @(); Baloes = @(); Novos = @(); Base = $null; GravarVersao = $false; Motivo = '' }
    try {
        if ($null -eq $Passos) { $Passos = Get-PassosDaApresentacao $P }
        if ($null -eq $Passos) { $plano.Motivo = 'conteúdo da apresentação ausente ou ilegível'; return $plano }
        # Passo da versão que ainda não existe, ou com tipo/versão ilegível, não entra (o Test-Conteudo acusa na hora de gerar o release).
        $todos = @(@($Passos) | Where-Object { $_.Desde -and $_.Desde -le $Instalada -and $script:TiposDePasso -contains $_.Tipo })
        $estado = Get-EstadoApresentacao $P
        $nova = $false; $base = $estado.Versao
        if (-not $base) {
            $anterior = Get-VersaoAnteriorDoInstalador $P
            if ($anterior) { $base = $anterior; $plano.Motivo = "atualização da versão $anterior (dito pelo instalador)" }
            elseif (Test-InstalacaoAnterior $P) { $base = $script:VersaoLegada; $plano.Motivo = "instalação anterior à apresentação (presume a $($script:VersaoLegada))" }
            else { $nova = $true; $plano.Motivo = 'instalação nova' }
        } else { $plano.Motivo = "última versão vista: $base" }
        $plano.Base = $base

        if ($nova) { $sel = $todos }
        elseif ($Instalada -gt $base) { $sel = @($todos | Where-Object { $_.Desde -gt $base }) }
        else { $sel = @() }

        # Passeio pendente de antes entra junto (sem repetir), desde que o passo ainda exista.
        $jaTem = @{}; foreach ($s in $sel) { $jaTem[$s.Id] = $true }
        $extras = @($todos | Where-Object { $_.Tipo -eq 'balao' -and ($estado.Pendentes -contains $_.Id) -and -not $jaTem.ContainsKey($_.Id) })

        $janelas = @($sel | Where-Object { $_.Tipo -eq 'janela' })
        $baloes = @(@($sel | Where-Object { $_.Tipo -eq 'balao' }) + $extras)
        $plano.Janelas = Sort-PassosDaApresentacao $janelas (-not $nova)
        $plano.Baloes = Sort-PassosDaApresentacao $baloes $false
        $plano.Novos = Sort-PassosDaApresentacao $sel (-not $nova)

        if ($sel.Count -gt 0) { $plano.Modo = $(if ($nova) { 'Completa' } else { 'Novidades' }) }
        elseif ($baloes.Count -gt 0) { $plano.Modo = 'Passeio' }
        $plano.GravarVersao = ($plano.Modo -eq 'Nenhuma') -and (-not $nova) -and ($Instalada -gt $base)
    } catch { $plano.Motivo = "erro ao montar o plano: $($_.Exception.Message)" }
    $plano
}

# "Ver apresentação" no Painel: a apresentação inteira de novo, a pedido, sem ler nem gravar o estado. Só oferece o passeio pelos botões
# se $ComPasseio (há um aparelho aberto: os balões apontam para os botões de verdade). Sem janela de boas-vindas a mostrar, Modo = 'Nenhuma'.
function Get-PlanoDeRevisao($P, [version]$Instalada, [bool]$ComPasseio, $Passos = $null) {
    $plano = @{ Modo = 'Nenhuma'; Janelas = @(); Baloes = @(); Novos = @(); Base = $null; GravarVersao = $false; Motivo = 'revisão pedida pela pessoa' }
    try {
        if ($null -eq $Passos) { $Passos = Get-PassosDaApresentacao $P }
        if ($null -eq $Passos) { $plano.Motivo = 'conteúdo da apresentação ausente ou ilegível'; return $plano }
        $todos = @(@($Passos) | Where-Object { $_.Desde -and $_.Desde -le $Instalada -and $script:TiposDePasso -contains $_.Tipo })
        $plano.Janelas = Sort-PassosDaApresentacao @($todos | Where-Object { $_.Tipo -eq 'janela' }) $false
        if ($ComPasseio) { $plano.Baloes = Sort-PassosDaApresentacao @($todos | Where-Object { $_.Tipo -eq 'balao' }) $false }
        $plano.Novos = @(@($plano.Janelas) + @($plano.Baloes))
        if (@($plano.Janelas).Count -gt 0) { $plano.Modo = 'Completa' }
    } catch { $plano.Motivo = "erro ao montar o plano de revisão: $($_.Exception.Message)" }
    $plano
}

# Chamar quando a apresentação COMEÇA (ou, se não há nada a mostrar, em silêncio): grava a versão vista e o passeio pendente.
# Nunca baixa a versão guardada (volta de versão não apaga o que a pessoa já viu).
function Set-ApresentacaoIniciada($P, $Plano, [version]$Instalada) {
    if ($Plano.Modo -eq 'Nenhuma' -and -not $Plano.GravarVersao) { return $true }
    $v = if ($Plano.Base -and $Plano.Base -gt $Instalada) { $Plano.Base } else { $Instalada }
    $pend = if ($Plano.Modo -eq 'Nenhuma') { @() } else { @($Plano.Baloes | ForEach-Object { $_.Id }) }
    Save-EstadoApresentacao $P $v $pend
}

# O passeio pelos botões terminou ou foi pulado.
function Set-PasseioConcluido($P) {
    $e = Get-EstadoApresentacao $P
    if (-not $e.Existe) { return $false }
    Save-EstadoApresentacao $P $e.Versao @()
}

# As páginas da janela de boas-vindas/novidades, a partir do plano. Devolve @{ Rotulo; Paginas; TemPasseio }.
#   Completa:  uma página por passo de janela;
#   Novidades: um resumo (a lista de tudo que é novo, balões incluídos) e depois uma página por passo de janela;
#   nos dois, se há balões, uma página final que oferece o passeio pelos botões (a janela devolve 'Passeio' se a pessoa aceitar).
# Cada página: @{ Tipo = 'resumo'|'passo'|'final'; Id; Titulo; Texto; Itens; Primario; Secundario }. Sem nada a mostrar, Paginas vem vazia.
function Get-PaginasDaApresentacao($Plano, [version]$Instalada) {
    $r = @{ Rotulo = $(if ($Plano.Modo -eq 'Completa') { 'Boas-vindas' } else { 'Novidades' }); Paginas = @(); TemPasseio = $false }
    if ($Plano.Modo -ne 'Completa' -and $Plano.Modo -ne 'Novidades') { return $r }
    $baloes = @($Plano.Baloes)
    $r.TemPasseio = ($baloes.Count -gt 0)
    $paginas = New-Object Collections.ArrayList
    if ($Plano.Modo -eq 'Novidades') {
        $titulos = @(@($Plano.Novos) | ForEach-Object { $_.Titulo })
        # Cabem 7 linhas: até 7 novidades aparecem todas; passando disso, 6 e uma linha "e mais N" (nunca "e mais 1").
        $itens = @($titulos)
        if ($titulos.Count -gt $script:LimiteItensDoResumo) { $itens = @($titulos | Select-Object -First ($script:LimiteItensDoResumo - 1)); $itens += "e mais $($titulos.Count - $itens.Count)" }
        [void]$paginas.Add(@{ Tipo = 'resumo'; Id = 'resumo'; Titulo = "Novidades da versão $Instalada"; Texto = 'Veja o que mudou desde a última vez que você usou o emulador.'; Itens = $itens; Primario = ''; Secundario = '' })
    }
    foreach ($j in @($Plano.Janelas)) {
        [void]$paginas.Add(@{ Tipo = 'passo'; Id = $j.Id; Titulo = $j.Titulo; Texto = $j.Texto; Itens = @(); Primario = ''; Secundario = '' })
    }
    if ($r.TemPasseio) {
        $novo = ($Plano.Modo -eq 'Novidades')
        $um = ($baloes.Count -eq 1)
        [void]$paginas.Add(@{
            Tipo = 'final'; Id = 'passeio'; Itens = @()
            Titulo = $(if ($novo -and $um) { 'Onde fica o botão novo' } elseif ($novo) { 'Onde estão as novidades' } else { 'Agora, os botões' })
            Texto = $(if ($novo -and $um) { 'Mostro o botão na janela do emulador e como usar. Leva poucos segundos.' } elseif ($novo) { 'Mostro, um a um, os botões novos e onde eles ficam na janela do emulador. Leva menos de um minuto.' } else { 'Mostro, um a um, os botões que ficam acima da janela do emulador e para que serve cada um. Leva menos de um minuto.' })
            Primario = $(if ($novo -and $um) { 'Mostrar o botão novo' } elseif ($novo) { 'Mostrar os botões novos' } else { 'Mostrar os botões' }); Secundario = 'Agora não'
        })
    }
    if ($paginas.Count -gt 0 -and $paginas[$paginas.Count - 1].Tipo -ne 'final') { $paginas[$paginas.Count - 1].Primario = 'Concluir' }
    $r.Paginas = @($paginas.ToArray())
    $r
}

# ---------------------------------------------------------------- O recado do passeio e o desfazer do cancelamento

# Avisa o Barra.ps1 que ele deve mostrar os balões (só os ids; o texto e o alvo ele lê do passos.json).
function Write-SinalDoPasseio($P, $Plano) {
    try {
        New-Item -ItemType Directory -Force $P.Home | Out-Null
        $arquivo = Get-ArquivoDoSinal $P
        $json = [ordered]@{ Baloes = @($Plano.Baloes | ForEach-Object { $_.Id }); Hora = (Get-Date).ToString('s') } | ConvertTo-Json
        [IO.File]::WriteAllText("$arquivo.tmp", $json, (New-Object Text.UTF8Encoding $true))
        Move-Item -LiteralPath "$arquivo.tmp" -Destination $arquivo -Force
        $true
    } catch { $false }
}

function Remove-SinalDoPasseio($P) { try { Remove-Item -LiteralPath (Get-ArquivoDoSinal $P) -Force -ErrorAction SilentlyContinue } catch { } }

# Uma cópia do estado guardado (os bytes do arquivo, ou $null se não há), para desfazer se a abertura for cancelada antes de a pessoa ler.
function Get-CopiaDoEstado($P) {
    try { $a = Get-ArquivoDeEstado $P; if (Test-Path -LiteralPath $a) { , [IO.File]::ReadAllBytes($a) } else { $null } } catch { $null }
}
function Restore-CopiaDoEstado($P, $Copia) {
    try {
        $a = Get-ArquivoDeEstado $P
        if ($null -eq $Copia) { Remove-Item -LiteralPath $a -Force -ErrorAction SilentlyContinue }
        else { [IO.File]::WriteAllBytes("$a.tmp", [byte[]]$Copia); Move-Item -LiteralPath "$a.tmp" -Destination $a -Force }
        $true
    } catch { $false }
}

# O "x" da tela de carregando foi clicado: se a apresentação ainda está aberta, fecha e DESFAZ o que ela gravou ao abrir (a pessoa
# cancelou a abertura do aparelho antes de ler; na próxima vez ela vê tudo de novo). Devolve $true se desfez.
# Se a apresentação já terminou (ela leu, pulou ou aceitou o passeio), não mexe em nada.
function Stop-Apresentacao($P, $Processo, $CopiaDoEstado) {
    try {
        if ($null -eq $Processo -or $Processo.HasExited) { return $false }
        Stop-Process -Id $Processo.Id -Force -ErrorAction Stop
        [void]$Processo.WaitForExit(3000)
        [void](Restore-CopiaDoEstado $P $CopiaDoEstado)
        Remove-SinalDoPasseio $P
        $true
    } catch { $false }
}
