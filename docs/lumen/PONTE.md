# Trilha da ponte — Segunda Mente ↔ Lumen

**Origem:** D-066 e o questionário `docs/questionario/2026-11-14-sync-contrato-e-roadmaps.md`. Contrato: [CONTRATO-SYNC.md](CONTRATO-SYNC.md).

Até o checkpoint da ponte, esta é a única lista de trabalho dos dois repositórios. A F12 (aqui) e a L6 (no Lumen `playertwo1/lumen`) só registram o estado e apontam para cá. Funcionalidades novas pausam nos dois lados; validações de uso real já pendentes continuam. Depois do checkpoint, os roadmaps voltam a andar separados, e etapas que precisarem dos dois lados de novo entram aqui como nova etapa.

**Fatia da ponte:** só tarefas, só pela caixa de correio. Celular consulta ao abrir o app e a cada 1 hora.

**Checkpoint da ponte:** uma tarefa criada no PC chega uma vez ao celular na primeira consulta, e o alarme toca se ela chegou antes do horário; concluir num lado cancela o aviso no outro depois da consulta. Visto no S25 e no notebook.

| # | Lado | Passo | Subfase | Estado |
|---|---|---|---|---|
| 1 | SM | D-066, esta trilha e o contrato v1 (envelope, cifra da caixa de correio, `task`) | F12-01 | Feito; falta o dono ler o texto final do contrato |
| 2 | Lumen | Vetores sintéticos de `coucou-mailbox/v1`, teste dos exemplos de tarefa no Rust, spec L6 corrigida | L6 / F12-01 | Feito na `main` do Lumen (release `windows-v0.7.3`) |
| 3 | SM | Teste Dart dos exemplos de tarefa do contrato | F12-01 | Feito (`test/domain/models/todo_item_sync_contract_test.dart`) |
| 4 | Dono + IA | Implantar o Worker com a caixa de correio na conta Cloudflare e medir o uso | F12-02 / L6.1 | Feito em 2026-11-15 (`https://coucou-link.<seu-subdominio>.workers.dev`, `ACCESS_KEY` no cofre do Windows, ciclo HTTP/cifra validado e `freePlan` medido em sala efêmera) |
| 5 | Lumen | QR de pareamento com os dados do relay; revogação | L6.2 | Feito na `main` do Lumen (release `windows-v0.7.3`) |
| 6 | SM | Ler o QR, guardar os segredos com segurança, revogar | F12-03 | Feito; validado no S25 em 2026-11-15 (pareamento pelo link, T18 PASS; o QR do Lumen pequeno demais para a câmera) |
| 7 | Lumen | Cifra da caixa de correio contra os vetores; outbox e aplicação idempotente das tarefas; "salvo neste PC" ≠ "sincronizado" | L6.3 | Feito na `main` do Lumen (release `windows-v0.7.3`) |
| 8 | SM | Cifra contra os vetores; outbox e aplicação idempotente das tarefas; consulta ao abrir e a cada 1 hora; status visível | F12-04 | Feito; validado no S25 + notebook em 2026-11-15 |
| 9 | SM + Lumen | Avisos cancelados no outro aparelho; checkpoint da ponte | F12-05 / L6.4 (tarefas) | **Feito em 2026-11-15:** checkpoint da ponte PASS no S25 Ultra e no notebook (Lumen 0.7.3), com T06, AC-02, T08, AC-08, T05, T18 e WorkManager; roteiro e achados em `docs/testes/F12-checkpoint-ponte-s25.md` |

**Depois do checkpoint (fora da trilha, por dependência):** LAN TLS e WebSocket ao vivo; testes de caos (F12-07).

## Etapa 2 — personas, comentários e preferências (F12-06 / L6.4)

Aberta em 2026-12-24. [Plano](../fases/F12-06-personas-comentarios-preferencias.md). Um passo por vez; as tarefas não podem mudar de comportamento em nenhum deles. Quem recebe um tipo é publicado antes de quem envia.

| # | Lado | Passo | Fatia | Estado |
|---|---|---|---|---|
| 10 | SM | Campos finais da v1.1, `peer_info`, partes e exemplos no contrato, com teste Dart | F12-06a | Feito em 2026-12-24 (`test/domain/models/sync_contract_v11_test.dart`) |
| 11 | Lumen | Teste Rust dos mesmos exemplos | F12-06a | Feito em 2026-12-24 na branch `feat/contrato-sync-v11` do Lumen (`sync_contract.rs`), integrado na `main` |
| 12 | Dono | Aceitar o contrato v1.1 (fecha também o passo 1) | F12-06a | Feito em 2026-12-25 (D-098) |
| 13 | SM + Lumen | Motor comum, sem tipo novo ligado | F12-06b | Feito em 2026-12-25; ligado nos dois apps em 2026-12-27 (F12-06h) |
| 14 | SM + Lumen | Preferências nos dois sentidos | F12-06c | Feito em 2026-12-25; ligado nos dois apps em 2026-12-27 (F12-06h) |
| 15 | SM + Lumen | Personas: o celular envia, o Lumen aplica e devolve só `enabled` | F12-06d | Feito em 2026-12-25; ligado nos dois apps em 2026-12-27 (F12-06h) |
| 16 | SM | Receber, juntar, guardar e mostrar notas | F12-06e | Feito em 2026-12-25; ligado nos dois apps em 2026-12-27 (F12-06h) |
| 17 | Lumen | Enviar notas prontas, em partes e em ritmo | F12-06e | Feito em 2026-12-25; ligado nos dois apps em 2026-12-27 (F12-06h) |
| 18 | SM + Lumen | Comentários e respostas | F12-06f | Feito em 2026-12-25; ligado nos dois apps em 2026-12-27 (F12-06h) |
| 19 | SM + Lumen + dono | Caos e checkpoint no S25 e no notebook | F12-06g / F12-07 | Caos automatizado feito; S25 e notebook `NOT_RUN` |
