# F20-07 — Conversa coletiva no S25

Estado: `NOT_RUN`. Usa o APK release oficial instalado por cima (`adb install -r`), sem limpar dados. As mensagens abaixo são sintéticas; apagar a conversa de teste no fim.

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

Anotar tokens dos passos 2 e 6 para comparar o custo das falas extras.
