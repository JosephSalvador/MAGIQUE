[Setup]
SetupIconFile=app_icon.ico
AppId={{A93219AE-45E7-4676-8E14-971E23F40899}
AppName=Magique Bar POS
AppVersion=1.0
DefaultDirName={localappdata}\Programs\Magique Bar POS
DefaultGroupName=Magique
PrivilegesRequired=lowest
OutputDir=..\..\desktop-out
OutputBaseFilename=Magique-Bar-Setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
UninstallDisplayName=Magique Bar POS
UninstallDisplayIcon={app}\app_icon.ico

[Files]
Source: "launcher.ps1"; DestDir: "{app}"; Flags: ignoreversion
Source: "app_icon.ico"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\..\desktop-seed\seed\*"; DestDir: "{app}\seed"; Flags: ignoreversion recursesubdirs

[Icons]
Name: "{group}\Magique Bar POS"; Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File ""{app}\launcher.ps1"""; WorkingDir: "{app}"; IconFilename: "{app}\app_icon.ico"
Name: "{autodesktop}\Magique Bar POS"; Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File ""{app}\launcher.ps1"""; WorkingDir: "{app}"; IconFilename: "{app}\app_icon.ico"

[Run]
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File ""{app}\launcher.ps1"""; Description: "Launch Magique Bar POS"; Flags: nowait postinstall skipifsilent
