from pathlib import Path
D=Path('docs/v3')
for i,n in enumerate(['lia','tom','olivia']):
 f=D/f'rostos/{i}.png'
 if f.exists():f.rename(D/f'rostos/{n}.png')
p=D/'render.py'
s=p.read_text('utf8')
if 'def rosto(' not in s:
 s=s.replace('def wave(y):','''def rosto(x,y,r,j=0):
 pic=Image.open(D/'rostos'/(['lia','tom','olivia'][j]+'.png')).convert('RGB')
 size=(4*r,4*r)
 mask=Image.new('L',size);ImageDraw.Draw(mask).ellipse((0,0,4*r-1,4*r-1),255)
 im.paste(ImageOps.fit(pic,size,method=Image.Resampling.LANCZOS),(2*(x-r),2*(y-r)),mask)
def wave(y):''')
 s=s.replace(' status();im.save',""" if k=='character_config':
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
 status();im.save""")
 p.write_text(s,'utf8')
p=D/'gestos.html';s=p.read_text('utf8')
if 'id="lia"' not in s:
 s=s.replace('<h1 id="title">','<img id="lia" hidden src="rostos/lia.png" alt="Lia" style="float:right;width:48px;height:48px;border-radius:50%;margin-top:10px"><h1 id="title">').replace('idx=i;let a=',"idx=i;$('#lia').hidden=i!==5;let a=")
 p.write_text(s,'utf8')