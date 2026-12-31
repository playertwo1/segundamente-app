> Parte do [ROADMAP](../../ROADMAP.md): regras, estados, ordem de trabalho e mapa das fases. Estado atual e próxima ação: [STATE.md](../../STATE.md).

## F5V — Redesign visual

**Estado:** IN_PROGRESS. Pausada pela D-050 em 2026-11-13 e retomada pelo dono em 2026-12-31 (D-105).

| ID | Entrega verificável | Prio | Depende de | Estado | Evidência de aceite |
|---|---|---:|---|---|---|
| F5V-01 | Aplicar tokens AMOLED e navegação superior sem barra inferior persistente | P1 | D-017, D-022 | DONE | Testes de widget e capturas no AVD; navegação superior e ausência da barra inferior conferidas; validação global no S25 fica em F5V-05 |
| F5V-02 | Aplicar direção visual à timeline, cartões, conhecimento, insights e memórias | P1 | F5V-01 | REVIEW | Estados principais e famílias de cartão cobertos por testes; comparação com pranchas; discrepâncias registradas |
| F5V-03 | Atualizar entrada, conversa, anexos, importação TXT e acesso explícito a Conversar | P1 | F5V-01 | REVIEW | Fluxos de abrir, revisar, cancelar, importar e erro cobertos por teste e evidência visual |
| F5V-04 | Atualizar calendário, detalhes, compartilhar, relatórios, configurações, modelos, agentes e backup | P1 | F5V-01 | REVIEW | Testes de interação e capturas das famílias de tela; sem remoção de funções suportadas |
| F5V-05 | Revisar estados vazios/erro, escala, contraste, leitor de tela e aparelho | P1 | F5V-02, F5V-03, F5V-04 | NOT_RUN | Checklist de acessibilidade, capturas comparadas e validação final no S25 registradas |

**Direção aprovada:** DESIGN.md (D-104, 2026-12-30) e, onde não divergirem, as pranchas em docs/INDEX.md. A D-104 volta a prever barra inferior, ao contrário da F5V-01. Propostas por tela em [F5V-revisao-telas](../fases/F5V-revisao-telas.md). Usar temas/componentes existentes e mapear rotas antes de alterar navegação. Mudança de interação precisa de teste de widget conforme AGENTS.md. F5V não fecha F0–F5.

**Retomada (2026-12-31):** F5V-02 a F5V-04 têm código e testes de widget na PR #147 e esperam a conferência do dono no S25, que é a F5V-05. A F5V-01 foi substituída em parte: a barra inferior voltou (D-104).

**S25 (2026-12-31, parcial):** Hoje, Tarefas, Diário, Caixa, menu, Agenda, Mapa, Conhecimento, Tópicos, Insights, Memória, Dicionário, Visões salvas, Personas e conversa abertas em pé, sem corte nem erro no log. Defeito achado e corrigido: o aviso "Tarefa excluída · Desfazer" não saía da tela e cobria a barra de navegação. Texto a 200% conferido por teste de widget e corrigido em 16 arquivos; resta um estouro na edição do modelo. Falta no S25: TalkBack, texto ampliado, 120 Hz, comparação com as pranchas e o aceite do dono.

**Distribuição das pranchas:** 12/13, 14 e 17 em F5V-02; 20 também em F5V-02; 22 em F5V-03; 19 em F5V-04. A 17 usa fábricas de insight existentes; mapas só mostram coordenadas disponíveis, sem inventar grafo. A 20 reaproveita o tour e não edita Memex Guide.md. A 19 usa ShareService e folha nativa. A 22 mantém a importação em TXT; DOCX fica fora por F2-03. O bloqueio por PIN da prancha 15 permanece desativado conforme D-027.
