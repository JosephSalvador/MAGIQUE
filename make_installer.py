from pathlib import Path
r=Path('.installer-work')
def change(f,a,b):
 p=r/f;s=p.read_text();assert a in s,a;p.write_text(s.replace(a,b,1))
d=r/'deploy/desktop-pos'
(d/'setup.iss').write_text(r'''
[Setup]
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

[Files]
Source: "launcher.ps1"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\..\desktop-seed\seed\*"; DestDir: "{app}\seed"; Flags: ignoreversion recursesubdirs

[Icons]
Name: "{group}\Magique Bar POS"; Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File ""{app}\launcher.ps1"""; WorkingDir: "{app}"
Name: "{autodesktop}\Magique Bar POS"; Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File ""{app}\launcher.ps1"""; WorkingDir: "{app}"

[Run]
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File ""{app}\launcher.ps1"""; Description: "Launch Magique Bar POS"; Flags: nowait postinstall skipifsilent
'''.strip(),encoding='utf-8')
w='.github/workflows/desktop-pos-production.yml'
change(w,'      - uses: actions/upload-artifact@v4','''      - name: Build Windows setup
        shell: pwsh
        run: |
          $ErrorActionPreference = 'Stop'
          if (!(Test-Path 'C:\\Program Files (x86)\\Inno Setup 6\\ISCC.exe')) {
            choco install innosetup --yes --no-progress
            if ($LASTEXITCODE -ne 0) { throw 'Inno Setup installation failed' }
          }
          Expand-Archive -Path desktop-out/starter.zip -DestinationPath desktop-seed
          & 'C:\\Program Files (x86)\\Inno Setup 6\\ISCC.exe' deploy/desktop-pos/setup.iss
          if ($LASTEXITCODE -ne 0) { throw 'Setup build failed' }
      - uses: actions/upload-artifact@v4''')
change('deploy/desktop-pos/publish-desktop-pos.sh','docker cp "$dir/starter.zip"','docker cp "$dir/Magique-Bar-Setup.exe" "mbos-api:$target/setup.exe.new"\ndocker cp "$dir/starter.zip"')
change('deploy/desktop-pos/publish-desktop-pos.sh','mv "$1/$2.zip.new"','mv "$1/setup.exe.new" "$1/setup.exe" && mv "$1/$2.zip.new"')
change('deploy/desktop-pos/publish-desktop-pos.sh','rm -f "$dir/$hash.zip"','rm -f "$dir/Magique-Bar-Setup.exe" "$dir/$hash.zip"')
change('backend/src/Magique.Api/Controllers/DesktopPosDownloadsController.cs','    private IActionResult Send(','''    [HttpGet("setup")]
    public IActionResult Setup() => Send("setup.exe", "application/octet-stream", false, "Magique-Bar-Setup.exe");

    private IActionResult Send(''')

