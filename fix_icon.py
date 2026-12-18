from PIL import Image,ImageDraw
from pathlib import Path
import subprocess as s,os
r=Path('.icon-work')
files=['apps/magique_pos/windows/runner/resources/app_icon.ico','deploy/desktop-pos/setup.iss','.github/workflows/desktop-pos-production.yml']
for f in files:
 p=r/f;p.parent.mkdir(parents=True,exist_ok=True)
 if not f.endswith('.ico'): p.write_bytes(s.check_output(['git','show','origin/main:'+f]))
logo=Image.open('.artifacts/magique-supplied-logo.png').convert('RGBA').crop((328,0,720,400))
im=Image.new('RGBA',(256,256))
d=ImageDraw.Draw(im);d.rounded_rectangle((0,0,255,255),radius=46,fill='white')
logo.thumbnail((192,192),Image.Resampling.LANCZOS)
im.alpha_composite(logo,((256-logo.width)//2,(256-logo.height)//2))
im.save(r/files[0],format='ICO',sizes=[(16,16),(24,24),(32,32),(48,48),(64,64),(128,128),(256,256)])
import shutil
p=r/'deploy/desktop-pos/app_icon.ico';shutil.copyfile(r/files[0],p);files.append('deploy/desktop-pos/app_icon.ico')
p=r/files[1];t=p.read_text();t=t.replace('[Setup]','[Setup]\nSetupIconFile=app_icon.ico');p.write_text(t)
p=r/files[2];t=p.read_text()
needle='      - run: python "deploy/desktop-pos/build_release.py"'
assert needle in t
step="""      - name: Include Microsoft Visual C++ runtime
        shell: pwsh
        run: |
          $ErrorActionPreference = 'Stop'
          $vs = & "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe" -latest -property installationPath
          $crt = Get-ChildItem "$vs\VC\Redist\MSVC" -Directory | Sort-Object Name -Descending | ForEach-Object {
            Get-ChildItem (Join-Path $_.FullName 'x64') -Directory -Filter 'Microsoft.VC*.CRT' -ErrorAction SilentlyContinue
          } | Select-Object -First 1
          if (!$crt) { throw 'VC++ x64 redistributable directory not found' }
          $dest = 'apps/magique_pos/build/windows/x64/runner/Release'
          Copy-Item (Join-Path $crt.FullName '*.dll') $dest -Force
          foreach ($dll in @('vcruntime140.dll','vcruntime140_1.dll','msvcp140.dll')) {
            if (!(Test-Path (Join-Path $dest $dll))) { throw "Missing runtime: $dll" }
          }
"""
t=t.replace(needle,step+needle,1);p.write_text(t,encoding='utf8',newline='\n')
env=dict(os.environ,GIT_INDEX_FILE=str((r/'index').resolve()))
def git(*a,data=None):
 return s.check_output(['git',*a],input=data,env=env).decode().strip()
git('read-tree','origin/main')
for f in files:
 blob=git('hash-object','-w','--stdin',data=(r/f).read_bytes())
 git('update-index','--add','--cacheinfo',f'100644,{blob},{f}')
c=git('commit-tree',git('write-tree'),'-p','origin/main',data=b'Brand Windows POS and include required VC runtime\n')
git('update-ref','refs/heads/codex/pos-icon-runtime',c)
print(c)
