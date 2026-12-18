from pathlib import Path
import subprocess
root=Path('.installer-work')
files=['deploy/desktop-pos/launcher.ps1','deploy/desktop-pos/Magique Bar.cmd','deploy/desktop-pos/publish-desktop-pos.sh','backend/src/Magique.Api/Controllers/DesktopPosDownloadsController.cs','.github/workflows/desktop-pos-production.yml']
for f in files:
 p=root/f;p.parent.mkdir(parents=True,exist_ok=True)
 p.write_bytes(subprocess.check_output(['git','show','origin/main:'+f]))
