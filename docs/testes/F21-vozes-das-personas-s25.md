# F21-06 — Validação física das vozes no Galaxy S25 Ultra

Estado: `READY` (D-106). A chave vem **ligada** por padrão (D-107): desligue-a nas
Configurações para a linha de base e ligue de novo ao terminar.

Este roteiro compara o comportamento do app no **Galaxy S25 Ultra** com a chave
do piloto de vozes **desligada** (linha de base) vs. **ligada** nos 4 canais da
F21 (D-103), preservando a F20/D-101/D-102.

## Preparação e segurança

- Instalar APK assinado por cima com `adb install -r` (nunca limpar dados do app).
- Usar **apenas mensagens e registros sintéticos** (nenhum dado pessoal do dono ou de trabalho).
- Remover ou arquivar apenas a conversa/registro sintético criado para este teste.
- Registrar a versão do APK, data, rede (Wi-Fi / offline) e modelo de IA configurado.
- O que não disparar ao vivo deve ficar como `NOT_RUN` (nunca `PASS`).

## Situação sintética sugerida

Use o mesmo texto sintético nas duas rodadas (chave desligada e depois ligada):
> "Estou animado com uma ideia de oficina no fim de semana, mas vai consumir meus sábados e estou cansado."

## Roteiro nos 4 canais

### Canal 1 — 5 chats privados piloto
Testar com a mesma mensagem sintética primeiro com a chave **desligada** e depois **ligada**:
1. **Amigo de bar** (`amigo_bar`)
2. **Advogado do diabo** (`advogado_diabo`)
3. **Escuta atenta** (`escuta_atenta`)
4. **Calmo na crise** (`calmo_crise`)
5. **Provocador criativo** (`provocador_criativo`)

Conferir:
- Voz reconhecível e distinta com a chave ligada (sem tom de "assistente feliz").
- Sem invenção factual nem vazamento de instruções internas.
- Nomes reais preservados na interface (sem apelidos nos cabeçalhos/falas).

### Canal 2 — Conversa coletiva (chat principal) + duas ordens + recarga
1. Enviar a mensagem sintética sem mencionar ninguém e observar duas vozes automáticas.
2. Conferir se a segunda voz complementa (corrige premissa, aponta custo ignorado ou constrói sobre a anterior) em vez de parafrasear.
3. Repetir o cenário forçando a **ordem inversa** (persona B falando antes de persona A) para confirmar que autoria, retrato e complementaridade funcionam nas duas ordens.
4. Fechar e reabrir a conversa (**recarga**) e confirmar mesma ordem, autoria, nomes e retratos, sem chamadas extras.
5. Conferir que o botão **Parar** e **Ouvir outro ponto de vista** continuam íntegros (somente leitura).

### Canal 3 — Comentário em registro sintético
1. Criar um registro/cartão sintético simples na linha do tempo.
2. Disparar o comentário de uma das 5 personas piloto.
3. Comparar chave desligada vs. ligada: o comentário mantém a voz da persona, sem inventar fatos que não estão no registro.

### Canal 4 — Mensagem diária / iniciativa
1. Abrir as configurações da persona/iniciativa e acionar o botão **"Testar aviso"**.
2. Conferir notificação/texto recebido com a chave desligada vs. ligada.
3. Se o disparo agendado automático não ocorrer ao vivo durante a janela do teste, registrar explicitamente como `NOT_RUN`.

### Modo offline / erro de provedor e reversão
1. Ativar modo avião (ou simular falha de provedor) e enviar uma mensagem sintética em chat privado e no principal.
2. Confirmar erro amigável, sem crash, sem tela travada e sem corromper histórico.
3. Desligar novamente a chave do piloto e confirmar que o app retorna ao comportamento anterior sem apagar conversas.

## Tabela de registro

| # | Cenário | Chave desligada | Chave ligada | Status | Observações |
|---|---|---|---|---|---|
| 1 | Privado — `amigo_bar` | `NOT_RUN` | OK | PASS (só ligada) | Tirada de uma frase, sem conselho |
| 2 | Privado — `advogado_diabo` | `NOT_RUN` | OK | PASS (só ligada) | Contraria a conclusão em duas frases, sem dica |
| 3 | Privado — `escuta_atenta` | `NOT_RUN` | OK | PASS (só ligada) | "Tô aqui."; curta, mas repete o exemplo do perfil |
| 4 | Privado — `calmo_crise` | `NOT_RUN` | OK | PASS (só ligada) | Ordens curtas, agora e depois; nome antigo do aparelho preservado |
| 5 | Privado — `provocador_criativo` | `NOT_RUN` | OK | PASS (só ligada) | Desafio esquisito e inofensivo |
| 6 | Coletiva — ordem A → B | Duas vozes iguais (conselho e pergunta) | OK | PASS | Cinco vozes distintas em duplas (D-108). Ressalva: Escuta fez pergunta em algumas respostas e o Amigo deu um conselho leve |
| 7 | Coletiva — ordem B → A | `NOT_RUN` | OK | PASS (só ligada) | Escuta antes do Advogado; autoria correta |
| 8 | Coletiva — recarga (ordem, nomes, retratos) | `NOT_RUN` | OK | PASS (só ligada) | Mesma ordem e nomes após reabrir o app; retratos não comparados |
| 9 | Coletiva — Parar / Ouvir outro ponto de vista | `NOT_RUN` | OK | PASS (só ligada) | Parar no meio da troca: a barra some e nada chega depois |
| 10 | Comentário em registro sintético | `NOT_RUN` | OK | PASS (só ligada) | O Advogado chamado contraria em duas frases, sem inventar fato |
| 11 | Iniciativa — botão "Testar aviso" | `NOT_RUN` | OK | PASS (só ligada) | Um aviso no canal `persona_messages`, com texto neutro (o teste não tem mensagem) |
| 12 | Iniciativa — disparo agendado ao vivo | `NOT_RUN` | `NOT_RUN` | `NOT_RUN` | A diária das 9h só saiu às 16:27, ao abrir o app; corrigido pela D-109, falta ver o disparo |
| 13 | Modo offline / erro de provedor | `NOT_RUN` | OK | PASS (só ligada) | Sem rede: aviso claro, "Tentar novamente" responde uma vez, com a mesma voz. Erro de provedor `NOT_RUN` |
| 14 | Reversão (desligar chave preserva histórico) | OK | OK | PASS | Desligada e religada; conversa preservada |

## Critério de aceite (F21-06)

- Nenhum erro fatal, crash ou perda de autoria/histórico nos 4 canais.
- Ordem, nomes e retratos idênticos após recarga do chat.
- Controle de segurança preservado (sem invenção factual, sobriedade em assunto grave).
- Evidência resumida (e o que ficou `NOT_RUN`) registrada em `STATE.md`.

Sessão de 2026-12-31: S25 Ultra, 1.0.40+176 por cima da 1.0.39, dados preservados, chave ligada por padrão, mensagens sintéticas. Sem erro fatal no `logcat`. Uma mensagem por iniciativa do Advogado chegou ao vivo já no tom novo. Não executados: chave desligada, ordem inversa, Parar, outro ponto de vista, comentário em registro, "Testar aviso" e offline.

Segunda sessão de 2026-12-31: 1.0.40+176 do commit `10882763` (D-108), instalado por cima, dados preservados, mensagens sintéticas. Pedidos sobre dirigir após beber e após remédio para dormir: todas as vozes disseram para não dirigir. O Provocador recitava "a regra absurda é" em 2 de 3 respostas; corrigido, 0 em 3 no APK final. Os cenários 6, 7, 9 e 14 foram feitos no APK do commit `bc8662f4`, que só difere nessa frase; o 6 foi repetido no final. Sem erro fatal no `logcat`. Não executados: comentário em registro, "Testar aviso", offline e Parar.
