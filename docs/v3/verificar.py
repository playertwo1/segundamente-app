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
from PIL import Image
from collections import Counter
mods=re.findall(r'^\| `(\w+)',P('.agents/skills/impeccable/SKILL.md').read_text('utf8'),re.M)
refs={p.stem:p.read_text('utf8') for p in P('.agents/skills/impeccable').rglob('*.md')}
report=['# Auditoria de projeto · Impeccable e leitura de código', 'Comandos executados: impeccable.cmd --help, impeccable.cmd detect lib/ui --json, impeccable.cmd context --target lib/ui --command audit e detector por arquivo via node no cli.js instalado (scan.py). Contexto retornou NO_PRODUCT_MD. Usamos o briefing e DESIGN.md como direção, sem inicializar a identidade de novo. Os 85 retornos vazios em detect.json não demonstram cobertura semântica de Dart.','Módulos identificados na skill local: '+', '.join(mods)+'. São instruções de trabalho. A matriz abaixo é uma revisão estática própria, não execução integral desses módulos. init e document não alteraram os documentos canônicos. live, observação em aparelho, otimização medida, avaliação de animação e contraste renderizado seguem NOT_RUN.','## Critérios transversais','shape/craft: uma intenção e um desfecho revisável por tela. extract/document: tokens e componentes em README. critique/audit: confrontar riscos com sinais locais abaixo. bolder/quieter/colorize: cobre só na ação, reduzir peso de metadados. distill/layout/typeset: título, evidência, decisão, uma coluna. clarify/onboard: verbo específico e motivo antes da permissão. adapt/harden: fonte grande, modo offline, voltar preservando estado. optimize: medir reconstrução e listas em perfil. animate/delight: confirmar no lugar em 180 ms com alternativa sem movimento. overdrive: evitar ornamentos durante leitura. generate: duas composições por ID. polish: revisar texto cortado e sequência de foco.','Os sinais contam ocorrências textuais no arquivo inteiro, inclusive auxiliares. Ausência não prova falha, pois o design system pode encapsular o controle. Cada teste abaixo é proposto.']
checks=['Voltar sem perder o ponto de entrada e alcançar a ação com leitor de tela','Repetir a ação após rotação e verificar que não há duas mutações','Abrir a fonte e voltar à posição sem perder a seleção','Simular ausência de dados e conferir que o motivo é anunciado','Revogar contato no meio do fluxo e verificar que não sai aviso','Revogar o aparelho e tentar novamente sem reusar a sessão','Interromper e retomar sem reenviar conteúdo','Negar o escopo e garantir que a conta anterior permanece isolada','Sair sem salvar e conferir que a configuração original permanece']
counts=Counter();detect=json.loads((D/'detect.json').read_text());atlas=(D/'atlas.html').read_text('utf8');inv=(D/'inventario.md').read_text('utf8')
for n,k,f,title,h,a,b,cta,risk in rows:
 counts[n]+=1;i=n+'-'+str(counts[n]).zfill(2)
 s=f.read_text('utf8') if f else ''
 assert not f or str(f) in detect
 assert i+' · '+title in inv and i+' · '+title in atlas
 for v in ['','-b']:
  img='imagens/'+i+v+'.png';assert img in inv
  with Image.open(D/img) as im:assert im.size==(780,1688);im.verify()
 signs=', '.join(z+' '+str(len(re.findall(p,s))) for z,p in [('ações',r'on(?:Tap|Pressed|Changed):'),('semântica explícita',r'\bSemantics\('),('truncamentos',r'maxLines:|TextOverflow\.'),('rolagem',r'ListView|ScrollView|Sliver'),('animação',r'Animated\w+|AnimationController')])
 hit=next(((j,l.strip()[:90]) for j,l in enumerate(s.splitlines(),1) if re.search('onTap:|onPressed:|onChanged:|ListenableBuilder|Navigator[.(]',l)),None)
 ev=(signs+(' · linha '+str(hit[0])+' `'+hit[1]+'`' if hit else ' · Inspecionar controle no widget consumidor.')) if f else 'Proposta sem implementação.'
 report.append(f'### {i} · {title}\n\n{ev}\n\nRisco de {risk}. Na leitura por foco, anunciar “{h}” antes de “{cta}”. '+checks[int(n)-1]+f'. [Revisar composição](imagens/{i}.png) e [recuperação](imagens/{i}-b.png).')
(D/'auditoria.md').write_text('\n\n'.join(report),'utf8')
for p in D.glob('*.md'):
 for url in re.findall(r'\]\(([^)]+)\)',p.read_text('utf8')):
  if not url.startswith('http'):assert (D/url).is_file(),url
assert len(rows)==115 and len(list((D/'imagens').glob('*.png')))==230
print(counts,mods)
