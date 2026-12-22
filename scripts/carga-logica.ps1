# Lógica de "aplicar uma carga pronta" no EqM Móvel instalado no aparelho, sem janela nenhuma (as janelas estão no Carga.ps1).
#
# A carga é o banco do app (eqmmovel.db) e a pasta Anexos, e chega de um destes jeitos:
#   - o .zip de backup que o próprio EqM Móvel gera, com senha. O nome é eqmmovel_backup_<data>_<hora>_<origem>_<id do aparelho>.zip e a
#     senha é o último bloco;
#   - o .db solto, com ou sem a pasta Anexos.
# O destino é /sdcard/Android/data/<app>/files, a pasta externa do app, que o adb alcança sem root.

$script:NomeDoBanco = 'eqmmovel.db'
$script:PrefixoDoEqm = 'com.informa.eqmmovel'

# O zip vem com AES-256 (formato WinZip), que nem o Windows nem o .NET Framework abrem. Em vez de embutir um 7-Zip, o formato é lido aqui: a
# chave sai de PBKDF2-SHA1 (1000 voltas), os dados estão em AES-CTR (contador little-endian a partir de 1) e um HMAC-SHA1 de 10 bytes no fim
# de cada arquivo diz se ele chegou inteiro. C# 5: é o compilador que o PowerShell 5.1 tem.
if (-not ('InForma.ZipDaCarga' -as [type])) {
Add-Type -Language CSharp -TypeDefinition @'
using System;
using System.IO;
using System.IO.Compression;
using System.Security.Cryptography;
using System.Text;
using System.Threading.Tasks;

namespace InForma {
    public static class ZipDaCarga {
        // Entrega os bytes já decifrados de um trecho do arquivo, somando o HMAC do que leu (cifrado).
        class Decifrador : Stream {
            readonly Stream origem; readonly ICryptoTransform aes; readonly HMACSHA1 mac; long resta;
            readonly byte[] contador = new byte[16]; readonly byte[] mascara = new byte[16]; int usado = 16;
            public Decifrador(Stream origem, long tamanho, ICryptoTransform aes, HMACSHA1 mac) { this.origem = origem; this.resta = tamanho; this.aes = aes; this.mac = mac; }
            public override int Read(byte[] b, int inicio, int n) {
                n = (int)Math.Min(n, resta);
                if (n <= 0) return 0;
                n = origem.Read(b, inicio, n);
                if (n <= 0) throw new InvalidDataException("O arquivo .zip está incompleto.");
                resta -= n;
                mac.TransformBlock(b, inicio, n, null, 0);
                for (int i = 0; i < n; i++) {
                    if (usado == 16) {
                        for (int c = 0; c < 16 && ++contador[c] == 0; c++) { }
                        aes.TransformBlock(contador, 0, 16, mascara, 0); usado = 0;
                    }
                    b[inicio + i] ^= mascara[usado++];
                }
                return n;
            }
            public override bool CanRead { get { return true; } }
            public override bool CanSeek { get { return false; } }
            public override bool CanWrite { get { return false; } }
            public override long Length { get { throw new NotSupportedException(); } }
            public override long Position { get { throw new NotSupportedException(); } set { throw new NotSupportedException(); } }
            public override void Flush() { }
            public override long Seek(long o, SeekOrigin s) { throw new NotSupportedException(); }
            public override void SetLength(long v) { throw new NotSupportedException(); }
            public override void Write(byte[] b, int o, int n) { throw new NotSupportedException(); }
        }

        // Tira do zip só o que interessa (eqmmovel.db e Anexos/<arquivo>) para a pasta de destino. Roda fora da thread da janela.
        public static Task ExtrairAsync(string zip, string senha, string destino) { return Task.Factory.StartNew(delegate { Extrair(zip, senha, destino); }); }

        public static void Extrair(string zip, string senha, string destino) {
            using (FileStream f = new FileStream(zip, FileMode.Open, FileAccess.Read, FileShare.ReadWrite)) {
                // O índice do zip fica no fim. Sem ele o arquivo foi cortado no caminho (acontece com backup compartilhado pelo celular).
                int n = (int)Math.Min(f.Length, 65557);
                byte[] fim = new byte[n]; f.Position = f.Length - n; Ler(f, fim, n);
                int p = n - 22;
                while (p >= 0 && BitConverter.ToUInt32(fim, p) != 0x06054b50) p--;
                if (p < 0) throw new InvalidDataException("O arquivo .zip está cortado ou não é um .zip. Peça o arquivo de novo.");
                int entradas = BitConverter.ToUInt16(fim, p + 10);
                uint tamIndice = BitConverter.ToUInt32(fim, p + 12), posIndice = BitConverter.ToUInt32(fim, p + 16);
                if (entradas == 0xFFFF || posIndice == 0xFFFFFFFF) throw new InvalidDataException("O arquivo .zip é grande demais (formato zip64).");
                if ((long)posIndice + tamIndice > f.Length) throw new InvalidDataException("O arquivo .zip está danificado.");
                byte[] ind = new byte[tamIndice]; f.Position = posIndice; Ler(f, ind, ind.Length);

                int q = 0;
                for (int i = 0; i < entradas; i++) {
                    if (q + 46 > ind.Length || BitConverter.ToUInt32(ind, q) != 0x02014b50) throw new InvalidDataException("O arquivo .zip está danificado.");
                    int flags = BitConverter.ToUInt16(ind, q + 8), metodo = BitConverter.ToUInt16(ind, q + 10);
                    long comprimido = BitConverter.ToUInt32(ind, q + 20), original = BitConverter.ToUInt32(ind, q + 24), pos = BitConverter.ToUInt32(ind, q + 42);
                    int tNome = BitConverter.ToUInt16(ind, q + 28), tExtra = BitConverter.ToUInt16(ind, q + 30), tCom = BitConverter.ToUInt16(ind, q + 32);
                    string nome = ((flags & 0x800) != 0 ? Encoding.UTF8 : Encoding.GetEncoding(System.Globalization.CultureInfo.CurrentCulture.TextInfo.OEMCodePage)).GetString(ind, q + 46, tNome).Replace('\\', '/');
                    int extra = q + 46 + tNome, fimExtra = extra + tExtra;
                    q = fimExtra + tCom;

                    string saida = Destino(nome, destino);
                    if (saida == null) continue;
                    int forca = 0;
                    if (metodo == 99) {
                        while (extra + 4 <= fimExtra) {
                            int id = BitConverter.ToUInt16(ind, extra), t = BitConverter.ToUInt16(ind, extra + 2);
                            if (id == 0x9901 && t >= 7) { forca = ind[extra + 8]; metodo = BitConverter.ToUInt16(ind, extra + 9); break; }
                            extra += 4 + t;
                        }
                        if (forca < 1 || forca > 3) throw new InvalidDataException("O arquivo .zip está danificado.");
                    }
                    else if ((flags & 1) != 0) throw new InvalidDataException("O arquivo .zip usa um tipo de senha que o emulador não conhece. Use o backup gerado pelo próprio EqM Móvel.");
                    if (metodo != 0 && metodo != 8) throw new InvalidDataException("O arquivo .zip usa uma compactação que o emulador não conhece.");

                    byte[] local = new byte[30]; f.Position = pos; Ler(f, local, 30);
                    f.Position = pos + 30 + BitConverter.ToUInt16(local, 26) + BitConverter.ToUInt16(local, 28);
                    Directory.CreateDirectory(Path.GetDirectoryName(saida));
                    using (FileStream o = new FileStream(saida, FileMode.Create, FileAccess.Write)) {
                        if (forca > 0) ExtrairAes(f, comprimido, metodo, forca, senha, o); else Copiar(new Trecho(f, comprimido), metodo, o);
                        if (o.Length != original) throw new InvalidDataException("O arquivo .zip está danificado: " + Path.GetFileName(saida) + " veio incompleto.");
                    }
                }
            }
        }

        // Só o banco e os arquivos direto dentro de Anexos. Nome com caminho no meio não passa: nada pode sair da pasta de destino.
        static string Destino(string nome, string destino) {
            if (nome.Equals("eqmmovel.db", StringComparison.OrdinalIgnoreCase)) return Path.Combine(destino, "eqmmovel.db");
            if (!nome.StartsWith("Anexos/", StringComparison.OrdinalIgnoreCase)) return null;
            string arq = nome.Substring(7);
            if (arq.Length == 0 || arq == ".." || arq == "." || arq.IndexOfAny(Path.GetInvalidFileNameChars()) >= 0) return null;
            return Path.Combine(destino, "Anexos", arq);
        }

        static void ExtrairAes(Stream f, long comprimido, int metodo, int forca, string senha, Stream o) {
            int tSal = 4 + 4 * forca, tChave = 8 + 8 * forca;
            byte[] sal = new byte[tSal], confere = new byte[2], macLido = new byte[10];
            Ler(f, sal, tSal); Ler(f, confere, 2);
            byte[] k;
            using (Rfc2898DeriveBytes kdf = new Rfc2898DeriveBytes(Encoding.UTF8.GetBytes(senha), sal, 1000)) k = kdf.GetBytes(2 * tChave + 2);
            if (k[2 * tChave] != confere[0] || k[2 * tChave + 1] != confere[1]) throw new UnauthorizedAccessException("A senha não confere.");
            byte[] chave = new byte[tChave], chaveMac = new byte[tChave];
            Array.Copy(k, 0, chave, 0, tChave); Array.Copy(k, tChave, chaveMac, 0, tChave);
            using (Aes aes = Aes.Create()) {
                aes.Mode = CipherMode.ECB; aes.Padding = PaddingMode.None; aes.Key = chave;
                using (ICryptoTransform cifra = aes.CreateEncryptor()) using (HMACSHA1 mac = new HMACSHA1(chaveMac)) {
                    Decifrador d = new Decifrador(f, comprimido - tSal - 12, cifra, mac);
                    Copiar(d, metodo, o);
                    byte[] sobra = new byte[4096]; while (d.Read(sobra, 0, sobra.Length) > 0) { }      // o HMAC cobre tudo, até o que o deflate não precisou ler
                    mac.TransformFinalBlock(sobra, 0, 0); Ler(f, macLido, 10);
                    for (int i = 0; i < 10; i++) if (mac.Hash[i] != macLido[i]) throw new InvalidDataException("O arquivo .zip está danificado.");
                }
            }
        }

        static void Copiar(Stream dados, int metodo, Stream o) {
            if (metodo == 0) dados.CopyTo(o); else using (DeflateStream z = new DeflateStream(dados, CompressionMode.Decompress, true)) z.CopyTo(o);
        }
        static void Ler(Stream s, byte[] b, int n) {
            int lido = 0;
            while (lido < n) { int r = s.Read(b, lido, n - lido); if (r <= 0) throw new InvalidDataException("O arquivo .zip está incompleto."); lido += r; }
        }
        // Um trecho do arquivo sem senha (zip refeito à mão).
        class Trecho : Stream {
            readonly Stream s; long resta;
            public Trecho(Stream s, long n) { this.s = s; resta = n; }
            public override int Read(byte[] b, int i, int n) { n = (int)Math.Min(n, resta); if (n <= 0) return 0; n = s.Read(b, i, n); resta -= n; return n; }
            public override bool CanRead { get { return true; } }
            public override bool CanSeek { get { return false; } }
            public override bool CanWrite { get { return false; } }
            public override long Length { get { throw new NotSupportedException(); } }
            public override long Position { get { throw new NotSupportedException(); } set { throw new NotSupportedException(); } }
            public override void Flush() { }
            public override long Seek(long o, SeekOrigin x) { throw new NotSupportedException(); }
            public override void SetLength(long v) { throw new NotSupportedException(); }
            public override void Write(byte[] b, int o, int n) { throw new NotSupportedException(); }
        }
    }
}
'@
}

# A senha do backup: o último bloco do nome. O navegador e o Teams acrescentam " (1)" quando o arquivo já existe na pasta: não faz parte dela.
function Get-SenhaDoBackup([string]$Arquivo) {
    $nome = [IO.Path]::GetFileNameWithoutExtension($Arquivo) -replace '\s*\(\d+\)$', ''
    if ($nome -match '_([^_\s]+)$') { $Matches[1] } else { '' }
}

# Todo arquivo do SQLite começa com este texto. Evita levar para o app um arquivo que só tem o nome de banco.
function Test-BancoSqlite([string]$Arquivo) {
    $b = New-Object byte[] 16
    $fs = New-Object IO.FileStream($Arquivo, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
    try { $n = $fs.Read($b, 0, 16) } finally { $fs.Dispose() }
    $n -eq 16 -and [Text.Encoding]::ASCII.GetString($b) -eq "SQLite format 3`0"
}

# Os EqM Móvel instalados: um app por cliente (com.informa.eqmmovel, com.informa.eqmmovel.<cliente>). O comando devolve uma linha por app,
# "<pacote> versionName=<versão>"; a leitura fica separada para ter teste.
$script:ComandoDosApps = "for p in `$(pm list packages $script:PrefixoDoEqm | cut -d: -f2); do echo `$p `$(dumpsys package `$p | grep -m1 versionName=); done"
function ConvertFrom-ListaDeApps([string]$Saida) {
    foreach ($linha in ($Saida -split '\r?\n')) {
        if ($linha -match '^\s*(com\.informa\.eqmmovel((?:\.[A-Za-z0-9_]+)*))(?:\s+versionName=(\S+))?\s*$') {
            $sufixo = ($Matches[2] -replace '\.', ' ').Trim().ToUpper()
            [pscustomobject]@{ Pacote = $Matches[1]; Versao = [string]$Matches[3]; Nome = $(if ($sufixo) { "EqM Móvel $sufixo" } else { 'EqM Móvel' }) }
        }
    }
}

# O que dizer quando o "adb install" não deu certo. O código do Android (INSTALL_...) vai junto, para o suporte.
function Get-MotivoDaInstalacao([string]$Saida) {
    $codigo = $(if ($Saida -match '(INSTALL_[A-Z_]+)') { $Matches[1] } else { '' })
    $motivo = switch -Regex ($codigo) {
        'PARSE_FAILED|INVALID_APK'  { 'O arquivo escolhido não é um .apk válido, ou está incompleto.'; break }
        'INSUFFICIENT_STORAGE'      { 'Não há espaço livre no aparelho.'; break }
        'OLDER_SDK|DEPRECATED_SDK'  { 'Este .apk não serve para a versão do Android deste aparelho.'; break }
        'NO_MATCHING_ABIS'          { 'Este .apk não serve para o processador do emulador.'; break }
        default                     { 'O Android recusou a instalação.' }
    }
    "Não consegui instalar o app.`n`n$motivo$(if ($codigo) { "`n($codigo)" })"
}

function Get-PastaDoApp([string]$Pacote) { "/sdcard/Android/data/$Pacote/files" }

# A carga que já existe na pasta do app: @{ Banco; Anexos (quantos) }.
function Get-ComandoDoQueExiste([string]$Pacote) {
    $d = Get-PastaDoApp $Pacote
    "[ -f $d/$script:NomeDoBanco ] && echo BANCO; echo ANEXOS=`$(ls $d/Anexos 2>/dev/null | wc -l)"
}
function ConvertFrom-OQueExiste([string]$Saida) {
    @{ Banco = $Saida -match '(?m)^BANCO\s*$'; Anexos = $(if ($Saida -match 'ANEXOS=\s*(\d+)') { [int]$Matches[1] } else { 0 }) }
}

# O banco guarda o caminho completo de cada anexo, com o nome do app em que ele foi criado (.../Android/data/<app>/files/Anexos/<arquivo>). Numa
# carga que veio do app de outro cliente o EqM Móvel procuraria as fotos na pasta errada; aqui o caminho passa a ser o do app de destino. Só muda
# o que aponta para outro app. Devolve quantos caminhos mudou. MEXE no arquivo dado: passe sempre uma cópia da carga, nunca o original.
# O SQLite usado é o que vem no Windows 10 e 11 (winsqlite3.dll); não vai nada a mais no pacote.
if (-not ('InForma.BancoDaCarga' -as [type])) {
Add-Type -Language CSharp -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Text;

namespace InForma {
    public static class BancoDaCarga {
        const string D = "winsqlite3.dll";
        [DllImport(D)] static extern int sqlite3_open_v2(byte[] arquivo, out IntPtr db, int modo, IntPtr vfs);
        [DllImport(D)] static extern int sqlite3_close(IntPtr db);
        [DllImport(D)] static extern int sqlite3_prepare_v2(IntPtr db, byte[] sql, int n, out IntPtr st, IntPtr resto);
        [DllImport(D)] static extern int sqlite3_bind_text(IntPtr st, int i, byte[] texto, int n, IntPtr descarte);
        [DllImport(D)] static extern int sqlite3_step(IntPtr st);
        [DllImport(D)] static extern int sqlite3_finalize(IntPtr st);
        [DllImport(D)] static extern int sqlite3_changes(IntPtr db);
        [DllImport(D)] static extern IntPtr sqlite3_errmsg16(IntPtr db);
        static byte[] Utf8(string s) { return Encoding.UTF8.GetBytes(s + "\0"); }

        static int Executar(IntPtr db, string sql, string p1) {
            IntPtr st;
            if (sqlite3_prepare_v2(db, Utf8(sql), -1, out st, IntPtr.Zero) != 0) throw new Exception(Marshal.PtrToStringUni(sqlite3_errmsg16(db)));
            try {
                if (p1 != null) sqlite3_bind_text(st, 1, Utf8(p1), -1, new IntPtr(-1));      // -1 = o SQLite faz a cópia dele
                int r = sqlite3_step(st);
                if (r != 100 && r != 101) throw new Exception(Marshal.PtrToStringUni(sqlite3_errmsg16(db)));
                return r;
            } finally { sqlite3_finalize(st); }
        }

        public static int AjustarCaminhos(string banco, string pastaDeAnexos) {
            IntPtr db;
            int aberto = sqlite3_open_v2(Utf8(banco), out db, 2, IntPtr.Zero);               // 2 = leitura e escrita, sem criar
            try {
                if (aberto != 0) throw new Exception("não abriu o banco (" + aberto + ")");
                if (Executar(db, "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'ANEXO' COLLATE NOCASE", null) != 100) return 0;
                const string meio = "'/files/Anexos/'";
                Executar(db, "UPDATE ANEXO SET CAMINHO_ARQUIVO = ?1 || substr(CAMINHO_ARQUIVO, instr(CAMINHO_ARQUIVO, " + meio + ") + 13) " +
                             "WHERE instr(CAMINHO_ARQUIVO, " + meio + ") > 0 AND instr(CAMINHO_ARQUIVO, substr(?1, instr(?1, '/Android/data/')) || '/') = 0", pastaDeAnexos);
                return sqlite3_changes(db);
            } finally { sqlite3_close(db); }
        }
    }
}
'@
}
# A pasta Anexos como o próprio app a escreve no banco (/storage/emulated/0 é o mesmo lugar que /sdcard).
function Get-PastaDeAnexosNoBanco([string]$Pacote) { "/storage/emulated/0/Android/data/$Pacote/files/Anexos" }

# Troca a carga atual pela nova, que já está inteira em .carga-nova, na mesma pasta: daqui em diante só há apagar e renomear, então não existe
# um meio do caminho em que o app fique com um banco pela metade. Os -wal, -shm e -journal são do banco antigo: ao lado do novo o corromperiam.
# Sem Anexos na carga nova, os do aparelho ficam como estão.
#
# O chmod garante que o app consiga GRAVAR: o que o adb põe na pasta pertence ao usuário "shell", e não ao app. Inclui a própria pasta, que é do
# "shell" quando o app nunca tinha sido aberto (o "|| true" é para quando ela é do app, e o chmod dela é recusado sem fazer falta).
function Get-ComandoDaTroca([string]$Pacote, [bool]$ComAnexos) {
    $d = Get-PastaDoApp $Pacote; $b = $script:NomeDoBanco
    $anexos = $(if ($ComAnexos) { 'rm -rf Anexos && ' } else { '' })
    "cd $d && { chmod a+rwx . 2>/dev/null || true; } && chmod -R a+rwX .carga-nova && ${anexos}rm -f $b $b-wal $b-shm $b-journal && mv .carga-nova/* . && rm -rf .carga-nova && echo CARGA_OK"
}
