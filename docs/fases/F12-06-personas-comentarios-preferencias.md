# F12-06 — Plano: personas, comentários e preferências entre o celular e o Lumen

**Data:** 2026-12-24 · **Estado:** plano escrito; nenhum código feito (`NOT_RUN`).
**Base:** [contrato, §9](../lumen/CONTRATO-SYNC.md), decisões D7 a D12 e D18 do [questionário de 2026-11-14](../questionario/2026-11-14-sync-contrato-e-roadmaps.md). Estado de cada fatia: [F12](../roadmap/F12-sync-com-o-lumen.md). Ordem entre os dois repositórios: [PONTE](../lumen/PONTE.md).

## Resultado esperado

1. Persona criada ou editada no celular aparece no Lumen. O Lumen só liga e desliga.
2. Nota do Anotador chega ao celular com os comentários das personas. O dono responde no celular e a resposta aparece no PC, uma vez só.
3. Atalhos do Todo e ajustes de comentário ficam iguais nos dois lados.
4. As tarefas continuam funcionando como hoje, inclusive com um dos lados em versão antiga.

Notas entram porque o AC-04 comenta uma nota: sem ela no celular, não há onde responder. Conversas e memória ficam na F12-08, porque nenhum critério do Portão F12 depende delas.

## O que o código mostra hoje

| Achado | Consequência no plano |
|---|---|
| Os dois lados só aplicam `task`; o resto vai para a quarentena e é confirmado no relay | Um app antigo não quebra, mas nada sai da quarentena depois de atualizar. Fatia b |
| A quarentena do celular guarda 500 itens e descarta os mais antigos | Não enviar tipo novo antes de o outro lado dizer que o entende. Fatia b |
| O contrato manda ignorar `mutation_id` repetido, e as partes de uma nota usam o mesmo | Quem segue o contrato à risca descartaria da segunda parte em diante como repetição. Partes também dependem do anúncio de suporte |
| As 15 personas padrão têm os mesmos IDs nos dois apps (`socio_tecnico` etc.) | A conciliação é por ID, sem duplicar |
| Personas criadas no celular têm ID numérico (`6`, `7`) | Um ID igual criado no Lumen seria outra persona. Regra na fatia d |
| No Lumen, o prompt usa `identity` e `rules`, preenchidos a partir da semente | Se só `persona` for atualizada, o Lumen continua com a personalidade antiga. Ao receber, ele recalcula as duas partes |
| Apagar persona no celular remove o arquivo, sem marca de exclusão | Sem a marca, a exclusão não viaja |
| A atualização da semente recoloca personas padrão no Lumen | Persona apagada poderia voltar. A semente passa a respeitar a marca |
| `created_at` do comentário é número no Lumen e ISO no contrato | Conversão na borda, com teste |
| `max_comment_characters` é a quantidade de personas (1 a 15), não de letras, nos dois apps | O contrato passa a dizer isso |

## Como fica o motor

- **Um consumidor por aparelho.** O serviço atual continua dono da leitura, da confirmação e da ordem do lote, e entrega cada envelope ao manipulador do tipo. `task` é o primeiro, sem mudar de comportamento.
- **Anúncio de suporte.** Cada app envia, dentro da mesma cifra, um envelope `peer_info` com os tipos que entende (`entity_types`) e se aceita partes (`chunks`). O id é o do aparelho; reenvia só quando a lista muda ou após novo pareamento. Sem anúncio, o outro lado recebe só `task`. Um app antigo guarda esse envelope na quarentena, sem dano.
- **Quarentena reaproveitada.** Após atualizar, o app reaplica os envelopes guardados cujo tipo passou a conhecer, na ordem original e sem depender do registro de `mutation_id` já visto.
- **Estado de sync separado do dado.** Versão, cópia base e fila de cada tipo ficam no armazenamento do sync. Os YAML de persona e de ajustes não mudam de formato.
- **Gravação antes da confirmação.** O `ack` só sai depois de a entidade e o estado estarem gravados. São arquivos diferentes, então um encerramento no meio pode gravar só o primeiro: aplicar de novo o mesmo envelope tem de dar o mesmo resultado.
- **Código novo em arquivos próprios.** `todo_sync_service.dart` já passa de 2.800 linhas; cada manipulador nasce separado, com teste próprio.
- **Envio inicial em ritmo.** No máximo 200 mensagens pendentes por vez (o limite do Worker é 500), com tarefas sempre na frente.

## Regras por tipo

| Tipo | Quem escreve | Concorrência | Exclusão |
|---|---|---|---|
| `preference` | Os dois | Vence a última alteração | Não se apaga; voltar ao padrão é uma alteração |
| `persona` | Celular. O Lumen só muda `enabled` | `enabled`: última alteração. Outros campos vindos do Lumen são ignorados | Marca de exclusão, só pelo celular |
| `note` | Lumen | Não há: o celular só lê | Marca de exclusão, só pelo Lumen; os comentários somem junto |
| `note_comment` | Os dois, cada um cria os seus | Sem edição; repetição é cortada pelo `id` | Marca de exclusão, por quem apagar |

- Receber qualquer tipo **nunca** chama a IA. Comentário automático só nasce no Lumen, que criou a nota.
- Comentário que chega antes da nota espera por ela, guardado e contado, em vez de ser descartado.
- `is_primary_companion` segue o celular. Fundo de chat e caminho local de retrato não viajam: retrato padrão vai como `asset://`; retrato por foto vira as iniciais no Lumen.

## Fatias

Cada fatia tem branch própria, testes no mesmo commit e pode ser publicada sozinha. No Lumen, sempre em worktree separada a partir de `origin/main`, removida ao terminar.

### a. Contrato v1.1 fechado
- **[SM]** Passar para a §9 do contrato os campos finais, `peer_info`, partes, regras por tipo e um exemplo sintético de cada, incluindo exclusão e nota em duas partes.
- **[SM + Lumen]** Teste que lê os exemplos, converte e compara, em Dart e em Rust.
- **Aceite:** os mesmos exemplos passam nos dois lados. O dono aceita o texto (fecha também a F12-01).

### b. Motor comum
- **[SM]** `lib/data/services/todo_sync_service.dart`: separar o encaminhamento por tipo, o anúncio e o reaproveitamento da quarentena.
- **[Lumen]** O mesmo em `windows/src-tauri/src/tasks/sync.rs`.
- **Aceite:** todos os testes atuais de sync passam sem alteração; app novo com app antigo troca tarefas e não envia tipo novo; envelope em quarentena é aplicado uma vez após atualizar; app encerrado entre gravar e confirmar não perde nem repete.

### c. Preferências
- **[SM]** `todo_shortcut_settings.dart` e `comment_settings_service.dart`. **[Lumen]** atalhos em `tasks/model.rs` e `CommentSettings` em `notes/personas.rs`.
- Vem primeiro por ser o menor tipo: prova o caminho inteiro. No primeiro encontro, o celular vale.
- **Aceite:** mudança em cada lado chega ao outro; mudança offline nos dois termina igual; valor antigo reenviado não volta; valor fora de 1 a 15 é recusado.

### d. Personas
- **[SM]** `character_service.dart`: criar, editar, ligar e apagar geram envio; exclusão deixa marca; a semente respeita a marca.
- **[Lumen]** `notes/personas.rs`: aplica por ID, recalcula `identity` e `rules` quando `persona` muda, preserva `role`, `user_profile` e `color`, e passa a mostrar persona sincronizada só com o liga e desliga.
- **Primeiro encontro:** cópia de segurança do arquivo de personas do Lumen. Mesmo ID padrão: vale o celular. Persona criada só no Lumen: continua local, com o rótulo "só neste PC", e recebe outro ID se o número bater com uma do celular.
- **Aceite:** 15 personas continuam 15; edição no celular muda o prompt usado no Lumen; apagada não volta após sync, reinício nem nova semente; desligar no PC desliga no celular.

### e. Notas no celular, só leitura
- **[Lumen]** Envia nota `ready`, em partes quando passa de 64 KiB. **[SM]** Junta as partes, guarda em pasta própria do workspace por `FileSystemService` e mostra lista e leitura.
- Antes da tela, uma maquete curta para o dono escolher onde as notas aparecem.
- **Aceite:** nota grande chega inteira com as partes fora de ordem, repetidas e com o app encerrado no meio; parte faltando nunca vira nota incompleta; apagar no PC apaga no celular; a nota não entra na timeline nem gera chamada de IA.

### f. Comentários
- **[Lumen]** Envia os comentários existentes e os novos de cada nota sincronizada. **[SM]** Mostra a conversa da nota e envia a resposta do dono.
- **Aceite (AC-04, T10):** persona comenta no PC, aparece uma vez no celular; a resposta do celular aparece uma vez no PC; reenvio não recria nada; o contador de chamadas de IA não muda ao receber, nos dois lados.

### g. Caos e checkpoint
- **[SM]** Ampliar `todo_sync_chaos_test.dart` com os quatro tipos. **[Lumen]** Equivalente em Rust.
- **[Dono + IA]** S25 com APK release oficial e notebook, pareados: AC-04, T10, T20 e repetição das tarefas (AC-02, AC-08). Aproveita a mesma sessão da F12-07.
- **Aceite:** nenhuma perda ou duplicação, com o que não rodar marcado `NOT_RUN`.

## Como voltar atrás

- Cada tipo tem uma chave interna. Desligada, o app deixa de anunciar e enviar o tipo; as tarefas seguem.
- Voltar à versão anterior do app não perde dados: YAML e arquivos do Lumen mantêm o formato, e o estado dos tipos novos fica em arquivo separado do estado das tarefas, que a versão antiga não lê nem reescreve. A fatia b prova isso com teste antes de seguir.
- A cópia das personas do Lumen permite restaurar o primeiro encontro.

## Riscos

| Risco | Tratamento |
|---|---|
| Mexer no motor quebrar as tarefas | Fatia b não muda comportamento e não aceita alteração nos testes atuais |
| Notas antigas encherem a fila | Ritmo de 200 pendentes e janela inicial (decisão 1) |
| Nota do trabalho no celular | Mesma cifra ponta a ponta das tarefas; nada em log; testes só com dados sintéticos |
| T20 fala em "preferência aprendida", que não existe em nenhum app | Provar com persona apagada e preferência alterada; registrar que o caso literal só valerá quando esse recurso existir |

## Decisões do dono

1. **Notas antigas.** Recomendado: enviar só as dos últimos 30 dias, com um botão no Lumen para mandar as anteriores. Trava a fatia e.
2. **Persona criada só no Lumen.** Recomendado: fica local, como na fatia d. A alternativa é importar uma vez para o celular. Trava a fatia d.
3. **Resposta do dono pelo celular.** Recomendado: a persona não responde sozinha, como diz o contrato ("receber nunca chama a IA"). Trava a fatia f.

O aceite do contrato v1.1 vem no fim da fatia a, com o texto pronto.
