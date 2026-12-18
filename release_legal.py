import os, subprocess as s
from pathlib import Path
env=dict(os.environ,GIT_INDEX_FILE=str(Path('.ui-work/legal-index').resolve()))
def git(*args,data=None):
 return s.check_output(['git',*args],input=data,env=env).decode().strip()
git('read-tree','origin/main')
for name in ['about.html','privacy.html','terms.html']:
 f='apps/magique_portal/web/'+name
 blob=git('hash-object','-w','--stdin',data=(Path('.ui-work')/f).read_bytes())
 git('update-index','--add','--cacheinfo',f'100644,{blob},{f}')
commit=git('commit-tree',git('write-tree'),'-p','origin/main',data=b'Add public Google sign-in information pages\n')
git('update-ref','refs/heads/codex/google-public-pages',commit)
print(commit)
