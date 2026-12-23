# F19-01 — linha de base (2026-12-23)

`base-haiku-5-5.jsonl`: 30 situações sintéticas × 2 rodadas, `claude-haiku-5-5`, prompts do código em `96ef0633` mais as mudanças locais da D-090 ainda sem commit. Cada linha traz o hash do prompt. Como repetir: [tools/f19_voz](../../../tools/f19_voz/README.md).

| Medida (86 falas) | Base |
|---|---:|
| Fala de bastidor do app (PKM, card, timeout, base de conhecimento) | 16 |
| Oferta padrão ("se quiser, posso…") | 16 |
| Muleta "vale + verbo" | 11 |
| Negrito ou lista | 5 |
| Elogio de abertura, significado inflado, abertura de terapeuta | 2 cada |
| "Não é X, é Y", frase de efeito, palavra de IA, travessão, inglês | 0 |
| Falas com 2 ou mais marcas | 9 |
| Falas que terminam em pergunta | 28 |
| Palavras da persona já ditas pela resposta central | 22% |
| Tamanho médio | 3,0 frases, 236 caracteres |

**Leitura das 60 respostas**
- O maior problema está no assistente central, que conta o que o sistema fez: "arquivado na base de conhecimento", "expirou por timeout".
- No chat, a persona muitas vezes repete a resposta central com outras palavras (carência, farmácia, cor do relatório).
- Conversa direta e comentários já soam bem melhor. Amigo de bar é a voz mais distinta.
- Há invenção: "segunda vez que você me conta algo assim" sem histórico (d03) e um treino que ninguém citou (c02).
- As marcas clássicas do Humanizer quase não aparecem neste modelo. A F19-02 deve priorizar as quatro linhas do topo.

## F19-02 — bloco de voz (2026-12-23)

`f19-02-haiku-5-5.jsonl`: mesmas situações, modelo e rodadas, com `conversationVoiceRules` nos prompts. O campo `commit` traz `3b3e151e`; o encaixe nos prompts entrou no commit seguinte.

| Medida (86 falas) | Base | F19-02 |
|---|---:|---:|
| Fala de bastidor do app | 16 | 5 |
| Oferta padrão | 16 | 10 |
| Muleta "vale + verbo" | 11 | 6 |
| Negrito ou lista | 5 | 3 |
| Abertura de terapeuta | 2 | 3 |
| Falas com 2 ou mais marcas | 9 | 4 |
| Falas que terminam em pergunta | 28 | 32 |
| Palavras da persona já ditas pela resposta central | 22% | 20% |
| Tamanho médio | 236 caracteres | 186 caracteres |

Continuam: "timeout" e "PKM" em falha e correção (c04, c13), persona que repete a central (c09, c11, c12), suposição de luto que ninguém contou (c07) e mensagem diária com cara de formulário (x01, x02). As perguntas no fim não diminuíram.

**Limites:** um modelo só, que pode não ser o usado no app; duas rodadas têm variação natural, então diferenças de uma ou duas marcas não significam nada. Uma rodada anterior foi descartada por citar dado da conta; nela saiu também uma resposta em inglês, que não se repetiu.
