> Parte do [ROADMAP](../../ROADMAP.md): regras, estados, ordem de trabalho e mapa das fases. Estado atual e próxima ação: [STATE.md](../../STATE.md).

## F12 — Sync com o Lumen

**Estado:** IN_PROGRESS desde 2026-11-14 (D-066). Checkpoint da ponte fechado em 2026-11-15 (S25 + notebook); daqui em diante esta tabela volta a ser a ordem de trabalho da F12, por dependência. Primeira fatia: só tarefas, só pela caixa de correio.

**Objetivo:** celular e Lumen trocam tarefas, notas (inclusive do anotador), conversas e comentários das personas, personas, preferências confirmadas e memória resumida, mesmo com um deles desligado. Timeline e mídia ficam só no celular.

**Limites:** transporte do Coucou (LAN TLS + relay E2EE do dono) com caixa de correio persistente no Worker; o Cloudflare nunca vê conteúdo. `mutation_id` idempotente, tombstones, conflito de texto visível, "salvo no aparelho" diferente de "sincronizado". Comentário de persona só é gerado no aparelho que criou a nota.

| ID | Entrega verificável | Prio | Depende de | Estado | Evidência de aceite |
|---|---|---:|---|---|---|
| F12-01 | Contrato de sync (entidades, eventos, versões, conflitos) em `docs/lumen/CONTRATO-SYNC.md`, lido pelos dois repositórios | P0 | F11-01 | IN_PROGRESS | Revisado pelo dono; exemplos fictícios validados por teste nos dois lados |
| F12-02 | Caixa de correio persistente no relay (Worker + Durable Objects/SQLite), no repositório do fork | P0 | F12-01 | DONE (implantado na Cloudflare em 2026-11-15 em `https://coucou-link.<seu-subdominio>.workers.dev`, `ACCESS_KEY` sincronizado com o cofre do Windows e ciclo HTTP + `freePlan` medido em produção em sala efêmera) | Mensagem enviada com o outro lado desligado é entregue uma vez ao reconectar; uso medido contra o plano Free |
| F12-03 | Pareamento Segunda Mente ↔ Lumen por QR (protocolo do Coucou), com revogação | P0 | F12-01 | DONE (2026-11-15: pareado no S25 e no notebook pelo link; T18 PASS com revogação real; roteiro `docs/testes/F12-checkpoint-ponte-s25.md`. Leitura do QR pela câmera falhou: QR pequeno no Lumen, achado aberto) | Pareamento no S25 e no notebook; aparelho revogado não recebe nada novo (T18) |
| F12-04 | Outbox e aplicação idempotente no Android, com status de sync visível; consulta ao abrir e a cada 1 hora (D-066) | P0 | F12-02, F12-03 | DONE (2026-11-15 no S25 + notebook: T06, AC-02, T08 e WorkManager em segundo plano PASS; roteiro `docs/testes/F12-checkpoint-ponte-s25.md`) | Replay não duplica; exclusão offline não ressuscita (T06, T08, AC-02) |
| F12-05 | Avisos nos dois aparelhos: concluir/adiar num cancela no outro | P0 | F12-04, F11-04 | DONE (2026-11-15 no S25 + notebook: AC-08 nos dois aparelhos, concluir no PC cancela alarme e notificação no S25, adiar no S25 tira o toast do PC; roteiro `docs/testes/F12-checkpoint-ponte-s25.md`) | AC-08 e T05 nos dois aparelhos |
| F12-06 | Personas, comentários e preferências sincronizados sem duplicar comentário | P0 | F12-04 | READY (checkpoint da ponte fechado em 2026-11-15; D-066). [Plano](../fases/F12-06-personas-comentarios-preferencias.md) de 2026-12-24, em sete fatias abaixo | AC-04, T10, T20 |
| F12-07 | Testes de caos: offline, troca de rede, edição simultânea, relógio errado | P0 | F12-04 | IN_PROGRESS (2026-12-24: lado do celular coberto por `test/data/services/todo_sync_chaos_test.dart`, com o segundo aparelho simulado pelo código do app; achou e corrigiu a perda do conflito de texto. Falta repetir com o S25 e o Lumen reais: `NOT_RUN`) | T02, T07 e cenários registrados sem perda |
| F12-08 | Conversas com persona e memória resumida entre os dois apps (contrato, §9: `conversation_turn` e `memory_entry`; D10 e D11 do questionário) | P1 | F12-06 | BACKLOG (separada da F12-06 em 2026-12-24; fora do Portão F12) | Conversa do PC aparece uma vez no celular e entra na memória sem chamada de IA ao receber; o Lumen só lê a memória |

### Fatias da F12-06

Uma por vez, nesta ordem. Detalhes, arquivos e testes no [plano](../fases/F12-06-personas-comentarios-preferencias.md).

| Fatia | Entrega | Lado | Depende de | Estado |
|---|---|---|---|---|
| F12-06a | Contrato v1.1 fechado, com exemplos testados em Dart e Rust | SM + Lumen | — | DONE (2026-12-25: D-098; contrato v1.1 aceito e integrado na `main` dos dois apps; CI Main verde no celular e suíte Rust verde no Lumen) |
| F12-06b | Motor comum: um consumidor, anúncio de suporte, quarentena reaproveitada | SM + Lumen | a | DONE (2026-12-25: 49 testes Dart + 26 testes Rust aprovados sem alterar os testes existentes; estado v1.1 separado, `peer_info`, quarentena reaproveitada, prioridade `task`, 200/8MiB e prazo 30d; integrado na `main` dos dois apps) |
| F12-06c | Preferências | SM + Lumen | b | DONE (2026-12-25: 56 testes Dart + 31 testes Rust aprovados sem alterar testes anteriores; LWW por preferência com desempate §6.3, celular vence no primeiro encontro + `initial_sync_done`, validação estrita de 1..15 e 3 horários distintos, `id` desconhecido em quarentena; integrado na `main` dos dois apps) |
| F12-06d | Personas, com exclusão e primeiro encontro | SM + Lumen | c; decisão 2 | DONE (2026-12-25: 40 testes Dart + 36 `tasks::sync` + 13 `notes::personas` aprovados; UUID v4, tombstones >= 90d respeitados pela semente, backup pré-sync, `identity`/`rules` recalculados, proteção contra restaurar padrão, colisão `pc-<uuid>`, `enabled` LWW §6.3; integrado na `main` dos dois apps) |
| F12-06e | Notas do Lumen no celular, só leitura, em partes | SM + Lumen | b; decisão 1 | DONE (2026-12-25: 56 testes Dart + 40 testes Rust `tasks::sync` aprovados; pasta própria `LumenNotes/`, reassembly persistente em partes com SHA-256, expiração 30d, janela inicial 30d + botão de anteriores, tela só leitura sem cores hardcoded; integrado na `main` dos dois apps) |
| F12-06f | Comentários das notas e resposta pelo celular | SM + Lumen | d, e; decisão 3 | DONE (2026-12-25: 17 testes Dart + 44 testes Rust `tasks::sync` aprovados; dedup por `id`, conversão `"character"`→`"persona"` e ms→ISO, órfãos com TTL 30d e promoção automática, exclusão em cascata ao apagar nota, zero chamadas de IA, UI de conversa sem cores hardcoded; integrado na `main` dos dois apps) |
| F12-06g | Caos com os tipos novos e checkpoint no S25 + notebook | SM + Lumen + dono | f | IN_PROGRESS (2026-12-26: caos automatizado v1.1 integrado na `main` dos dois apps — `sync_v11_chaos_test.dart` com 30/30 testes v1.1 + `sync_v11_chaos.rs` com 48/48 testes Rust `tasks::sync`; falta checkpoint físico no S25 + notebook: `NOT_RUN`) |
| F12-06h | Ligação final: os quatro tipos dentro dos dois apps, com tela e ganchos | SM + Lumen | f | REVIEW (2026-12-28: quatro tipos ligados nos dois apps, auditoria independente corrigida, CI do celular verde e testes do Lumen aprovados, detalhes em STATE.md; falta S25 + notebook: `NOT_RUN`) |

**Portão F12:** AC-02, AC-04 e AC-08 aprovados no S25 e no notebook; nenhuma perda ou duplicação.
