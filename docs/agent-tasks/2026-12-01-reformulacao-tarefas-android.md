# Reformulação da aba Tarefas no Android

Status: proposta para revisão e implementação em etapas. Base revisada: main `e48ee78ae2df3a664c7a314691b4f9097f4f335d` e fluxo distribuído na v1.0.23. Escopo: aba Tarefas, editor, busca, ações do Assistente Ativo e entrada por notificações no Android. Não é uma troca do motor de tarefas nem uma nova integração.

## Problema e resultado esperado

Rafael confirmou que o aviso chega no celular. Ao tocar, não encontra a tarefa real nem consegue editar ou concluir. O objetivo é permitir **capturar, decidir o que fazer e agir**, sem caçar uma tarefa em vários painéis.

Na v1.0.23 há duas entradas diferentes:

- **Assistente Ativo:** um aviso de tarefa individual já carrega o ID (`aa:task:<id>`), mas o destino é uma linha de texto dentro do painel, não a tarefa editável. O canal `active_assistant` não publica ações. Avisos agrupados, sugestões e resumos têm destinos de natureza diferente.
- **Alarme de tarefa:** já publica Adiar, Concluir e Abrir. Embora carregue o ID, o toque no corpo e a ação Abrir encaminham para a lista genérica. Não presumir que a notificação observada era um desses dois tipos em particular; corrigir e testar ambos.
- **Aba Tarefas:** já tem lista única, estados de atraso, prioridade, busca global, recorrência, subtarefas, anexos e exclusão com Desfazer. Hoje, Próximas e Sem data já existem como agrupamentos, mas Próximas não tem entrada direta. Diagnóstico, Assistente, busca e filtro competem no topo, e o Assistente pode aparecer também como faixa. A revisão reorganiza o acesso sem tirar capacidades nem criar cópias da tarefa.

Evidência: [rota dos dois avisos](https://github.com/playertwo1/segundamente-app/blob/v1.0.23/lib/main.dart#L93-L153), [toque consome destino e abre painel](https://github.com/playertwo1/segundamente-app/blob/v1.0.23/lib/ui/todo/widgets/todo_screen.dart#L127-L147), [foco em texto](https://github.com/playertwo1/segundamente-app/blob/v1.0.23/lib/ui/todo/widgets/active_assistant_sheet.dart#L237-L248), [canal sem ações](https://github.com/playertwo1/segundamente-app/blob/v1.0.23/lib/data/services/active_assistant_notifier.dart#L268-L291), [ações existentes do alarme](https://github.com/playertwo1/segundamente-app/blob/v1.0.23/lib/data/services/todo_alarm_service.dart#L417-L454), [abas e agrupamentos](https://github.com/playertwo1/segundamente-app/blob/v1.0.23/lib/ui/todo/view_models/todo_viewmodel.dart#L21-L34).

## Referências e decisões

| Referência oficial | Aproveitar | Não trazer agora |
| --- | --- | --- |
| [Todoist — Hoje](https://www.todoist.com/help/todoist/get-started/plan-your-day-with-the-today-view-UVUXaiSs), [Próximas](https://www.todoist.com/help/todoist/get-started/plan-your-week-with-the-upcoming-view-OKOg1mR8) e [captura rápida](https://www.todoist.com/help/todoist/features/use-task-quick-add-in-todoist-va4Lhpzz) | Separar execução de planejamento; salvar um título sem preencher o editor inteiro; sugerir data de forma visível e removível | Assinaturas, projetos/etiquetas novos, sintaxe avançada e calendário externo |
| [Microsoft To Do — Meu Dia e sugestões](https://support.microsoft.com/en-us/todo/my-day-and-suggestions) | Assistente recomenda, pessoa escolhe. Sugestão não toma o lugar da lista. Adicionar ao foco não duplica a tarefa | Reset de datas, cópias, colaboração e mudança automática de prioridade |
| [TickTick — listas inteligentes](https://help.ticktick.com/articles/7055782283059396608) e [lembretes](https://help.ticktick.com/articles/7055782395743567872) | Entrada clara para próximas datas; distinguir concluir, adiar e dispensar; ações no contexto | Matriz, hábitos, Pomodoro na aba e alarmes invasivos |
| [Android — comportamento de notificações](https://developer.android.com/design/ui/mobile/guides/home-screen/notifications) e [alvos de toque](https://developer.android.com/guide/topics/ui/accessibility/apps) | Toque leva ao destino real; ações proporcionais à entidade; foco, rótulos de leitor de tela e alvos de pelo menos 48 dp | Ações destrutivas na notificação, alteração silenciosa e dependência de gestos |

As referências informam o comportamento e, conforme solicitado pelo Rafael, também a composição visual. Preservar a direção AMOLED e consultar as [pranchas F11 aprovadas](../reviews/F11-todo-referencias/REFERENCIAS.md). Capturar a versão atual com tarefas fictícias no aparelho ou emulador antes de alterar a composição; comparar atual e proposta na mesma dimensão. Não regravar as imagens aprovadas. Se o novo desenho alterar uma decisão aprovada, solicitar aceite visual antes da troca.

## Direção visual da proposta

Adapte a **composição** das referências: ordem da informação, densidade, posição dos controles e como os detalhes aparecem. Não copiar telas completas, cores, fontes, ícones, ilustrações ou marca de outro app. [DESIGN.md](../../DESIGN.md) e [pranchas F11 aprovadas](../reviews/F11-todo-referencias/REFERENCIAS.md) têm precedência.

| Superfície | Ideia visual e tradução para Segunda Mente |
| --- | --- |
| **Hoje** | [Things](https://culturedcode.com/things/blog/2025/09/things-for-os-26/): hierarquia tipográfica e pouco contorno; usar o cabeçalho Tarefas, três seletores textuais internos e agrupamentos com divisores finos. Um aviso “Assistente · 2 sugestões” ocupa uma única linha discreta, inspirado na separação de sugestões do [Microsoft To Do](https://support.microsoft.com/en-us/todo/my-day-and-suggestions). |
| **Próximas** | [Todoist — tela Android](https://www.todoist.com/help/todoist/get-started/plan-your-week-with-the-upcoming-view-OKOg1mR8): cabeçalhos de data fáceis de localizar e lista em ordem cronológica. Nesta proposta, usar datas em texto e filas simples, sem importar a barra de navegação nem exigir calendário mensal. |
| **Todas e busca** | Manter o padrão de lista do app: círculo de conclusão à esquerda, título no centro em até duas linhas, segunda linha só para data e metadados úteis. Mostrar filtros ativos em uma linha própria; sem cartões para cada tarefa, sem etiquetas demais. |
| **Captura** | [TickTick — inclusão rápida](https://help.ticktick.com/articles/7055782422935240704): título em primeiro plano e atalhos opcionais. Usar superfície curta com campo focado, chips textuais e botão Salvar; abrir o mesmo editor completo só por Mais opções. |
| **Detalhe e aviso** | Usar a hierarquia editorial do app: título, estado, prazo, lembrete, subtarefas. **Editar** e **Concluir** com texto, sem esconder no menu. Avisos continuam nativos do Android, sem componente visual próprio. |

### Composição inicial para validar

Em Hoje, a primeira dobra mostra: cabeçalho e busca → Hoje / Próximas / Todas → Assistente discreto, somente se relevante → primeira seção de tarefas. Exemplo sintético: “Atrasadas · 1” → “Revisar orçamento”; “Com horário” → “15h · Ligar para fornecedor”; “Sem data · 3” como seção recolhível no fim. Manter o controle **Nova tarefa** existente alcançável, sem cobrir a última linha. No detalhe, usar um único bloco de ações: Editar secundária, Concluir em destaque quando aplicável.

Aplicar `AppTheme` e `AppColors`: preto AMOLED `#000000`, marfim `#F3EEE6`, cinza quente `#AAA6A0`, divisores `#33312E` e âmbar `#E99A3D` só para seleção, confirmação ou ação principal; manter Inter. Sem azul novo, gradiente, vidro, sombra pesada ou barra inferior global. Manter alvos de 48 dp, estado/tratamento de atraso também por texto e layouts que cedem à escala de fonte. Capturar com o app real: Hoje normal e vazio, Próximas, captura com teclado, detalhe aberto por aviso e 320 dp/fonte ampliada. O comparativo deve mostrar que as ações ficaram mais fáceis de encontrar e que ainda parece a Segunda Mente.

## Etapa 1 — Tornar notificações acionáveis

| Origem | Toque no corpo | Ações |
| --- | --- | --- |
| Assistente, uma tarefa real | Abrir a tarefa por ID na superfície de detalhe compartilhada com lista e busca | **Concluir** e **Editar**; editar abre o editor da mesma tarefa; adiar fica no detalhe se a origem oferecer uma ação válida |
| Alarme de tarefa | Abrir a mesma superfície de detalhe por ID, inclusive pela ação Abrir já distribuída | Preservar **Concluir** e **Adiar**; **Editar** visível no detalhe, sem remover ações de avisos já emitidos |
| Resumo, grupo de tarefas | Abrir o resumo ou a lista do grupo; cada tarefa abre seu detalhe | Nunca concluir um grupo inteiro |
| Sugestão de persona | Abrir a sugestão para revisar | Aceitar ou dispensar; não concluir nem criar sem confirmação |
| Tarefa concluída, removida ou indisponível | Mostrar estado ou mensagem clara, sem redirecionar para outra tarefa | Não gravar nada; indisponível por erro de carga oferece tentar novamente |

- Roteamento tipado por destino, ID e intenção; interpretar formatos já publicados `aa:task:`, `aa:briefing:`, `aa:suggestion:`, `aa:assistant`, `todoAlarm:`. Não alterar `persona:`/avisos do PC/Bento. Reutilizar a navegação existente e respeitar bloqueio do app e tela bloqueada. Resolver por ID após carregar dados, não por título, posição, aba ou filtro. Não empilhar duas telas Tarefas no mesmo toque.
- Concluir chama a operação explícita **done=true**, não alterna. Toque repetido, aviso velho e recorrência não podem completar outro item ou gerar duas sucessoras. Use o registro vigente da coleção, preserve comportamento de sync, conclusão e alarmes. Atualizar lista, contadores e diagnóstico sem deixar a notificação parecer concluída antes da gravação; tratar erro de forma visível. Não incluir textos de tarefa em logs.
- **Adiar aviso** é diferente de **reagendar tarefa**. O primeiro adia só a próxima tentativa de lembrete; o segundo altera prazo e mostra a mudança antes de salvar. Não pedir permissões novas nem mudar configuração de tela bloqueada. Não confundir aceite pelo Android com leitura pelo usuário.
- Preservar o [PR #7](https://github.com/playertwo1/segundamente-app/pull/7), que trata a inferência errada a partir da bandeja. A confiabilidade da fila de envio é uma trilha separada; este trabalho trata destino, ações e UX.

## Etapa 2 — Reorganizar a navegação e a lista

- **Hoje** como entrada padrão proposta: seções Atrasadas (quando houver), Com horário e Sem horário. **Sem data** fica no final, recolhível e acessível na própria aba, respeitando D-051. Nenhum prazo é atribuído por aparecer ali. Mostrar contagem e atalho para revisar sem data. Não abrir uma segunda caixa de entrada que duplique itens.
- **Próximas**: agrupar por data, começando pelo próximo compromisso; oferecer Hoje para voltar rapidamente. Mostrar a próxima semana primeiro sem esconder datas posteriores. Não duplicar a agenda externa nem cruzar tarefas e compromissos como se fossem a mesma entidade.
- **Todas**: visão completa com filtros Atrasadas, Sem data, Concluídas, Prioridade e origem quando realmente disponível. Atrasadas e histórico continuam alcançáveis. Filtros ativos são visíveis e têm limpar; se não houver resultados, dizer qual filtro esvaziou a lista. Busca global encontra tarefas concluídas e abertas, mostra estado e data e abre por ID; filtro da lista principal não deve restringir a busca global sem indicação explícita.
- Cabeçalho com título, busca e menu para opções menos frequentes; filtro junto à lista quando útil. **Conferir lembretes** continua encontrável no menu/ajuda. Assistente aparece como uma entrada só, abaixo do cabeçalho, com contagem e atalho às sugestões; não bloquear a lista nem repetir o mesmo aviso em faixas. Agrupar alertas de sistema recuperáveis sem esconder falha séria; distinguir vazio inicial, filtro vazio, carregamento, modo offline e erro de sync.
- Linha: botão de conclusão independente, título clicável, horário/data e indicadores somente quando relevantes (prioridade, recorrência, subtarefas, origem). Não depender de cor. Detalhe: texto, estado, prazo/lembrete claramente distintos, repetição, subtarefas, anexos, origem e ações explícitas. Ver pelo toque, editar sem caça ao menu. Preservar tema, texto legível, alvos 48 dp, TalkBack, fonte ampliada e Voltar restaura aba, posição e filtro.

## Etapa 3 — Captura, editor e Assistente

- **+ Nova tarefa:** título focado, salvar só com texto. Chips opcionais: Hoje, Amanhã, Data, Prioridade. Sem horário não cria alarme; escrever um termo como “relatório de amanhã da diretoria” não altera prazo de modo oculto. Se reconhecer uma data, mostrar sugestão removível e permitir ajuste; não remover texto sem confirmação. Salvar sem rede, sem depender de IA. Abas não determinam horário invisível; data pré-preenchida, se houver, precisa aparecer.
- **Editor completo:** o mesmo para lista, busca e aviso. Separar Data/Hora, Lembrete, Repetição e opções avançadas. Ao editar lembrete, deixar claro a qual ocorrência se refere. Cancelar não grava. Preservar detalhes no armazenamento e versões para sync; não criar campos ou rotas duplicados para cada entrada.
- **Assistente:** separar sugestões de tarefas existentes. Mostrar origem e motivo curto; aceitar, ignorar ou editar antes de criar. Nenhuma ação automática muda data, prioridade ou estado da tarefa. Dar opção de revisar tarefas paradas sem esconder tarefas confirmadas. Preservar os controles de silêncio e frequência.
- **Conclusão e recuperação:** manter reabrir/exclusão com Desfazer onde já funciona. Se adicionar Desfazer para conclusão, usar operação que preserve a série; não prometer desfazer uma recorrência se a próxima já tiver sido criada e não puder ser revertida com segurança. Sem migração de dados para desenhar a tela.

## Implementação e aceite

1. **Primeiro o fluxo de ponta a ponta:** `main.dart`, `todo_alarm_service.dart`, `active_assistant_notifier.dart`, resolvedor de destino e tela de tarefa. Reutilizar `TodoViewModel` → `MemexRouter` → `TodoRepository` e a operação existente de conclusão/edição. Extrair widgets menores só conforme necessário; não reescrever a tela e a persistência juntas.
2. **Depois a navegação e o detalhe:** separar Shell Tarefas, linha, detalhe e busca de `todo_screen.dart`; os agrupamentos são projeções dos mesmos registros, não novas tabelas. Deixar a lógica de filtros/ordem fora dos widgets. Ordenação estável entre recarregamentos; preservar itens e estado do editor se a tela for interrompida.
3. **Por último a captura e revisão do Assistente.** Manter etapas revisáveis, com testes próprios. Sem novo SDK, biblioteca de UI, serviço remoto, mudança de permissões, Google Agenda, alterações no Lumen/Bento ou publicação de APK nesta proposta.

### Casos obrigatórios

- [ ] Com duas tarefas de título igual, em abas diferentes e com filtro ativo, toque no aviso da A abre A, nunca B; editar altera só A. Rodar alarme legado e Assistente Ativo, app aberto, em segundo plano e aberto a frio.
- [ ] Botão Concluir altera a tarefa uma vez, inclusive em toque repetido/offline; uma série gera exatamente uma sucessora e a recorrência continua válida. Ausência, atraso na carga, falha de gravação e bloqueio do app não viram sucesso.
- [ ] Testes separados de resumo/grupo, sugestão, alerta antigo, concluído, tombstone, conta ativa incorreta, rota já aberta, cancelar edição, modo avião e Voltar. Nada cria tarefa sem ação explícita.
- [ ] Em 320 dp e texto ampliado, claro e AMOLED: sem truncar ações, sem tirar foco do TalkBack e sem sobrepor a última linha com o botão de adicionar.
- [ ] Criar título sem data sem abrir o editor completo; encontrar uma vencida, um item sem data e uma concluída; limpar filtro; abrir pelo mesmo detalhe; cancelar edição sem alterar alerta, anexos ou série.
- [ ] Rodar testes existentes em `test/ui/todo`, `test/domain/use_cases/active_assistant_focus_test.dart`, `test/data/services/todo_alarm_service_test.dart` e novos testes do roteador/ações. Usar dados fictícios; sem chamadas pagas.
- [ ] Capturas atual/proposta no Galaxy S25 Ultra ou AVD com viewport anotado e depois smoke real no S25. Registrar PASS/FAIL/NOT_RUN separados para layout, TalkBack, notificações em segundo plano e sem internet. Não chamar o PR de implementado enquanto só houver especificação.

## Exemplo para guiar a primeira entrega

Às 15h, chega “Enviar orçamento”. Tocar no corpo mostra **Enviar orçamento**, data e ações **Editar** e **Concluir**. Tocar **Concluir** na notificação registra só essa tarefa e ela deixa a lista de pendências. Um aviso “3 tarefas atrasadas” abre a lista correspondente, sem concluir nada. Uma sugestão de persona aparece para revisão, não como tarefa já criada.
