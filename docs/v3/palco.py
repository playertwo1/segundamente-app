from pathlib import Path
from collections import Counter
import json,re
d=Path(__file__).parent
spec="""aurora roda roda folha busca escolha trava gaveta aurora roda progresso aurora
feito semana ciclo semana folha feito folha folha busca chave semana
folha voz dupla busca gaveta gaveta pagina mapa galeria dupla pagina dupla busca escudo arvore folha pagina pagina galeria pagina arvore
etapas pilha etapas chave ciclo grafico galeria grafico etapas
chave arvore rostos folha rostos fala grafico escudo
dupla ponte ponte radar
pilha ponte etapas pagina feito fala pilha voz fala escolha escudo folha pagina
ponte escudo gaveta escolha escudo escudo trava gaveta folha chave
etapas escolha etapas radar progresso dupla cofre escudo pilha grafico escudo gaveta radar escolha chave escudo etapas escolha radar gaveta grafico rostos pilha busca gaveta escudo chave"""
defs="""aurora|Primeira luz|A hora muda a luz da paisagem. Mantenha a leitura imóvel.|1800
roda|Leque de captura|As ações se abrem a partir do botão de captura. Disponibilize a mesma escolha em lista.|640
folha|Papel de bolso|O rascunho ganha linhas de texto. Preserve a edição ao voltar.|780
busca|Lente de busca|Os resultados se reorganizam em torno do termo. Preserve o foco no campo.|600
escolha|Marca de seleção|O indicador passa à nova opção sem deslocar os itens.|460
trava|Fecho|A trava muda de estado sem mostrar o conteúdo privado. Espere o retorno do sistema.|700
gaveta|Índice lateral|O índice desliza com o gesto. Voltar recupera a posição de leitura.|520
progresso|Trilha de progresso|Mostre avanço apenas com uma medida real. Se não houver total, use o nome da etapa.|1150
chave|Interruptor de luz|A mudança de preferência combina posição, cor e texto. Reverta se a gravação falhar.|450
feito|Visto em tinta|O traço se fecha no próprio item. Mantenha a ação de desfazer acessível.|700
semana|Semana elástica|O dia escolhido se expande e mantém os dias vizinhos visíveis.|790
ciclo|Próxima volta|O arco liga duas ocorrências sem mudar a série inteira.|920
voz|Fôlego|A onda de entrada repousa ao pausar. Os níveis aqui são sintéticos.|1450
dupla|Antes e depois|Uma divisória percorre duas versões. A comparação não aplica alterações.|1050
pagina|Virada de página|O próximo trecho se revela pela margem. Preserve o ponto de retorno.|800
mapa|Ponto de encontro|A área aproximada se acomoda sob o marcador. A precisão depende da autorização.|920
galeria|Da miniatura ao detalhe|A miniatura cresce desde a posição escolhida. Voltar refaz o caminho.|750
escudo|Cortina de privacidade|O trecho privado é coberto antes da prévia. Mascarar a tela não substitui remover dados do envio.|760
arvore|Ramos de memória|A origem se ramifica em referências. Ofereça também a lista textual.|1050
etapas|Rastro do evento|Cada marco representa uma etapa observável. Nunca deduza entrega ou leitura por tempo.|1290
pilha|Correspondência|O primeiro item sai da pilha e revela o seguinte. Permita desfazer e operar sem deslizar.|780
grafico|Linha de evidência|O traço liga observações da amostra. Preserve os valores para leitores de tela.|1200
rostos|Roda de personas|Lia, Tom e Olívia trocam de posição. A escolha continua local até a confirmação.|870
fala|Resposta à vista|A fala surge perto do rosto da persona. Não mova o histórico se a pessoa estiver lendo.|980
ponte|Eco entre aparelhos|O sinal de retorno depende de confirmação remota. Em caso de queda, mantenha a pendência.|1550
radar|Janela de conexão|Uma varredura curta identifica o dispositivo. Reconhecimento ainda exige confirmação.|1220
cofre|Arquivo protegido|As páginas se agrupam em uma cópia. Só indique sucesso após verificar a integridade.|1100"""
meta={k:[title,desc,int(ms)] for k,title,desc,ms in (r.split('|') for r in defs.splitlines())}
rows=[];counts=Counter()
for row in sorted((d/'telas.txt').read_text('utf8').splitlines()):
 first,title,h,a,b,cta,risk=row.split('|');n,key=first.split();i=int(n)-1
 name=spec.splitlines()[i].split()[counts[n]];counts[n]+=1
 code=n+'-'+str(counts[n]).zfill(2)
 rows.append([code,title,h,a,b,cta,name,key])
assert list(counts.values())==list(map(lambda l:len(l.split()),spec.splitlines()))
s=(d/'palco.template').read_text('utf8').replace('ROWS_JSON',json.dumps(rows,ensure_ascii=False)).replace('META_JSON',json.dumps(meta,ensure_ascii=False))
(d/'palco.html').write_text(s,'utf8')
p=d/'atlas.html';s=p.read_text('utf8')
if 'palco.html' not in s:
 s=s.replace('<header>','<header><a style="color:#ffb26e;margin-right:16px" href="palco.html">Todas as animações</a>').replace('</style><article>','article a{color:#ffc691;display:block;padding:12px 0}header{z-index:2}</style><article>')
 for code,title,*_ in rows:
  tag=f'<b>{code} · {title}</b>';assert tag in s
  s=s.replace(tag,tag+f'<a href="palco.html#{code}">Experimentar movimento ↗</a>')
 p.write_text(s,'utf8')
assert s.count('palco.html#')==len(rows)==115
print(len(rows),len(set(r[6] for r in rows)))

lines=['# Movimento por tela · Horizonte','[Explorar o palco](palco.html) · [Atlas](atlas.html)','As 115 referências usam 27 padrões compartilhados. O palco desenha a interação em uma camada sobre a referência e dissolve para a imagem alternativa. No Flutter, animar o próprio componente, sem adicionar uma folha de demonstração. Os tempos são de estudo. Usar 140–220 ms para respostas simples e 220–340 ms para abrir detalhes. Gestos seguem o dedo. Reprodução longa só por iniciativa do usuário.','No retorno, preservar seleção e foco. Interrupção começa na posição atual. Redução de movimento troca diretamente os estados, com anúncio semântico. Nunca simular sucesso, verificar serviço e consentimento. No protótipo, o seletor de padrão leva ao primeiro exemplo daquela família.','|Tela|Ação de referência|Padrão|Estudo (ms)|','|---|---|---|---:|']
for code,title,h,a,b,cta,k,key in rows:
 lines.append(f'|{code} · {title}|{cta}|{meta[k][0]}|{meta[k][2]}|')
for title,desc,ms in meta.values():lines.extend(['','## '+title,desc])
(d/'MOVIMENTOS.md').write_text(chr(10).join(lines),'utf8')