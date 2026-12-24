from pathlib import Path as P
import re,subprocess,concurrent.futures,json
D=P('docs/v3')
files={x.stem:x for x in P('lib').rglob('*.dart')}
rows=[]
for l in sorted((D/'telas.txt').read_text('utf8').splitlines()):
 n,key=l.split('|')[0].split()
 k=key.split('@')[0]
 f=next((files[k+s] for s in ['_page','_screen','_dialog','_sheet',''] if k+s in files),None)
 assert f or k.startswith('+'),k
 rows.append((n,key,f,*l.split('|')[1:]))
print(len(rows),[str(x) for x in files.values() if x.stem.endswith(('_page','_screen','_dialog','_sheet')) and x not in [r[2] for r in rows]])

def scan(f):
 p=subprocess.run(['node',str(P.home()/'AppData/Roaming/npm/node_modules/impeccable/cli/bin/cli.js'),'detect',str(f),'--json'],capture_output=True)
 return str(f),[p.returncode,p.stdout.decode()[:250],p.stderr.decode()[:120]]
with concurrent.futures.ThreadPoolExecutor(4) as pool:
 result=dict(pool.map(scan,set(r[2] for r in rows if r[2])))
(D/'detect.json').write_text(json.dumps(result,indent=1))