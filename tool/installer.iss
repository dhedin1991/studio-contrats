; Installateur Windows de Studio Contrats (Inno Setup).
; Généré et compilé automatiquement par GitHub Actions : voir .github/workflows/build.yml
#define AppName "Studio Contrats"
#define AppExe "studio_contrats.exe"

[Setup]
AppId={{B7C3E1A2-5D44-4F0B-9E1D-3A6C2F8B1D90}
AppName={#AppName}
AppVersion={#GetEnv("APP_VERSION")}
AppPublisher=Studio Contrats
DefaultDirName={autopf}\Studio Contrats
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
SourceDir=..
OutputDir=.
OutputBaseFilename=StudioContrats-Setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
SetupIconFile=windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#AppExe}

[Languages]
Name: "french"; MessagesFile: "compiler:Languages\French.isl"

[Tasks]
Name: "desktopicon"; Description: "Créer un raccourci sur le Bureau"; GroupDescription: "Raccourcis :"

[Files]
Source: "build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\{#AppExe}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExe}"; Description: "Lancer {#AppName}"; Flags: nowait postinstall skipifsilent
