; Photo Ratio Sorter - installer (Inno Setup 6), built by tools\build-release.ps1
; Per-user install, no administrator rights: the app keeps its settings next to itself (app\data).
; Defines from the build script: AppVersion, StageDir (files to install), OutDir. TestBuild = separate identity
; (own app id, registry key and mutex), so the installer can be tested next to a real installation.
#ifndef AppVersion
  #error Run tools\build-release.ps1, it passes the version and folders.
#endif
#ifdef TestBuild
  #define Id "PhotoRatioSorterTest"
  #define AppGuid "{{0C1C5C0B-6A0B-4B0E-9B57-5E1D2F7A0001}"
  #define Title "Photo Ratio Sorter TEST"
#else
  #define Id "PhotoRatioSorter"
  #define AppGuid "{{8E0B6B5E-3C52-4A5C-9D1B-7F2C64A1D3E9}"
  #define Title "Photo Ratio Sorter"
#endif

[Setup]
; Never change AppId: updates and uninstall find the installed app by it
AppId={#AppGuid}
AppName={#Title}
AppVersion={#AppVersion}
AppVerName={#Title} {#AppVersion}
AppPublisher=vecolam
AppPublisherURL=https://github.com/vecolam/PhotoRatioSorter
AppUpdatesURL=https://github.com/vecolam/PhotoRatioSorter/releases
VersionInfoVersion={#AppVersion}
PrivilegesRequired=lowest
DefaultDirName={autopf}\{#Id}
DisableProgramGroupPage=yes
DisableWelcomePage=yes
; The app holds this mutex while it runs: setup and uninstall ask to close it first
AppMutex={#Id}_SingleInstance
CloseApplications=no
UninstallDisplayIcon={app}\PhotoRatioSorter.exe
UninstallDisplayName={#Title}
SetupIconFile=..\..\app\PhotoRatioSorter.ico
WizardStyle=modern
Compression=lzma2/max
SolidCompression=yes
MinVersion=10.0
OutputDir={#OutDir}
OutputBaseFilename={#Id}-{#AppVersion}-setup
; Language follows Windows, the same way as in the app
ShowLanguageDialog=no
LanguageDetectionMethod=uilanguage

[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "sk"; MessagesFile: "compiler:Languages\Slovak.isl"

[CustomMessages]
en.TaskContext=Add "Run Photo Ratio Sorter" to the right-click menu of folders
sk.TaskContext=Pridať „Spustiť Triedič fotiek“ do pravého kliku na priečinok
en.TaskDesktop=Create a desktop icon
sk.TaskDesktop=Vytvoriť ikonu na ploche
; The same text as ContextMenuLabel in app\lang
en.MenuLabel=Run Photo Ratio Sorter
sk.MenuLabel=Spustiť Triedič fotiek
en.DeleteData=Delete your settings and the Undo history too?%n%nChoose No to keep them for a later installation. Your photos are never touched.
sk.DeleteData=Zmazať aj nastavenia a históriu „Späť“?%n%nPri voľbe Nie ostanú pre prípadnú ďalšiu inštaláciu. Fotiek sa odinštalovanie nedotkne.

[Tasks]
Name: "contextmenu"; Description: "{cm:TaskContext}"
Name: "desktopicon"; Description: "{cm:TaskDesktop}"; Flags: unchecked

[Dirs]
; Folders left by an earlier uninstall (kept settings) are removed too, once they are empty
Name: "{app}"; Flags: uninsalwaysuninstall
Name: "{app}\app"; Flags: uninsalwaysuninstall
Name: "{app}\app\lib"; Flags: uninsalwaysuninstall
Name: "{app}\app\lang"; Flags: uninsalwaysuninstall

[InstallDelete]
; Program parts of an older version (app\lang stays, it may hold a translation added by the user)
Type: files; Name: "{app}\app\lib\*.ps1"

[Files]
Source: "{#StageDir}\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion

[Icons]
Name: "{autoprograms}\{#Title}"; Filename: "{app}\PhotoRatioSorter.exe"
Name: "{autodesktop}\{#Title}"; Filename: "{app}\PhotoRatioSorter.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\PhotoRatioSorter.exe"; Description: "{cm:LaunchProgram,{#Title}}"; Flags: nowait postinstall skipifsilent

[Code]
const
  DirKey = 'Software\Classes\Directory\shell\{#Id}';
  BgKey  = 'Software\Classes\Directory\Background\shell\{#Id}';
  UninstKey = 'Software\Microsoft\Windows\CurrentVersion\Uninstall\{#StringChange(AppGuid, "{{", "{")}_is1';

var
  TasksPreset: Boolean;

// The entry may belong to another copy of the app (the portable ZIP): that one is never removed
function MenuKeyIsOurs(const Key: String): Boolean;
var
  Cmd: String;
begin
  Result := RegQueryStringValue(HKCU, Key + '\command', '', Cmd) and
    (Pos(Lowercase(ExpandConstant('{app}\PhotoRatioSorter.exe')), Lowercase(Cmd)) > 0);
end;

procedure RemoveMenu;
begin
  if MenuKeyIsOurs(DirKey) then RegDeleteKeyIncludingSubkeys(HKCU, DirKey);
  if MenuKeyIsOurs(BgKey) then RegDeleteKeyIncludingSubkeys(HKCU, BgKey);
end;

// Same values as Install-ContextMenu in app\lib\06-controls.ps1
procedure WriteMenuKey(const Key, Placeholder: String);
var
  Exe: String;
begin
  Exe := ExpandConstant('{app}\PhotoRatioSorter.exe');
  if not (RegWriteStringValue(HKCU, Key, '', CustomMessage('MenuLabel')) and
          RegWriteStringValue(HKCU, Key, 'Icon', '"' + Exe + '",0') and
          RegWriteStringValue(HKCU, Key + '\command', '', '"' + Exe + '" "' + Placeholder + '"')) then
    Log('Right-click menu entry could not be written: ' + Key);
end;

// Update: the tick shows how it really is now (the entry can also be switched in the app's Settings)
procedure CurPageChanged(CurPageID: Integer);
begin
  if (CurPageID = wpSelectTasks) and not TasksPreset then
  begin
    TasksPreset := True;
    if RegKeyExists(HKCU, UninstKey) and (ExpandConstant('{param:TASKS|}') = '') then
    begin
      if RegKeyExists(HKCU, DirKey) or RegKeyExists(HKCU, BgKey) then WizardSelectTasks('contextmenu')
      else WizardSelectTasks('!contextmenu');
    end;
  end;
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then
  begin
    if WizardIsTaskSelected('contextmenu') then
    begin
      WriteMenuKey(DirKey, '%1');
      WriteMenuKey(BgKey, '%V');
    end
    else RemoveMenu;
  end;
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  Data: String;
begin
  Data := ExpandConstant('{app}\app\data');
  if CurUninstallStep = usUninstall then
  begin
    RemoveMenu;
    if DirExists(Data) and
       (SuppressibleMsgBox(CustomMessage('DeleteData'), mbConfirmation, MB_YESNO or MB_DEFBUTTON2, IDNO) = IDYES) then
      DelTree(Data, True, True, True);
  end;
end;
