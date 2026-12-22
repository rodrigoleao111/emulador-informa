# Recompila o que o emulador usa para receber acentos do teclado do PC: teclado.apk (o layout, de apk\) e aplicar-teclado.jar (de
# AplicarTeclado.java). Só é preciso se um deles mudar; emulador.kcm é usado direto. Precisa de um JDK e de um Android SDK.
# O .apk é assinado com a chave de depuração da máquina: ele não vai para loja nenhuma e é instalado uma vez por aparelho.
param(
    [string]$Sdk = $(if ($env:ANDROID_HOME) { $env:ANDROID_HOME } else { Join-Path $env:LOCALAPPDATA 'Android\Sdk' }),
    [string]$Jdk = 'C:\Program Files\Android\Android Studio\jbr',
    [string]$Chave = (Join-Path $env:USERPROFILE '.android\debug.keystore')
)
$ErrorActionPreference = 'Stop'
$plataforma = Join-Path $Sdk 'platforms\android-35\android.jar'
$bt = Get-ChildItem (Join-Path $Sdk 'build-tools') -Directory | Where-Object { $_.Name -match '^\d+\.\d+\.\d+$' } | Sort-Object { [version]$_.Name } | Select-Object -Last 1 | ForEach-Object FullName
foreach ($f in $plataforma, "$bt\aapt2.exe", "$Jdk\bin\javac.exe", $Chave) { if (-not (Test-Path $f)) { throw "Não encontrei $f." } }
$env:JAVA_HOME = $Jdk
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('teclado-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory $tmp | Out-Null
function Rodar([string]$Oque, [scriptblock]$Bloco) {
    $ErrorActionPreference = 'Continue'      # estas ferramentas escrevem avisos no stderr; o que vale é o código de saída
    $saida = & $Bloco 2>&1
    if ($LASTEXITCODE -ne 0) { throw "$Oque falhou:`n$($saida | Out-String)" }
}
try {
    Rodar 'aapt2 compile' { & "$bt\aapt2.exe" compile --dir "$PSScriptRoot\apk\res" -o "$tmp\res.zip" }
    Rodar 'aapt2 link' { & "$bt\aapt2.exe" link -I $plataforma --manifest "$PSScriptRoot\apk\AndroidManifest.xml" -o "$tmp\u.apk" "$tmp\res.zip" }
    Rodar 'zipalign' { & "$bt\zipalign.exe" -f 4 "$tmp\u.apk" "$tmp\a.apk" }
    Rodar 'apksigner' { & "$bt\apksigner.bat" sign --ks $Chave --ks-pass pass:android --v4-signing-enabled false --out "$PSScriptRoot\teclado.apk" "$tmp\a.apk" }
    Rodar 'javac' { & "$Jdk\bin\javac.exe" --release 8 -cp $plataforma -d $tmp "$PSScriptRoot\AplicarTeclado.java" }
    $classes = Get-ChildItem $tmp -Filter *.class | ForEach-Object FullName
    Rodar 'd8' { & "$bt\d8.bat" --release --lib $plataforma --output "$PSScriptRoot\aplicar-teclado.jar" $classes }
    Get-ChildItem $PSScriptRoot -File | Where-Object { $_.Extension -in '.apk', '.jar' } | ForEach-Object { "Gerado: $($_.FullName) ($($_.Length) bytes)" }
}
finally { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }
