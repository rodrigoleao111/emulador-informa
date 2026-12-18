; Instalador do Emulador In Forma (Inno Setup 6). Compile com build.ps1.
;
; A instalação em si (download, SDK, AVDs) roda no Instalar.ps1, SEM janela. O script escreve o progresso em
; {app}\logs\progresso.txt e o desfecho em {app}\logs\resultado.txt; o código abaixo lê esses arquivos e desenha
; a barra e os textos no próprio assistente.
;
; Para testar a tela sem baixar nada:  Instalar-Emulador-InForma-<versão>.exe /SIMULAR=OK    (ou ERRO, ou ACEL)
#ifndef AppVersao
  #define AppVersao "1.0.0"
#endif
; Estes dois valores só mudam em builds de teste (ver build.ps1 -Teste), para o teste não mexer na instalação real.
#ifndef AppGuid
  #define AppGuid "{{7D3B9C41-5E2A-4F6B-9A10-3C8E52D7B614}"
#endif
#ifndef GrupoMenu
  #define GrupoMenu "In Forma"
#endif
#define AppNome "Emulador In Forma"
#define PS "{sys}\WindowsPowerShell\v1.0\powershell.exe"
#define PSArgs "-NoProfile -ExecutionPolicy Bypass"

[Setup]
AppId={#AppGuid}
AppName={#AppNome}
AppVersion={#AppVersao}
AppPublisher=In Forma
DefaultDirName={localappdata}\InForma\Emulador
DefaultGroupName={#GrupoMenu}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
LicenseFile=..\recursos\licenca.txt
OutputDir=..\dist
OutputBaseFilename=Instalar-Emulador-InForma-{#AppVersao}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
UninstallDisplayName={#AppNome}
CloseApplications=no
SetupIconFile=..\recursos\icones\tablet.ico
UninstallDisplayIcon={app}\icones\tablet.ico

[Languages]
Name: "ptbr"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"

[Tasks]
Name: "desktopicon"; Description: "Criar atalhos na Área de Trabalho"; Flags: unchecked

[Files]
Source: "..\scripts\*.ps1"; DestDir: "{app}\scripts"; Flags: ignoreversion
Source: "..\scripts\*.cmd"; DestDir: "{app}\scripts"; Flags: ignoreversion
Source: "..\recursos\icones\*.ico"; DestDir: "{app}\icones"; Flags: ignoreversion

[Icons]
Name: "{group}\Emulador In Forma - Tablet"; Filename: "{#PS}"; Parameters: "{#PSArgs} -WindowStyle Hidden -File ""{app}\scripts\Iniciar.ps1"" -Perfil Tablet"; IconFilename: "{app}\icones\tablet.ico"; Flags: runminimized
Name: "{group}\Emulador In Forma - Celular"; Filename: "{#PS}"; Parameters: "{#PSArgs} -WindowStyle Hidden -File ""{app}\scripts\Iniciar.ps1"" -Perfil Celular"; IconFilename: "{app}\icones\celular.ico"; Flags: runminimized
Name: "{group}\Emulador In Forma - Modo compatibilidade (sem placa de video)"; Filename: "{#PS}"; Parameters: "{#PSArgs} -WindowStyle Hidden -File ""{app}\scripts\Iniciar.ps1"" -Perfil Tablet -Compatibilidade"; IconFilename: "{app}\icones\tablet.ico"; Flags: runminimized
Name: "{group}\Emulador In Forma - Restaurar tablet ao estado de fabrica"; Filename: "{#PS}"; Parameters: "{#PSArgs} -WindowStyle Hidden -File ""{app}\scripts\Iniciar.ps1"" -Perfil Tablet -Restaurar"; IconFilename: "{app}\icones\tablet.ico"; Flags: runminimized
Name: "{group}\Emulador In Forma - Restaurar celular ao estado de fabrica"; Filename: "{#PS}"; Parameters: "{#PSArgs} -WindowStyle Hidden -File ""{app}\scripts\Iniciar.ps1"" -Perfil Celular -Restaurar"; IconFilename: "{app}\icones\celular.ico"; Flags: runminimized
; "Reparar" roda no console de propósito: é o caminho de quem já está com problema e precisa ver o que acontece.
Name: "{group}\Reparar instalacao do Emulador In Forma"; Filename: "{#PS}"; Parameters: "{#PSArgs} -File ""{app}\scripts\Instalar.ps1"" -Pasta ""{app}"" -AceitouLicencas -Forcar"
Name: "{group}\Verificar atualizacoes do Emulador In Forma"; Filename: "{#PS}"; Parameters: "{#PSArgs} -WindowStyle Hidden -File ""{app}\scripts\Atualizar.ps1"""; IconFilename: "{app}\icones\tablet.ico"; Flags: runminimized
Name: "{autodesktop}\Emulador In Forma - Tablet"; Filename: "{#PS}"; Parameters: "{#PSArgs} -WindowStyle Hidden -File ""{app}\scripts\Iniciar.ps1"" -Perfil Tablet"; IconFilename: "{app}\icones\tablet.ico"; Flags: runminimized; Tasks: desktopicon
Name: "{autodesktop}\Emulador In Forma - Celular"; Filename: "{#PS}"; Parameters: "{#PSArgs} -WindowStyle Hidden -File ""{app}\scripts\Iniciar.ps1"" -Perfil Celular"; IconFilename: "{app}\icones\celular.ico"; Flags: runminimized; Tasks: desktopicon

[Run]
; Só aparece quando a atualização automática (Iniciar.ps1 / Atualizar.ps1) chamou o instalador com /ABRIR=Tablet|Celular.
Filename: "{#PS}"; Parameters: "{#PSArgs} -WindowStyle Hidden -File ""{app}\scripts\Iniciar.ps1"" -Perfil {param:ABRIR|Tablet}"; Description: "Abrir o emulador agora"; Flags: postinstall nowait runhidden skipifsilent; Check: OfereceAbrir

[UninstallRun]
Filename: "{#PS}"; Parameters: "{#PSArgs} -File ""{app}\scripts\Desinstalar.ps1"" -Pasta ""{app}"""; Flags: runhidden waituntilterminated; RunOnceId: "EncerraEmulador"

[UninstallDelete]
; Tudo que o Instalar.ps1 cria (SDK, aparelhos, logs) mora dentro de {app}.
Type: filesandordirs; Name: "{app}"

[Code]
var
  ArqStatus, ArqResultado: String;
  InstalacaoFalhou: Boolean;
  MensagemFalha, UltimaLinha: String;

{ Lê logs\progresso.txt e move a barra e os textos do assistente. }
procedure AtualizarTela;
var
  L: TStringList;
  Linha: String;
  P, Pct: Integer;
begin
  L := TStringList.Create;
  try
    try
      L.LoadFromFile(ArqStatus);
      if L.Count > 0 then
      begin
        Linha := L[0];
        if Linha <> UltimaLinha then
        begin
          UltimaLinha := Linha;
          Log('Progresso: ' + Linha);   { aparece no log quando o instalador roda com /LOG=arquivo }
        end;
        P := Pos('|', Linha);
        if P > 1 then
        begin
          Pct := StrToIntDef(Copy(Linha, 1, P - 1), -1);
          if Pct >= 0 then
            WizardForm.ProgressGauge.Position := Pct;
          WizardForm.StatusLabel.Caption := Copy(Linha, P + 1, MaxInt);
        end;
        if L.Count > 1 then
          WizardForm.FilenameLabel.Caption := L[1];
      end;
    except
      { o script pode estar trocando o arquivo neste instante; a próxima volta do laço lê de novo }
    end;
  finally
    L.Free;
  end;
end;

{ Lê logs\resultado.txt (linha 1 = OK|ACEL|ERRO, linha 2 = mensagem, demais = avisos) e reage. }
procedure TratarResultado(const App: String);
var
  R: TStringList;
  Codigo, Msg, Avisos, PowerShell: String;
  I, Rc: Integer;
begin
  Codigo := 'ERRO';
  Msg := 'Não consegui ler o resultado da instalação.';
  Avisos := '';
  R := TStringList.Create;
  try
    try
      R.LoadFromFile(ArqResultado);
      if R.Count > 0 then Codigo := Trim(R[0]);
      Msg := '';
      if R.Count > 1 then Msg := Trim(R[1]);
      for I := 2 to R.Count - 1 do
        if Trim(R[I]) <> '' then
          Avisos := Avisos + #13#10 + '- ' + Trim(R[I]);
    except
      Codigo := 'ERRO';
    end;
  finally
    R.Free;
  end;

  if Codigo = 'ERRO' then
  begin
    InstalacaoFalhou := True;
    MensagemFalha := Msg;
    SuppressibleMsgBox('Não foi possível concluir a instalação do emulador:' + #13#10#13#10 + Msg + #13#10#13#10 +
           'Os registros estão em: ' + App + '\logs', mbError, MB_OK, IDOK);
    Exit;
  end;

  if Codigo = 'ACEL' then
  begin
    if SuppressibleMsgBox('O emulador foi instalado, mas a aceleração por hardware do Windows (Plataforma de Hipervisor) não está ativa, e sem ela o emulador não abre.' + #13#10#13#10 +
              'Ativar agora? O Windows vai pedir permissão de administrador e depois será preciso reiniciar o computador.', mbConfirmation, MB_YESNO, IDNO) = IDYES then
    begin
      PowerShell := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
      Rc := 1;
      ShellExec('runas', PowerShell,
                '-NoProfile -ExecutionPolicy Bypass -File "' + App + '\scripts\AtivarVirtualizacao.ps1"',
                '', SW_HIDE, ewWaitUntilTerminated, Rc);
      if Rc = 0 then
        SuppressibleMsgBox('Recurso ativado. REINICIE o computador antes de abrir o emulador.', mbInformation, MB_OK, IDOK)
      else
        SuppressibleMsgBox('Não consegui ativar o recurso. Peça ao TI para habilitar "Plataforma de Hipervisor do Windows" e a virtualização na BIOS.', mbError, MB_OK, IDOK);
    end
    else
      SuppressibleMsgBox('Sem a aceleração o emulador não abre. Ative "Plataforma de Hipervisor do Windows" nos Recursos do Windows e reinicie o computador.', mbInformation, MB_OK, IDOK);
  end;

  if Avisos <> '' then
    SuppressibleMsgBox('Instalação concluída, com avisos:' + Avisos, mbInformation, MB_OK, IDOK);
end;

{ Relógio do Windows: chama TempoPassou a cada 250 ms, no mesmo padrão do exemplo oficial CodeDll.iss do Inno Setup. }
function SetTimer(hWnd, nIDEvent, uElapse, lpTimerFunc: Longword): Longword;
external 'SetTimer@user32.dll stdcall';

function KillTimer(hWnd, nIDEvent: Longword): Bool;
external 'KillTimer@user32.dll stdcall';

procedure TempoPassou(Arg1, Arg2, Arg3, Arg4: Longword);
begin
  if WizardForm <> nil then
    AtualizarTela;
end;

var
  CliqueId: Longword;

{ Dado um instante depois de a página "Pronto pra instalar" aparecer: clicar em "Instalar" dentro do próprio CurPageChanged
  não faz nada (o assistente ainda está montando a página). }
procedure CliqueAutomatico(Arg1, Arg2, Arg3, Arg4: Longword);
begin
  KillTimer(0, CliqueId);
  if (WizardForm <> nil) and (WizardForm.CurPageID = wpReady) then
    WizardForm.NextButton.OnClick(WizardForm.NextButton);
end;

procedure ExecutarInstalacao;
var
  App, Cmd, Sim: String;
  Rc: Integer;
  RelogioId: Longword;
  Iniciou: Boolean;
begin
  App := ExpandConstant('{app}');
  ArqStatus := App + '\logs\progresso.txt';
  ArqResultado := App + '\logs\resultado.txt';
  ForceDirectories(App + '\logs');
  DeleteFile(ArqStatus);
  DeleteFile(ArqResultado);

  Sim := ExpandConstant('{param:SIMULAR|}');
  if (Sim <> 'OK') and (Sim <> 'ERRO') and (Sim <> 'ACEL') then
    Sim := '';

  WizardForm.ProgressGauge.Min := 0;
  WizardForm.ProgressGauge.Max := 100;
  WizardForm.ProgressGauge.Position := 0;
  WizardForm.StatusLabel.Caption := 'Iniciando a instalação do emulador...';
  WizardForm.FilenameLabel.Caption := '';

  Cmd := App + '\scripts\Instalar-Oculto.cmd';

  { O script roda sem janela. Enquanto o Exec espera (o Setup continua tratando mensagens, então a janela não congela),
    um relógio lê o progresso do script a cada 250 ms e move a barra. }
  RelogioId := SetTimer(0, 0, 250, CreateCallback(@TempoPassou));
  try
    Iniciou := Exec(ExpandConstant('{cmd}'), '/C ""' + Cmd + '" "' + App + '" ' + Sim + '"', '', SW_HIDE, ewWaitUntilTerminated, Rc);
  finally
    if RelogioId <> 0 then
      KillTimer(0, RelogioId);
  end;

  if not Iniciou then
  begin
    InstalacaoFalhou := True;
    MensagemFalha := 'Não consegui iniciar o script de instalação.';
    SuppressibleMsgBox(MensagemFalha, mbError, MB_OK, IDOK);
    Exit;
  end;

  AtualizarTela;
  WizardForm.ProgressGauge.Position := WizardForm.ProgressGauge.Max;
  WizardForm.FilenameLabel.Caption := '';

  TratarResultado(App);
end;

{ Atualização automática: o instalador novo é chamado com /ATUALIZACAO=1 por quem já tem o emulador instalado. As perguntas
  da primeira instalação (licença, pasta, atalhos, "pronto para instalar") já foram respondidas e a pasta vem em /DIR. }
function ShouldSkipPage(PageID: Integer): Boolean;
begin
  Result := False;
  if ExpandConstant('{param:ATUALIZACAO|0}') = '1' then
    Result := (PageID = wpLicense) or (PageID = wpSelectDir) or (PageID = wpSelectTasks) or
              (PageID = wpSelectProgramGroup) or (PageID = wpReady);
end;

{ Só aceita exatamente Tablet ou Celular: o valor vai parar na linha de comando do PowerShell. }
function OfereceAbrir: Boolean;
var
  Perfil: String;
begin
  Perfil := ExpandConstant('{param:ABRIR|}');
  Result := ((Perfil = 'Tablet') or (Perfil = 'Celular')) and not InstalacaoFalhou;
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then
    ExecutarInstalacao;
end;

procedure CurPageChanged(CurPageID: Integer);
begin
  { O Inno não deixa pular a página "Pronto pra instalar" (ShouldSkipPage não vale para ela): numa atualização o clique em
    "Instalar" é dado pelo próprio assistente, e o usuário vê direto a barra de progresso. }
  if (CurPageID = wpReady) and (ExpandConstant('{param:ATUALIZACAO|0}') = '1') then
    CliqueId := SetTimer(0, 0, 300, CreateCallback(@CliqueAutomatico));
  if (CurPageID = wpFinished) and InstalacaoFalhou then
  begin
    WizardForm.FinishedHeadingLabel.Caption := 'A instalação não foi concluída';
    WizardForm.FinishedLabel.Caption := MensagemFalha + #13#10#13#10 +
      'Feche este assistente e execute o instalador de novo: o que já foi baixado é aproveitado.';
  end;
end;
