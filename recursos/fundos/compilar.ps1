# Recompila aplicar-fundo.jar (o aplicador de papel de parede) a partir de AplicarFundo.java. Só é preciso se o .java mudar.
# Precisa de um JDK (javac) e de um Android SDK com platforms\android-NN e build-tools (d8). Os caminhos são procurados sozinhos;
# passe -Sdk e -Javac se estiverem em outro lugar.
param(
    [string]$Sdk = $(if ($env:ANDROID_HOME) { $env:ANDROID_HOME } else { Join-Path $env:LOCALAPPDATA 'Android\Sdk' }),
    [string]$Javac = ''
)
$ErrorActionPreference = 'Stop'
if (-not $Javac) {
    $c = Get-Command javac -ErrorAction SilentlyContinue
    if ($c) { $Javac = $c.Source }
    else { $Javac = @('C:\Program Files\Android\Android Studio\jbr\bin\javac.exe') | Where-Object { Test-Path $_ } | Select-Object -First 1 }
}
if (-not $Javac) { throw 'javac não encontrado: instale um JDK ou passe -Javac.' }
# Precisa de API 31+ (AttributionSource). O android.jar mais novo serve.
$plataforma = Get-ChildItem (Join-Path $Sdk 'platforms') -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'android.jar') } |
    Sort-Object { [int](($_.Name -replace '\D+', ' ').Trim().Split(' ')[0]) } | Select-Object -Last 1
$d8 = Get-ChildItem (Join-Path $Sdk 'build-tools') -Directory | Sort-Object Name | Select-Object -Last 1 | ForEach-Object { Join-Path $_.FullName 'd8.bat' }
if (-not $plataforma -or -not (Test-Path $d8)) { throw "SDK incompleto em $Sdk (preciso de platforms e build-tools)." }
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('fundo-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory $tmp | Out-Null
try {
    # O javac escreve avisos ("Note: ... deprecated API") no stderr: com 'Stop' isso viraria erro, então só o código de saída conta.
    $ErrorActionPreference = 'Continue'
    $saida = & $Javac --release 8 -cp (Join-Path $plataforma.FullName 'android.jar') -d $tmp (Join-Path $PSScriptRoot 'AplicarFundo.java') 2>&1
    if ($LASTEXITCODE -ne 0) { throw "javac falhou:`n$($saida | Out-String)" }
    $ErrorActionPreference = 'Stop'
    $classes = Get-ChildItem $tmp -Recurse -Filter *.class | ForEach-Object FullName
    & $d8 --release --lib (Join-Path $plataforma.FullName 'android.jar') --output (Join-Path $PSScriptRoot 'aplicar-fundo.jar') $classes
    if ($LASTEXITCODE -ne 0) { throw 'd8 falhou.' }
    "Gerado: $(Join-Path $PSScriptRoot 'aplicar-fundo.jar')"
}
finally { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }
