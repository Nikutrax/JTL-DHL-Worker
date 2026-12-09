; SPDX-License-Identifier: GPL-3.0-only
; Inno Setup 6.3+ development bootstrapper. All persistent installation is
; performed by the existing manifest-managed PowerShell installer.
#ifndef PayloadDir
  #error PayloadDir must be defined by Build-WindowsSetup.ps1
#endif

[Setup]
AppId=JTL-Shipping-Worker-Dev-Setup
AppName=JTL Shipping Worker
AppVersion=1.19-dev
AppPublisher=NikuTRAX Community
VersionInfoVersion=1.19.0.0
VersionInfoDescription=JTL Shipping Worker Entwicklungs-Setup
CreateAppDir=no
Uninstallable=no
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
DisableStartupPrompt=yes
DisableWelcomePage=no
DisableFinishedPage=yes
DisableProgramGroupPage=yes
CloseApplications=no
RestartApplications=no
OutputBaseFilename=JTL-Shipping-Worker-v1.19-dev-Setup
SetupIconFile={#PayloadDir}\ShippingWorker.ico
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
SetupLogging=yes

[Languages]
Name: "german"; MessagesFile: "compiler:Languages\German.isl"

[Files]
Source: "{#PayloadDir}\*"; DestDir: "{tmp}\payload"; Flags: recursesubdirs createallsubdirs ignoreversion deleteafterinstall

[Messages]
WizardReady=Einrichtungsassistent starten
ReadyLabel1=Das Setup entpackt die Programmdateien temporär und öffnet den Einrichtungsassistenten.
ReadyLabel2a=Vorhandene Installationen, Aufgaben und Versanddaten werden nicht automatisch verändert.
ReadyLabel2b=Klicken Sie auf „Assistent starten“, um die Einrichtung zu öffnen.
ButtonInstall=Assistent starten

[Code]
var
  SmokeMode: Boolean;
  SetupResult: Integer;

function InitializeSetup(): Boolean;
var
  I: Integer;
  SilentMode: Boolean;
begin
  SmokeMode := False;
  SilentMode := False;
  SetupResult := 0;
  for I := 1 to ParamCount do
  begin
    if Uppercase(ParamStr(I)) = '/SMOKETEST' then SmokeMode := True;
    if (Uppercase(ParamStr(I)) = '/SILENT') or
       (Uppercase(ParamStr(I)) = '/VERYSILENT') then SilentMode := True;
  end;
  { No unattended configuration or shipping activation. }
  Result := not SilentMode or SmokeMode;
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  Args, Payload: String;
  ExitCode: Integer;
begin
  if CurStep <> ssPostInstall then Exit;
  if WizardSilent and not SmokeMode then
  begin
    SetupResult := 42;
    Exit;
  end;
  Payload := ExpandConstant('{tmp}\payload');
  Args := '-NoProfile -NonInteractive -ExecutionPolicy Bypass -STA -File "' +
          Payload + '\Invoke-WindowsSetup.ps1"';
  if SmokeMode then Args := Args + ' -SmokeTest';
  if not WizardSilent then WizardForm.Hide;
  if not Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
              Args, Payload, SW_HIDE, ewWaitUntilTerminated, ExitCode) then
  begin
    Log('Setup assistant could not start: ' + IntToStr(ExitCode));
    SetupResult := 42;
  end
  else if ExitCode <> 0 then
  begin
    Log('Setup assistant failed: ' + IntToStr(ExitCode));
    SetupResult := 43;
  end;
  if not WizardSilent then
  begin
    WizardForm.Show;
    if SetupResult <> 0 then
      MsgBox('Der Assistent konnte nicht ausgeführt werden. Setup-Protokoll prüfen.', mbError, MB_OK);
  end;
end;

function GetCustomSetupExitCode(): Integer;
begin
  Result := SetupResult;
end;
