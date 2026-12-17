[Setup]
SetupIconFile=app_icon.ico
AppId={{A93219AE-45E7-4676-8E14-971E23F40899}
AppName=Magique Bar POS
AppVersion=1.2
DefaultDirName={localappdata}\Programs\Magique Bar POS
DefaultGroupName=Magique
PrivilegesRequired=lowest
OutputDir=..\..\desktop-out
OutputBaseFilename=Magique-Bar-Setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
UninstallDisplayIcon={app}\app_icon.ico
UninstallDisplayName=Magique Bar POS

[Files]
Source: "app_icon.ico"; DestDir: "{app}"; Flags: ignoreversion
Source: "MagiqueBar.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\..\desktop-seed\seed\*"; DestDir: "{app}\seed"; Flags: ignoreversion recursesubdirs

[Icons]
Name: "{group}\Magique Bar POS"; Filename: "{app}\MagiqueBar.exe"; WorkingDir: "{app}"; IconFilename: "{app}\app_icon.ico"
Name: "{autodesktop}\Magique Bar POS"; Filename: "{app}\MagiqueBar.exe"; WorkingDir: "{app}"; IconFilename: "{app}\app_icon.ico"

[Run]
Filename: "{app}\MagiqueBar.exe"; Description: "Launch Magique Bar POS"; Flags: nowait postinstall skipifsilent