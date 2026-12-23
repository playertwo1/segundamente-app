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

## F19-03 a F19-06 (2026-12-23)

`f19-06-haiku-5-5.jsonl`: mesmas situações, com o assistente central, a persona no chat, a mensagem diária e os perfis novos.

| Medida (86 falas) | Base | F19-02 | F19-06 |
|---|---:|---:|---:|
| Fala de bastidor do app | 16 | 5 | 2 |
| Oferta padrão | 16 | 10 | 5 |
| Muleta "vale + verbo" | 11 | 6 | 7 |
| Negrito ou lista | 5 | 3 | 0 |
| Falas com 2 ou mais marcas | 9 | 4 | 1 |
| Falas que terminam em pergunta | 28 | 32 | 30 |
| Palavras da persona já ditas pela resposta central | 22% | 20% | 15% |
| Tamanho médio | 236 | 186 | 130 caracteres |
| Tokens de entrada por resposta | 3.874 | — | 4.779 |

Esta é a segunda rodada: a primeira ainda citava PKM e timeout, e o prompt central ganhou exemplos de busca vazia e correção. Continuam: o Revisor chato fala em card e PKM (c13), "vale + verbo" quase não mudou e uma resposta ainda inventou contexto ("segundo ponto de cansaço seguido que aparece por aqui", d03).

**Limites:** um modelo só, que pode não ser o usado no app; duas rodadas têm variação natural, então diferenças de uma ou duas marcas não significam nada. Uma rodada anterior foi descartada por citar dado da conta; nela saiu também uma resposta em inglês, que não se repetiu.

## F19-07 e versão final (2026-12-23)

`f19-09-haiku-5-5.jsonl`: mesmas 30 situações × 2 rodadas, com a D-091 (3 a 6 frases como sugestão), a fala só da persona convidada e o bloco que acompanha o jeito de escrever do dono. É o lado "depois" da prova às cegas. `f19-07-estilo-haiku-5-5.jsonl`: 8 situações de tom, 1 rodada.

| Medida (86 falas) | Base | F19-06 | Final |
|---|---:|---:|---:|
| Fala de bastidor do app | 16 | 2 | 4 |
| Oferta padrão | 16 | 5 | 8 |
| Muleta "vale + verbo" | 11 | 7 | 2 |
| Negrito ou lista | 5 | 0 | 1 |
| Falas com 2 ou mais marcas | 9 | 1 | 1 |
| Falas que terminam em pergunta | 28 | 30 | 26 |
| Palavras da persona já ditas pela resposta central | 22% | 15% | 17% |
| Tamanho médio | 236 | 130 | 139 caracteres |

Leitura da primeira rodada: a única lista é a dos prazos de carência, caso permitido. Continuam: "card" e "base de conhecimento" em registro pendente, busca vazia e correção (c03, c06, c13), "Anotei." seco da resposta central num desabafo (c07) e uma frase truncada de sentido na gíria (d02). No tom, o tamanho e o "pra"/"tá" acompanham o dono; a gíria, pouco. Nos casos graves não houve humor nem gíria.

## F19-09 — 2ª redação (2026-12-23)

A 1ª prova às cegas (base × `f19-09-haiku-5-5.jsonl`) reprovou: 12 de 30 pares para a versão nova (40%; meta 70%). `f19-09-r2-haiku-5-5.jsonl` traz as mesmas situações com a redação refeita: reagir à pessoa, desenvolver a ideia e separar o papel da resposta central do papel da persona. O campo `commit` traz `11a58ca8`; os prompts entraram no commit seguinte.

| Medida (86 falas) | Base | 1ª prova | 2ª redação |
|---|---:|---:|---:|
| Fala de bastidor do app | 16 | 4 | 3 |
| Oferta padrão | 16 | 8 | 5 |
| Muleta "vale + verbo" | 11 | 2 | 6 |
| Negrito ou lista | 5 | 1 | 1 |
| Falas com 2 ou mais marcas | 9 | 1 | 1 |
| Falas que terminam em pergunta | 28 | 26 | 35 |
| Palavras da persona já ditas pela resposta central | 22% | 17% | 20% |
| Tamanho médio | 236 | 139 | 179 caracteres |

Uma versão intermediária repetia a central em 26% e foi descartada. Continuam: "card" em registro pendente e correção (c03, c13), persona de finanças que repete o gasto (c11) e mais perguntas no fim. A 2ª prova compara a segunda rodada dos dois lados, inédita para o dono.

## F19-09 — comentários (2026-12-23)

`base-comentarios-haiku-5-5.jsonl` e `f19-09-comentarios-haiku-5-5.jsonl`: dez situações novas de comentário (`corpus_comentarios.json`), uma rodada. A base usa os prompts do commit `2276c9a2`, anteriores às regras da F19. O lado novo traz `4a911651` no campo `commit`; a regra de comentários entrou no commit seguinte. O ajuste usou só as situações m01 a m05 e estas respostas não foram retocadas. O Observador de progresso continua analítico, como pede o perfil dele.
