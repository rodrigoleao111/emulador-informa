# Recompila os dois programinhas que rodam no aparelho: aplicar-fundo.jar (papel de parede, de AplicarFundo.java) e aplicar-idioma.jar
# (idioma do sistema, de AplicarIdioma.java). Só é preciso se o .java mudar; -Fontes escolhe quais recompilar (o padrão é os dois).
# Precisa de um JDK (javac) e de um Android SDK com platforms\android-NN e build-tools (d8). Os caminhos são procurados sozinhos;
# passe -Sdk e -Javac se estiverem em outro lugar.
param(
    [string]$Sdk = $(if ($env:ANDROID_HOME) { $env:ANDROID_HOME } else { Join-Path $env:LOCALAPPDATA 'Android\Sdk' }),
    [string]$Javac = '',
    [string[]]$Fontes = @('AplicarFundo', 'AplicarIdioma')
)
$ErrorActionPreference = 'Stop'
if (-not $Javac) {
    $c = Get-Command javac -ErrorAction SilentlyContinue
    if ($c) { $Javac = $c.Source }
    else { $Javac = @('C:\Program Files\Android\Android Studio\jbr\bin\javac.exe') | Where-Object { Test-Path $_ } | Select-Object -First 1 }
}
if (-not $Javac) { throw 'javac não encontrado: instale um JDK ou passe -Javac.' }
# O AplicarFundo precisa de API 31+ (AttributionSource). O android.jar mais novo serve.
$plataforma = Get-ChildItem (Join-Path $Sdk 'platforms') -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'android.jar') } |
    Sort-Object { [int](($_.Name -replace '\D+', ' ').Trim().Split(' ')[0]) } | Select-Object -Last 1
$d8 = Get-ChildItem (Join-Path $Sdk 'build-tools') -Directory | Sort-Object Name | Select-Object -Last 1 | ForEach-Object { Join-Path $_.FullName 'd8.bat' }
if (-not $plataforma -or -not (Test-Path $d8)) { throw "SDK incompleto em $Sdk (preciso de platforms e build-tools)." }
# Nome do .jar: AplicarFundo -> aplicar-fundo.jar, AplicarIdioma -> aplicar-idioma.jar.
foreach ($fonte in $Fontes) {
    $jar = ($fonte -creplace '([a-z])([A-Z])', '$1-$2').ToLower() + '.jar'
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ('fundos-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory $tmp | Out-Null
    try {
        # O javac escreve avisos ("Note: ... deprecated API") no stderr: com 'Stop' isso viraria erro, então só o código de saída conta.
        $ErrorActionPreference = 'Continue'
        $saida = & $Javac --release 8 -cp (Join-Path $plataforma.FullName 'android.jar') -d $tmp (Join-Path $PSScriptRoot "$fonte.java") 2>&1
        if ($LASTEXITCODE -ne 0) { throw "javac falhou em ${fonte}:`n$($saida | Out-String)" }
        $ErrorActionPreference = 'Stop'
        $classes = Get-ChildItem $tmp -Recurse -Filter *.class | ForEach-Object FullName
        & $d8 --release --lib (Join-Path $plataforma.FullName 'android.jar') --output (Join-Path $PSScriptRoot $jar) $classes
        if ($LASTEXITCODE -ne 0) { throw "d8 falhou em $fonte." }
        "Gerado: $(Join-Path $PSScriptRoot $jar)"
    }
    finally { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }
}
