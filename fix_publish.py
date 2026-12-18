import subprocess as s,os
from pathlib import Path
p=Path('.installer-work/fix.yml')
f='.github/workflows/desktop-pos-production.yml'
t=s.check_output(['git','show','origin/main:'+f]).decode()
a='cp deploy/desktop-pos/publish-desktop-pos.sh desktop-out/'
assert a in t
t=t.replace(a, "tr -d '\\r' < deploy/desktop-pos/publish-desktop-pos.sh > desktop-out/publish-desktop-pos.sh")
p.write_text(t,encoding='utf8',newline='\n')
env=dict(os.environ,GIT_INDEX_FILE=str((p.parent/'fix-index').resolve()))
def git(*a,data=None):
 return s.check_output(['git',*a],input=data,env=env).decode().strip()
git('read-tree','origin/main')
blob=git('hash-object','-w','--stdin',data=p.read_bytes())
git('update-index','--add','--cacheinfo',f'100644,{blob},{f}')
c=git('commit-tree',git('write-tree'),'-p','origin/main',data=b'Normalize Windows checkout line endings for POS publish\n')
git('update-ref','refs/heads/codex/pos-publish-fix',c)
print(c)
