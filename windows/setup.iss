[Setup]
AppId={{6E1C3B52-0D0B-4B0E-9C0B-7A4E2F5D8A31}
AppName=leshy
AppVersion={#Version}
AppVerName=leshy {#Version}
AppPublisher=mikegsaunders
AppPublisherURL=https://github.com/mikegsaunders/leshy
AppSupportURL=https://github.com/mikegsaunders/leshy/issues
VersionInfoVersion={#Version}
DefaultDirName={localappdata}\Programs\leshy
PrivilegesRequired=lowest
ArchitecturesAllowed=x64os
ArchitecturesInstallIn64BitMode=x64os
MinVersion=10.0.17763
DisableDirPage=yes
DisableProgramGroupPage=yes
UsePreviousAppDir=no
CloseApplications=no
ChangesEnvironment=yes
WizardStyle=modern
SetupIconFile={#From}\leshy.ico
UninstallDisplayIcon={app}\leshy.exe
UninstallDisplayName=leshy
OutputDir={#Out}
OutputBaseFilename=leshy-setup-x86_64
Compression=lzma2
SolidCompression=yes

[Messages]
ConfirmUninstall=This removes %1 and ends every shell it holds. Your settings stay. Go ahead?

[Files]
Source: "{#From}\leshy.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#From}\leshy-start.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#From}\vcruntime140.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#From}\licences\*"; DestDir: "{app}\licences"; Flags: ignoreversion
Source: "{#From}\SKILL.md"; DestDir: "{%USERPROFILE}\.claude\skills\leshy"; Flags: ignoreversion; Check: UsesClaude

[Icons]
Name: "{userprograms}\leshy"; Filename: "{app}\leshy-start.exe"; IconFilename: "{app}\leshy.exe"; Comment: "A terminal"; AppUserModelID: "leshy"

[Run]
Filename: "{app}\leshy-start.exe"; Description: "Open leshy"; Flags: postinstall nowait skipifsilent

[Code]
const
  Avx2 = 40;

var
  Folder, Stamp: String;

function ProcessorHas(Feature: Cardinal): LongBool;
external 'IsProcessorFeaturePresent@kernel32.dll stdcall';

function SetVariable(Name, Value: String): LongBool;
external 'SetEnvironmentVariableW@kernel32.dll stdcall';

function UsesClaude: Boolean;
begin
  Result := DirExists(ExpandConstant('{%USERPROFILE}\.claude'));
end;

function InitializeSetup: Boolean;
begin
  Result := ProcessorHas(Avx2);
  if not Result then
    SuppressibleMsgBox('This processor is too old for leshy, as it has no AVX2.', mbCriticalError, MB_OK, IDOK);
end;

function ProgramName(Which: Integer): String;
begin
  case Which of
    0: Result := 'leshy.exe';
    1: Result := 'leshy-start.exe';
  else
    Result := 'vcruntime140.dll';
  end;
end;

procedure ClearOld(Where: String);
var
  Found: TFindRec;
begin
  if FindFirst(Where + '\old-*', Found) then
  try
    repeat
      DeleteFile(Where + '\' + Found.Name);
    until not FindNext(Found);
  finally
    FindClose(Found);
  end;
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Which: Integer;
  Name: String;
begin
  Result := '';
  Folder := ExpandConstant('{app}');
  Stamp := GetDateTimeString('yyyymmddhhnnss', #0, #0);
  ClearOld(Folder);
  for Which := 0 to 2 do
  begin
    Name := ProgramName(Which);
    if FileExists(Folder + '\' + Name) and not RenameFile(Folder + '\' + Name, Folder + '\old-' + Stamp + '-' + Name) then
      Result := Name + ' could not be moved out of the way, so nothing was replaced.';
    if Result <> '' then Exit;
  end;
end;

procedure DeinitializeSetup;
var
  Which: Integer;
  Name: String;
begin
  if Folder = '' then Exit;
  for Which := 0 to 2 do
  begin
    Name := ProgramName(Which);
    if not FileExists(Folder + '\' + Name) then
      RenameFile(Folder + '\old-' + Stamp + '-' + Name, Folder + '\' + Name);
  end;
end;

function ReadPath(var Path: String): Boolean;
begin
  Path := '';
  Result := RegQueryStringValue(HKCU, 'Environment', 'Path', Path) or not RegValueExists(HKCU, 'Environment', 'Path');
end;

procedure CurStepChanged(Step: TSetupStep);
var
  Path: String;
begin
  if (Step <> ssPostInstall) or not ReadPath(Path) then Exit;
  if Pos(';' + Lowercase(ExpandConstant('{app}')) + ';', ';' + Lowercase(Path) + ';') > 0 then Exit;
  if (Path <> '') and (Path[Length(Path)] <> ';') then Path := Path + ';';
  RegWriteExpandStringValue(HKCU, 'Environment', 'Path', Path + ExpandConstant('{app}'));
end;

procedure LeavePath;
var
  Path, Ours: String;
  At: Integer;
begin
  if not ReadPath(Path) then Exit;
  Ours := ';' + Lowercase(ExpandConstant('{app}'));
  Path := ';' + Path + ';';
  At := Pos(Ours + ';', Lowercase(Path));
  if At = 0 then Exit;
  Delete(Path, At, Length(Ours));
  RegWriteExpandStringValue(HKCU, 'Environment', 'Path', Copy(Path, 2, Length(Path) - 2));
end;

procedure CurUninstallStepChanged(Step: TUninstallStep);
var
  Where: String;
  Code, Tries: Integer;
begin
  if Step <> usUninstall then Exit;
  Where := ExpandConstant('{app}');
  SetVariable('LESHY_FOLDER', Where);
  Exec(Where + '\leshy.exe', 'stop', Where, SW_HIDE, ewWaitUntilTerminated, Code);
  Sleep(1000);
  Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
    '-NoProfile -Command "Get-Process | Where-Object { $_.Path -and (Split-Path $_.Path) -eq $env:LESHY_FOLDER -and $_.Name -like ''*leshy*'' } | Stop-Process -Force"',
    Where, SW_HIDE, ewWaitUntilTerminated, Code);
  Tries := 0;
  while FileExists(Where + '\leshy.exe') and not DeleteFile(Where + '\leshy.exe') and (Tries < 40) do
  begin
    Sleep(250);
    Tries := Tries + 1;
  end;
  ClearOld(Where);
  LeavePath;
end;
