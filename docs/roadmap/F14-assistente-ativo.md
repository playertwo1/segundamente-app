> Parte do [ROADMAP](../../ROADMAP.md): regras, estados, ordem de trabalho e mapa das fases. Estado atual e próxima ação: [STATE.md](../../STATE.md).

## F14 — Assistente ativo

**Estado:** REVIEW (`D-074`, 2026-11-15 — código e testes locais de `F14-01` a `F14-03` prontos; falta validação física no Galaxy S25 Ultra e acoplamentos posteriores de Calendar `F13-04` e Lumen `F12-06`).

Avisos do Assistente Ativo também saem no canal Android `active_assistant` (resumo, uma notificação para tarefas paradas e sugestão do dia). A lista permanece. S25 `NOT_RUN`. D-085 e a conversa da persona não mudaram.

**Objetivo:** o assistente puxa a conversa: resumo de manhã e de tarde, cobrança de tarefas paradas há dias e sugestões das personas ao longo do dia; no Lumen pode falar.

**Limites:** horários e silêncio configuráveis; nada que o usuário confirmou é escondido; sugestão nunca vira tarefa sem confirmação (D-051); resumo não inventa fatos.

| ID | Entrega verificável | Prio | Depende de | Estado | Evidência de aceite |
|---|---|---:|---|---|---|
| F14-01 | Resumo de manhã e de tarde (compromissos, prioridades, atrasadas) | P1 | F11 (Calendar F13-04 quando aberto) | REVIEW (`D-074`, escopo local sem Calendar; alarme no horário, D-109; S25 `NOT_RUN`) | Horários e silêncio configuráveis (`ActiveAssistantSettings`, `DailyBriefingBuilder`, `ActiveAssistantSheet`, `ActiveAssistantSettingsPage`); testes |
| F14-02 | Cobrança de tarefas paradas há dias | P1 | F11 | REVIEW (`D-074`; S25 `NOT_RUN`) | Detector configurável e silenciável por tarefa (`StalledTaskDetector`) sem ocultar tarefas confirmadas; testes com relógio fixo |
| F14-03 | Sugestões das personas ao longo do dia, com limite de frequência | P2 | Personas locais (Lumen via F12-06 depois) | REVIEW (`D-074`, escopo celular; S25 `NOT_RUN`) | Limite diário, espaçamento e silêncio testados (`PersonaSuggestionGovernor`); sugestão passa por `TodoProposalCard` sem criar tarefa direto |

## Entrega das personas

Em 20/12/2026 o dono relatou que nunca recebeu um aviso das personas, priorizou e autorizou executar toda a fila `F14-04` a `F14-09` agora, em ordem sequencial (`04 → 05 → 06 → 07 → 08 → 09`). Prioridade P1 para as seis fatias abaixo: `F14-05` a `F14-08` estão em `REVIEW` com código e testes locais aprovados em 20/12/2026 (`flutter analyze --no-pub` com `No issues found!`; 130 testes F14 aprovados em 13 arquivos; `git diff --check` e `check_arb_key_parity.py` OK). `F14-04` (diagnóstico físico) e `F14-09` seguem `NOT_RUN` (apenas emuladores disponíveis, Galaxy S25 Ultra desconectado). A F14-03 continua em REVIEW. O aviso de sugestão em `active_assistant` não comprova entrega no canal `persona_messages`. Roteiro reproduzível de `F14-04` e `F14-09` para o Galaxy S25 Ultra em [docs/testes/F14-personas-s25.md](../testes/F14-personas-s25.md) (`NOT_RUN`, aparelho desconectado).

### Referências de interface · F14-05 e F14-08

Propostas com dados sintéticos. A publicação pelo Android ainda precisa ser conferida na bandeja. A iniciativa espontânea não tem horário prometido.

| Rotina desligada | Canal bloqueado | Próximo envio |
|---|---|---|
| ![Teste avulso com rotina desligada](../imagens/f14/desligada.svg) | ![Mensagem salva, com acesso aos ajustes do Android](../imagens/f14/bloqueada.svg) | ![Horário de amanhã e acesso à conversa](../imagens/f14/agendada.svg) |

### Revisão Impeccable · 20/12/2026

Método nativo Android, revisão estática de [PersonaDailyMessageSettingsCard](../../lib/ui/character/widgets/persona_daily_message_settings_card.dart) e maquetes. Detector web inaplicável. Avaliação qualitativa antes da implementação.

| Rodada | Achado e critério de aceite |
|---|---|
| Critique | Clareza 2/5. O botão de teste depende de persona disponível e gravação em curso, mas independe da rotina (409–412). Explicar o teste avulso junto ao botão. Recuperação 3/5. Já há acesso aos ajustes, mas falta confirmar a mudança ao retornar (379–387). |
| Typeset | O estado de entrega hoje usa 12 sp e cor terciária (394–400). Dar destaque ao impedimento em Inter 20 semibold, explicar em 14 e reservar 13 para metadados. Manter horários legíveis em formato local. |
| Layout | Mostrar estado antes de persona e hora. Margens de 22 dp e linhas de 56 dp nas maquetes de 360 dp. A 320 dp ou texto ampliado, empilhar nome e seletor e permitir quebra. |
| Delight | Se a mensagem foi salva sem aviso, oferecer acesso direto à conversa com o nome da persona. Conservar o horário e a seleção ao voltar dos ajustes. Evitar comemorar um teste como entrega diária. |
| Audit | Alto risco de estado desatualizado ao voltar dos ajustes. Reconsultar permissão e canal em resumed. Risco médio de corte no dropdown com nome longo (288–304). O mínimo visual de 32 dp (385) exige medir o alvo efetivo de 48 dp. Validar TalkBack, texto a 200%, PT/EN e foco após retorno. |
| Animate | Após releitura confirmada, substituir o estado em 160 ms com transição de opacidade e ajustar a altura em 200 ms, sem deslocar o foco. Anunciar a mudança uma vez. Com redução de movimento, troca imediata. Nenhuma animação enquanto o Android ainda não respondeu. |

### F14-04 — Localizar a primeira etapa que falhou

**Estado:** `DONE` para a mensagem diária (2026-12-31): o agendamento estava certo, mas o Android segurou a tarefa do WorkManager porque o app estava no grupo de pouco uso, e a mensagem das 9h só saiu às 16:27:07, ao abrir o app. Correção na D-109. Iniciativa espontânea em segundo plano: `NOT_RUN`. Roteiro em [docs/testes/F14-personas-s25.md](../testes/F14-personas-s25.md).

Comparar a versão instalada com a revisão investigada. Em perfil sintético, registrar por tentativa a origem, horário previsto, execução, decisão de falar, gravação, tentativa de publicação e presença na bandeja. Usar identificador temporário sem texto, nome ou ID pessoal. Rodar o aviso de teste como controle. Se ele chegar, continuar até uma mensagem automática. Aceite exige identificar a primeira divergência por fluxo ou marcar a etapa sem evidência como NOT_RUN.

### F14-05 — Mostrar se o envio está habilitado

**Estado:** `REVIEW` (código e testes de widget PT/EN aprovados em 2026-12-20; S25 `NOT_RUN`).

Após 04, conferir instalação nova e atualização. Em `persona_daily_message.dart` a rotina diária nasce desligada. Em `persona_daily_message_settings_card.dart`, distinguir rotina desligada, persona indisponível, permissão do app negada e canal bloqueado. Mostrar próxima tentativa quando habilitada e atualizar ao voltar dos ajustes. Cobrir cada estado em teste de widget PT/EN. Preservar escolhas e não ativar envios sem consentimento.

### F14-06 — Executar a mensagem diária sem reabrir o app

**Estado:** `REVIEW` (código e testes locais aprovados em 2026-12-20; S25 `NOT_RUN`).

Após 04, rastrear agendamento em `PersonaDailyMessageService`, despacho em `health_service.dart` e reconciliação em `main.dart`. Investigar o retorno de sucesso sem usuário no worker e verificar se sobra uma próxima execução. Simular relógio, troca de horário, reinício e contexto de IA ausente. Aceite exige uma mensagem por dia elegível, saudação alternativa quando cabível e próximo trabalho agendado. Registrar separadamente entregas recuperadas só na abertura.

### F14-07 — Rastrear a iniciativa espontânea

**Estado:** `REVIEW` (código e testes locais aprovados em 2026-12-20; S25 `NOT_RUN`).

Após 04, seguir `CharacterInitiativeService.scheduleNextWake` até `character_initiative_handler.dart` e `PersonaMessageNotifier.notify`. Com decisão simulada de falar e app em segundo plano, exigir um registro e uma chamada ao notificador. Testar também decisão de silêncio, adiamento e app em primeiro plano, onde o notificador hoje suprime o aviso. Verificar se o executor acorda sem interação e documentar os limites observados. Não forçar a persona a falar para passar no teste.

### F14-08 — Recuperar avisos bloqueados sem repetir mensagens

**Estado:** `REVIEW` (código e testes locais aprovados em 2026-12-20; S25 `NOT_RUN`).

Após 05–07, reproduzir com o canal compartilhado bloqueado e depois liberado. No fluxo diário cobrir `historySaved=true` com `notificationPosted=false` e a reconciliação concorrente com o worker. Na iniciativa distinguir supressão intencional de falha de publicação. Para cada defeito confirmado, registrar teste falhando antes e passando depois. Exigir histórico único, no máximo um aviso por mensagem, sem disparar mensagens antigas em lote, e toque abrindo a conversa correta.

### F14-09 — Comprovar a entrega no Galaxy S25 Ultra

**Estado:** `NOT_RUN`. Com a D-109, o S25 tem o alarme armado para 2027-01-01 09:00 (conferido em `dumpsys alarm`); falta ver a mensagem chegar sem abrir o app e repetir após reinício.

Após 08, usar dados sintéticos e registrar versão, estado da bateria, permissões, canal, horários previsto e observado e resultado PASS/FAIL/NOT_RUN por cenário. Testar a diária com tela bloqueada e app em segundo plano, repetir após reinício sem abrir o app e observar o ciclo seguinte. Para iniciativa, acompanhar uma decisão real de envio em segundo plano. Silêncio deliberado deixa a entrega NOT_RUN. Separar remoção dos recentes de parada forçada. Confirmar bandeja, toque, histórico e ausência de duplicatas com o dono. Aviso manual, retorno do plugin e histórico isolado não fecham o aceite.

### F14-10 — Ritmo, assunto e custo da iniciativa

**Estado:** `REVIEW` (D-095, 2026-12-24; testes locais; S25 e tokens reais `NOT_RUN`).

A persona vê tarefas em aberto, avisa até três vezes por dia e não chama o modelo no silêncio nem a cada registro. No S25, conferir em um dia de uso: nenhum aviso de madrugada, no máximo três avisos, sem repetir a mesma tarefa, e o consumo do Character Agent em Estatísticas antes e depois.

**Portão F14:** Incluir evidências de F14-09 para os dois fluxos. Configurável, silenciável e sem tarefa criada sem confirmação, com validação no S25 (e acoplamentos de Calendar `F13-04` / Lumen `F12-06` quando abertos).
