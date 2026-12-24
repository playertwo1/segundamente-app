from pathlib import Path
import shutil
D=Path('docs/v3')
old=D/'editorial'
if not old.exists():
 old.mkdir()
 for f in ['atlas.html','render.py','painel.png','imagens']:
  (shutil.copytree if (D/f).is_dir() else shutil.copy2)(D/f,old/f)
 (old/'atlas.html').write_text((old/'atlas.html').read_text('utf8').replace('primeira-versao/','../primeira-versao/'),'utf8')
p=(old/'render.py').read_text('utf8')
p=p.replace("BG='#090909'","BG='#090909'").replace("txt(21,137,title,34,W,1)",'''txt(21,136,title,40 if root else 32,W,2 if root else 1)
 if k not in ['persona_chat','agent_chat','+live','floating_chat']:
  # O horizonte e seu reflexo
  d.arc((354,139,426,181),180,360,fill=A,width=3)
  ln(169,80,220,80,W);ln(182,84,208,84,A);ln(190,88,200,88,A)
  dot(208,73,3,W)''')
p=p.replace("rect(13,743,377,813,'#232324',35,'#454443')","rect(13,743,377,813,'#191918',35,'#35332f')").replace("if j==active:rect(x-40,749,x+40,807,'#403631',29)","if j==active:ln(x-11,750,x+11,750,A,2)")
p=p.replace("A if j<24 else G","A if j<24 else '#77736e'").replace("ico(42,y,'e768',BG,14)","ico(42,y,'e768',BG,14);dot(193,y,3,W)")
p=p.replace("  if j==1:rect(x-21,y-19,x+21,y+50,A,20)","  if j==1:rect(x-21,y-19,x+21,y+50,A,20)\n  elif j in [0,2,4]:dot(x,y+48,2,A)")
p=p.replace(" mask=Image.new", """ # reflexos, voo e vegetação das margens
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
 mask=Image.new""")
p=p.replace("txt(24,661,'0:14   ·   Nota de voz',14,G)","txt(24,661,'0:06  /  0:14     ·     Nota de voz',14,G)")
p=p.replace("  txt(195,137,title,20,W,1,True)","""  d.arc((326,99,454,227),28,318,fill=A,width=3);dot(223,68,3,W)
  txt(195,137,title,20,W,1,True)""")
p=p.replace("  section(313,", "  section(313,")
(D/'render.py').write_text(p,'utf8')
atlas=(old/'atlas.html').read_text('utf8').replace('../primeira-versao/','editorial/').replace('<header>',"""<header><a href="movimento.html" style="color:#ffb26e;margin-right:20px">Experimentar movimentos</a>""")
(D/'atlas.html').write_text(atlas,'utf8')