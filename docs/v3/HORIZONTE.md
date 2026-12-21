# Horizonte · direção de arte e movimento

[Palco interativo das 115 telas](palco.html) · [Mapa para implementação](MOVIMENTOS.md)

## Segunda série · [Oito gestos interativos](gestos.html)

Arraste no desenho ou controle o tempo pela barra. Cada duração é a da demonstração. Em produção a velocidade acompanha o gesto ou a resposta real do serviço. Com movimento reduzido, mostrar só os dois estados. Pausar fora de tela. Não repetir automaticamente.

|Fatia|Cena|Aplicação no Flutter|
|---|---|---|
|01|Última luz · 2600 ms|CustomPainter com céu, órbita solar e reflexo vinculados à hora local. Permitir explorar a hora sem alterar o relógio. Não animar a cada abertura.|
|03|Tinta sonora · 1450 ms|Interpolar as amostras da onda até as linhas da transcrição. Só revelar texto real recebido, preservar áudio e edição.|
|02|Troca de trilho · 880 ms|Reordenar por arraste. Em uso direto acompanhar o dedo e assentar em 180 ms. Oferecer alternativa por menu, desfazer e manter prazo.|
|03|Revelação · 1350 ms|Recortar capa com ClipPath a partir da linha do horizonte. Em navegação normal limitar a 300 ms e aguardar desbloqueio.|
|04|Constelação · 1500 ms|Ligar fontes de um insight selecionado. Exibir as mesmas fontes como lista acessível. Não inferir vínculos pelo desenho.|
|05|Margem viva · 1180 ms|Traçar a ligação entre trecho e proposta. Só criar tarefa após confirmação separada.|
|06–07|Travessia · 2150 ms|Mostrar ida, fila e aceite por eventos distintos, nunca por cronômetro. Se o PC estiver offline, permanecer em fila com controle de cancelamento.|
|02|Eclipse · 1050 ms|Concentrar a leitura em uma tarefa. Ao sair restaurar filtros e posição, sem mudar a tarefa.|

O protótipo não acessa serviços. Teste local com Python, Playwright e Edge instalado: `python docs/v3/testar_gestos.py`. Verifica pausa, retomada, arraste e redução de movimento nas oito cenas.

Proposta visual para o Segunda Mente. [Interações](movimento.html) · [Atlas](atlas.html) · [Edição anterior](editorial/atlas.html). Os IDs e as fatias permanecem iguais.

O desenho no topo é um sol com três reflexos. É uma assinatura estática. Durante uma atividade, a Órbita de D-087 ocupa seu lugar, sem empilhar marcas. Quando terminar, remova o indicador e anuncie o resultado. Não reservar outra faixa. Em espaço reduzido, preferir o título. Manter o conteúdo imóvel. Nenhuma animação decorativa contínua.

O Diário usa ilustrações autorais de lago, mata e relevo como exemplos de capas. Uma foto escolhida pelo usuário prevalece. Não atribuir paisagem fictícia ao local de uma memória. Usar serifada em títulos de destinos e relatos, sem serifa nos controles, dados e formulários. Converter os tamanhos para estilos escaláveis. As fontes e ícones Windows do estudo são aproximações. Nunca reduzir automaticamente texto para caber como faz o gerador de referências.

|Fatia e evento|Movimento em Flutter|Alternativa acessível|
|---|---|---|
|01 · Trocar destino|Dissolver conteúdo em 180–230 ms com pilhas preservadas. O traço cobre muda de aba. Não deslocar a lista.|Troca imediata, anunciar seleção.|
|01 e 06 · Sincronizar|CustomPainter no cabeçalho, ponto no arco enquanto houver atividade real. O período de 950 ms da demonstração não mede progresso. Parar ao sair de cena e em erro.|Ponto fixo e texto de estado. Anunciar uma vez no início e no fim.|
|02 · Concluir|Em 320 ms preencher círculo, desenhar o visto e riscar o título. Atualizar contador só após persistir. Manter a posição durante a janela de desfazer. Em falha restaurar estado anterior.|Trocar ícone e contador imediatamente. Oferecer Desfazer por botão e leitor.|
|03 · Reproduzir|Ponto e cor da onda seguem posição real do player. Pausar mantém posição. Isolar pintura com RepaintBoundary, sem reconstruir a timeline.|Atualizar tempo por segundo. Sem deslocamento contínuo.|
|04 e 05 · Abrir sugestão|Folha de 320 ms com curva (0.22,0.8,0.25,1). Preservar conversa, explicitar origem, não executar ao abrir. Fechar devolve foco.|Exibir imediatamente, restringir foco à folha, aceitar Voltar.|
|07 · Conversa|Entrada de mensagem em 160 ms, só se o usuário já estiver no fim. Durante leitura de histórico, oferecer Novas mensagens.|Sem rolagem forçada. Agrupar deltas antes de anunciar.|
|08 e 09 · Conexões e ajustes|Troca local de rótulo e ícone em 140 ms. Manter confirmação sensível aberta até resultado.|Estado textual persistente, sem depender da cor.|

Usar MediaQuery.disableAnimationsOf, TickerMode e Semantics. Parar controladores em dispose e no segundo plano. Testar com texto a 200%, TalkBack, 60/120 Hz em profile, perda de rede, interrupção e toque repetido. Não transmitir sucesso por tempo decorrido. A prévia HTML é uma simulação sem áudio nem tráfego de rede. As quatro cenas interativas ilustram os fluxos principais. As demais transições são especificações.
