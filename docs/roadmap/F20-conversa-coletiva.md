> Parte do [ROADMAP](../../ROADMAP.md): regras, estados, ordem de trabalho e mapa das fases. Estado atual e próxima ação: [STATE.md](../../STATE.md).

## F20 — Conversa coletiva entre personas

**Estado:** REVIEW (D-101): falta a F20-07 no S25. Auditoria externa em [F20.md](../reviews/F20.md). O dono aprovou o [plano](../planos/2026-12-28-conversas-dinamicas-entre-personas.md) em 2026-12-29.

**Objetivo:** no chat principal, quantas personas o assunto pedir podem falar, responder umas às outras e parar quando não houver mais nada a acrescentar.

**Limites**
- Só no chat principal, com texto e fora da Consulta rápida. Conversa privada e comentários de registros não mudam.
- Sem teto de participantes ou sorteio. A D-102 pede duas vozes em comentários comuns quando houver duas disponíveis, mantendo as exceções para pedidos individuais e falas simples.
- Um turno continua sendo uma única mensagem salva. Mensagens antigas abrem como antes.
- As personas não executam ferramentas de escrita nem leem a memória privada umas das outras.
- A troca acaba com o turno. Nada continua sozinho depois.

| ID | Entrega verificável | Depende de | Estado |
|---|---|---|---|
| F20-01 | Casos sintéticos de 1 a 6 vozes e uso de tokens contando a chamada extra (P0) | — | DONE |
| F20-02 | Falas com autor e destino estáveis, salvas junto do texto (P1) | F20-01 | DONE |
| F20-03 | Escolha aberta, com motivo, grupo fechado ("só a Ana") e dispensa ("sem a Ana") (P2) | F20-02 | DONE |
| F20-04 | Turno coletivo gerado, exibido em ordem e recarregado igual (P3) | F20-03 | DONE |
| F20-05 | Entrada tardia e réplica dentro de um limite de chamadas (P4) | F20-04 | DONE |
| F20-06 | Parar, ouvir outro ponto de vista e ajuste nas Configurações (P5) | F20-05 | DONE |
| F20-07 | Comparação com modelo real e conferência no S25 (P6) | F20-06 | DONE em 2026-12-31 · 14 passos PASS após corrigir a criação de tarefa; comparação de tokens `NOT_RUN` ([roteiro](../testes/F20-conversa-coletiva-s25.md)) |

**Portão F20:** F20-01 a F20-06 com testes e auditoria externa em STATE.md; F20-07 com modelo real no S25, sem autoria trocada, ação repetida nem fala depois de parar. P7 do plano fica fora até haver necessidade comprovada.
