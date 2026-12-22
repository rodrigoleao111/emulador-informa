# Testes da lógica da apresentação (scripts\apresentacao-logica.ps1): quem vê o quê, em que versão, e se o conteúdo está em ordem.
# Não abre janela nem emulador e não mexe na instalação: cada caso roda numa pasta temporária que é apagada no fim.
#   Uso:  powershell -NoProfile -ExecutionPolicy Bypass -File testes\apresentacao.testes.ps1
# Sai com código 0 se tudo passou, 1 se algum caso falhou. Não vai no instalador.

$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
. "$repo\scripts\config.ps1"
. "$repo\scripts\apresentacao-logica.ps1"

$script:Total = 0; $script:Falhas = 0
function Caso([string]$Nome, [scriptblock]$Corpo) {
    $script:Total++
    try { & $Corpo; Write-Host "  ok     $Nome" -ForegroundColor DarkGreen }
    catch { $script:Falhas++; Write-Host "  FALHOU $Nome`n         $($_.Exception.Message)" -ForegroundColor Red }
}
function Espera($Atual, $Esperado, [string]$O = 'valor') {
    $a = if ($Atual -is [array]) { $Atual -join ',' } else { "$Atual" }
    $e = if ($Esperado -is [array]) { $Esperado -join ',' } else { "$Esperado" }
    if ($a -ne $e) { throw "$O`: esperava [$e], veio [$a]" }
}
function Ids($Lista) { @(@($Lista) | ForEach-Object { $_.Id }) }

$tmp = Join-Path ([IO.Path]::GetTempPath()) ("informa-teste-apresentacao-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
# Uma "instalação" vazia por caso: Raiz (onde fica apresentacao\passos.json) e Home (onde fica o estado e as marcas).
function Nova-Instalacao([string]$Nome) {
    $raiz = Join-Path $tmp $Nome
    New-Item -ItemType Directory -Force (Join-Path $raiz 'home'), (Join-Path $raiz 'apresentacao') | Out-Null
    @{ Raiz = $raiz; Home = (Join-Path $raiz 'home') }
}
function Passo([string]$Id, [string]$Desde, [string]$Tipo, [string]$Alvo = '', [int]$Indice = 0) {
    @{ Indice = $Indice; Id = $Id; Desde = (ConvertTo-VersaoSegura $Desde); Tipo = $Tipo; Alvo = $Alvo; Titulo = "Título $Id"; Texto = "Texto $Id" }
}
# Conteúdo de teste, em ordem de arquivo: duas janelas (uma antiga, uma nova), dois balões (um da 1.2.0, um da 1.3.0) e um passo do futuro.
$fx = @(
    (Passo 'j-antiga' '1.0.0' 'janela' '' 0), (Passo 'j-nova' '1.3.0' 'janela' '' 1),
    (Passo 'b-nova' '1.3.0' 'balao' 'btn-girar' 2), (Passo 'b-meio' '1.2.0' 'balao' 'btn-print' 3),
    (Passo 'j-futura' '1.4.0' 'janela' '' 4)
)
function Marca-Antiga($P) { New-Item -ItemType File -Force (Join-Path $P.Home 'animacoes-InForma_Tablet.ok') | Out-Null }
$v13 = [version]'1.3.0'

try {
    Write-Host "`nSeleção do que mostrar" -ForegroundColor Cyan

    Caso 'instalação nova: Completa, tudo até a versão instalada, na ordem do arquivo' {
        $P = Nova-Instalacao 'nova'
        $pl = Get-PlanoDaApresentacao $P $v13 $fx
        Espera $pl.Modo 'Completa' 'modo'
        Espera (Ids $pl.Janelas) 'j-antiga,j-nova' 'janelas'
        Espera (Ids $pl.Baloes) 'b-nova,b-meio' 'balões (ordem do arquivo)'
        Espera $pl.GravarVersao $false 'GravarVersao'
    }
    Caso 'passo de versão futura nunca aparece' {
        $P = Nova-Instalacao 'futuro'
        $pl = Get-PlanoDaApresentacao $P $v13 $fx
        if ((Ids $pl.Janelas) -contains 'j-futura') { throw 'j-futura (1.4.0) apareceu na 1.3.0' }
    }
    Caso 'quem já usava o pacote (marca de aparelho, sem estado): só Novidades, a partir da 1.2.0' {
        $P = Nova-Instalacao 'legado'; Marca-Antiga $P
        $pl = Get-PlanoDaApresentacao $P $v13 $fx
        Espera $pl.Modo 'Novidades' 'modo'
        Espera (Ids $pl.Janelas) 'j-nova' 'janelas'
        Espera (Ids $pl.Baloes) 'b-nova' 'balões (b-meio é da 1.2.0, já vista)'
        Espera $pl.Base ([version]'1.2.0') 'base'
    }
    Caso 'estado 1.2.0 e instalada 1.3.0: Novidades' {
        $P = Nova-Instalacao 'e120'; [void](Save-EstadoApresentacao $P ([version]'1.2.0') @())
        $pl = Get-PlanoDaApresentacao $P $v13 $fx
        Espera $pl.Modo 'Novidades' 'modo'; Espera (Ids $pl.Janelas) 'j-nova' 'janelas'; Espera (Ids $pl.Baloes) 'b-nova' 'balões'
    }
    Caso 'pulou versões (1.0.0 para 1.3.0): tudo que entrou depois, por versão e depois pela ordem do arquivo' {
        $P = Nova-Instalacao 'pulou'; [void](Save-EstadoApresentacao $P ([version]'1.0.0') @())
        $pl = Get-PlanoDaApresentacao $P $v13 $fx
        Espera $pl.Modo 'Novidades' 'modo'
        Espera (Ids $pl.Janelas) 'j-nova' 'janelas (j-antiga é da 1.0.0, já vista)'
        Espera (Ids $pl.Baloes) 'b-nova,b-meio' 'balões (sempre na ordem do arquivo, não por versão)'
    }
    Caso 'mesma versão: Nenhuma, e nada a gravar' {
        $P = Nova-Instalacao 'igual'; [void](Save-EstadoApresentacao $P $v13 @())
        $pl = Get-PlanoDaApresentacao $P $v13 $fx
        Espera $pl.Modo 'Nenhuma' 'modo'; Espera $pl.GravarVersao $false 'GravarVersao'
    }
    Caso 'versão nova sem novidade visível: Nenhuma, mas a versão é gravada em silêncio' {
        $P = Nova-Instalacao 'silencio'; [void](Save-EstadoApresentacao $P $v13 @())
        $pl = Get-PlanoDaApresentacao $P ([version]'1.3.1') $fx
        Espera $pl.Modo 'Nenhuma' 'modo'; Espera $pl.GravarVersao $true 'GravarVersao'
        [void](Set-ApresentacaoIniciada $P $pl ([version]'1.3.1'))
        Espera (Get-EstadoApresentacao $P).Versao ([version]'1.3.1') 'versão gravada'
        Espera (Get-PlanoDaApresentacao $P ([version]'1.3.1') $fx).GravarVersao $false 'não grava de novo'
    }
    Caso 'volta de versão (estado 1.4.0, instalada 1.3.0): Nenhuma e não baixa o estado' {
        $P = Nova-Instalacao 'volta'; [void](Save-EstadoApresentacao $P ([version]'1.4.0') @())
        $pl = Get-PlanoDaApresentacao $P $v13 $fx
        Espera $pl.Modo 'Nenhuma' 'modo'; Espera $pl.GravarVersao $false 'GravarVersao'
        [void](Set-ApresentacaoIniciada $P $pl $v13)
        Espera (Get-EstadoApresentacao $P).Versao ([version]'1.4.0') 'estado intacto'
    }

    Caso 'volta de versão com passeio pendente: mostra o passeio, mas o estado não baixa de 1.4.0' {
        $P = Nova-Instalacao 'volta-pendente'; [void](Save-EstadoApresentacao $P ([version]'1.4.0') @('b-nova'))
        $pl = Get-PlanoDaApresentacao $P $v13 $fx
        Espera $pl.Modo 'Passeio' 'modo'
        [void](Set-ApresentacaoIniciada $P $pl $v13)
        Espera (Get-EstadoApresentacao $P).Versao ([version]'1.4.0') 'versão guardada'
    }

    Write-Host "`nPáginas da janela" -ForegroundColor Cyan

    Caso 'Completa: uma página por janela e a final do passeio; o rótulo é Boas-vindas' {
        $P = Nova-Instalacao 'pg-completa'
        $pg = Get-PaginasDaApresentacao (Get-PlanoDaApresentacao $P $v13 $fx) $v13
        Espera $pg.Rotulo 'Boas-vindas' 'rótulo'; Espera (Ids $pg.Paginas) 'j-antiga,j-nova,passeio' 'páginas'
        Espera $pg.Paginas[-1].Tipo 'final' 'tipo da última'; Espera $pg.Paginas[-1].Primario 'Mostrar os botões' 'botão principal'
        Espera $pg.Paginas[-1].Secundario 'Agora não' 'botão secundário'; Espera $pg.Paginas[0].Primario '' 'páginas comuns usam Próximo'
    }
    Caso 'Novidades: resumo com tudo que é novo (janelas e balões), depois as janelas e a final' {
        $P = Nova-Instalacao 'pg-novidades'; [void](Save-EstadoApresentacao $P ([version]'1.2.0') @())
        $pg = Get-PaginasDaApresentacao (Get-PlanoDaApresentacao $P $v13 $fx) $v13
        Espera $pg.Rotulo 'Novidades' 'rótulo'; Espera (Ids $pg.Paginas) 'resumo,j-nova,passeio' 'páginas'
        Espera $pg.Paginas[0].Itens 'Título j-nova,Título b-nova' 'itens do resumo'
        Espera $pg.Paginas[0].Titulo 'Novidades da versão 1.3.0' 'título do resumo'
        Espera $pg.Paginas[-1].Primario 'Mostrar o botão novo' 'botão principal (um balão só: singular)'
    }
    Caso 'o resumo não lista o passeio pendente de antes como novidade' {
        $P = Nova-Instalacao 'pg-pendente'; [void](Save-EstadoApresentacao $P ([version]'1.2.0') @('b-meio'))
        $pl = Get-PlanoDaApresentacao $P $v13 $fx
        Espera (Ids $pl.Baloes) 'b-nova,b-meio' 'balões do passeio (com o pendente, ordem do arquivo)'
        Espera (Ids $pl.Novos) 'j-nova,b-nova' 'novos'
        $pg = Get-PaginasDaApresentacao $pl $v13
        Espera $pg.Paginas[0].Itens 'Título j-nova,Título b-nova' 'itens do resumo'
        Espera $pg.Paginas[-1].Primario 'Mostrar os botões novos' 'botão principal (dois balões: plural)'
    }
    Caso 'sem balões: não há página final e a última oferece Concluir' {
        $P = Nova-Instalacao 'pg-sem-baloes'
        $so = @($fx | Where-Object { $_.Tipo -eq 'janela' })
        $pg = Get-PaginasDaApresentacao (Get-PlanoDaApresentacao $P $v13 $so) $v13
        Espera (Ids $pg.Paginas) 'j-antiga,j-nova' 'páginas'; Espera $pg.TemPasseio $false 'TemPasseio'
        Espera $pg.Paginas[-1].Primario 'Concluir' 'última'
    }
    Caso 'exatamente 7 novidades: aparecem as 7, sem "e mais"' {
        $P = Nova-Instalacao 'pg-sete'; [void](Save-EstadoApresentacao $P ([version]'1.2.0') @())
        $sete = @(1..7 | ForEach-Object { Passo "p$_" '1.3.0' 'janela' '' $_ })
        $it = (Get-PaginasDaApresentacao (Get-PlanoDaApresentacao $P $v13 $sete) $v13).Paginas[0].Itens
        Espera @($it).Count 7 'linhas'; if ($it -match 'e mais') { throw 'cortou sem precisar' }
    }
    Caso 'novidade só de balões: resumo e final, sem páginas de janela' {
        $P = Nova-Instalacao 'pg-so-baloes'; [void](Save-EstadoApresentacao $P ([version]'1.2.0') @())
        $so = @($fx | Where-Object { $_.Tipo -eq 'balao' })
        Espera (Ids (Get-PaginasDaApresentacao (Get-PlanoDaApresentacao $P $v13 $so) $v13).Paginas) 'resumo,passeio' 'páginas'
    }
    Caso 'resumo com mais de 7 novidades: 6 linhas e "e mais N" (7 linhas ao todo)' {
        $P = Nova-Instalacao 'pg-muitas'; [void](Save-EstadoApresentacao $P ([version]'1.2.0') @())
        $muitos = @(1..10 | ForEach-Object { Passo "p$_" '1.3.0' 'janela' '' $_ })
        $it = (Get-PaginasDaApresentacao (Get-PlanoDaApresentacao $P $v13 $muitos) $v13).Paginas[0].Itens
        Espera @($it).Count 7 'linhas'; Espera $it[-1] 'e mais 4' 'última linha'
    }
    Caso 'Passeio e Nenhuma: nenhuma página' {
        $P = Nova-Instalacao 'pg-nenhuma'; [void](Save-EstadoApresentacao $P $v13 @('b-nova'))
        Espera @((Get-PaginasDaApresentacao (Get-PlanoDaApresentacao $P $v13 $fx) $v13).Paginas).Count 0 'em Passeio'
        [void](Save-EstadoApresentacao $P $v13 @())
        Espera @((Get-PaginasDaApresentacao (Get-PlanoDaApresentacao $P $v13 $fx) $v13).Paginas).Count 0 'em Nenhuma'
    }

    Write-Host "`nPasseio pendente e estado" -ForegroundColor Cyan

    Caso 'ciclo completo: começa (grava), reabre e cai no Passeio, conclui e não aparece mais' {
        $P = Nova-Instalacao 'ciclo'
        $pl = Get-PlanoDaApresentacao $P $v13 $fx
        [void](Set-ApresentacaoIniciada $P $pl $v13)
        $e = Get-EstadoApresentacao $P
        Espera $e.Versao $v13 'versão vista'; Espera $e.Pendentes 'b-nova,b-meio' 'pendentes'
        $pl2 = Get-PlanoDaApresentacao $P $v13 $fx
        Espera $pl2.Modo 'Passeio' 'modo ao reabrir sem concluir'; Espera (Ids $pl2.Janelas) '' 'janelas'
        Espera (Ids $pl2.Baloes) 'b-nova,b-meio' 'balões pendentes (ordem do arquivo, mesmo gravados em outra)'
        [void](Set-PasseioConcluido $P)
        Espera (Get-PlanoDaApresentacao $P $v13 $fx).Modo 'Nenhuma' 'modo depois de concluir'
    }
    Caso 'um só pendente sobrevive ao arquivo (JSON de lista com 1 item)' {
        $P = Nova-Instalacao 'um'; [void](Save-EstadoApresentacao $P $v13 @('b-nova'))
        $e = Get-EstadoApresentacao $P
        Espera $e.Pendentes 'b-nova' 'pendentes'; Espera @($e.Pendentes).Count 1 'quantidade'
    }
    Caso 'pendente de antes + novidade da versão nova: junta sem repetir' {
        $P = Nova-Instalacao 'junta'; [void](Save-EstadoApresentacao $P ([version]'1.2.0') @('b-meio', 'b-nova'))
        $pl = Get-PlanoDaApresentacao $P $v13 $fx
        Espera $pl.Modo 'Novidades' 'modo'; Espera (Ids $pl.Baloes) 'b-nova,b-meio' 'balões sem repetir'
    }
    Caso 'pendente cujo passo não existe mais é ignorado' {
        $P = Nova-Instalacao 'sumiu'; [void](Save-EstadoApresentacao $P $v13 @('passo-que-saiu'))
        Espera (Get-PlanoDaApresentacao $P $v13 $fx).Modo 'Nenhuma' 'modo'
    }
    Caso 'estado quebrado ou com versão ilegível vale como "nunca viu"' {
        $P = Nova-Instalacao 'quebrado'
        Set-Content (Get-ArquivoDeEstado $P) '{{{ isto não é json' -Encoding UTF8
        Espera (Get-EstadoApresentacao $P).Existe $false 'estado quebrado'
        Espera (Get-PlanoDaApresentacao $P $v13 $fx).Modo 'Completa' 'modo'
        Set-Content (Get-ArquivoDeEstado $P) '{"UltimaVersaoVista":"abc","BaloesPendentes":[]}' -Encoding UTF8
        Espera (Get-EstadoApresentacao $P).Existe $false 'versão ilegível'
    }
    Caso 'o arquivo de estado é JSON válido, em UTF-8 com BOM, sem sobras' {
        $P = Nova-Instalacao 'arquivo'; [void](Save-EstadoApresentacao $P $v13 @('b-nova'))
        $f = Get-ArquivoDeEstado $P; $b = [IO.File]::ReadAllBytes($f)
        Espera ('{0:X2}{1:X2}{2:X2}' -f $b[0], $b[1], $b[2]) 'EFBBBF' 'BOM'
        $j = [IO.File]::ReadAllText($f, [Text.Encoding]::UTF8) | ConvertFrom-Json
        Espera $j.UltimaVersaoVista '1.3.0' 'versão'
        if (Test-Path "$f.tmp") { throw 'sobrou o .tmp' }
    }

    Write-Host "`nAtualização: a versão anterior que o instalador anotou" -ForegroundColor Cyan

    function Anota-Anterior($P, [string]$Texto) { [IO.File]::WriteAllText((Get-ArquivoDaVersaoAnterior $P), $Texto, (New-Object Text.UTF8Encoding $true)) }
    Caso 'sem estado e com versão anotada: Novidades desde ela (e não "instalação nova")' {
        $P = Nova-Instalacao 'ant-1'; Anota-Anterior $P '1.1.1'
        $pl = Get-PlanoDaApresentacao $P $v13 $fx
        Espera $pl.Modo 'Novidades' 'modo'; Espera $pl.Base ([version]'1.1.1') 'base'
        Espera (Ids $pl.Janelas) 'j-nova' 'janelas'; Espera (Ids $pl.Baloes) 'b-nova,b-meio' 'balões (b-meio é da 1.2.0, que quem estava na 1.1.1 não viu)'
    }
    Caso 'a versão anotada vale mais que a marca de aparelho antigo' {
        $P = Nova-Instalacao 'ant-2'; Marca-Antiga $P; Anota-Anterior $P '1.1.1'
        Espera $(Get-PlanoDaApresentacao $P $v13 $fx).Base ([version]'1.1.1') 'base'
    }
    Caso 'com estado guardado, a versão anotada é ignorada' {
        $P = Nova-Instalacao 'ant-3'; Anota-Anterior $P '1.0.0'; [void](Save-EstadoApresentacao $P $v13 @())
        Espera (Get-PlanoDaApresentacao $P $v13 $fx).Modo 'Nenhuma' 'modo'
    }
    Caso 'versão anotada igual à instalada (reinstalou): nada a mostrar' {
        $P = Nova-Instalacao 'ant-4'; Anota-Anterior $P '1.3.0'
        $pl = Get-PlanoDaApresentacao $P $v13 $fx
        Espera $pl.Modo 'Nenhuma' 'modo'; Espera $pl.GravarVersao $false 'GravarVersao'
    }
    Caso 'versão anotada ilegível ou vazia: cai na regra de antes' {
        $P = Nova-Instalacao 'ant-5'; Anota-Anterior $P 'abc'
        Espera (Get-PlanoDaApresentacao $P $v13 $fx).Modo 'Completa' 'ilegível, sem marca antiga'
        Anota-Anterior $P ''; Marca-Antiga $P
        $pl = Get-PlanoDaApresentacao $P $v13 $fx
        Espera $pl.Modo 'Novidades' 'vazia, com marca antiga'; Espera $pl.Base ([version]'1.2.0') 'base'
    }
    Caso 'ao começar a apresentação, a versão anotada vira estado (e passa a valer o estado)' {
        $P = Nova-Instalacao 'ant-6'; Anota-Anterior $P '1.2.0'
        $pl = Get-PlanoDaApresentacao $P $v13 $fx
        [void](Set-ApresentacaoIniciada $P $pl $v13)
        Espera (Get-EstadoApresentacao $P).Versao $v13 'estado gravado'
        Anota-Anterior $P '1.0.0'
        Espera (Get-PlanoDaApresentacao $P $v13 $fx).Modo 'Passeio' 'a anotação antiga não manda mais (resta o passeio pendente)'
    }

    Write-Host "`nVer apresentação: a revisão pedida pela pessoa" -ForegroundColor Cyan

    Caso 'com aparelho aberto: todas as janelas e todos os balões, na ordem do arquivo, mesmo já vistos' {
        $P = Nova-Instalacao 'rev-1'; [void](Save-EstadoApresentacao $P $v13 @())
        $pl = Get-PlanoDeRevisao $P $v13 $true $fx
        Espera $pl.Modo 'Completa' 'modo'; Espera (Ids $pl.Janelas) 'j-antiga,j-nova' 'janelas'; Espera (Ids $pl.Baloes) 'b-nova,b-meio' 'balões'
        Espera (Ids $pl.Novos) 'j-antiga,j-nova,b-nova,b-meio' 'novos'
        Espera $pl.GravarVersao $false 'GravarVersao'
        $pg = Get-PaginasDaApresentacao $pl $v13
        Espera $pg.Rotulo 'Boas-vindas' 'rótulo'; Espera $pg.TemPasseio $true 'oferece o passeio'
    }
    Caso 'sem aparelho aberto: só as janelas, sem oferecer o passeio (Concluir no fim)' {
        $P = Nova-Instalacao 'rev-2'
        $pl = Get-PlanoDeRevisao $P $v13 $false $fx
        Espera $pl.Modo 'Completa' 'modo'; Espera @($pl.Baloes).Count 0 'balões'
        $pg = Get-PaginasDaApresentacao $pl $v13
        Espera $pg.TemPasseio $false 'oferece o passeio'; Espera $pg.Paginas[-1].Primario 'Concluir' 'botão do fim'
    }
    Caso 'passo de versão futura nunca entra na revisão' {
        $P = Nova-Instalacao 'rev-3'
        $pl = Get-PlanoDeRevisao $P $v13 $true $fx
        if ((Ids $pl.Novos) -contains 'j-futura') { throw 'j-futura (1.4.0) apareceu' }
    }
    Caso 'a revisão não lê nem grava nada: estado e pendências ficam como estavam' {
        $P = Nova-Instalacao 'rev-4'; [void](Save-EstadoApresentacao $P $v13 @('b-meio'))
        $antes = [IO.File]::ReadAllText((Get-ArquivoDeEstado $P))
        [void](Get-PlanoDeRevisao $P $v13 $true $fx)
        Espera ([IO.File]::ReadAllText((Get-ArquivoDeEstado $P))) $antes 'estado'
        if (Test-Path (Get-ArquivoDoSinal $P)) { throw 'a revisão deixou recado' }
    }
    Caso 'conteúdo ausente: Nenhuma, sem exceção' {
        $P = Nova-Instalacao 'rev-5'
        Espera (Get-PlanoDeRevisao $P $v13 $true).Modo 'Nenhuma' 'modo'
    }

    Write-Host "`nSem conteúdo ou com conteúdo ruim: nunca atrapalha" -ForegroundColor Cyan

    Caso 'passos.json ausente: Nenhuma, sem exceção e sem avançar a versão' {
        $P = Nova-Instalacao 'sem-json'; [void](Save-EstadoApresentacao $P ([version]'1.2.0') @())
        $pl = Get-PlanoDaApresentacao $P $v13
        Espera $pl.Modo 'Nenhuma' 'modo'; Espera $pl.GravarVersao $false 'GravarVersao'
    }
    Caso 'passos.json quebrado: idem' {
        $P = Nova-Instalacao 'json-quebrado'
        Set-Content (Get-ArquivoDePassos $P) '{ "passos": [ { "id": ' -Encoding UTF8
        Espera (Get-PlanoDaApresentacao $P $v13).Modo 'Nenhuma' 'modo'
    }
    Caso 'passo com "desde" ilegível é ignorado; os outros seguem' {
        $P = Nova-Instalacao 'desde-ruim'
        $ruim = @{ Indice = 9; Id = 'x'; Desde = $null; Tipo = 'janela'; Alvo = ''; Titulo = 't'; Texto = 't' }
        $pl = Get-PlanoDaApresentacao $P $v13 (@($ruim) + $fx)
        Espera (Ids $pl.Janelas) 'j-antiga,j-nova' 'janelas'
    }
    Caso 'conteúdo lido do arquivo mantém os acentos' {
        $P = Nova-Instalacao 'acentos'
        $j = '{ "passos": [ { "id": "a", "desde": "1.3.0", "tipo": "janela", "titulo": "Ação rápida", "texto": "Configurações em português: são, não, coração." } ] }'
        [IO.File]::WriteAllText((Get-ArquivoDePassos $P), $j, (New-Object Text.UTF8Encoding $true))
        $p = (Get-PassosDaApresentacao $P)[0]
        Espera $p.Titulo 'Ação rápida' 'título'; Espera $p.Texto 'Configurações em português: são, não, coração.' 'texto'
    }

    Write-Host "`nValidação do conteúdo (o que o build confere antes do release)" -ForegroundColor Cyan

    function Passos-Bons { @(
        @{ Indice = 0; Id = 'um-passo'; Desde = [version]'1.3.0'; Tipo = 'janela'; Alvo = ''; Titulo = 'Título'; Texto = 'Texto' },
        @{ Indice = 1; Id = 'outro-passo'; Desde = [version]'1.3.0'; Tipo = 'balao'; Alvo = 'btn-girar'; Titulo = 'Título'; Texto = 'Texto' }
    ) }
    function Erros-De($Passos) { (Test-ConteudoDaApresentacao $Passos $v13).Erros }
    function Quebra([string]$Campo, $Valor) { $l = Passos-Bons; $l[0][$Campo] = $Valor; Erros-De $l }
    function Quebra-Balao([string]$Campo, $Valor) { $l = Passos-Bons; $l[1][$Campo] = $Valor; Erros-De $l }
    function Exige-Erro($Erros, [string]$Trecho) { if (-not (@($Erros) -match [regex]::Escape($Trecho))) { throw "esperava um erro com '$Trecho'; veio: $(@($Erros) -join ' | ')" } }

    Caso 'conteúdo bom: sem erros' { Espera @(Erros-De (Passos-Bons)).Count 0 'erros' }
    Caso 'sem arquivo (null): erro' { Exige-Erro (Erros-De $null) 'ausente' }
    Caso 'id repetido' { $l = Passos-Bons; $l[1].Id = 'um-passo'; Exige-Erro (Erros-De $l) 'id repetido' }
    Caso 'id fora do padrão (maiúscula e espaço)' { Exige-Erro (Quebra 'Id' 'Um Passo') 'minúsculo' }
    Caso 'sem id' { Exige-Erro (Quebra 'Id' '') 'falta o id' }
    Caso '"desde" ilegível' { Exige-Erro (Quebra 'Desde' $null) "'desde'" }
    Caso '"desde" maior que a versão do pacote (erro de digitação, como 1.30.0)' { Exige-Erro (Quebra 'Desde' ([version]'1.30.0')) 'maior que a versão' }
    Caso 'tipo inválido' { Exige-Erro (Quebra 'Tipo' 'popup') 'tipo' }
    Caso 'balão sem alvo' { Exige-Erro (Quebra-Balao 'Alvo' '') 'sem alvo' }
    Caso 'balão com alvo desconhecido' { Exige-Erro (Quebra-Balao 'Alvo' 'btn-inexistente') 'desconhecido' }
    Caso 'janela com alvo' { Exige-Erro (Quebra 'Alvo' 'btn-girar') 'janela não tem alvo' }
    Caso 'título vazio e texto vazio' { Exige-Erro (Quebra 'Titulo' ' ') 'falta o título'; Exige-Erro (Quebra 'Texto' '') 'falta o texto' }
    Caso 'título e texto acima do limite' {
        Exige-Erro (Quebra 'Titulo' ('x' * ($script:LimiteTitulo + 1))) 'título com'
        Exige-Erro (Quebra 'Texto' ('x' * ($script:LimiteTexto + 1))) 'texto com'
    }
    Caso 'quebra de linha dentro do texto' { Exige-Erro (Quebra 'Texto' "linha 1`nlinha 2") 'numa linha só' }
    Caso 'versão sem nenhum passo: só aviso, não erro' {
        $r = Test-ConteudoDaApresentacao (Passos-Bons) ([version]'1.3.1')
        Espera @($r.Erros).Count 0 'erros'; Espera @($r.Avisos).Count 1 'avisos'
    }

    Write-Host "`nO conteúdo de verdade (recursos\apresentacao\passos.json)" -ForegroundColor Cyan

    $real = Get-PassosDaApresentacao @{ Raiz = (Join-Path $repo 'recursos'); Home = $tmp }
    # Durante o desenvolvimento o conteúdo já descreve a versão que vai sair, e o Versao do config.ps1 só sobe no release. Por isso os
    # casos valem para a maior versão do conteúdo (ou a do pacote, se for maior); a diferença vira aviso, e o build.ps1 a torna erro.
    $versaoPacote = [version]$Cfg.Versao
    $maior = @(@($real) | Where-Object { $_.Desde } | ForEach-Object { $_.Desde } | Sort-Object)[-1]
    $alvo = if ($maior -and $maior -gt $versaoPacote) { $maior } else { $versaoPacote }
    if ($alvo -gt $versaoPacote) { Write-Host "  aviso  o conteúdo já é da $alvo e o pacote ainda é a $versaoPacote (suba Versao em scripts\config.ps1 antes do release; o build vai exigir)" -ForegroundColor Yellow }

    Caso "passos.json de verdade: sem erros para a versão $alvo" {
        $r = Test-ConteudoDaApresentacao $real $alvo
        if (@($r.Erros).Count) { throw "`n           - " + (@($r.Erros) -join "`n           - ") }
        foreach ($a in $r.Avisos) { Write-Host "         aviso: $a" -ForegroundColor Yellow }
    }
    Caso 'passos.json de verdade: instalação nova ganha ao menos uma janela e um balão' {
        $pl = Get-PlanoDaApresentacao @{ Raiz = (Join-Path $repo 'recursos'); Home = (Join-Path $tmp 'real-nova') } $alvo
        Espera $pl.Modo 'Completa' 'modo'
        if (@($pl.Janelas).Count -lt 1 -or @($pl.Baloes).Count -lt 1) { throw "janelas=$(@($pl.Janelas).Count) balões=$(@($pl.Baloes).Count)" }
    }
    Caso 'passos.json de verdade: quem atualiza da versão anterior recebe só passos novos, e há algum' {
        $P = @{ Raiz = (Join-Path $repo 'recursos'); Home = (Join-Path $tmp 'real-anterior') }
        New-Item -ItemType Directory -Force $P.Home | Out-Null
        $anterior = [version]'1.2.0'; [void](Save-EstadoApresentacao $P $anterior @())
        $pl = Get-PlanoDaApresentacao $P $alvo
        $todos = @(@($pl.Janelas) + @($pl.Baloes))
        if ($alvo -gt $anterior -and $todos.Count -lt 1) { throw "a $alvo não tem nenhuma novidade para quem está na $anterior" }
        foreach ($s in $todos) { if ($s.Desde -le $anterior) { throw "o passo '$($s.Id)' (desde $($s.Desde)) não é novidade" } }
    }
}
finally {
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host ''
if ($script:Falhas) { Write-Host "$($script:Falhas) de $($script:Total) casos FALHARAM." -ForegroundColor Red; exit 1 }
Write-Host "Todos os $($script:Total) casos passaram." -ForegroundColor Green
exit 0
