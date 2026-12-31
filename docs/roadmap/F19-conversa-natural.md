> Parte do [ROADMAP](../../ROADMAP.md): regras, estados, ordem de trabalho e mapa das fases. Estado atual e próxima ação: [STATE.md](../../STATE.md).

## F19 — Conversa natural

**D-100 · Conversa entre personas (REVIEW).** Até duas personas habilitadas por afinidade ou chamada nominal. Verificar no S25 a segunda reação, a ordem das falas após reabrir o chat e a ausência de repetições. Chat privado continua individual.

**Complemento de 28/12/2026 · Pesquisa de notícias (REVIEW).** Chat privado e persona convidada podem consultar manchetes antes da resposta. Conferir no S25 com “O que saiu hoje sobre a NASA?”, uma continuação sobre o mesmo assunto e “Como foi seu dia?”. Verificar fonte, data, voz e ausência de busca na saudação. Evidência local em [STATE.md](../../STATE.md). F19-05 permanece independente.

**Estado:** REVIEW. O dono mandou fechar com os comentários empatados ([D-094](../DECISIONS.md)). F19-01 a F19-04 e F19-06 a F19-09 DONE. Falta só a F19-05. Em 2026-12-31 o texto da diária foi conferido no S25 (duas frases, na voz do Advogado, sem inventar motivo), mas ela saiu às 16:27, ao abrir o app; falta vê-la chegar às 9h (D-109). Auditoria em [F19.md](../reviews/F19.md).

**Objetivo:** o assistente central e as personas escrevem como uma pessoa numa conversa, sem os vícios de texto de IA.

**Fonte:** [blader/humanizer](https://github.com/blader/humanizer) 5.0.2 (commit `772ddef`, MIT), lida por inteiro. É um prompt com 26 padrões para reescrever rascunhos em inglês. Aqui os padrões viram regras para quem escreve a primeira versão, adaptadas para chat em pt-BR. O próprio projeto diz que só cobre inglês, então os exemplos em português são nossos e precisam da prova da F19-01. Se algum trecho for copiado, manter o aviso da licença MIT.

**Limites**
- Soar natural não é fingir ser gente. A persona continua dizendo a verdade se perguntarem se é IA e não inventa corpo, rotina nem lembrança.
- Fatos, números, datas, citações, incerteza e avisos de falha não mudam por estilo.
- Cada persona mantém a própria voz. As regras gerais cortam vícios e não deixam todas iguais.
- Sem segunda chamada ao modelo para "humanizar" a resposta: dobra custo e espera e pode mudar um fato. A correção fica no prompt e nos exemplos.
- Fora do escopo: cartões, PKM, relatórios, insights e textos do dono. Enganar detector de IA não é objetivo.

### O que o código mostra hoje

| Achado | Onde |
|---|---|
| As regras de estilo estão repetidas com redações diferentes na conversa direta, na iniciativa e nos comentários. O assistente central só tem "concise, warm, and direct" | `character_conversation_skill.dart`, `character_initiative_skill.dart`, `lib/agent/prompts.dart`, `super_agent/prompts.dart` |
| No chat principal, a persona recebe só `persona`. Os exemplos de fala e a instrução final do perfil ficam de fora, inclusive na chamada extra da D-090 | `buildMainChatParticipationPrompt`, `buildMissingChatReplyPrompt` |
| Essa chamada extra vê só a última mensagem e a resposta central, sem a conversa anterior | `ChatService.missingPersonaParagraph` |
| A mensagem diária envia ao modelo só o **nome** da persona. O pedido de citar o item, dizer por que importa e convidar a revisitar dá sempre o mesmo formato | `PersonaDailyContextRanker.buildContextPrompt` |
| Sem contexto ou sem IA, a saudação diária é sempre a mesma frase, para todas as personas | `PersonaDailyScheduler.localFallbackGreeting` |
| Exemplos contradizem as regras: a Escuta atenta abre com "Parece que…" (o prompt de comentários proíbe "It sounds like") e o Provocador criativo começa os dois exemplos com "E se" (o guia dele manda evitar) | `app_localizations_ext_pt.dart` |
| Os balões de uma mesma resposta são gravados juntos, com um único aviso à tela no fim | `character_conversation_handler.dart` |

### Fatias

| ID | Entrega verificável | Prio | Depende de | Estado |
|---|---|---:|---|---|
| F19-01 | Amostra de comparação e contador de vícios | P1 | — | DONE |
| F19-02 | Regras de voz num lugar só | P1 | F19-01 | DONE |
| F19-03 | Assistente central sem cara de chatbot | P1 | F19-02 | DONE |
| F19-04 | Persona com a voz completa no chat principal | P1 | F19-02 | DONE |
| F19-05 | Mensagem diária e saudações com voz própria | P1 | F19-02 | REVIEW |
| F19-06 | Revisão dos perfis e exemplos das personas | P1 | F19-02 | DONE |
| F19-07 | Acompanhar o jeito de escrever do dono | P2 | F19-03, F19-04 | DONE |
| F19-08 | Tamanho e ritmo dos balões | P2 | F19-04 | DONE |
| F19-09 | Prova às cegas e conferência no S25 | P1 | F19-03 a F19-06 | DONE |

#### F19-01 — Amostra de comparação e contador de vícios
Montar cerca de 30 situações sintéticas em pt-BR: saudação, desabafo, vitória pequena, pergunta factual, pedido de tarefa, registro salvo, falha de ferramenta, discordância, assunto grave e mensagem só com gíria. Guardar as respostas atuais com modelo, versão do prompt e data. Um script em `tools/` conta marcas da lista da F19-02 por resposta. Ele só aponta; uma marca isolada não reprova.
**Aceite:** linha de base salva em `docs/medicoes/`, sem dado pessoal, e teste do contador com casos que devem e que não devem ser marcados.
**Resultado (2026-12-23):** [linha de base](../medicoes/f19/README.md) com 60 respostas e ferramentas em [tools/f19_voz](../../tools/f19_voz/README.md). Os vícios mais comuns são falar dos bastidores do app, oferta padrão, "vale + verbo" e persona repetindo a resposta central.

#### F19-02 — Regras de voz num lugar só
Criar um bloco compartilhado em `lib/agent/` e usá-lo no assistente central, na conversa direta, na iniciativa, nos comentários, na mensagem diária e na chamada extra. Remover as versões repetidas. Manter o bloco curto, porque ele entra em toda chamada. Conteúdo, com o número do padrão de origem:

| Regra | Evitar em pt-BR | Origem |
|---|---|---|
| Não contar bastidores do app; dizer o resultado para a pessoa | "salvo no PKM", "o card", "deu timeout" | F19-01 |
| Persona acrescenta algo ou fala pouco; não refaz a resposta central | mesma explicação com outras palavras | F19-01, 26 |
| Começar pelo que importa, sem anúncio nem elogio à pergunta | "Ótima pergunta!", "Vamos lá", "A verdade é que" | 4, 22 |
| Parar quando acabou, sem moral nem oferta padrão | "E isso é o que importa", "No fim das contas", "Se quiser, posso…" sem utilidade real, "Vale notar…" | 2, 22 |
| Dizer a coisa direto, sem negar algo que ninguém disse | "Não é só X, é Y", "Mais do que X, é Y" | 1, 5 |
| Não aumentar o que é pequeno nem fazer frase de efeito | "um passo importante", "um marco", "no fundo, é sobre…" | 3, 13 |
| Não repetir o que a pessoa acabou de contar | "Você passou o dia todo tentando…" | 26 |
| Usar palavra comum; listar três itens só se forem três | "crucial", "jornada", "potencializar", "foco, clareza e propósito" | 6, 12 |
| Escrever como mensagem: sem título, negrito ou lista em conversa comum, e sem travessão ligando toda frase | "**Resumo:**", "cansaço — mas também alívio —" | 8, 19, 20 |
| Variar abertura e formato entre uma resposta e outra | "Parece que…" e pergunta no fim em todo turno | 2, 7 |

Exceções no próprio bloco: correção verdadeira, contraste útil, incerteza real, citação literal, passos ou comparação que ficam melhores em lista e marca de fala definida no perfil da persona.
**Aceite:** testes confirmam o bloco uma única vez em cada um dos seis prompts, em PT e EN, com as regras de verdade, segurança e privacidade intactas.
**Resultado (2026-12-23):** bloco em `lib/agent/conversation_voice.dart`, testado uma vez em cada um dos seis prompts. O chat principal usa o do assistente central. Na [medição](../medicoes/f19/README.md), fala de bastidor caiu de 16 para 5, oferta padrão de 16 para 10 e "vale + verbo" de 11 para 6.

#### F19-03 — Assistente central sem cara de chatbot
Ajustar `superAgentSystemPrompt`: confirmar registro em uma frase, responder antes de explicar e não narrar etapas internas. Exemplo: "Anotei. A consulta ficou para sexta, mas falta o horário." Falhas e pendências continuam explícitas.
**Aceite:** testes do prompt e as situações da F19-01 que usam ferramentas, sem perda de fato nem confirmação falsa.
**Resultado (2026-12-23):** seção "Closing a turn" no prompt. Nas situações com ferramentas, a falha virou "Não consegui salvar. Quer que eu tente de novo?" e a tarefa pendente de confirmação continua explícita.

#### F19-04 — Persona com a voz completa no chat principal
Incluir os exemplos e a instrução final do perfil em `buildMainChatParticipationPrompt` e `buildMissingChatReplyPrompt`. Dar à chamada extra um trecho curto e limitado da conversa recente. O perfil segue como orientação de estilo, abaixo das regras de segurança. Manter o rótulo `**Nome:**`, usado para separar as falas, e a garantia de resposta da D-090.
**Aceite:** testes com perfil completo, perfil sem exemplos e perfil importado com instrução maliciosa; registrar o aumento de tokens por mensagem.
**Resultado (2026-12-23):** perfil completo nos dois prompts, com a tag protegida contra perfil importado. Custo com o Amigo de bar: cerca de 214 tokens a mais por mensagem e 259 na chamada extra, mais até 375 de conversa recente (6 mensagens, 1.500 caracteres).

#### F19-05 — Mensagem diária e saudações com voz própria
Passar a voz da persona ao prompt diário e deixar que ela escolha como puxar o assunto, sem exigir explicação, pergunta e convite juntos. Trocar a saudação única por algumas variações locais, sem repetir a do dia anterior e sem inventar motivo. Incluir a instrução de idioma no prompt da iniciativa, que hoje não a traz.
**Aceite:** testes PT/EN com relógio fixo, limite de duas frases mantido e funcionamento offline sem chamada de IA.
**Resultado (2026-12-23):** a persona escolhe um caminho (comentar, perguntar ou lembrar) e há seis saudações locais por idioma, sem repetir a da véspera em 400 dias testados.

#### F19-06 — Revisão dos perfis e exemplos das personas
Rever em PT e EN `example_dialogue`, `first_message` e `style_guide` das personas padrão. Os exemplos ensinam mais que as regras, então precisam variar abertura, tamanho e final. Corrigir as contradições da tabela acima.
Quem já usa o app só recebe a mudança por nova migração em `CharacterService` (`_currentSeedVersion` está em 6). Atualizar um campo apenas se ele ainda for igual ao padrão antigo; perfil editado pelo dono não muda.
**Aceite:** testes de migração com perfil intacto, editado e importado, preservando estado ativo, principal, avatar e fundo. Verificar também se o `AGENTS.md` já gerado no workspace da persona fica com o exemplo antigo.
**Resultado (2026-12-23):** três trocas novas por persona em PT e EN e migração para o seed 7, que compara o SHA-256 de cada campo com os textos já distribuídos. `AGENTS.md` e `Identity.md` guardavam o exemplo antigo e só são regravados se nunca foram editados.

#### F19-07 — Acompanhar o jeito de escrever do dono
Usar as mensagens recentes que já estão na conversa como referência de tamanho, formalidade e gíria. Servem só para o estilo: não viram fato, não são copiadas e não vão para a memória. A persona se aproxima sem imitar erros de digitação nem perder a própria voz. Nada além do que a conversa já envia ao modelo.
**Aceite:** a mesma pergunta em tom curto e informal e em tom formal gera respostas adequadas a cada um; em assunto grave, o humor sai.
**Resultado (2026-12-23):** o dono autorizou avançar a fase inteira antes do fechamento no S25. Regra no bloco de voz comum, sem envio nem gravação a mais. Na [medição](../medicoes/f19/README.md), o tamanho e o "pra"/"tá" acompanham; a gíria, pouco.

#### F19-08 — Tamanho e ritmo dos balões
**Decisão do dono (2026-12-23, D-091):** cerca de 3–6 frases em assunto substantivo é uma sugestão, nem teto nem meta. Os prompts já dizem isso.
Na conversa direta aberta, mostrar os balões da mesma resposta um a um, com intervalo curto e indicador de digitação. Gravar tudo de uma vez, como hoje; o ritmo é só visual. Tocar na tela mostra o restante. Histórico, app reaberto e movimento reduzido aparecem na hora.
**Aceite:** testes de widget para ordem, toque, reabertura no meio, nova mensagem do dono durante a exibição e movimento reduzido.
**Resultado (2026-12-23):** os balões do mesmo turno aparecem um a um, com 600 a 1.800 ms entre eles conforme o tamanho. App em segundo plano também recebe tudo na hora.
**S25 (2026-12-23):** no primeiro APK os balões apareceram juntos, porque qualquer serviço que lê a tela ligava o modo de acessibilidade. Agora só “reduzir movimento” desliga o ritmo. Conferido em vídeo: balões em 6,0, 7,8 e 9,6 s, emoji em 10,2 s (PASS).

#### F19-09 — Prova às cegas e conferência no S25
Rodar as situações da F19-01 com o mesmo modelo, antes e depois. O dono compara os pares sem saber qual é o novo e marca qual parece mais com uma conversa. Conferir à parte fatos, segurança, custo e tempo de resposta. Repetir uma falha com outra redação antes de criar regra nova.
**Aceite:** o dono prefere a versão nova em pelo menos 70% dos pares com preferência, nenhum fato alterado e as personas ainda reconhecíveis sem o nome. No S25: chat principal, conversa direta, comentário e mensagem diária.
**Andamento (2026-12-23):** página e apuração em `tools/f19_voz/prova_cega.py`; prova `30775cc2` respondida pelo dono.
**1ª prova, reprovada:** 30 pares com preferência; versão nova em 12 (40%, meta 70%). A nova venceu em falhas, buscas e desabafos. Perdeu em conquista, ideia, opinião, saudação, luto e conversa direta (2 de 8): ficou seca demais.
**2ª redação:** o bloco de voz pede reação à pessoa, com razão ou detalhe; o tamanho segue o assunto. No chat, a resposta central informa e a persona reage. [Medição](../medicoes/f19/README.md). A prova `caf6b85e` usa a segunda rodada de respostas, que o dono ainda não tinha visto.
**2ª prova, abaixo da meta:** versão nova em 20 de 30 pares (66,7%; meta 70%, ou 21). No chat principal, 12 de 13. Na conversa direta, 5 de 8. Nos comentários em registros, 1 de 5: é onde a versão antiga ainda agrada mais. 
**3ª prova, só comentários (`768707a1`):** o dono pediu para refazer os comentários com 10 pares. A regra agora pede reagir primeiro e não avaliar o relato como prova. As dez situações são novas e não entraram no ajuste. Resultado: 5 de 10 (50%), abaixo da meta. A nova perdeu nos dois desabafos (`n03`, `n09`), no cansaço (`n06`), em um plano (`n05`) e em uma vitória pequena (`n08`). O dono decidiu fechar com o empate (D-094).
**S25, APK do commit `7b942199` (2026-12-23):** chat principal (PASS: só a persona chamada fala, e o Curador responde à pergunta), conversa direta (PASS) e aviso de teste da mensagem diária publicado com texto neutro (PASS). Comentário em registro novo: duas personas reagiram com naturalidade (PASS no tom), mas as duas afirmaram que o móvel do registro estava de pé, o que o texto não dizia. Texto da mensagem diária gerado com a nova redação: `NOT_RUN`.

**Portão F19:** F19-01 a F19-06 e F19-09 com evidência em STATE.md. F19-07 e F19-08 são melhorias e não bloqueiam.
