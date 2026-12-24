# Auditoria de projeto · Impeccable e leitura de código

Comandos executados: impeccable.cmd --help, impeccable.cmd detect lib/ui --json, impeccable.cmd context --target lib/ui --command audit e detector por arquivo via node no cli.js instalado (scan.py). Contexto retornou NO_PRODUCT_MD. Usamos o briefing e DESIGN.md como direção, sem inicializar a identidade de novo. Os 85 retornos vazios em detect.json não demonstram cobertura semântica de Dart.

Módulos identificados na skill local: craft, shape, init, document, extract, critique, audit, polish, bolder, quieter, distill, harden, onboard, animate, colorize, typeset, layout, delight, overdrive, clarify, adapt, optimize, live, generate. São instruções de trabalho. A matriz abaixo é uma revisão estática própria, não execução integral desses módulos. init e document não alteraram os documentos canônicos. live, observação em aparelho, otimização medida, avaliação de animação e contraste renderizado seguem NOT_RUN.

## Critérios transversais

shape/craft: uma intenção e um desfecho revisável por tela. extract/document: tokens e componentes em README. critique/audit: confrontar riscos com sinais locais abaixo. bolder/quieter/colorize: cobre só na ação, reduzir peso de metadados. distill/layout/typeset: título, evidência, decisão, uma coluna. clarify/onboard: verbo específico e motivo antes da permissão. adapt/harden: fonte grande, modo offline, voltar preservando estado. optimize: medir reconstrução e listas em perfil. animate/delight: confirmar no lugar em 180 ms com alternativa sem movimento. overdrive: evitar ornamentos durante leitura. generate: duas composições por ID. polish: revisar texto cortado e sequência de foco.

Os sinais contam ocorrências textuais no arquivo inteiro, inclusive auxiliares. Ausência não prova falha, pois o design system pode encapsular o controle. Cada teste abaixo é proposto.

### 01-01 · Hoje

Proposta sem implementação.

Risco de perder urgências no histórico. Na leitura por foco, anunciar “Terça, 12 de maio” antes de “Capturar”. Voltar sem perder o ponto de entrada e alcançar a ação com leitor de tela. [Revisar composição](imagens/01-01.png) e [recuperação](imagens/01-01-b.png).

### 01-02 · Atividade atual

Proposta sem implementação.

Risco de progresso fictício. Na leitura por foco, anunciar “Transcrevendo áudio” antes de “Parar transcrição”. Voltar sem perder o ponto de entrada e alcançar a ação com leitor de tela. [Revisar composição](imagens/01-02.png) e [recuperação](imagens/01-02-b.png).

### 01-03 · Capturar

ações 6, semântica explícita 0, truncamentos 4, rolagem 1, animação 2 · linha 123 `Navigator.pop(ctx);`

Risco de escolha de motor antes da intenção. Na leitura por foco, anunciar “O que você quer guardar?” antes de “Criar tarefa”. Voltar sem perder o ponto de entrada e alcançar a ação com leitor de tela. [Revisar composição](imagens/01-03.png) e [recuperação](imagens/01-03-b.png).

### 01-04 · Nota rápida

ações 7, semântica explícita 0, truncamentos 1, rolagem 0, animação 0 · linha 88 `onTap: _close,`

Risco de perder rascunho ao sair. Na leitura por foco, anunciar “Ideia para o encontro” antes de “Guardar nota”. Voltar sem perder o ponto de entrada e alcançar a ação com leitor de tela. [Revisar composição](imagens/01-04.png) e [recuperação](imagens/01-04-b.png).

### 01-05 · Busca

ações 22, semântica explícita 2, truncamentos 6, rolagem 5, animação 0 · linha 69 `child: ListenableBuilder(`

Risco de misturar tipos de resultado. Na leitura por foco, anunciar “Reunião” antes de “Filtrar resultados”. Voltar sem perder o ponto de entrada e alcançar a ação com leitor de tela. [Revisar composição](imagens/01-05.png) e [recuperação](imagens/01-05-b.png).

### 01-06 · Idioma

ações 5, semântica explícita 0, truncamentos 6, rolagem 1, animação 0 · linha 44 `onTap: onTap,`

Risco de troca sem prévia. Na leitura por foco, anunciar “Idioma do aplicativo” antes de “Aplicar idioma”. Voltar sem perder o ponto de entrada e alcançar a ação com leitor de tela. [Revisar composição](imagens/01-06.png) e [recuperação](imagens/01-06-b.png).

### 01-07 · Desbloquear

ações 8, semântica explícita 2, truncamentos 0, rolagem 0, animação 0 · linha 88 `onPressed: () => Navigator.of(ctx).pop(),`

Risco de prévia privada visível. Na leitura por foco, anunciar “Seu diário está protegido” antes de “Desbloquear”. Voltar sem perder o ponto de entrada e alcançar a ação com leitor de tela. [Revisar composição](imagens/01-07.png) e [recuperação](imagens/01-07-b.png).

### 01-08 · Biblioteca

ações 15, semântica explícita 0, truncamentos 0, rolagem 1, animação 0 · linha 47 `Navigator.of(context).pop();`

Risco de 14 destinos concorrentes. Na leitura por foco, anunciar “Diário e mídia” antes de “Abrir ajustes”. Voltar sem perder o ponto de entrada e alcançar a ação com leitor de tela. [Revisar composição](imagens/01-08.png) e [recuperação](imagens/01-08-b.png).

### 01-09 · Início

ações 12, semântica explícita 1, truncamentos 2, rolagem 1, animação 0 · linha 730 `return ValueListenableBuilder<Locale>(`

Risco de voltar à aba errada. Na leitura por foco, anunciar “Retomar de onde parei” antes de “Continuar”. Voltar sem perder o ponto de entrada e alcançar a ação com leitor de tela. [Revisar composição](imagens/01-09.png) e [recuperação](imagens/01-09-b.png).

### 01-10 · Atalhos

ações 0, semântica explícita 0, truncamentos 2, rolagem 1, animação 6 · Inspecionar controle no widget consumidor.

Risco de gesto difícil de descobrir. Na leitura por foco, anunciar “Acesso rápido” antes de “Ver como lista”. Voltar sem perder o ponto de entrada e alcançar a ação com leitor de tela. [Revisar composição](imagens/01-10.png) e [recuperação](imagens/01-10-b.png).

### 01-11 · Voz offline

ações 4, semântica explícita 0, truncamentos 0, rolagem 0, animação 0 · linha 169 `Navigator.of(context).pop(result);`

Risco de consumo inesperado. Na leitura por foco, anunciar “Português do Brasil” antes de “Baixar modelo”. Voltar sem perder o ponto de entrada e alcançar a ação com leitor de tela. [Revisar composição](imagens/01-11.png) e [recuperação](imagens/01-11-b.png).

### 01-12 · Boas-vindas

ações 4, semântica explícita 0, truncamentos 2, rolagem 1, animação 0 · linha 152 `final completedStorageSetup = await Navigator.push<bool>(`

Risco de cadastro obrigatório. Na leitura por foco, anunciar “Comece pelo diário” antes de “Continuar”. Voltar sem perder o ponto de entrada e alcançar a ação com leitor de tela. [Revisar composição](imagens/01-12.png) e [recuperação](imagens/01-12-b.png).

### 02-01 · Tarefa concluída

Proposta sem implementação.

Risco de perder próxima ocorrência. Na leitura por foco, anunciar “Pauta revisada” antes de “Desfazer conclusão”. Repetir a ação após rotação e verificar que não há duas mutações. [Revisar composição](imagens/02-01.png) e [recuperação](imagens/02-01-b.png).

### 02-02 · Planejar o dia

Proposta sem implementação.

Risco de mudar vencimento ao planejar. Na leitura por foco, anunciar “2 escolhidas para hoje” antes de “Incluir no meu dia”. Repetir a ação após rotação e verificar que não há duas mutações. [Revisar composição](imagens/02-02.png) e [recuperação](imagens/02-02-b.png).

### 02-03 · Repetição

Proposta sem implementação.

Risco de mudar toda a série. Na leitura por foco, anunciar “Toda terça-feira” antes de “Salvar repetição”. Repetir a ação após rotação e verificar que não há duas mutações. [Revisar composição](imagens/02-03.png) e [recuperação](imagens/02-03-b.png).

### 02-04 · Agenda

ações 6, semântica explícita 1, truncamentos 9, rolagem 2, animação 1 · linha 142 `return ListenableBuilder(`

Risco de confundir tarefa com evento. Na leitura por foco, anunciar “12 mai    Terça-feira” antes de “Ver semana”. Repetir a ação após rotação e verificar que não há duas mutações. [Revisar composição](imagens/02-04.png) e [recuperação](imagens/02-04-b.png).

### 02-05 · Adicionar rápido

ações 0, semântica explícita 0, truncamentos 0, rolagem 0, animação 0 · Inspecionar controle no widget consumidor.

Risco de campos demais na captura. Na leitura por foco, anunciar “Comprar café” antes de “Adicionar”. Repetir a ação após rotação e verificar que não há duas mutações. [Revisar composição](imagens/02-05.png) e [recuperação](imagens/02-05-b.png).

### 02-06 · Concluir tarefa

ações 0, semântica explícita 0, truncamentos 0, rolagem 0, animação 0 · Inspecionar controle no widget consumidor.

Risco de encerrar série por engano. Na leitura por foco, anunciar “Preparar o café” antes de “Concluir”. Repetir a ação após rotação e verificar que não há duas mutações. [Revisar composição](imagens/02-06.png) e [recuperação](imagens/02-06-b.png).

### 02-07 · Editar tarefa

ações 33, semântica explícita 4, truncamentos 1, rolagem 4, animação 1 · linha 137 `return InkWell(onTap: onTap, child: line);`

Risco de confusão entre alarme e prazo. Na leitura por foco, anunciar “Revisar pauta” antes de “Salvar tarefa”. Repetir a ação após rotação e verificar que não há duas mutações. [Revisar composição](imagens/02-07.png) e [recuperação](imagens/02-07-b.png).

### 02-08 · Criar tarefa

ações 7, semântica explícita 0, truncamentos 1, rolagem 1, animação 0 · linha 181 `Navigator.of(context).pop(`

Risco de data interpretada sem revisão. Na leitura por foco, anunciar “Ligar amanhã às 10h” antes de “Criar tarefa”. Repetir a ação após rotação e verificar que não há duas mutações. [Revisar composição](imagens/02-08.png) e [recuperação](imagens/02-08-b.png).

### 02-09 · Buscar tarefas

ações 4, semântica explícita 1, truncamentos 0, rolagem 4, animação 0 · linha 67 `return ListenableBuilder(`

Risco de confundir concluídas com abertas. Na leitura por foco, anunciar “Pauta” antes de “Mostrar filtros”. Repetir a ação após rotação e verificar que não há duas mutações. [Revisar composição](imagens/02-09.png) e [recuperação](imagens/02-09-b.png).

### 02-10 · Atalhos de tarefas

ações 4, semântica explícita 0, truncamentos 0, rolagem 1, animação 0 · linha 38 `body: ListenableBuilder(`

Risco de ação acidental na tela bloqueada. Na leitura por foco, anunciar “Na tela inicial” antes de “Aplicar atalhos”. Repetir a ação após rotação e verificar que não há duas mutações. [Revisar composição](imagens/02-10.png) e [recuperação](imagens/02-10-b.png).

### 02-11 · Tarefas

ações 17, semântica explícita 4, truncamentos 2, rolagem 5, animação 4 · linha 184 `Navigator.of(context).pop();`

Risco de atrasos escondidos por filtros. Na leitura por foco, anunciar “Hoje   3     Próximas   5” antes de “Nova tarefa”. Repetir a ação após rotação e verificar que não há duas mutações. [Revisar composição](imagens/02-11.png) e [recuperação](imagens/02-11-b.png).

### 03-01 · Revisar nota

Proposta sem implementação.

Risco de transcrição incorreta. Na leitura por foco, anunciar “Ideia para o encontro” antes de “Salvar no diário”. Abrir a fonte e voltar à posição sem perder a seleção. [Revisar composição](imagens/03-01.png) e [recuperação](imagens/03-01-b.png).

### 03-02 · Gravar nota

Proposta sem implementação.

Risco de salvar gravação sem revisão. Na leitura por foco, anunciar “00:14   Gravando” antes de “Encerrar e revisar”. Abrir a fonte e voltar à posição sem perder a seleção. [Revisar composição](imagens/03-02.png) e [recuperação](imagens/03-02-b.png).

### 03-03 · Correções

ações 2, semântica explícita 0, truncamentos 0, rolagem 1, animação 0 · linha 40 `return ListenableBuilder(`

Risco de alterar original sem perceber. Na leitura por foco, anunciar “Trecho reconhecido” antes de “Confirmar correção”. Abrir a fonte e voltar à posição sem perder a seleção. [Revisar composição](imagens/03-03.png) e [recuperação](imagens/03-03-b.png).

### 03-04 · Glossário

ações 2, semântica explícita 0, truncamentos 0, rolagem 1, animação 0 · linha 51 `return ListenableBuilder(`

Risco de alteração sem noção de impacto. Na leitura por foco, anunciar “Termos pessoais” antes de “Editar termo”. Abrir a fonte e voltar à posição sem perder a seleção. [Revisar composição](imagens/03-04.png) e [recuperação](imagens/03-04-b.png).

### 03-05 · Conhecimento

ações 12, semântica explícita 0, truncamentos 4, rolagem 2, animação 0 · linha 53 `return ListenableBuilder(`

Risco de árvore profunda. Na leitura por foco, anunciar “Recentes” antes de “Buscar arquivos”. Abrir a fonte e voltar à posição sem perder a seleção. [Revisar composição](imagens/03-05.png) e [recuperação](imagens/03-05-b.png).

### 03-06 · Pasta

ações 1, semântica explícita 0, truncamentos 0, rolagem 2, animação 0 · linha 155 `onTap: () {`

Risco de perder caminho de volta. Na leitura por foco, anunciar “Referências” antes de “Abrir arquivo”. Abrir a fonte e voltar à posição sem perder a seleção. [Revisar composição](imagens/03-06.png) e [recuperação](imagens/03-06-b.png).

### 03-07 · Leitura

ações 2, semântica explícita 0, truncamentos 0, rolagem 2, animação 0 · linha 238 `onPressed: _isDownloading ? null : _downloadFile,`

Risco de linhas longas sem contexto. Na leitura por foco, anunciar “Guia de reuniões” antes de “Ver fontes”. Abrir a fonte e voltar à posição sem perder a seleção. [Revisar composição](imagens/03-07.png) e [recuperação](imagens/03-07-b.png).

### 03-08 · Escolher local

ações 10, semântica explícita 2, truncamentos 4, rolagem 1, animação 0 · linha 330 `Navigator.pop(context, result);`

Risco de precisão desnecessária. Na leitura por foco, anunciar “Buscar um lugar” antes de “Confirmar local”. Abrir a fonte e voltar à posição sem perder a seleção. [Revisar composição](imagens/03-08.png) e [recuperação](imagens/03-08-b.png).

### 03-09 · Mídia

ações 11, semântica explícita 1, truncamentos 10, rolagem 13, animação 0 · linha 60 `return ListenableBuilder(`

Risco de perder vínculo com registro. Na leitura por foco, anunciar “Maio • 12 arquivos” antes de “Selecionar”. Abrir a fonte e voltar à posição sem perder a seleção. [Revisar composição](imagens/03-09.png) e [recuperação](imagens/03-09-b.png).

### 03-10 · Revisar memória

ações 9, semântica explícita 0, truncamentos 2, rolagem 1, animação 0 · linha 75 `return ListenableBuilder(`

Risco de substituição silenciosa. Na leitura por foco, anunciar “Sugestão de atualização” antes de “Aceitar alteração”. Abrir a fonte e voltar à posição sem perder a seleção. [Revisar composição](imagens/03-10.png) e [recuperação](imagens/03-10-b.png).

### 03-11 · Memória

ações 0, semântica explícita 0, truncamentos 0, rolagem 2, animação 0 · linha 43 `return ListenableBuilder(`

Risco de fato sem procedência. Na leitura por foco, anunciar “O que o Lumen lembra” antes de “Revisar memória”. Abrir a fonte e voltar à posição sem perder a seleção. [Revisar composição](imagens/03-11.png) e [recuperação](imagens/03-11-b.png).

### 03-12 · Versões

ações 0, semântica explícita 0, truncamentos 2, rolagem 1, animação 0 · linha 29 `return ListenableBuilder(`

Risco de restauração da versão errada. Na leitura por foco, anunciar “Resumo semanal” antes de “Comparar versões”. Abrir a fonte e voltar à posição sem perder a seleção. [Revisar composição](imagens/03-12.png) e [recuperação](imagens/03-12-b.png).

### 03-13 · Buscas salvas

ações 13, semântica explícita 1, truncamentos 4, rolagem 2, animação 0 · linha 58 `onPressed: () => Navigator.pop(context, false),`

Risco de filtro ativo invisível. Na leitura por foco, anunciar “Meus filtros” antes de “Editar filtros”. Abrir a fonte e voltar à posição sem perder a seleção. [Revisar composição](imagens/03-13.png) e [recuperação](imagens/03-13-b.png).

### 03-14 · Compartilhar

ações 4, semântica explícita 0, truncamentos 0, rolagem 0, animação 0 · linha 66 `onTap: onToggleStyle,`

Risco de vazar metadados. Na leitura por foco, anunciar “Caminhada no parque” antes de “Escolher destino”. Abrir a fonte e voltar à posição sem perder a seleção. [Revisar composição](imagens/03-14.png) e [recuperação](imagens/03-14-b.png).

### 03-15 · Etiquetas

ações 3, semântica explícita 1, truncamentos 2, rolagem 1, animação 0 · linha 31 `return ListenableBuilder(`

Risco de recuos ilegíveis. Na leitura por foco, anunciar “Minhas etiquetas” antes de “Criar etiqueta”. Abrir a fonte e voltar à posição sem perder a seleção. [Revisar composição](imagens/03-15.png) e [recuperação](imagens/03-15-b.png).

### 03-16 · Novo documento

ações 7, semântica explícita 0, truncamentos 1, rolagem 1, animação 0 · linha 126 `onTap: () async {`

Risco de documento sem origem. Na leitura por foco, anunciar “Título do documento” antes de “Criar documento”. Abrir a fonte e voltar à posição sem perder a seleção. [Revisar composição](imagens/03-16.png) e [recuperação](imagens/03-16-b.png).

### 03-17 · Documento

ações 7, semântica explícita 3, truncamentos 1, rolagem 1, animação 0 · linha 58 `onPressed: () => Navigator.of(context).pop(),`

Risco de perder fio de origem. Na leitura por foco, anunciar “Plano da semana” antes de “Voltar à conversa”. Abrir a fonte e voltar à posição sem perder a seleção. [Revisar composição](imagens/03-17.png) e [recuperação](imagens/03-17-b.png).

### 03-18 · Registro

ações 21, semântica explícita 1, truncamentos 14, rolagem 5, animação 0 · linha 383 `onPressed: () => Navigator.pop(context),`

Risco de origem do resumo incerta. Na leitura por foco, anunciar “Caminhada no parque” antes de “Ouvir áudio”. Abrir a fonte e voltar à posição sem perder a seleção. [Revisar composição](imagens/03-18.png) e [recuperação](imagens/03-18-b.png).

### 03-19 · Modelos de registro

ações 2, semântica explícita 0, truncamentos 0, rolagem 2, animação 0 · linha 121 `onTap: () => _openPreview(context, templateId, data, title),`

Risco de aplicar sem prévia. Na leitura por foco, anunciar “Diário de viagem” antes de “Usar modelo”. Abrir a fonte e voltar à posição sem perder a seleção. [Revisar composição](imagens/03-19.png) e [recuperação](imagens/03-19-b.png).

### 03-20 · Diário

ações 22, semântica explícita 3, truncamentos 4, rolagem 4, animação 2 · linha 134 `onPressed: () => Navigator.pop(ctx, false),`

Risco de cartões extensos ocultam o dia. Na leitura por foco, anunciar “Terça, 12 de maio” antes de “Novo registro”. Abrir a fonte e voltar à posição sem perder a seleção. [Revisar composição](imagens/03-20.png) e [recuperação](imagens/03-20-b.png).

### 03-21 · Temas

ações 11, semântica explícita 1, truncamentos 4, rolagem 2, animação 0 · linha 42 `return ListenableBuilder(`

Risco de confundir inferência com tag. Na leitura por foco, anunciar “Assuntos recorrentes” antes de “Explorar tema”. Abrir a fonte e voltar à posição sem perder a seleção. [Revisar composição](imagens/03-21.png) e [recuperação](imagens/03-21-b.png).

### 04-01 · Entrega do aviso

Proposta sem implementação.

Risco de tratar publicação como leitura. Na leitura por foco, anunciar “Salva às 09:04” antes de “Abrir canal”. Simular ausência de dados e conferir que o motivo é anunciado. [Revisar composição](imagens/04-01.png) e [recuperação](imagens/04-01-b.png).

### 04-02 · Caixa

Proposta sem implementação.

Risco de perder aviso dispensado. Na leitura por foco, anunciar “Novidades” antes de “Abrir conversa”. Simular ausência de dados e conferir que o motivo é anunciado. [Revisar composição](imagens/04-02.png) e [recuperação](imagens/04-02-b.png).

### 04-03 · Testar notificação

Proposta sem implementação.

Risco de atribuir leitura ao sistema. Na leitura por foco, anunciar “Teste local enviado” antes de “Confirmar que vi”. Simular ausência de dados e conferir que o motivo é anunciado. [Revisar composição](imagens/04-03.png) e [recuperação](imagens/04-03-b.png).

### 04-04 · Assistente ativo

ações 14, semântica explícita 0, truncamentos 0, rolagem 1, animação 0 · linha 160 `onPressed: _load,`

Risco de avisos sobrepostos. Na leitura por foco, anunciar “Quando me avisar” antes de “Salvar regras”. Simular ausência de dados e conferir que o motivo é anunciado. [Revisar composição](imagens/04-04.png) e [recuperação](imagens/04-04-b.png).

### 04-05 · Assistente

ações 15, semântica explícita 0, truncamentos 1, rolagem 1, animação 0 · linha 107 `return ListenableBuilder(`

Risco de interrupção sem saída. Na leitura por foco, anunciar “Próxima ação” antes de “Abrir tarefa”. Simular ausência de dados e conferir que o motivo é anunciado. [Revisar composição](imagens/04-05.png) e [recuperação](imagens/04-05-b.png).

### 04-06 · Análise

ações 5, semântica explícita 0, truncamentos 0, rolagem 1, animação 0 · linha 391 `onPressed: _fetchDetail,`

Risco de confundir correlação com conselho. Na leitura por foco, anunciar “Manhãs mais livres” antes de “Planejar um bloco”. Simular ausência de dados e conferir que o motivo é anunciado. [Revisar composição](imagens/04-06.png) e [recuperação](imagens/04-06-b.png).

### 04-07 · Modelos de análise

ações 0, semântica explícita 0, truncamentos 0, rolagem 1, animação 0 · Inspecionar controle no widget consumidor.

Risco de custo e dados pouco claros. Na leitura por foco, anunciar “Revisão semanal” antes de “Gerar prévia”. Simular ausência de dados e conferir que o motivo é anunciado. [Revisar composição](imagens/04-07.png) e [recuperação](imagens/04-07-b.png).

### 04-08 · Insights

ações 12, semântica explícita 0, truncamentos 0, rolagem 3, animação 0 · linha 97 `onPressed: isPinning ? null : () => _onTogglePin(vm, item),`

Risco de número sem denominador. Na leitura por foco, anunciar “Sua semana” antes de “Ver análise”. Simular ausência de dados e conferir que o motivo é anunciado. [Revisar composição](imagens/04-08.png) e [recuperação](imagens/04-08-b.png).

### 04-09 · Diagnóstico

ações 4, semântica explícita 0, truncamentos 0, rolagem 1, animação 0 · linha 157 `onPressed: _busy ? null : _load,`

Risco de confundir permissão com entrega. Na leitura por foco, anunciar “Lembretes aproximados” antes de “Ver ajustes Android”. Simular ausência de dados e conferir que o motivo é anunciado. [Revisar composição](imagens/04-09.png) e [recuperação](imagens/04-09-b.png).

### 05-01 · Contato da Lia

Proposta sem implementação.

Risco de fadiga de alertas. Na leitura por foco, anunciar “Sugestões pessoais” antes de “Salvar preferência”. Revogar contato no meio do fluxo e verificar que não sai aviso. [Revisar composição](imagens/05-01.png) e [recuperação](imagens/05-01-b.png).

### 05-02 · Por que recebi?

Proposta sem implementação.

Risco de inferência opaca. Na leitura por foco, anunciar “A pauta vence hoje” antes de “Marcar como útil”. Revogar contato no meio do fluxo e verificar que não sai aviso. [Revisar composição](imagens/05-02.png) e [recuperação](imagens/05-02-b.png).

### 05-03 · Imagem da persona

ações 2, semântica explícita 1, truncamentos 0, rolagem 1, animação 0 · linha 69 `if (avatar != null && context.mounted) Navigator.pop(context, avatar);`

Risco de substituição acidental. Na leitura por foco, anunciar “Foto da Lia” antes de “Aplicar imagem”. Revogar contato no meio do fluxo e verificar que não sai aviso. [Revisar composição](imagens/05-03.png) e [recuperação](imagens/05-03-b.png).

### 05-04 · Editar persona

ações 27, semântica explícita 1, truncamentos 17, rolagem 5, animação 0 · linha 96 `onPressed: () => Navigator.of(context).pop(false),`

Risco de estilo confundido com poderes. Na leitura por foco, anunciar “Lia” antes de “Salvar persona”. Revogar contato no meio do fluxo e verificar que não sai aviso. [Revisar composição](imagens/05-04.png) e [recuperação](imagens/05-04-b.png).

### 05-05 · Personas

ações 27, semântica explícita 1, truncamentos 17, rolagem 5, animação 0 · linha 96 `onPressed: () => Navigator.of(context).pop(false),`

Risco de papel pouco explícito. Na leitura por foco, anunciar “Lia • Organização” antes de “Conversar”. Revogar contato no meio do fluxo e verificar que não sai aviso. [Revisar composição](imagens/05-05.png) e [recuperação](imagens/05-05-b.png).

### 05-06 · Lia

ações 11, semântica explícita 3, truncamentos 7, rolagem 4, animação 4 · linha 179 `Navigator.pop(context);`

Risco de ação automática implícita. Na leitura por foco, anunciar “Bom dia!” antes de “Revisar sugestão”. Revogar contato no meio do fluxo e verificar que não sai aviso. [Revisar composição](imagens/05-06.png) e [recuperação](imagens/05-06-b.png).

### 05-07 · Semana da Lia

ações 5, semântica explícita 0, truncamentos 0, rolagem 1, animação 0 · linha 114 `return ListenableBuilder(`

Risco de volume confundido com valor. Na leitura por foco, anunciar “3 mensagens” antes de “Ajustar frequência”. Revogar contato no meio do fluxo e verificar que não sai aviso. [Revisar composição](imagens/05-07.png) e [recuperação](imagens/05-07-b.png).

### 05-08 · Importar persona

ações 6, semântica explícita 0, truncamentos 0, rolagem 2, animação 0 · linha 159 `Navigator.of(context).pop(character);`

Risco de confiar em prompt externo. Na leitura por foco, anunciar “Prévia • Lia” antes de “Revisar importação”. Revogar contato no meio do fluxo e verificar que não sai aviso. [Revisar composição](imagens/05-08.png) e [recuperação](imagens/05-08-b.png).

### 06-01 · Conflito

Proposta sem implementação.

Risco de perder mudança concorrente. Na leitura por foco, anunciar “Duas edições da pauta” antes de “Escolher versão”. Revogar o aparelho e tentar novamente sem reusar a sessão. [Revisar composição](imagens/06-01.png) e [recuperação](imagens/06-01-b.png).

### 06-02 · Dispositivos

Proposta sem implementação.

Risco de estado online enganoso. Na leitura por foco, anunciar “Notebook autorizado” antes de “Revisar acesso”. Revogar o aparelho e tentar novamente sem reusar a sessão. [Revisar composição](imagens/06-02.png) e [recuperação](imagens/06-02-b.png).

### 06-03 · Confirmar vínculo

Proposta sem implementação.

Risco de vincular PC incorreto. Na leitura por foco, anunciar “Notebook da sala” antes de “Confirmar aparelho”. Revogar o aparelho e tentar novamente sem reusar a sessão. [Revisar composição](imagens/06-03.png) e [recuperação](imagens/06-03-b.png).

### 06-04 · Conectar Lumen

ações 10, semântica explícita 0, truncamentos 1, rolagem 1, animação 0 · linha 45 `await Navigator.of(context).push<void>(`

Risco de QR pequeno no PC. Na leitura por foco, anunciar “Abra o Lumen no PC” antes de “Ler código”. Revogar o aparelho e tentar novamente sem reusar a sessão. [Revisar composição](imagens/06-04.png) e [recuperação](imagens/06-04-b.png).

### 07-01 · Histórico do PC

Proposta sem implementação.

Risco de reexecutar ao abrir. Na leitura por foco, anunciar “Conversa arquivada” antes de “Ver mensagens”. Interromper e retomar sem reenviar conteúdo. [Revisar composição](imagens/07-01.png) e [recuperação](imagens/07-01-b.png).

### 07-02 · Lumen no PC

Proposta sem implementação.

Risco de cancelamento incerto. Na leitura por foco, anunciar “Notebook • Ao vivo” antes de “Interromper”. Interromper e retomar sem reenviar conteúdo. [Revisar composição](imagens/07-02.png) e [recuperação](imagens/07-02-b.png).

### 07-03 · Missão

Proposta sem implementação.

Risco de execução tardia. Na leitura por foco, anunciar “Preparar resumo” antes de “Solicitar cancelamento”. Interromper e retomar sem reenviar conteúdo. [Revisar composição](imagens/07-03.png) e [recuperação](imagens/07-03-b.png).

### 07-04 · Resultado da missão

Proposta sem implementação.

Risco de aceitar sem evidência. Na leitura por foco, anunciar “Resumo disponível” antes de “Revisar resultado”. Interromper e retomar sem reenviar conteúdo. [Revisar composição](imagens/07-04.png) e [recuperação](imagens/07-04-b.png).

### 07-05 · Revisão

Proposta sem implementação.

Risco de aceite remoto indevido. Na leitura por foco, anunciar “Criar tarefa local?” antes de “Confirmar criação”. Interromper e retomar sem reenviar conteúdo. [Revisar composição](imagens/07-05.png) e [recuperação](imagens/07-05-b.png).

### 07-06 · Conversa

ações 34, semântica explícita 7, truncamentos 31, rolagem 5, animação 6 · linha 787 `Navigator.of(context).pop();`

Risco de motor ativo ambíguo. Na leitura por foco, anunciar “Lumen no celular” antes de “Escrever mensagem”. Interromper e retomar sem reenviar conteúdo. [Revisar composição](imagens/07-06.png) e [recuperação](imagens/07-06-b.png).

### 07-07 · Conversas

ações 5, semântica explícita 0, truncamentos 4, rolagem 1, animação 0 · linha 84 `onPressed: () => Navigator.of(context).pop(false),`

Risco de misturar origens. Na leitura por foco, anunciar “Recentes” antes de “Buscar conversa”. Interromper e retomar sem reenviar conteúdo. [Revisar composição](imagens/07-07.png) e [recuperação](imagens/07-07-b.png).

### 07-08 · Conversa por voz

ações 7, semântica explícita 2, truncamentos 0, rolagem 1, animação 0 · linha 76 `child: ListenableBuilder(`

Risco de gravação imperceptível. Na leitura por foco, anunciar “Ouvindo…” antes de “Parar de ouvir”. Interromper e retomar sem reenviar conteúdo. [Revisar composição](imagens/07-08.png) e [recuperação](imagens/07-08-b.png).

### 07-09 · Conversa rápida

ações 2, semântica explícita 0, truncamentos 0, rolagem 0, animação 0 · linha 54 `SystemNavigator.pop();`

Risco de perder contexto ao expandir. Na leitura por foco, anunciar “Consulta local” antes de “Abrir conversa”. Interromper e retomar sem reenviar conteúdo. [Revisar composição](imagens/07-09.png) e [recuperação](imagens/07-09-b.png).

### 07-10 · Abrir assistente

ações 0, semântica explícita 0, truncamentos 0, rolagem 0, animação 0 · Inspecionar controle no widget consumidor.

Risco de modo de escrita pouco claro. Na leitura por foco, anunciar “Escolha o contexto” antes de “Continuar”. Interromper e retomar sem reenviar conteúdo. [Revisar composição](imagens/07-10.png) e [recuperação](imagens/07-10-b.png).

### 07-11 · Revisar envio

ações 2, semântica explícita 0, truncamentos 0, rolagem 1, animação 0 · linha 97 `onPressed: onCancel,`

Risco de anexo inesperado. Na leitura por foco, anunciar “Mensagem para o modelo” antes de “Confirmar envio”. Interromper e retomar sem reenviar conteúdo. [Revisar composição](imagens/07-11.png) e [recuperação](imagens/07-11-b.png).

### 07-12 · Editar resumo

ações 17, semântica explícita 1, truncamentos 4, rolagem 1, animação 0 · linha 110 `onPressed: () => Navigator.pop(context, false),`

Risco de reescrever evidência. Na leitura por foco, anunciar “Ajustar decisão” antes de “Salvar ajuste”. Interromper e retomar sem reenviar conteúdo. [Revisar composição](imagens/07-12.png) e [recuperação](imagens/07-12-b.png).

### 07-13 · Resumo da conversa

ações 2, semântica explícita 0, truncamentos 0, rolagem 0, animação 0 · linha 66 `onPressed: () {`

Risco de resumo tomado como execução. Na leitura por foco, anunciar “Plano de terça” antes de “Revisar tarefa”. Interromper e retomar sem reenviar conteúdo. [Revisar composição](imagens/07-13.png) e [recuperação](imagens/07-13-b.png).

### 08-01 · Conta conectada

Proposta sem implementação.

Risco de conta ativa invisível. Na leitura por foco, anunciar “Acesso concedido” antes de “Ver itens recentes”. Negar o escopo e garantir que a conta anterior permanece isolada. [Revisar composição](imagens/08-01.png) e [recuperação](imagens/08-01-b.png).

### 08-02 · Revisar acesso

Proposta sem implementação.

Risco de enviar conteúdo ao modelo. Na leitura por foco, anunciar “Destino • Neste aparelho” antes de “Autorizar leitura”. Negar o escopo e garantir que a conta anterior permanece isolada. [Revisar composição](imagens/08-02.png) e [recuperação](imagens/08-02-b.png).

### 08-03 · Google Drive

Proposta sem implementação.

Risco de indexação involuntária. Na leitura por foco, anunciar “Selecionar arquivo” antes de “Abrir seletor”. Negar o escopo e garantir que a conta anterior permanece isolada. [Revisar composição](imagens/08-03.png) e [recuperação](imagens/08-03-b.png).

### 08-04 · GitHub

Proposta sem implementação.

Risco de acesso à organização inteira. Na leitura por foco, anunciar “Repositórios selecionados” antes de “Escolher repositórios”. Negar o escopo e garantir que a conta anterior permanece isolada. [Revisar composição](imagens/08-04.png) e [recuperação](imagens/08-04-b.png).

### 08-05 · Gmail

Proposta sem implementação.

Risco de leitura integral desnecessária. Na leitura por foco, anunciar “Cabeçalhos de e-mail” antes de “Conectar Gmail”. Negar o escopo e garantir que a conta anterior permanece isolada. [Revisar composição](imagens/08-05.png) e [recuperação](imagens/08-05-b.png).

### 08-06 · Outlook

Proposta sem implementação.

Risco de acesso amplo à caixa. Na leitura por foco, anunciar “Assuntos e remetentes” antes de “Conectar conta”. Negar o escopo e garantir que a conta anterior permanece isolada. [Revisar composição](imagens/08-06.png) e [recuperação](imagens/08-06-b.png).

### 08-07 · Desconectar

Proposta sem implementação.

Risco de retenção invisível. Na leitura por foco, anunciar “Gmail neste aparelho” antes de “Desconectar Gmail”. Negar o escopo e garantir que a conta anterior permanece isolada. [Revisar composição](imagens/08-07.png) e [recuperação](imagens/08-07-b.png).

### 08-08 · Conexões

Proposta sem implementação.

Risco de consentimento genérico. Na leitura por foco, anunciar “Contas e arquivos” antes de “Escolher serviço”. Negar o escopo e garantir que a conta anterior permanece isolada. [Revisar composição](imagens/08-08.png) e [recuperação](imagens/08-08-b.png).

### 08-09 · Item externo

Proposta sem implementação.

Risco de duplicar tarefa por reimportação. Na leitura por foco, anunciar “Revisão solicitada” antes de “Propor tarefa”. Negar o escopo e garantir que a conta anterior permanece isolada. [Revisar composição](imagens/08-09.png) e [recuperação](imagens/08-09-b.png).

### 08-10 · Google Agenda

ações 2, semântica explícita 0, truncamentos 0, rolagem 0, animação 0 · linha 89 `onPressed: onDisconnect,`

Risco de confundir conta com Gmail. Na leitura por foco, anunciar “Calendário vinculado” antes de “Gerenciar acesso”. Negar o escopo e garantir que a conta anterior permanece isolada. [Revisar composição](imagens/08-10.png) e [recuperação](imagens/08-10-b.png).

### 09-01 · Atividade

ações 2, semântica explícita 0, truncamentos 0, rolagem 3, animação 0 · linha 35 `return ListenableBuilder(`

Risco de fila sem resultado legível. Na leitura por foco, anunciar “Hoje • 09:12” antes de “Ver execução”. Sair sem salvar e conferir que a configuração original permanece. [Revisar composição](imagens/09-01.png) e [recuperação](imagens/09-01-b.png).

### 09-02 · Motores e agentes

ações 4, semântica explícita 0, truncamentos 3, rolagem 1, animação 0 · linha 137 `onPressed: () async {`

Risco de nomes internos opacos. Na leitura por foco, anunciar “Agentes ativos” antes de “Ajustar agente”. Sair sem salvar e conferir que a configuração original permanece. [Revisar composição](imagens/09-02.png) e [recuperação](imagens/09-02-b.png).

### 09-03 · Estado do agente

ações 4, semântica explícita 0, truncamentos 6, rolagem 2, animação 0 · linha 166 `onPressed: _loadStates,`

Risco de expor prompt privado. Na leitura por foco, anunciar “Última execução” antes de “Ver etapas”. Sair sem salvar e conferir que a configuração original permanece. [Revisar composição](imagens/09-03.png) e [recuperação](imagens/09-03-b.png).

### 09-04 · Configurar IA

ações 7, semântica explícita 0, truncamentos 0, rolagem 1, animação 0 · linha 53 `await Navigator.push<bool>(`

Risco de enviar dados sem aviso. Na leitura por foco, anunciar “Escolha o provedor” antes de “Testar conexão”. Sair sem salvar e conferir que a configuração original permanece. [Revisar composição](imagens/09-04.png) e [recuperação](imagens/09-04-b.png).

### 09-05 · Processamento

ações 2, semântica explícita 0, truncamentos 2, rolagem 3, animação 0 · linha 170 `onTap: () => _showTaskDetail(task),`

Risco de repetir trabalho já salvo. Na leitura por foco, anunciar “1 pendência” antes de “Tentar novamente”. Sair sem salvar e conferir que a configuração original permanece. [Revisar composição](imagens/09-05.png) e [recuperação](imagens/09-05-b.png).

### 09-06 · Confirmar restauração

ações 2, semântica explícita 0, truncamentos 0, rolagem 1, animação 0 · linha 63 `onPressed: () => Navigator.pop(context, false),`

Risco de perda de dados recentes. Na leitura por foco, anunciar “Cópia de 10 mai” antes de “Revisar substituição”. Sair sem salvar e conferir que a configuração original permanece. [Revisar composição](imagens/09-06.png) e [recuperação](imagens/09-06-b.png).

### 09-07 · Cópias de segurança

ações 21, semântica explícita 1, truncamentos 2, rolagem 2, animação 0 · linha 474 `onTap: () async {`

Risco de confundir sync com backup. Na leitura por foco, anunciar “Última cópia • 10 mai” antes de “Criar cópia”. Sair sem salvar e conferir que a configuração original permanece. [Revisar composição](imagens/09-07.png) e [recuperação](imagens/09-07-b.png).

### 09-08 · Agente personalizado

ações 18, semântica explícita 0, truncamentos 3, rolagem 2, animação 0 · linha 89 `onPressed: () => Navigator.pop(ctx, false),`

Risco de privilégios implícitos. Na leitura por foco, anunciar “Revisor de notas” antes de “Revisar permissões”. Sair sem salvar e conferir que a configuração original permanece. [Revisar composição](imagens/09-08.png) e [recuperação](imagens/09-08-b.png).

### 09-09 · Importar

ações 8, semântica explícita 1, truncamentos 0, rolagem 2, animação 0 · linha 79 `Navigator.of(context).maybePop();`

Risco de duplicação em lote. Na leitura por foco, anunciar “Arquivo selecionado” antes de “Revisar notas”. Sair sem salvar e conferir que a configuração original permanece. [Revisar composição](imagens/09-09.png) e [recuperação](imagens/09-09-b.png).

### 09-10 · Armazenamento

ações 7, semântica explícita 0, truncamentos 6, rolagem 1, animação 0 · linha 192 `onPressed: () {`

Risco de limpeza irreversível. Na leitura por foco, anunciar “Neste aparelho” antes de “Gerenciar espaço”. Sair sem salvar e conferir que a configuração original permanece. [Revisar composição](imagens/09-10.png) e [recuperação](imagens/09-10-b.png).

### 09-11 · Ferramentas internas

ações 21, semântica explícita 0, truncamentos 0, rolagem 1, animação 0 · linha 58 `onPressed: () => Navigator.of(context).pop(false),`

Risco de dados sensíveis em exportação. Na leitura por foco, anunciar “Diagnóstico local” antes de “Inspecionar”. Sair sem salvar e conferir que a configuração original permanece. [Revisar composição](imagens/09-11.png) e [recuperação](imagens/09-11-b.png).

### 09-12 · Depuração

ações 14, semântica explícita 2, truncamentos 0, rolagem 1, animação 0 · linha 146 `onPressed: () => Navigator.of(context).pop(false),`

Risco de modo persistente esquecido. Na leitura por foco, anunciar “Sessão de teste” antes de “Abrir ferramentas”. Sair sem salvar e conferir que a configuração original permanece. [Revisar composição](imagens/09-12.png) e [recuperação](imagens/09-12-b.png).

### 09-13 · Placa

ações 10, semântica explícita 0, truncamentos 3, rolagem 1, animação 0 · linha 63 `await Navigator.of(context).push<void>(`

Risco de confundir broker e relay. Na leitura por foco, anunciar “Mochi • MQTT” antes de “Testar conexão”. Sair sem salvar e conferir que a configuração original permanece. [Revisar composição](imagens/09-13.png) e [recuperação](imagens/09-13-b.png).

### 09-14 · Laboratório

ações 0, semântica explícita 0, truncamentos 0, rolagem 1, animação 0 · Inspecionar controle no widget consumidor.

Risco de ativar sem contexto. Na leitura por foco, anunciar “Recursos em teste” antes de “Ver riscos”. Sair sem salvar e conferir que a configuração original permanece. [Revisar composição](imagens/09-14.png) e [recuperação](imagens/09-14-b.png).

### 09-15 · Localização

ações 10, semântica explícita 0, truncamentos 0, rolagem 1, animação 0 · linha 234 `onPressed: () => Navigator.pop(context, false),`

Risco de coleta contínua. Na leitura por foco, anunciar “Contexto de lugar” antes de “Salvar preferência”. Sair sem salvar e conferir que a configuração original permanece. [Revisar composição](imagens/09-15.png) e [recuperação](imagens/09-15-b.png).

### 09-16 · Registros técnicos

ações 7, semântica explícita 0, truncamentos 0, rolagem 2, animação 0 · linha 229 `onPressed: () {`

Risco de copiar segredos. Na leitura por foco, anunciar “Filtrar por serviço” antes de “Copiar sem dados pessoais”. Sair sem salvar e conferir que a configuração original permanece. [Revisar composição](imagens/09-16.png) e [recuperação](imagens/09-16-b.png).

### 09-17 · Histórico da conta

ações 13, semântica explícita 0, truncamentos 4, rolagem 2, animação 0 · linha 223 `onPressed: _isAuthLoading ? null : _handleAuth,`

Risco de expor identificador. Na leitura por foco, anunciar “Atividade da conta” antes de “Fechar histórico”. Sair sem salvar e conferir que a configuração original permanece. [Revisar composição](imagens/09-17.png) e [recuperação](imagens/09-17-b.png).

### 09-18 · Capacidades

ações 0, semântica explícita 0, truncamentos 0, rolagem 0, animação 0 · Inspecionar controle no widget consumidor.

Risco de capacidade incompatível. Na leitura por foco, anunciar “Modelo local” antes de “Trocar modelo”. Sair sem salvar e conferir que a configuração original permanece. [Revisar composição](imagens/09-18.png) e [recuperação](imagens/09-18-b.png).

### 09-19 · Editar modelo

ações 33, semântica explícita 0, truncamentos 4, rolagem 3, animação 5 · linha 260 `Navigator.of(context, rootNavigator: true).pop();`

Risco de erro só após salvar. Na leitura por foco, anunciar “Modelo local” antes de “Testar modelo”. Sair sem salvar e conferir que a configuração original permanece. [Revisar composição](imagens/09-19.png) e [recuperação](imagens/09-19-b.png).

### 09-20 · Modelos

ações 12, semântica explícita 0, truncamentos 5, rolagem 2, animação 0 · linha 158 `onPressed: () => Navigator.pop(context),`

Risco de padrão incerto. Na leitura por foco, anunciar “Padrão • Local” antes de “Adicionar modelo”. Sair sem salvar e conferir que a configuração original permanece. [Revisar composição](imagens/09-20.png) e [recuperação](imagens/09-20-b.png).

### 09-21 · Uso da IA

ações 6, semântica explícita 1, truncamentos 16, rolagem 6, animação 0 · linha 307 `onTap: _selectDateRange,`

Risco de custo ausente parecer zero. Na leitura por foco, anunciar “Últimos 7 dias” antes de “Ver por modelo”. Sair sem salvar e conferir que a configuração original permanece. [Revisar composição](imagens/09-21.png) e [recuperação](imagens/09-21-b.png).

### 09-22 · Perfil

ações 12, semântica explícita 0, truncamentos 0, rolagem 1, animação 0 · linha 116 `onTap: () {`

Risco de misturar identidade e sistema. Na leitura por foco, anunciar “Meu espaço” antes de “Abrir ajustes”. Sair sem salvar e conferir que a configuração original permanece. [Revisar composição](imagens/09-22.png) e [recuperação](imagens/09-22-b.png).

### 09-23 · Reprocessar

ações 7, semântica explícita 0, truncamentos 0, rolagem 1, animação 0 · linha 129 `onPressed: () => _selectStartDate(context),`

Risco de custo inesperado. Na leitura por foco, anunciar “8 registros selecionados” antes de “Revisar lote”. Sair sem salvar e conferir que a configuração original permanece. [Revisar composição](imagens/09-23.png) e [recuperação](imagens/09-23-b.png).

### 09-24 · Buscar ajuste

ações 3, semântica explícita 0, truncamentos 2, rolagem 1, animação 0 · linha 43 `onPressed: () => Navigator.pop(context),`

Risco de destino sem categoria. Na leitura por foco, anunciar “Avisos” antes de “Ver todos os resultados”. Sair sem salvar e conferir que a configuração original permanece. [Revisar composição](imagens/09-24.png) e [recuperação](imagens/09-24-b.png).

### 09-25 · Ajustes

ações 27, semântica explícita 2, truncamentos 22, rolagem 1, animação 0 · linha 177 `onPressed: () => Navigator.of(context).pop(false),`

Risco de opções técnicas prioritárias. Na leitura por foco, anunciar “Preferências” antes de “Buscar ajuste”. Sair sem salvar e conferir que a configuração original permanece. [Revisar composição](imagens/09-25.png) e [recuperação](imagens/09-25-b.png).

### 09-26 · Habilidades

ações 15, semântica explícita 0, truncamentos 4, rolagem 1, animação 0 · linha 158 `onPressed: () => Navigator.pop(ctx, false),`

Risco de poder de escrita oculto. Na leitura por foco, anunciar “Disponíveis para a IA” antes de “Ver acessos”. Sair sem salvar e conferir que a configuração original permanece. [Revisar composição](imagens/09-26.png) e [recuperação](imagens/09-26-b.png).

### 09-27 · Permissões

ações 11, semântica explícita 0, truncamentos 0, rolagem 1, animação 0 · linha 138 `onPressed: () => Navigator.of(context).pop(),`

Risco de pedir tudo de uma vez. Na leitura por foco, anunciar “Acesso no Android” antes de “Abrir ajustes do sistema”. Sair sem salvar e conferir que a configuração original permanece. [Revisar composição](imagens/09-27.png) e [recuperação](imagens/09-27-b.png).