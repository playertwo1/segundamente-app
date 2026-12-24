# Roteiro de teste no Galaxy S25 Ultra — F14-04 e F14-09 (Personas)

> **Fase:** [F14 — Assistente ativo](../roadmap/F14-assistente-ativo.md#entrega-das-personas) · **Estado atual:** `F14-04-A` e `F14-04-B` **`PASS`** no S25 (2026-12-20, Artemis); `F14-09-E` e `F14-09-F` conferidos em 2026-12-23 no agendamento; as entregas automáticas (`F14-04-C/D`, `F14-09-A..D` e `G`) seguem `NOT_RUN`.
> **Autorização:** fila `F14-04` a `F14-09` priorizada e autorizada pelo dono em 2026-12-20 (`04 → 05 → 06 → 07 → 08 → 09`).

Este roteiro cobre a investigação inicial (`F14-04`) e a comprovação física final (`F14-09`) dos dois fluxos no canal `persona_messages` (mensagem diária das personas e iniciativa espontânea).

---

## Regras de coleta e privacidade

1. **Perfil e dados sintéticos:** executar exclusivamente em perfil sintético de teste.
2. **Zero conteúdo pessoal:** nunca registrar texto de diário, nome real, e-mail, identificador pessoal ou conteúdo do dono em logs, capturas ou tabelas. Usar identificador temporário sintético (ex.: `run-s25-01`, `persona-sintetica-a`).
3. **Sem `PASS` simulado:** etapa não executada no aparelho físico recebe `NOT_RUN`. Aviso manual ("Testar aviso"), retorno de plugin ou histórico isolado não fecham o aceite de `F14-09`.
4. **Canal alvo:** `persona_messages` (distinto de `active_assistant`).

---

## Metadados da execução (preencher no aparelho)

| Campo | Valor observado |
|---|---|
| Data / fuso horário | `2026-12-20 08:31–08:35 -03` / `America/Sao_Paulo` |
| Versão instalada (`versionName` + `versionCode`) | Antes: `1.0.28+164` · Após instalação: `1.0.29+165` (`adb install -r` da release `v1.0.29`) |
| Commit / revisão de referência | `8d60ab2b` (release `v1.0.29`) |
| Estado da bateria / otimização Android | `not_whitelisted` no `dumpsys deviceidle whitelist` |
| Permissão de notificações do app | `POST_NOTIFICATIONS: granted=true` |
| Estado do canal `persona_messages` | Antes (1.0.28): inexistente (só `active_assistant`). Após "Testar aviso" (1.0.29): `mId='persona_messages'`, `mImportance=3`, `mVibrationEnabled=true`, `mShowBadge=true` |

---

## Parte 1 — F14-04: Localizar a primeira etapa que falhou

**Objetivo:** comparar a versão instalada no S25 com a revisão investigada e identificar a primeira divergência em cada fluxo, usando identificador temporário sintético.

### Passo a passo reproduzível

1. **Comparar versão:** registrar `versionName`, `versionCode` e se o build instalado contém os dois fluxos em `persona_messages`.
2. **Controle manual ("Testar aviso"):** em **Ajustes → Personas**, acionar o aviso de teste no perfil sintético.
   - Registrar se chegou na bandeja, horário e comportamento do toque.
   - Se chegar, prosseguir para os passos automáticos; se falhar, registrar a etapa exata da falha.
3. **Tentativa automática — Mensagem diária:** configurar horário local próximo no perfil sintético e aguardar sem interação.
   - Registrar por tentativa: origem (`worker` / `reconciliacao`), horário previsto, horário de execução, decisão de falar, gravação no histórico, tentativa de publicação e presença na bandeja.
4. **Tentativa automática — Iniciativa espontânea:** acompanhar uma janela real em segundo plano no perfil sintético.
   - Registrar: agendamento (`scheduleNextWake`), execução do handler, decisão (`falar` / `silencio` / `adiar`), gravação, chamada ao notificador e presença na bandeja.
5. **Fechamento da F14-04:** apontar a primeira etapa que falhou por fluxo, ou marcar explicitamente como `NOT_RUN` qualquer etapa sem evidência.

---

## Parte 2 — F14-09: Comprovar a entrega no Galaxy S25 Ultra

**Pré-requisito:** concluir `F14-05` a `F14-08`.

### Cenários reais obrigatórios

1. **Diária — tela bloqueada e app em segundo plano:**
   - Configurar horário previsto no perfil sintético, bloquear a tela e manter o app em segundo plano.
   - Verificar chegada na bandeja no canal `persona_messages`, toque abrindo a conversa correta, registro único no histórico e ausência de duplicatas.
2. **Diária — após reinício sem abrir o app:**
   - Reiniciar o S25 e **não** abrir o app.
   - Aguardar o horário previsto e verificar entrega na bandeja, toque, histórico único e ausência de duplicatas.
3. **Diária — ciclo seguinte:**
   - Sem reinstalar nem reconfigurar, aguardar o próximo ciclo diário e confirmar agendamento e entrega.
4. **Iniciativa espontânea — envio real em segundo plano:**
   - Acompanhar uma decisão real de envio com o app em segundo plano.
   - Se a persona decidir silêncio deliberado, registrar `NOT_RUN` para entrega (não forçar fala).
5. **Remoção dos recentes vs. parada forçada:**
   - **Remoção dos recentes:** remover o app da lista de recentes e observar o comportamento do próximo disparo.
   - **Parada forçada:** forçar parada nas configurações do Android e registrar separadamente o efeito observado (sem confundir com remoção dos recentes).
6. **Conferência final com o dono:** confirmar bandeja, toque, histórico único e ausência de duplicatas.

---

## Matriz de resultados

| ID | Cenário | Fluxo | Horário previsto | Horário observado | Origem / etapa | Resultado | Observação (sem dados pessoais) |
|---|---|---|---|---|---|---|---|
| F14-04-A | Comparação de versão instalada vs. revisão | Ambos | — | `2026-12-20 08:31` | Versão / build | `PASS` | S25 estava em `1.0.28+164` (canal `persona_messages` inexistente; rotina `Rotina desligada`). Atualizado para `1.0.29+165` preservando dados. |
| F14-04-B | Controle manual ("Testar aviso") | Controle | — | `2026-12-20 08:34` | Publicação / bandeja / toque | `PASS` | Artemis `f14-04-personas-settings` e `f14-04-tap-notification`: notificação `id=2000000007` no canal `persona_messages` (`importance=3`, `vis=PRIVATE`); toque abriu conversa da persona correta sem crash (`no_crashes`). |
| F14-04-C | Primeira falha na mensagem diária automática | Diária | `09:00` | — | Execução / gravação / bandeja | `NOT_RUN` | A rotina está ligada, e a tela de Personas mostra o último aviso publicado em 2026-12-23. A chegada não foi acompanhada, então não conta como prova. |
| F14-04-D | Primeira falha na iniciativa espontânea | Iniciativa | — | — | Wake / decisão / notificador | `NOT_RUN` | Aguarda janela real em segundo plano no S25. |
| F14-09-A | Diária com tela bloqueada e app em segundo plano | Diária | — | — | Bandeja / toque / histórico | `NOT_RUN` | Aguarda F14-05..08 e S25 |
| F14-09-B | Diária após reinício sem abrir o app | Diária | `2026-12-24 09:00` | `2026-12-24 09:33` (hora na bandeja) | Boot / worker / bandeja | Bandeja `PASS`, 33 min depois do previsto; toque, histórico e tom `NOT_RUN` | S25 reiniciado em 2026-12-23 às 19:04. Antes do primeiro desbloqueio havia 0 trabalhos. Às 19:14, após desbloquear e sem abrir o app, os 7 voltaram, com o das 9h (reagendamento `PASS`). Captura do dono às 9:47: um só aviso, com texto genérico; falta confirmar pelo histórico que era a diária. O dono pediu o texto da mensagem no aviso (D-096). |
| F14-09-C | Diária no ciclo seguinte | Diária | — | — | Reagendamento / bandeja | `NOT_RUN` | Aguarda F14-05..08 e S25 |
| F14-09-D | Iniciativa espontânea real em segundo plano | Iniciativa | — | — | Decisão / bandeja / histórico | `NOT_RUN` | Silêncio deliberado mantém `NOT_RUN` |
| F14-09-E | Remoção dos recentes (separado de parada forçada) | Ambos | — | `2026-12-23` | Sobrevivência / disparo | Agendamento `PASS`; disparo `NOT_RUN` | Fora dos recentes, os 7 trabalhos continuam agendados, incluindo o das 9h. |
| F14-09-F | Parada forçada no Android (registrado à parte) | Ambos | — | `2026-12-23` | Limite do SO | `PASS` (limite registrado) | A parada forçada apaga os 7 trabalhos e nada chega até o app ser aberto. Ao abrir, os 7 voltam, com o das 9h. |
| F14-09-G | Conferência final com o dono (bandeja, toque, sem duplicatas) | Ambos | — | — | Aceite final | `NOT_RUN` | Aguarda F14-05..08 e S25 |
