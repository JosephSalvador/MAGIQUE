from pathlib import Path
import subprocess as s,os
r=Path('.icon-work');f='.github/workflows/desktop-pos-production.yml';p=r/f
b=p.read_bytes().replace(bytes([11]),b'\\v')
p.write_bytes(b)
env=dict(os.environ,GIT_INDEX_FILE=str((r/'fix-index').resolve()))
def git(*a,data=None):
 return s.check_output(['git',*a],input=data,env=env).decode().strip()
git('read-tree','codex/pos-icon-runtime')
h=git('hash-object','-w','--stdin',data=b)
git('update-index','--cacheinfo',f'100644,{h},{f}')
c=git('commit-tree',git('write-tree'),'-p','codex/pos-icon-runtime',data=b'Correct VS discovery path\n')
git('update-ref','refs/heads/codex/pos-icon-runtime',c)
print(c)
