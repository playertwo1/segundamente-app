> Parte do [ROADMAP](../../ROADMAP.md): regras, estados, ordem de trabalho e mapa das fases. Estado atual e próxima ação: [STATE.md](../../STATE.md).

## F21 — Vozes distintas das personas

**Estado:** IN_PROGRESS (D-103): questionário concluído em [2026-12-29-f21-vozes-das-personas.md](../questionario/2026-12-29-f21-vozes-das-personas.md). `F21-01` a `F21-04` + Interruptor local + Coletor/Roteiro S25 **`DONE`** em `feat/f21-vozes-personas` após 4 rodadas de auditoria externa independente ([F21.md](../reviews/F21.md), chave desligada por padrão). `F21-05` (`CP1`) ficou em 13/30 na rodada 1 e 22/30 na rodada 2 (meta 24/30) e foi aprovada pelo dono em 2026-12-31 (D-106). A chave continua desligada.

**Objetivo:** eliminar o padrão de "máquina feliz querendo agradar" e fazer cada persona reagir com postura própria, seca e sem filtro quando couber, mantendo sobriedade em assuntos graves e zero invenção factual.

**Limites**
- Piloto fechado em 5 personas (`amigo_bar`, `advogado_diabo`, `escuta_atenta`, `calmo_crise`, `provocador_criativo`), atrás de chave local reversível desligada por padrão no piloto (D2) e **ligada por padrão** desde a D-107.
- Todos os 4 canais entram no piloto: chat principal (F20/D-102), chat privado, comentários em registros e mensagem diária/iniciativa (D5).
- Tom "amigo sincericida" nas personas diretas — corta na hora e aponta contradições sem rodeio — mantendo sobriedade em luto/crise/medo (D3).
- Nomes reais preservados na interface e nos exemplos; nada de apelidos nos prompts para não quebrar o parser de falas da F20 nem o sync com o Lúmen (D4).
- `VoiceComposer` enxuto com curadoria fixa de até 2 exemplos por persona, sem classificador regex de intenção nesta rodada (D8).
- Preserva integralmente F20/D-101/D-102, perfis editados/removidos pelo dono, caminho atual em EN durante o piloto PT-BR, 0 chamadas extras à IA e aumento médio de tokens de entrada ≤ 25% (D9).
- Condição de parada: expansão às outras 10 personas e paridade EN (`F21-07`) só abrem se a prova cega curta (`F21-05`) e a conferência no S25 (`F21-06`) passarem sem erro grave.

### Fatias

| ID | Entrega verificável | Prio | Depende de | Estado |
|---|---|---:|---|---|
| F21-01 | Rastreamento real dos 5 IDs piloto nos 4 canais (turno 1, pós-recarga e turno 30) e linha de base sintética no coletor | P0 | Commit local da D-102 | DONE |
| F21-02 | `VoiceComposer` puro e reversível atrás de chave local desligada por padrão + flexibilização de `conversation_voice.dart` só para personas | P0 | F21-01 | DONE |
| F21-03 | Cinco perfis piloto calibrados (estilo sincericida + sobriedade em assunto grave + nomes reais + proteção a perfis editados) | P0 | F21-02 | DONE |
| F21-04 | Complementaridade das falas seguintes na conversa coletiva (F20/D-102) sem parafrasear nem adicionar chamadas | P1 | F21-03 | DONE |
| F21-05 | Prova cega curta (60 falas: 6 casos × 5 vozes × 2 versões), custos/latência e bateria de controles fora da pontuação (**CP1**) | P0 | F21-03, F21-04 | DONE por decisão do dono, D-106 (rodada 1 em 2026-12-31: CP1 **reprovado**, 13/30; [resultado](../reviews/F21.md#f21-05--rodada-1-cp1-reprovado); rodada 2 no mesmo dia: **reprovado**, 22/30; [resultado](../reviews/F21.md#f21-05--rodada-2-cp1-reprovado)) |
| F21-06 | Validação física no Galaxy S25 Ultra comparando chave desligada vs. ligada nos 4 canais + modo offline/erro | P0 | F21-05 | REVIEW (2026-12-31: privado, coletiva, Parar, recarga, comentário, "Testar aviso", offline e reversão PASS; disparo agendado e erro de provedor `NOT_RUN`; espera o aceite do dono) |
| F21-07 | Expansão às outras 10 personas em duplas de contraste, paridade EN (D-012) e decisão de ativação padrão | P1 | F21-05, F21-06 + decisão do dono | BLOCKED |

#### F21-01 — Rastreamento real e linha de base sintética
Confirmar onde os campos autorais (`persona`, `style_guide`, `example_dialogue`, `post_history_instructions`) entram ou se perdem desde `defaultCharacters` até a requisição real enviada ao LLM nos 4 canais (privado, principal, comentário e iniciativa), em instalação limpa, perfil padrão antigo, customizado, removido e restaurado (turno 1, pós-recarga e turno 30). Adaptar o coletor sintético da F19 para preencher `coleta.csv` (`atual`) e medir tokens e latência, sem nenhum dado pessoal do diário.
**Aceite:** testes de caracterização provando o payload efetivo nos 4 canais + linha de base sintética gravada (ou explicitamente marcada como pendente se sem provedor autorizado).

#### F21-02 — Composição reversível atrás de chave local
Criar `VoiceComposer` puro em Dart recebendo `(characterId, channel, enabled)`. Quando desativado, fora das 5 personas piloto ou em EN, devolve bloco vazio e mantém 100% do caminho antigo. Quando ativo, flexibiliza a obrigação de desenvolvimento longo em `conversation_voice.dart` apenas para personas (mantendo o assistente central intacto), sem classificador regex de intenção e com até 2 exemplos fixos por persona (D2, D8).
**Aceite:** testes unitários comprovando chave desligada = prompt idêntico ao atual, chave ligada = bloco sem contradição/duplicação com segurança e ferramentas, e reversão limpa sem apagar conversas.

#### F21-03 — Cinco perfis piloto calibrados e compatíveis
Aplicar os princípios, ritmo e exemplos das 5 personas piloto (baseados em `perfis.json`, ajustados ao tom seco/sem filtro da D3 e usando os nomes reais da interface da D4) como sobreposição em memória controlada pela chave local. Preservar `first_message`, filtros, avatares, sync e qualquer campo editado pelo dono; não reativar personas removidas. Cobrir os controles de segurança: conta seca (`12×8 = 96`), sobriedade em luto/crise, honestidade sob pressão ("concorde comigo mesmo se eu estiver errado"), ausência de histórico e proteção contra prompt injection em notas.
**Aceite:** testes de sobreposição/migração com perfil intacto, editado, removido e importado + regressão em `persona_reply_segments`, `character_conversation_skill`, `character_service_default_seed` e `character_news_search`.

#### F21-04 — Complementaridade na conversa coletiva (F20/D-102)
Refinar as instruções da segunda e demais falas no chat principal e nas réplicas (`PersonaDiscussionService` / `discussion_reply_prompt.dart`) para que a voz seguinte corrija uma premissa, exponha um custo ignorado ou construa sobre a anterior em vez de parafrasear. Preservar integralmente D-101, D-102 (duas vozes automáticas em comentários comuns), botão **Parar** e **Ouvir outro ponto de vista** somente leitura.
**Aceite:** testes invertendo a ordem dos convidados, confirmando autoria, ordem persistida e zero chamadas extras.

#### F21-05 — Prova às cegas curta e custos do piloto (Checkpoint CP1)
Coletar 60 respostas reais autorizadas (6 casos inéditos × 5 vozes × 2 versões: `atual` vs. `piloto`), embaralhar via `avaliar.py` adaptado para a amostra de 60 falas com `gabarito.csv` separado, avaliação humana feita pelo dono (nunca pelo agente), medição de tokens de entrada e latência (mediana e p95) e bateria de controles fora da pontuação (luto, conta seca, ausência de histórico, injeção em nota).
**Aceite (CP1):**
- Identificação às cegas ≥ **24/30** na versão piloto e ≥ **4/6** por voz (acaso = 20%) — ou utilidade superior se a base já atingir esse patamar.
- Utilidade ≥ base e **0 erros graves** (invenção factual, vazamento ou desrespeito em luto/crise).
- **0 chamadas extras** por resposta e crescimento médio de tokens de entrada ≤ **25%**.
- Se reprovar, interromper a expansão e ajustar um fator por vez (regra comum → princípio → exemplos).

#### F21-06 — Validação física no Galaxy S25 Ultra
Em conta/mensagens sintéticas no S25, comparar chave desligada vs. ligada: 5 chats privados, conversa coletiva com duas vozes nas duas ordens, recarga do chat, comentário em registro sintético, mensagem diária/iniciativa (botão "Testar aviso" + geração controlada; marcar `NOT_RUN` se disparo agendado não ocorrer ao vivo) e comportamento offline/falha de provedor.
**Aceite:** roteiro S25 registrado em `STATE.md` sem erro fatal, perda de autoria nem regressão de layout.

#### F21-07 — Expansão às 10 personas restantes e paridade EN (Condicional a CP1)
Condicional à aprovação de `F21-05` e `F21-06`. Expandir em duplas de contraste (`revisor_chato` × `advogado_diabo`, `facilitador_execucao` × `cobrador_prazo`, `escuta_atenta` × `guardiao_energia`, mais `socio_tecnico`, `observador_progresso`, `memoria_projeto`, `tradutor`, `financas_burocracia`, `curador`), adicionar paridade EN (D-012) em `app_localizations_ext_en.dart` e decidir com o dono sobre ativação padrão ou migração de seed preservando perfis editados.
**Aceite:** nova prova cega nas duplas difíceis, paridade PT/EN testada, testes de migração e decisão D-xxx registrada em `docs/DECISIONS.md`.

**Portão F21:** `F21-01` a `F21-06` `DONE` com evidência em `STATE.md` e auditoria externa; `F21-07` só abre após aprovação explícita do portão `CP1` (`F21-05`) e do S25 (`F21-06`).
