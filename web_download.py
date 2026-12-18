import subprocess as s, os
from pathlib import Path
r=Path('.installer-work')
files=['apps/magique_portal/lib/features/auth/login_screen.dart','apps/magique_portal/lib/shared/widgets/mobile_downloads_dialog.dart']
for f in files:
 p=r/f;p.parent.mkdir(parents=True,exist_ok=True)
 t=s.check_output(['git','show','origin/main:'+f]).decode().replace('\r\n','\n')
 if 'login_screen' in f:
  t=t.replace("'Programu za Simu' : 'Mobile Apps'","'Pakua Programu' : 'Download Apps'").replace("'POS · Ops · Client'","'Windows POS · Android'").replace("Icons.android_rounded, size: 19","Icons.download_rounded, size: 19").replace("Icons.qr_code_2_rounded, size: 19","Icons.chevron_right_rounded, size: 19")
 else:
  a='                    _buildSideloadGuide(sw),'
  b="""                    FilledButton.icon(
                      onPressed: () async {
                        final opened = await platformOpenExternalUrl(
                          'https://api.magiquegroup.com/api/v1/desktop/pos/setup',
                        );
                        if (!opened && context.mounted) {
                          AppToast.error(context, sw ? 'Imeshindikana kufungua download' : 'Could not open download');
                        }
                      },
                      icon: const Icon(Icons.desktop_windows_rounded),
                      label: Text(sw ? 'Pakua Magique Bar POS kwa Windows' : 'Download Magique Bar POS for Windows'),
                    ),
                    const SizedBox(height: 18),
"""
  assert a in t
  t=t.replace(a,b+a,1)
 p.write_text(t,encoding='utf8',newline='\n')
env=dict(os.environ,GIT_INDEX_FILE=str((r/'web-index').resolve()))
def git(*a,data=None):
 return s.check_output(['git',*a],input=data,env=env).decode().strip()
git('read-tree','origin/main')
for f in files:
 blob=git('hash-object','-w','--stdin',data=(r/f).read_bytes())
 git('update-index','--add','--cacheinfo',f'100644,{blob},{f}')
c=git('commit-tree',git('write-tree'),'-p','origin/main',data=b'Expose Windows setup in web app downloads\n')
git('update-ref','refs/heads/codex/web-windows-download',c)
print(c)
