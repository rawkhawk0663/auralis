; Installationsprogramm für Auralis (Inno Setup). Wird beim Build erzeugt:
;   iscc /DAppVersion=0.1.5 windows\installer\auralis.iss
; Auralis wird nur für den eigenen Benutzer installiert (keine Admin-Rechte nötig),
; in %LOCALAPPDATA%\Programs\Auralis. Dort darf sich Auralis selbst aktualisieren
; (nur mit gültiger Unterschrift, siehe lib/app/updater.dart).

#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif

[Setup]
AppId={{2EC9D1F1-FEE0-4C61-8492-20E62235FE18}
AppName=Auralis
AppVersion={#AppVersion}
AppVerName=Auralis {#AppVersion}
AppPublisher=Auralis
DefaultDirName={localappdata}\Programs\Auralis
DisableDirPage=yes
DefaultGroupName=Auralis
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
OutputDir=..\..\build\installer
OutputBaseFilename=Auralis-Setup
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\Auralis.exe
UninstallDisplayName=Auralis
Compression=lzma2
SolidCompression=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
WizardStyle=modern
ShowLanguageDialog=no
LanguageDetectionMethod=uilanguage
CloseApplications=force
RestartApplications=no

[Languages]
; Sprache nach Windows: Deutsch (Schweizer Schreibweise) oder Englisch.
Name: "de"; MessagesFile: "German-CH.isl"
Name: "en"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\Auralis"; Filename: "{app}\Auralis.exe"
Name: "{autodesktop}\Auralis"; Filename: "{app}\Auralis.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\Auralis.exe"; Description: "{cm:LaunchProgram,Auralis}"; Flags: nowait postinstall skipifsilent

[UninstallDelete]
; Programmordner ganz wegräumen (auch alte Dateien von Updates).
Type: filesandordirs; Name: "{app}"
