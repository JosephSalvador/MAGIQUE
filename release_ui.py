import os, subprocess as s
from pathlib import Path
root=Path('.ui-work')
files=['backend/src/Magique.Api/Controllers/BarController.cs','backend/src/Magique.Application/Features/Bar/BarHospitalityOperations.cs','backend/src/Magique.Application/Features/Bar/Commands/BarSetupCommands.cs','packages/magique_core/lib/core/models/bar_models.dart','packages/magique_core/lib/core/services/api_service.dart','packages/magique_bar_ui/lib/widgets/quick_table.dart','packages/magique_bar_ui/lib/widgets/pos_table_picker.dart','packages/magique_bar_ui/lib/widgets/bar_visual_floor_map.dart','packages/magique_bar_ui/lib/widgets/bar_setup_station_table_dialog.dart','apps/magique_pos/lib/pos_shell.dart','apps/magique_portal/lib/features/bar/bar_inventory_screen.dart']
env=dict(os.environ,GIT_INDEX_FILE=str((root/'release-index').resolve()))
def git(*args,data=None):
 return s.check_output(['git',*args],input=data,env=env).decode().strip()
git('read-tree','origin/main')
for f in files:
 data=(root/f).read_text(encoding='utf-8-sig').encode()
 blob=git('hash-object','-w','--stdin',data=data)
 git('update-index','--add','--cacheinfo',f'100644,{blob},{f}')
tree=git('write-tree')
commit=git('commit-tree',tree,'-p','origin/main',data=b'Improve responsive bar navigation and on-demand table registration\n')
git('update-ref','refs/heads/codex/bar-rapid-ui',commit)
print(commit)
