import os,subprocess as s
from pathlib import Path
r=Path('.installer-work')
env=dict(os.environ,GIT_INDEX_FILE=str((r/'index').resolve()))
def git(*args,data=None):
 return s.check_output(['git',*args],input=data,env=env).decode().strip()
git('read-tree','origin/main')
for f in ['deploy/desktop-pos/setup.iss','deploy/desktop-pos/publish-desktop-pos.sh','backend/src/Magique.Api/Controllers/DesktopPosDownloadsController.cs','.github/workflows/desktop-pos-production.yml']:
 blob=git('hash-object','-w','--stdin',data=(r/f).read_bytes())
 git('update-index','--add','--cacheinfo',f'100644,{blob},{f}')
c=git('commit-tree',git('write-tree'),'-p','origin/main',data=b'Publish native Windows setup for Bar POS\n')
git('update-ref','refs/heads/codex/windows-setup',c)
print(c)
