# Testes da lógica de aplicar carga (scripts\carga-logica.ps1): a senha no nome do backup, o zip com AES, a lista de apps e os comandos que vão
# para o aparelho. Sem janela, sem emulador; os arquivos ficam numa pasta temporária que é apagada no fim.
#   Uso:  powershell -NoProfile -ExecutionPolicy Bypass -File testes\carga.testes.ps1
# Sai com código 0 se tudo passou, 1 se algum caso falhou. Não vai no instalador.

$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
. "$repo\scripts\carga-logica.ps1"

$script:Total = 0; $script:Falhas = 0
function Caso([string]$Nome, [scriptblock]$Corpo) {
    $script:Total++
    try { & $Corpo; Write-Host "  ok     $Nome" -ForegroundColor DarkGreen }
    catch { $script:Falhas++; Write-Host "  FALHOU $Nome`n         $($_.Exception.Message)" -ForegroundColor Red }
}
function Espera($Atual, $Esperado, [string]$O = 'valor') { if ("$Atual" -cne "$Esperado") { throw "$O`: esperava [$Esperado], veio [$Atual]" } }
# Extrai e devolve a mensagem do erro ('' = deu certo).
function Extrai([string]$Zip, [string]$Senha, [string]$Destino) {
    try { [InForma.ZipDaCarga]::Extrair($Zip, $Senha, $Destino); '' } catch { $_.Exception.GetBaseException().Message }
}

$tmp = Join-Path ([IO.Path]::GetTempPath()) ('carga-testes-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory $tmp | Out-Null

# Um .zip AES-256 de verdade, feito com o 7-Zip (o mesmo formato do zip4j, que o app usa): eqmmovel.db, "Anexos/foto ação.jpg" e um leia.txt
# que não é da carga. Senha: 0123456789ABCDEF.
$bytes = [Convert]::FromBase64String(@'
UEsDBBQAAAAAAAAAIQAAAAAAAAAAAAAAAAAHAAAAQW5leG9zL1BLAwQzAAEIYwAAACEAAAAAAFgAAAA8AAAAFgALAEFuZXhvcy9mb3RvIGHDp8Ojby5qcGcBmQcAAgBBRQMAAEaZpF+yLxfTZRhufQ
mUs2xHwhXEeSOVeR1AYRHtk1ScXd/dTVJJl6Hc9nYZgrGEivep/2gWtbp/UbUWE32A7KqQCWCxMIuFzjm5K87FgYzsz2D1piwb58ZQSwMEMwABAGMAAAAhAAAAAABKAAAAAAsAAAsACwBlcW1tb3Zl
bC5kYgGZBwACAEFFAwgAHunfICeQPWp/tObTDVbqLWxwD8sg0EcrfqSL9EZqZJUrvfqXyKRK+13w1urLt2zhWUWyckBkkOEIVC4PlzgeiqvUm9J+Phqa8nVQSwMEMwABAGMAAAAhAAAAAAAdAAAAAQ
AAAAgACwBsZWlhLnR4dAGZBwACAEFFAwAAF292sR2EGTHUFe3kv3BqhO7V7DIpaKRV8M0wC4ZQSwECPwAUAAAAAAAAACEAAAAAAAAAAAAAAAAABwAAAAAAAAAAABAAAAAAAAAAQW5leG9zL1BLAQI/
ADMAAQhjAAAAIQAAAAAAWAAAADwAAAAWAAsAAAAAAAAAIAAAACUAAABBbmV4b3MvZm90byBhw6fDo28uanBnAZkHAAIAQUUDAABQSwECPwAzAAEAYwAAACEAAAAAAEoAAAAACwAACwALAAAAAAAAAC
AAAAC8AAAAZXFtbW92ZWwuZGIBmQcAAgBBRQMIAFBLAQI/ADMAAQBjAAAAIQAAAAAAHQAAAAEAAAAIAAsAAAAAAAAAIAAAADoBAABsZWlhLnR4dAGZBwACAEFFAwAAUEsFBgAAAAAEAAQACQEAAIgB
AAAAAA==
'@)
$nomeDoZip = 'eqmmovel_backup_01_01_2026_10_00_00_share_0123456789ABCDEF.zip'
$zip = Join-Path $tmp $nomeDoZip
[IO.File]::WriteAllBytes($zip, $bytes)

try {
    Write-Host 'Senha no nome do arquivo'
    Caso 'último bloco do nome' { Espera (Get-SenhaDoBackup "C:\x y\$nomeDoZip") '0123456789ABCDEF' }
    Caso 'cópia baixada de novo, com (1)' { Espera (Get-SenhaDoBackup 'eqmmovel_backup_01_01_2026_10_00_00_share_0123456789ABCDEF (1).zip') '0123456789ABCDEF' }
    Caso 'nome sem blocos não tem senha' { Espera (Get-SenhaDoBackup 'carga.zip') '' }

    Write-Host 'O zip do backup'
    Caso 'tira o banco e os anexos, e só eles' {
        $d = Join-Path $tmp 'a'
        Espera (Extrai $zip (Get-SenhaDoBackup $zip) $d) ''
        Espera ((Get-ChildItem $d -Recurse -File | ForEach-Object { $_.FullName.Substring($d.Length + 1) } | Sort-Object) -join ';') 'Anexos\foto ação.jpg;eqmmovel.db'
        Espera (Get-Item "$d\eqmmovel.db").Length 2816 'tamanho do banco'
        Espera ([IO.File]::ReadAllBytes("$d\Anexos\foto ação.jpg") -join ',') ((0..59) -join ',') 'conteúdo do anexo'
        Espera (Test-BancoSqlite "$d\eqmmovel.db") $true 'é SQLite'
    }
    Caso 'senha errada' { Espera (Extrai $zip 'OUTRA' (Join-Path $tmp 'b')) 'A senha não confere.' }
    Caso 'arquivo cortado no meio' {
        $c = Join-Path $tmp 'cortado.zip'; [IO.File]::WriteAllBytes($c, [byte[]]$bytes[0..199])
        if ((Extrai $c 'x' (Join-Path $tmp 'c')) -notmatch 'cortado') { throw 'não acusou o corte' }
    }
    Caso 'byte trocado no conteúdo é pego pela conferência' {
        $c = Join-Path $tmp 'trocado.zip'; $b = [byte[]]$bytes.Clone()
        $nome = [Text.Encoding]::ASCII.GetString($b).IndexOf('eqmmovel.db')      # depois do nome: extra (11 bytes), sal (16) e conferência da senha (2)
        $i = $nome + 11 + 11 + 18 + 4; $b[$i] = $b[$i] -bxor 1
        [IO.File]::WriteAllBytes($c, $b)
        if (-not (Extrai $c '0123456789ABCDEF' (Join-Path $tmp 'd'))) { throw 'extraiu um arquivo danificado sem reclamar' }
    }
    Caso 'zip sem senha também serve, e nada sai da pasta de destino' {
        Add-Type -AssemblyName System.IO.Compression
        $c = Join-Path $tmp 'livre.zip'; $fs = [IO.File]::Create($c)
        $z = New-Object IO.Compression.ZipArchive $fs, ([IO.Compression.ZipArchiveMode]::Create)
        foreach ($n in 'eqmmovel.db', 'Anexos/a.jpg', 'Anexos/../../fora.txt', 'Anexos/sub/b.jpg', '../fora.txt') { $s = $z.CreateEntry($n).Open(); $s.Write([byte[]](1, 2, 3), 0, 3); $s.Dispose() }
        $z.Dispose(); $fs.Dispose()
        $d = Join-Path $tmp 'e\f'
        Espera (Extrai $c '' $d) ''
        Espera ((Get-ChildItem (Join-Path $tmp 'e') -Recurse -File | ForEach-Object { $_.Name } | Sort-Object) -join ';') 'a.jpg;eqmmovel.db'
        Espera (Test-Path (Join-Path $tmp 'fora.txt')) $false 'arquivo fora da pasta'
        Espera (Test-BancoSqlite "$d\eqmmovel.db") $false 'três bytes não são um banco'
    }

    Write-Host 'Caminho dos anexos no banco'
    Add-Type -Namespace InForma -Name SqlDeTeste -MemberDefinition @'
[DllImport("winsqlite3.dll")] static extern int sqlite3_open16([MarshalAs(UnmanagedType.LPWStr)] string f, out IntPtr db);
[DllImport("winsqlite3.dll")] static extern int sqlite3_close(IntPtr db);
[DllImport("winsqlite3.dll")] static extern int sqlite3_prepare16_v2(IntPtr db, [MarshalAs(UnmanagedType.LPWStr)] string s, int n, out IntPtr st, IntPtr r);
[DllImport("winsqlite3.dll")] static extern int sqlite3_step(IntPtr st);
[DllImport("winsqlite3.dll")] static extern int sqlite3_finalize(IntPtr st);
[DllImport("winsqlite3.dll")] static extern IntPtr sqlite3_column_text16(IntPtr st, int c);
public static string Rodar(string f, string s) {
    IntPtr db, st; var o = new System.Text.StringBuilder(); sqlite3_open16(f, out db);
    try {
        if (sqlite3_prepare16_v2(db, s, -1, out st, IntPtr.Zero) != 0) throw new Exception("SQL de teste: " + s);
        while (sqlite3_step(st) == 100) { var p = sqlite3_column_text16(st, 0); o.Append(p == IntPtr.Zero ? "NULL" : System.Runtime.InteropServices.Marshal.PtrToStringUni(p)).Append(';'); }
        sqlite3_finalize(st); return o.ToString();
    } finally { sqlite3_close(db); }
}
'@
    $cliente = '/storage/emulated/0/Android/data/com.informa.eqmmovel.cliente.a/files/Anexos'
    $padrao = '/storage/emulated/0/Android/data/com.informa.eqmmovel/files/Anexos'
    function Novo-Banco([string]$Nome, [string[]]$Caminhos) {
        $f = Join-Path $tmp $Nome
        [void][InForma.SqlDeTeste]::Rodar($f, 'CREATE TABLE ANEXO (CODG_ANEXO, CAMINHO_ARQUIVO)')
        foreach ($c in $Caminhos) { [void][InForma.SqlDeTeste]::Rodar($f, "INSERT INTO ANEXO VALUES (1, $(if ($c) { "'$c'" } else { 'NULL' }))") }
        $f
    }
    $ler = 'SELECT CAMINHO_ARQUIVO FROM ANEXO ORDER BY rowid'
    Caso 'carga de outro app passa a apontar para o de destino' {
        $f = Novo-Banco 'ação.db' "$cliente/foto ação.jpg", '/sdcard/Android/data/com.informa.eqmmovel.cliente.b/files/Anexos/sub/b.jpg'
        Espera ([InForma.BancoDaCarga]::AjustarCaminhos($f, (Get-PastaDeAnexosNoBanco 'com.informa.eqmmovel'))) 2
        Espera ([InForma.SqlDeTeste]::Rodar($f, $ler)) "$padrao/foto ação.jpg;$padrao/sub/b.jpg;"
    }
    Caso 'do app padrão para o de um cliente (um nome é o começo do outro)' {
        $f = Novo-Banco 'b.db' "$padrao/a.jpg"
        Espera ([InForma.BancoDaCarga]::AjustarCaminhos($f, (Get-PastaDeAnexosNoBanco 'com.informa.eqmmovel.cliente.a'))) 1
        Espera ([InForma.SqlDeTeste]::Rodar($f, $ler)) "$cliente/a.jpg;"
    }
    Caso 'o que já aponta para o app, está fora da pasta Anexos ou é nulo não muda' {
        $f = Novo-Banco 'c.db' "$padrao/a.jpg", '/sdcard/Android/data/com.informa.eqmmovel/files/Anexos/b.jpg', '/storage/emulated/0/DCIM/c.jpg', ''
        Espera ([InForma.BancoDaCarga]::AjustarCaminhos($f, $padrao)) 0
        Espera ([InForma.SqlDeTeste]::Rodar($f, $ler)) "$padrao/a.jpg;/sdcard/Android/data/com.informa.eqmmovel/files/Anexos/b.jpg;/storage/emulated/0/DCIM/c.jpg;NULL;"
    }
    Caso 'banco sem a tabela ANEXO não é erro; arquivo que não é banco é' {
        $f = Join-Path $tmp 'd.db'; [void][InForma.SqlDeTeste]::Rodar($f, 'CREATE TABLE OUTRA (A)')
        Espera ([InForma.BancoDaCarga]::AjustarCaminhos($f, $padrao)) 0
        $r = Join-Path $tmp 'ruim.db'; [IO.File]::WriteAllText($r, 'x' * 5000)
        $erro = ''; try { [void][InForma.BancoDaCarga]::AjustarCaminhos($r, $padrao) } catch { $erro = $_.Exception.GetBaseException().Message }
        if (-not $erro) { throw 'não acusou' }
    }

    Write-Host 'Apps instalados'
    Caso 'um app por cliente, com nome e versão' {
        $a = @(ConvertFrom-ListaDeApps "com.informa.eqmmovel versionName=2025.4.0.1`r`ncom.informa.eqmmovel.cliente.a versionName=4.0.0.1`n")
        Espera $a.Count 2
        Espera ($a.Nome -join ';') 'EqM Móvel;EqM Móvel CLIENTE A'
        Espera $a[0].Versao '2025.4.0.1'; Espera $a[1].Pacote 'com.informa.eqmmovel.cliente.a'
    }
    Caso 'nenhum app, ou só pacotes parecidos' {
        Espera @(ConvertFrom-ListaDeApps '').Count 0
        Espera @(ConvertFrom-ListaDeApps "com.informa.eqmmovelteste versionName=1`nadb.exe: no devices/emulators found").Count 0
    }
    Caso 'o que já existe na pasta do app' {
        $e = ConvertFrom-OQueExiste "BANCO`nANEXOS=8`n"; Espera "$($e.Banco) $($e.Anexos)" 'True 8'
        $e = ConvertFrom-OQueExiste "ANEXOS=0`n"; Espera "$($e.Banco) $($e.Anexos)" 'False 0'
    }

    Caso 'por que o .apk não instalou' {
        $m = Get-MotivoDaInstalacao 'adb.exe: failed to install C:\x\a.apk: Failure [INSTALL_PARSE_FAILED_NOT_APK: Failed to parse /data/app/base.apk]'
        if ($m -notmatch 'não é um \.apk válido' -or $m -notmatch 'INSTALL_PARSE_FAILED_NOT_APK' -or $m -match 'C:\\x') { throw $m }
        if ((Get-MotivoDaInstalacao 'adb.exe: no devices/emulators found') -notmatch 'recusou a instalação\.$') { throw 'sem código' }
    }

    Write-Host 'Comandos para o aparelho'
    Caso 'sem anexos na carga, os do aparelho não são apagados' {
        if ((Get-ComandoDaTroca 'com.informa.eqmmovel' $false) -match 'Anexos') { throw 'mexe nos anexos' }
        if ((Get-ComandoDaTroca 'com.informa.eqmmovel' $true) -notmatch 'rm -rf Anexos &&') { throw 'não troca os anexos' }
    }
    Caso 'nenhum comando tem aspas duplas (eles vão entre aspas para o adb)' {
        foreach ($c in $script:ComandoDosApps, (Get-ComandoDoQueExiste 'a.b'), (Get-ComandoDaTroca 'a.b' $true)) { if ($c.Contains('"')) { throw $c } }
    }
}
finally { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }

Write-Host ''
if ($script:Falhas) { Write-Host "$($script:Falhas) de $($script:Total) casos FALHARAM." -ForegroundColor Red; exit 1 }
Write-Host "Todos os $($script:Total) casos passaram." -ForegroundColor Green
exit 0
