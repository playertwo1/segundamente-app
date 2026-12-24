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
from PIL import Image,ImageDraw,ImageFont
from html import escape
from collections import Counter
from functools import lru_cache
@lru_cache(None)
def font(s,b):return ImageFont.truetype('C:/Windows/Fonts/'+('segoeuib' if b else 'segoeui')+'.ttf',s*2)
A='#E99A3D';W='#F3EEE6';G='#AAA6A0';L='#33312E'
def t(x,y,a,s=16,c=W,b=False,center=False,w=346):
 while font(s,b).getlength(a)>2*w:s-=1
 d.text((2*x,2*y),a,font=font(s,b),fill=c,anchor='mt' if center else 'lt')
def box(x,y,r,z,c,rad=0,out=None):d.rounded_rectangle((2*x,2*y,2*r,2*z),2*rad,fill=c,outline=out,width=3)
def line(x,y,r,z,c=L):d.line((2*x,2*y,2*r,2*z),fill=c,width=3)
groups=' Hoje Tarefas Diário Caixa Personas Dispositivos Conversas Conexões Ajustes'.split()
states=['','Rascunho preservado|Volte para continuar|Retomar','Sem tarefas neste filtro|Suas outras listas continuam aqui.|Limpar filtros','Nada para mostrar|Escolha outro período ou coleção.|Alterar seleção','Avisos pausados|Consulte as mensagens na Caixa.|Ver preferências','Contato pausado|Você ainda pode iniciar uma conversa.|Reativar contato','Notebook offline|A última cópia continua disponível.|Reconectar','Conexão interrompida|Resposta parcial • envio suspenso|Ver histórico','Acesso não concedido|Nenhum dado novo foi importado.|Rever acesso','Alteração não aplicada|A configuração anterior foi mantida.|Voltar']
index=['# Atlas de implementação','Riscos são hipóteses de uso. Os símbolos e linhas são evidência estática, não defeitos comprovados. Cada fluxo mostra uma decisão de design e uma variante de recuperação. IDs começam pela fatia.'];html=['<meta charset=utf-8><title>Lumen · Atlas</title><style>body{background:#151411;color:#f3eee6;font:17px Segoe UI;margin:4%}article{display:inline-block;vertical-align:top;margin:12px;width:min(350px,94%)}img{width:100%;border-radius:24px}button,input{padding:14px;border-radius:12px}header{position:sticky;top:0;background:#151411;padding:12px}b{color:#e99a3d}</style><header><input placeholder="Buscar tela ou fatia" oninput="document.querySelectorAll(\'article\').forEach(a=>a.hidden=!a.textContent.toLowerCase().includes(this.value.toLowerCase()))"> <button onclick="document.querySelectorAll(\'img\').forEach(i=>i.src=i.src.includes(\'-b.png\')?i.src.replace(\'-b.png\',\'.png\'):i.src.replace(\'.png\',\'-b.png\'))">Alternar estados</button></header><style>[hidden]{display:none}</style>']
count=Counter()
for n,k,f,title,h,a,b,cta,risk in rows:
 count[n]+=1;id=n+'-'+str(count[n]).zfill(2);g=groups[int(n)-1]
 if count[n]==1:index.append('## F'+n+' · '+g)
 src=f.read_text('utf8') if f else ''
 ev=[f'{i} {m[1]}' for i,l in enumerate(src.splitlines(),1) if (m:=re.search(r'(?:class |void |Future<[^>]+> |l10n\.)(\w+)',l)) and not m[1].startswith('_')]
 source=('['+f.as_posix()+'](../../'+f.as_posix()+') · '+', '.join(ev[:5])) if f else 'Nova superfície proposta'
 alt=states[int(n)].split('|')
 if k in ['lock_screen','user_setup','language_picker','main_menu_drawer','main','radial_menu','speech_model_download','global_search']:alt=['Opção indisponível','Confira os ajustes deste aparelho.','Voltar']
 if n=='02' and k not in ['todo','todo_search','calendar']:alt=['Dados incompletos','Confira o título e a ocorrência.','Revisar tarefa']
 if k=='+conflict':alt=['Versão desatualizada','Chegou outra edição do notebook.','Recomparar']
 if k=='reminder_diagnosis':alt=['Canal desativado','O aviso não pode aparecer.','Abrir canal']
 if k in ['+record','+draft','+orbit']:alt=['Processamento pausado','Seu áudio está salvo neste aparelho.','Retomar']
 if k in ['+done','+repeat']:alt=['Série alterada','Confira a próxima ocorrência.','Revisar série']
 if k=='duplex_voice':alt=['Microfone bloqueado','Continue por texto.','Digitar mensagem']
 if k=='lumen_pairing':alt=['Código expirado','Gere outro código no notebook.','Ler novo código']
 if k=='backup_restore_confirm':alt=['Cópia incompatível','Nenhum registro foi substituído.','Escolher outra cópia']
 for v in ['','-b']:
  im=Image.new('RGB',(780,1688),'black');d=ImageDraw.Draw(im)
  t(24,18,'9:41',14,W,True);t(295,18,'5G   ▰▰',13)
  line(31,65,21,75,W);line(21,75,31,85,W);t(53,67,'LUMEN   /   '+g.upper(),12,A,True);t(342,65,'•••',15)
  if k in ['+orbit','+live','duplex_voice']:
   d.arc((300,42,480,112),0,180,fill=A,width=4);box(191,52,199,60,W,4)
  t(22,122,title,31,W,True);line(22,180,368,180)
  t(23,211,h,21,W,True)
  chat=k in ['persona_chat','agent_chat','+live','floating_chat']
  if k in ['+record','duplex_voice']:
   for j in range(42):
    z=5+(j*17)%34;box(24+j*8,300-z,27+j*8,300+z,A,1)
   y=360
  elif k in ['insight','insight_detail','model_stats','persona_weekly_metrics','+home','calendar']:
   for j,z in enumerate([30,50,22,72,46,57,34]):
    box(27+j*49,334-z,57+j*49,334,A if j==3 else L,6);t(42+j*49,345,'STQQSSD'[j],12,G,False,True)
   y=390
  elif chat:
   box(23,265,73,315,'#362818',25);t(48,280,title[0],19,A,True,True);t(86,281,'Agora',14,G);y=335
  else:y=265
  for j,z in enumerate([a,b]):
   yy=y+j*78
   if chat:box(22,yy,355,yy+62,'#211e19',18)
   elif n=='02':box(23,yy+21,45,yy+43,None,11,A)
   else:line(22,yy+66,368,yy+66);t(350,yy+19,'›',23,A)
   t(57 if n=='02' else 35 if chat else 23,yy+22,z,17,W,False,False,283 if n=='02' else 308)
  if k in ['todo_editor','todo_quick_capture','todo_search','global_search','+draft','model_config_edit','settings_search']:
   line(22,247,364,247,A)
  if k in ['+record','+live','+orbit','+mission','duplex_voice']:t(23,y+182,'Em andamento',15,A,True)
  elif not chat:t(23,y+182,'Agora não' if n in ['05','06','08'] else 'Ver detalhes',15,A,True)
  if k in ['main','main_menu_drawer','timeline','+home','todo','+inbox']:
   box(14,53,42,92,'black')
   for m in [67,74,81]:line(20,m,39,m,W)
  box(22,649,368,706,A,18);t(195,668,cta,17,'black',True,True)
  line(0,736,390,736)
  for j,z in enumerate(['Hoje','Tarefas','Diário','Caixa']):
   x=49+97*j;c=A if j==[0,1,2,3,3,0,3,0,0][int(n)-1] else G
   box(x-10,752,x+10,772,None,[10,5,2,6][j],c)
   if j==1:line(x-6,762,x-1,767,c);line(x-1,767,x+7,756,c)
   if j==2:line(x,752,x,772,c)
   if j==3:line(x-9,760,x+9,760,c)
   t(x,781,z,13,c,True,True)
  box(137,829,253,833,W,2)
  if v:
   im=im.point(lambda i:i*.39);d=ImageDraw.Draw(im);box(0,495,390,870,'#191815',26);box(170,509,220,513,G,2)
   t(22,552,alt[0],23,W,True);t(22,600,alt[1],16,G);box(22,665,368,720,A,16);t(195,683,alt[2],17,'black',True,True);t(195,757,'Fechar',16,W,True,True)
  im.save(D/'imagens'/(id+v+'.png'))
 index.append(f'### {id} · {title}\n\n{source}\n\n**{g} → {title}.** Risco de {risk}. Dar destaque a “{h}”, mostrar “{a}” e “{b}” antes de “{cta}”. Em “{alt[0]}”, oferecer “{alt[2]}” sem repetir a operação.\n\n[Principal](imagens/{id}.png) · [Alternativa](imagens/{id}-b.png)')
 html.append(f'<article><b>{id} · {title}</b><p>{g} · {cta}</p><img loading=lazy src="imagens/{id}.png" alt="{title}"><p>Evitar {risk}.</p></article>')
(D/'atlas.html').write_text(''.join(html),'utf8');(D/'inventario.md').write_text('\n\n'.join(index),'utf8');print(count)
