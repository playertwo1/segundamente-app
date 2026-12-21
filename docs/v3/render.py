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
from PIL import Image,ImageDraw,ImageFont,ImageOps
import math,random,shutil
from functools import lru_cache
from collections import Counter
old=D/'primeira-versao'
old.mkdir(exist_ok=True)
for fn in ['imagens','atlas.html','render.py','inventario.md','telas.txt']:
 if not (old/fn).exists():
  (shutil.copytree if (D/fn).is_dir() else shutil.copy2)(D/fn,old/fn)
@lru_cache(None)
def font(s,f):return ImageFont.truetype('C:/Windows/Fonts/'+['segoeui','seguisb','georgia','georgiai','SegoeIcons'][f]+'.ttf',2*s)
A='#ffb26e';W='#faf4e9';G='#bbb6ad';L='#343230';PANEL='#1c1c1e';BG='#090909';M='#a9cebb'
def txt(x,y,z,s=17,c=W,f=0,mid=False,w=None):
 w=w or (360 if mid else 370-x)
 while font(s,f).getlength(z)>2*w:s-=1
 d.text((x*2,y*2),z,fill=c,font=font(s,f),anchor='mm' if mid else 'lm')
def rect(x,y,r,b,c,rad=0,o=None):d.rounded_rectangle((2*x,2*y,2*r,2*b),2*rad,c,o,2)
def ln(x,y,r,b,c=L,width=1):d.line((2*x,2*y,2*r,2*b),c,2*width)
def ico(x,y,z,c=A,s=20):txt(x,y,chr(int(z,16)),s,c,4,True)
def dot(x,y,r,c,o=None):rect(x-r,y-r,x+r,y+r,c,r,o)
def art(x,y,w,h,j=0):
 rng=random.Random(j)
 pal=[('#df9871','#ffdc9b','#895551','#573c43','#211f28'),('#879998','#f9dfae','#607779','#384f52','#142c32'),('#aca1b2','#ffe9cc','#81748e','#564c6a','#29283e')][j%3]
 img=Image.new('RGB',(2*w,2*h),pal[0]);q=ImageDraw.Draw(img)
 u=int(w*(1.48 if j%2==0 else .6));r=int(min(w,h)*.28)
 q.ellipse((u-r,h*.65-r,u+r,h*.65+r),pal[1])
 for m in range(3):
  pts=[(i,int(h*(.95+.31*m+.18*math.sin(i/w*4+j+m*2)+.09*math.sin(i/w*8+m)+rng.random()*.025))) for i in range(2*w)]
  q.polygon(pts+[(w*2,h*2),(0,h*2)],pal[m+2])
 for i in range(24):
  xx=rng.randrange(2*w);yy=int(h*1.95);sz=rng.randint(int(h*.2),int(h*.85))
  for p in range(4):
   cy=yy-sz+p*sz*.18;q.polygon([(xx,cy),(xx-sz*.13,cy+sz*.48),(xx+sz*.13,cy+sz*.48)],pal[-1])
 # reflexos, voo e vegetação das margens
 if w>=165:
  lake=int(1.37*h)
  q.rectangle((0,lake,w*2,h*2),pal[3])
  for i in range(520):
   yy=rng.randrange(lake,h*2);xx=rng.randrange(w*2)
   q.line((xx,yy,xx+rng.randrange(3,34),yy),pal[2] if i%3 else pal[4])
  for i in range(82):
   yy=rng.randrange(lake,h*2);dx=(yy-lake)*.23+5
   xx=u+rng.uniform(-dx,dx)
   q.line((xx,yy,xx+rng.randrange(2,22),yy),pal[1] if i%4==0 else pal[0],2)
  for i in range(3):
   xx=int(w*(.68+.15*i));yy=int(h*(.36+.095*(i%2)));r=5+2*i
   q.line([(xx-r,yy-3),(xx,yy+2),(xx+r,yy-3)],pal[4],2)
  for sign in [1,-1]:
   for i in range(52):
    xx=rng.uniform(0,w*.48);sz=h*(.16+.8*(1-xx/(w*.48)))*rng.uniform(.3,1.1)
    xx=xx if sign==1 else 2*w-xx
    for level in range(6):
     cy=2*h-sz+level*sz*.14
     thick=sz*(.06+.015*level)
     q.polygon([(xx,cy),(xx-thick,cy+sz*.37),(xx+thick,cy+sz*.37)],pal[4])
 mask=Image.new('L',img.size);ImageDraw.Draw(mask).rounded_rectangle((0,0,w*2-1,h*2-1),min(34,h//3),255)
 im.paste(Image.blend(img,Image.effect_noise(img.size,68).convert('RGB'),.085),(x*2,y*2),mask)
def bar(active):
 rect(13,743,377,813,'#191918',35,'#35332f')
 for j,(name,ic) in enumerate(zip(['Hoje','Tarefas','Diário','Caixa'],['e787','e73a','e82d','e715'])):
  x=61+89*j;c=A if active==j else W
  if j==active:ln(x-11,750,x+11,750,A,2)
  ico(x,767,ic,c,21);txt(x,792,name,12,c,1,True)
def button(z,y=688):
 rect(24,y-26,366,y+26,A,26);txt(195,y,z,17,BG,1,True,305)
def item(y,z,sub='',ic='e8a5',end='›',x=22):
 if ic:ico(x+12,y,ic,A,20)
 xx=x+40 if ic else x
 txt(xx,y-9 if sub else y,z,17,W,1,w=314-xx)
 if sub:txt(xx,y+13,sub,14,G,w=320-xx)
 if end:txt(345,y,end,21,G,0,True,42)
 ln(xx,y+33,363,y+33)
def rosto(x,y,r,j=0):
 pic=Image.open(D/'rostos'/(['lia','tom','olivia'][j]+'.png')).convert('RGB')
 size=(4*r,4*r)
 mask=Image.new('L',size);ImageDraw.Draw(mask).ellipse((0,0,4*r-1,4*r-1),255)
 im.paste(ImageOps.fit(pic,size,method=Image.Resampling.LANCZOS),(2*(x-r),2*(y-r)),mask)
def wave(y):
 for j in range(58):
  u=3+int((1+math.sin(j*.32))*10*abs(math.cos(j*2.1)))
  rect(76+5*j,y-u,78+5*j,y+u,A if j<24 else '#77736e',1)
 dot(42,y,19,A);ico(42,y,'e768',BG,14);dot(193,y,3,W)
def week(y):
 for j,z in enumerate('STQQSSD'):
  x=39+j*52
  if j==1:rect(x-21,y-19,x+21,y+50,A,20)
  elif j in [0,2,4]:dot(x,y+48,2,A)
  txt(x,y,z,13,BG if j==1 else G,1,True);txt(x,y+29,str(j+11),18,BG if j==1 else W,1,True)
def section(y,z):txt(22,y,z,21,W,1)
def status():
 txt(29,29,'9:41',15,W,1);ico(305,29,'e839',W,15);ico(328,29,'e701',W,15);rect(344,23,367,35,None,4,W);rect(346,25,363,33,W,2)
 rect(128,830,262,834,W,2)
alts={};index=[]
groups=' Hoje Tarefas Diário Caixa Personas Dispositivos Conversas Conexões Ajustes'.split()
states=['','Rascunho preservado|Volte para continuar|Retomar','Sem tarefas neste filtro|Suas outras listas continuam aqui.|Limpar filtros','Nada para mostrar|Escolha outro período ou coleção.|Alterar seleção','Avisos pausados|Consulte as mensagens na Caixa.|Ver preferências','Contato pausado|Você ainda pode iniciar uma conversa.|Reativar contato','Notebook offline|A última cópia continua disponível.|Reconectar','Conexão interrompida|Resposta parcial • envio suspenso|Ver histórico','Acesso não concedido|Nenhum dado novo foi importado.|Rever acesso','Alteração não aplicada|A configuração anterior foi mantida.|Voltar']
count=Counter()
for n,k,f,title,h,a,b,cta,risk in rows:
 count[n]+=1;id=n+'-'+str(count[n]).zfill(2);g=groups[int(n)-1]
 if count[n]==1:index.append('## F'+n+' · '+g)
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
 alts[id]=alt
count=Counter()
for n,k,f,title,h,a,b,cta,risk in rows:
 count[n]+=1;id=n+'-'+str(count[n]).zfill(2)
 im=Image.new('RGB',(780,1688),BG);d=ImageDraw.Draw(im)
 root=k in ['+home','todo','timeline','+inbox','main']
 ico(32,79,'e700' if root else 'e76b',W)
 ico(352,79,'e721' if root else 'e712',W)
 txt(21,136,title,40 if root else 32,W,2 if root else 1)
 if k not in ['persona_chat','agent_chat','+live','floating_chat']:
  # O horizonte e seu reflexo
  d.arc((354,139,426,181),180,360,fill=A,width=3)
  ln(169,80,220,80,W);ln(182,84,208,84,A);ln(190,88,200,88,A)
  dot(208,73,3,W)
 if k in ['timeline','main','timeline_card_detail','+draft','knowledge_file','thread_document']:
  txt(23,182,'Terça, 12 de maio   ·   07:45',15,G)
  art(20,212,350,206)
  txt(21,456,'Caminhada no parque' if root else h,28,W,2)
  for j,z in enumerate(['O sol atravessava os pinheiros. Fiquei','mais um pouco no caminho de volta,','ouvindo os pássaros perto do lago.'] if root or k=='timeline_card_detail' else [a,b]):txt(22,500+j*28,z,18,W,2)
  wave(613);txt(24,661,'0:06  /  0:14     ·     Nota de voz',14,G)
  if root:dot(335,685,27,A);ico(335,685,'e70f',BG);bar(2)
  else:txt(24,728,cta,18,A,1)
 elif k=='+home':
  txt(22,184,'Terça-feira, 12 de maio',17,G)
  art(20,219,350,133,1)
  txt(22,399,'Próxima tarefa',15,A,1)
  txt(22,438,'Revisar a pauta',29,W,2)
  txt(22,475,'10:30    /    Trabalho',16,G)
  ln(22,505,367,505)
  item(548,'Lia deixou uma sugestão','Abrir a conversa','e8bd')
  item(623,'Caminhada no parque','Diário   ·   Áudio de 14 s','e720')
  txt(22,694,'+   Capturar',18,A,1);bar(0)
 elif k in ['todo','calendar','+home','+plan','todo_search']:
  week(204)
  if k=='calendar':
   for j in range(6):
    y=302+j*66;txt(22,y,str(j+9).zfill(2)+':00',13,G);ln(76,y,369,y)
   for y,z in [(335,'Revisar pauta'),(491,'Almoço com Lia'),(632,'Reservar sala')]:
    rect(78,y,367,y+56,'#352a21',10);rect(78,y,82,y+56,A,2);txt(95,y+26,z)
  else:
   section(313,'Meu dia' if k!='todo' else 'Hoje');txt(313,315,'1 de 4',14,G)
   for j,(z,r) in enumerate([('Revisar pauta','10:30   ·   Trabalho'),('Reservar a sala','14:00   ·   Trabalho'),('Comprar café','Na volta para casa'),('Ler as anotações','Concluída às 08:15')]):
    y=377+73*j;item(y,z,r,'e73e' if j==3 else 'ea3a','')
   txt(22,684,'+   '+('Nova tarefa' if k=='todo' else cta),18,A,1)
  if root:bar(0 if k=='+home' else 1)
 elif k in ['persona_chat','agent_chat','+live','floating_chat']:
  rect(0,105,390,180,BG);dot(195,82,25,'#583c31');txt(195,81,'L' if k=='persona_chat' else '✳',25,A,3,True)
  d.arc((326,99,454,227),28,318,fill=A,width=3);dot(223,68,3,W)
  txt(195,137,title,20,W,1,True);txt(195,166,'Agora  ·  '+('Notebook' if k=='+live' else 'Neste celular'),14,G,0,True)
  rect(107,235,370,302,'#764427',22);txt(124,268,'Como está meu dia?',17)
  txt(21,353,'Lia' if k=='persona_chat' else 'Lumen',15,A,1)
  for j,z in enumerate(['Você tem uma reunião às 10h30.','Ainda dá tempo de revisar a pauta.','Quer abrir suas anotações?']):txt(21,392+j*29,z,18)
  ln(22,513,22,569,A,3);txt(39,526,'Revisar pauta',17,W,1);txt(39,554,'Hoje às 10:30   ·   Trabalho',15,G)
  txt(22,624,cta,17,A,1);rect(60,745,370,799,PANEL,27,L);ico(30,771,'e710');txt(78,771,'Mensagem',17,G);ico(340,771,'e720')
 elif k in ['+inbox','chat_history','character_config','main_menu_drawer','knowledge_base','knowledge_directory','+sources','settings','media_library','avatar_picker','timeline_template_gallery','insight_template_gallery']:
  if k in ['media_library','avatar_picker','timeline_template_gallery','insight_template_gallery']:
   txt(22,193,h,17,G)
   for j in range(6):art(20+178*(j%2),230+146*(j//2),171,139,j)
   button(cta,744)
  else:
   rect(19,180,371,224,PANEL,14);ico(42,202,'e721',G,16);txt(64,202,'Buscar',17,G)
   data={'+sources':['Outlook','Gmail','Google Drive','GitHub','Google Agenda'],'settings':['Meu perfil','Aparência e idioma','Notificações','Personas e modelos','Conexões','Privacidade e dados'],'main_menu_drawer':['Mídia','Conhecimento','Temas e etiquetas','Memória','Personas','Ajustes'],'+inbox':['Lia','Resumo semanal','Notebook','Lembretes'],'chat_history':['Lia','Lumen no PC','Consulta local'],'character_config':['Lia','Tom','Olívia']}.get(k,[h,a,b])
   for j,z in enumerate(data):
    sub=['A pauta vence em 20 min','Seu relatório está pronto','Missão concluída','2 tarefas para hoje'][j] if k in ['+inbox','chat_history'] else ''
    item(282+j*70,z,sub,['e77b','e8a5','e787','e715','e8b7','e713'][j])
   if root:bar(3)
   else:txt(22,755,cta,17,A,1)
 elif k in ['+record','duplex_voice','speech_model_download','+orbit']:
  dot(195,330,99,None,L);dot(195,330,76,'#291d13');ico(195,330,'e720' if k!='speech_model_download' else 'e896',A,46)
  txt(195,490,h,26,W,1,True);wave(568);txt(195,635,a,17,G,0,True);button(cta,741)
 elif k in ['insight','insight_detail','model_stats','persona_weekly_metrics','data_storage']:
  txt(22,200,h,19,G);txt(22,258,a,29,W,2)
  for j,z in enumerate([74,118,56,152,91,33,61]):
   x=39+52*j;rect(x-12,480-z,x+12,480,A if j==3 else '#76614f',8);txt(x,503,'STQQSSD'[j],14,G,1,True)
  item(589,b,'Ver origem dos dados','e9d2');txt(22,695,cta,18,A,1)
 elif k in ['+gmail','+outlook','+github','+drive','+connected','+revoke','+consent','+pair','lumen_pairing','lock_screen','user_setup','+devices','esp32_board']:
  if k=='user_setup':art(20,196,350,232,1)
  else:
   dot(195,305,84,'#211f1d');ico(195,305,{'lock_screen':'e72e','lumen_pairing':'e722','+gmail':'e715','+outlook':'e715','+drive':'e8b7','+github':'e943','+revoke':'e74d'}.get(k,'e770'),A,60)
  txt(195,475,h,23,W,1,True);txt(195,526,a,17,G,0,True);txt(195,574,b,17,W,1,True);button(cta,706);txt(195,767,'Voltar',16,A,0,True)
 elif k in ['+mission','+delivery','+test','reminder_diagnosis','agent_activity','async_task_list','log_viewer','agent_state_viewer','+result','+history','+why','active_assistant','+done']:
  txt(22,215,h,24,W,2);ln(36,303,36,536,L,2)
  for j,z in enumerate([a,b,cta]):
   y=303+j*116;dot(36,y,11,M if j==0 else BG,M if j==0 else A);txt(64,y,z,18,W,1);txt(64,y+32,['Registro local','Estado atual','Próxima ação'][j],14,G)
  txt(22,719,cta+'   ›',18,A,1)
 elif k in ['+review','+conflict','backup_restore_confirm','reprocess_cards','share_preview','send_confirmation_view','floating_todo_complete','action_center','radial_menu','open_super_agent','memory_review','corrections','data_import','tavern_import']:
  art(20,194,350,205,2);im=im.point(lambda p:p*.55);d=ImageDraw.Draw(im)
  rect(0,354,390,877,PANEL,30);rect(173,366,217,371,'#696766',3)
  txt(22,423,h,24,W,1);item(502,a,'','e8a5');item(573,b,'','e8b7');button(cta,701);txt(195,766,'Cancelar',17,A,1,True)
 elif 'search' in k or k in ['topics','tag_tree','saved_views','glossary','memory','report_revisions','skills_management','agent_config_list','model_config_list','+source','personal_center','memex_auth_section','session_report']:
  rect(20,184,370,230,PANEL,15);ico(42,207,'e721',G,17);txt(66,207,h if 'search' in k else 'Buscar',17)
  section(283,'Resultados' if 'search' in k else h);item(351,a,'','e8a5');item(426,b,'','e8b7');txt(22,536,cta,17,A,1)
 else:
  edit=any(z in k for z in ['edit','capture','add','quick','documents','draft'])
  toggle=any(z in k for z in ['settings','authorization','limits','experimental','google_agenda'])
  txt(23,201,'Nome' if edit else 'Preferências' if toggle else 'Detalhes',14,G)
  rect(18,225,372,292,PANEL,16);txt(34,258,h,19,W,1,w=310)
  rect(18,321,372,462,PANEL,18)
  for j,z in enumerate([a,b]):
   y=356+j*70;txt(34,y,z,17,W,0,w=259)
   if toggle:rect(305,y-14,355,y+14,M if not j else '#49484a',14);dot(341 if not j else 319,y,12,'white')
   else:ico(341,y,'e76c',G,14)
  ln(34,391,371,391)
  if edit:
   for j,ic in enumerate(['e787','e823','e8cb','e723']):ico(42+j*57,516,ic)
   txt(22,606,'Adicionar detalhes…',17,G)
  elif toggle:txt(24,497,'As mudanças valem neste aparelho.',14,G)
  elif k in ['+repeat','todo_shortcut_settings']:week(540)
  txt(195,712,cta,18,A,1,True)
 if k=='character_config':
  rect(0,162,390,810,BG)
  txt(22,192,'Escolha com quem conversar',16,G)
  for j,(nome,papel,frase) in enumerate([('Lia','Organização','Vamos organizar seu dia?'),('Tom','Foco','Por onde quer começar?'),('Olívia','Reflexão','O que ficou de hoje?')]):
   y=286+j*148
   rosto(73,y,51,j);txt(143,y-28,nome,26,W,2);txt(143,y+3,papel,16,A,1);txt(143,y+31,frase,15,G);ln(22,y+74,365,y+74)
  txt(22,731,'+   Criar persona',17,A,1)
 elif k=='avatar_picker':
  rect(0,164,390,815,BG)
  rosto(195,317,112);txt(195,470,'Lia',28,W,2,True)
  for j in range(3):
   if not j:dot(97,557,43,None,A)
   rosto(97+j*98,557,37,j)
  txt(195,647,'Escolher da galeria',17,A,1,True);button(cta,733)
 elif k=='persona_chat':rosto(195,82,30)
 elif k in ['+inbox','chat_history']:rosto(34,282,21)
 elif k=='+home':rosto(34,548,21)
 elif k=='tavern_import':rosto(195,262,72)
 elif n=='05':rosto(195,78,30)
 elif k=='thread_document':rosto(338,455,23)
 status();im.save(D/'imagens'/(id+'.png'))
 # Alternative state keeps the actual destination visible.
 alt=alts[id]
 im=im.point(lambda p:p*.37);d=ImageDraw.Draw(im)
 if n in ['02','04','06','08']:
  rect(29,306,361,536,'#242426',28,'#414140');txt(195,356,alt[0],20,W,1,True,297);txt(195,404,alt[1],16,G,0,True,295);ln(30,465,360,465,'#464648');ln(176,465,176,535,'#464648');txt(102,500,'Cancelar',16,W,0,True);txt(266,500,alt[2],16,A,1,True,159)
 else:
  rect(0,500,390,880,PANEL,29);rect(170,513,220,518,'#716e69',3)
  txt(23,568,alt[0],24,W,1);txt(23,619,alt[1],17,G);button(alt[2],708);txt(195,771,'Fechar',17,W,0,True)
 im.save(D/'imagens'/(id+'-b.png'))
print(count)
