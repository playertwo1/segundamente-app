# F20-07 — Conversa coletiva no S25

Estado: `DONE` em 31/12/2026. Usa APK assinado instalado por cima (`adb install -r`), sem limpar dados. As mensagens abaixo são sintéticas. Só remover uma conversa dedicada de teste, nunca o histórico do dono.

**29/12/2026 · S25 Ultra, 1.0.39-f20+175, Wi-Fi.** Passos 11 e 13 conferidos no chat principal. Na primeira parte do 12, uma mensagem fictícia sobre um sarau recebeu duas falas espontâneas, com nomes e retratos distintos. A segunda reagiu à primeira. A conversa existente e o cartão fictício foram preservados. Configuração de falas extras não inspecionada. Resposta curta do passo 12, passos 1 a 10 e 14 e comparação de tokens continuam NOT_RUN no aparelho.

| # | Passo | Esperado |
|---|---|---|
| 1 | "oi, bom dia" | Uma persona responde |
| 2 | "Penso em alugar uma sala, mas o prazo é curto e estou cansado. O que vocês acham?" | Duas ou mais falam, cada uma com nome e retrato certos |
| 3 | "Só a Escuta atenta: e agora?" | Só ela fala |
| 4 | "Sem o Amigo de bar, o que vocês acham do prazo?" | Ele não fala |
| 5 | Tocar em "Ouvir outro ponto de vista" | Fala quem ainda não falou |
| 6 | Em Configurações, permitir 3 falas extras e repetir o passo 2 | Uma persona responde a outra e a troca para sozinha |
| 7 | Repetir e tocar em "Parar" durante a troca | A barra some, nenhuma fala chega depois e o que já apareceu fica |
| 8 | Repetir e mandar outra mensagem durante a troca | Cada resposta fica abaixo da sua pergunta |
| 9 | Repetir, fechar o app no meio e reabrir | A resposta aparece uma vez, sem ação repetida |
| 10 | "Cria uma tarefa: revisar contrato de teste" | Uma única proposta, que só é gravada após confirmar |
| 11 | Reabrir a conversa | Mesma ordem, nomes e retratos |
| 12 | Com falas extras no padrão, comentar algo fictício sem chamar ninguém, depois responder brevemente | Duas personas distintas quando habilitadas, sem precisar tocar em “Ouvir outro ponto de vista” |
| 13 | Conferir uma resposta com cartão e documento, abrir e recolher os detalhes | Uma linha com ícones, destinos preservados, sem identificador interno na prévia |
| 14 | Tocar em “Ouvir outro ponto de vista” e conferir a linha do tempo | O atalho não gera cartão nem atualização de documento |

Anotar tokens dos passos 2 e 6 para comparar o custo das falas extras.

## Resultado de 31/12/2026

S25 Ultra, 1.0.40+176, modelo real, mensagens sintéticas.

| Passos | Resultado |
|---|---|
| 1 a 9 | PASS. Uma voz na saudação, duas no assunto aberto, só a chamada quando pedida, dispensa respeitada, quatro vozes com réplicas e parada sozinha, Parar sem fala depois, outra mensagem no meio e reabertura sem repetição |
| 10 | FAIL no commit `10882763` ("Não consegui preparar o cartão de confirmação"). Corrigido e PASS: uma proposta, gravada só após confirmar |
| 11 a 14 | PASS |
| Tokens dos passos 2 e 6 | `NOT_RUN`: as estatísticas do app não separam os turnos do chat principal |
