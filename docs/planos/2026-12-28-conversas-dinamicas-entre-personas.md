# Quem tem algo a acrescentar?
## Estudo e plano de evolução das conversas entre personas da Segunda Mente

**Para avaliação do dono · 28/12/2026 · Sem implementação.** Base inspecionada em `feat/pesquisa-personagens`, [commit 3ac8067e](https://github.com/playertwo1/segundamente-app/tree/3ac8067e054b8ffd53da82ddc01a8a5658fdb87d), versão 1.0.37+173. Este estudo não muda a D-100 nem abre uma fase. As simulações são roteiros de teste, não transcrições.

[1. Resumo](#resumo) · [2. Diagnóstico](#diagnostico) · [3. Referências](#referencias) · [4. Proposta](#proposta) · [5. Simulações](#exemplos) · [6. Plano](#plano) · [7. Evidências](#evidencias)

<a id="resumo"></a>
## 1. Resumo executivo

**Recomendação para avaliação** — preservar uma resposta rápida para perguntas simples e permitir que a conversa cresça enquanto alguém puder mudar a decisão, esclarecer uma dúvida ou acrescentar uma perspectiva relevante. A quantidade de participantes será uma consequência do assunto. O teste decisivo é conseguir **parar em duas vozes com dez habilitadas e admitir uma sexta quando a quinta revelar uma questão nova**.

Hoje o aplicativo escolhe até duas personas antes da primeira fala. Em geral, um mesmo SuperAgent escreve a resposta central e interpreta as convidadas. Aumentar o número de perfis no prompt deixaria mais espaço para personagens, mas não permitiria reconsiderar a escolha após uma descoberta. Também aumentaria o risco de todas soarem iguais.

Proponho **seleção local por relevância, falas identificadas e reavaliação depois de cada contribuição**. Um único responsável controla o turno. A primeira resposta pode fechar a questão. Uma continuação curta, somente de leitura, entra apenas se houver algo concreto a resolver. A usuária ou o usuário pode interromper a qualquer momento. Não há conversa em segundo plano depois do encerramento.

| Decisão a avaliar | Recomendação | Custo ou concessão |
|---|---|---|
| Quem pode entrar? | Qualquer persona habilitada e pertinente. Respeitar “só você” e convites explícitos. | Uma menção exige interpretação de intenção. Citar alguém não equivale a convidá-lo. |
| Quando gastar mais? | Lançar primeiro a seleção e o formato em uma geração. Avaliar continuações reais em piloto autorizado. | Uma geração simula o diálogo. Só a continuação permite reagir com um perfil ausente do contexto inicial. |
| Quem encerra? | O controlador local, ao faltar contribuição útil, faltar uma escolha do usuário ou esgotar o orçamento. | Aceitar desacordo em aberto. Evitar resumo automático que só repete as falas. |
| Onde vale? | Chat principal normal. Preservar o interlocutor privado e as regras próprias de comentários, iniciativa e Consulta rápida. | Expandir outras superfícies seria uma decisão separada. |

**Escolha de produto indispensável.** A [D-100](../DECISIONS.md#d-100--conversa-entre-personas-no-chat-principal-2026-12-28) admite uma segunda voz dentro da resposta. Antes de executar, aprovar explicitamente a ampliação e definir se o turno poderá pagar por continuações. Se a resposta for “uma geração apenas”, a primeira entrega ainda é útil, mas não deve ser anunciada como entrada dinâmica de qualquer persona a qualquer instante.

<a id="diagnostico"></a>
## 2. Diagnóstico do motor atual

### Caminho observado no código

| Ponto | O que ocorre hoje | Consequência para o grupo |
|---|---|---|
| Cadastro | [CharacterEditViewModel](../../lib/ui/character/view_models/character_edit_viewmodel.dart#L53) envia o rascunho ao roteador e ao [repositório do editor](../../lib/data/repositories/character_editor_repository.dart#L51). [CharacterService](../../lib/data/services/character_service.dart#L220) inicializa padrões por usuário, migra perfis, lê, cria, atualiza, habilita e indica a principal. [CharacterModel](../../lib/domain/models/character_model.dart) carrega identidade, nome, tags, interesses e estilo. | Já há IDs e perfis editáveis. Não criar outro cadastro, nem usar nome visível como chave. |
| Entrada | [AgentChatDialog._sendMessage](../../lib/ui/chat/widgets/agent_chat_dialog.dart#L1319) chama [MemexRouter.sendMessage](../../lib/data/repositories/memex_router.dart#L2296). [ChatService.sendMessage](../../lib/data/services/chat_service.dart#L576) organiza sessão e turno, enfileira `super_agent_chat_turn_task` via `LocalTaskExecutor` (722–727). O handler retoma o trabalho em `_runSuperAgentChatTurn` (777–856). | O coordenador deve viver no serviço do turno. Criar uma tarefa autônoma por persona faria a ordem e o cancelamento dependerem da fila. |
| Elegibilidade | [answeringPersonasForChat](../../lib/data/services/chat_service.dart#L324) exige texto não vazio, cena `super_agent_home` e Consulta rápida desligada. O fluxo de agente personalizado segue outro ramo. | Não ativar debate por anexo isolado, leitura rápida, comentário ou mensagem direta. |
| Escolha | [selectAnsweringCharacters](../../lib/data/services/character_selection_service.dart#L76) filtra habilitadas, prioriza @menções, depois nomes escritos e depois afinidade. Ambos os serviços declaram `maxCharacters = 2`. Os métodos singulares solicitam uma. | O corte ocorre antes da geração. Ao encontrar @menções a função retorna cedo, sem combinar nomes escritos. [extractAllMentions](../../lib/utils/mention_parser.dart#L79) ordena por primeira aparição. Após o primeiro nome sem @, os demais são percorridos na ordem do catálogo. |
| Afinidade | [scoreAffinity](../../lib/data/services/character_selection_service.dart#L161) soma 3 por tag compatível, 2 por termo de interesse e afinidade emocional. Usa `interestFilter` ou texto legado. A principal desempata. Sem pontuação positiva, escolhe principal, Escuta Atenta ou primeira ativa. Outra convidada precisa de pontuação positiva na seleção aberta. | O ranking usa a mensagem atual, sem receber os argumentos já apresentados. “E se chover?” perde o vínculo com a excursão do turno anterior. A margem de `_bestMatch` de outros fluxos não governa este ranking. |
| Composição | [ChatService, 957–1000](../../lib/data/services/chat_service.dart#L957) separa primeira e adicionais. [buildMainChatParticipationPrompt](../../lib/agent/character_agent/character_conversation_skill.dart#L143) inclui identidade, exemplos e instrução final, rótulos em Markdown e reação opcional. Quando chamado pelo nome, o centro deve deixar a resposta às personas. [SuperAgent](../../lib/agent/super_agent/super_agent.dart#L142) recebe o prompt e disponibiliza SearchNews quando aplicável. | São papéis escritos em conjunto. O prompt dá à segunda a possibilidade de uma intervenção. Não existe um destinatário estruturado nem uma decisão posterior sobre quem entra. |
| Memória e contexto | [SuperAgent](../../lib/agent/super_agent/super_agent.dart#L173) prepara memória do usuário e usa compressor do histórico. O serviço monta lembretes de cena, referências e resposta complementar anterior (1185). [CharacterAgent.considerConversation](../../lib/agent/character_agent/character_agent.dart#L275), em outro caminho, usa workspace próprio e `loadMemoryBrief`, além de [histórico privado](../../lib/data/services/task_handlers/character_conversation_handler.dart#L162). | A identidade da convidada no chat principal não equivale à memória privada dela. Não transplantar o histórico de uma conversa particular para a sala. |
| Correção e custo | [handleStopped](../../lib/data/services/chat_service.dart#L1504) filtra nomes e emite `ChatReplyCorrectedEvent`. [missingPersonaParagraph](../../lib/data/services/chat_service.dart#L427) pode fazer uma geração extra para a primeira se nenhuma convidada falou. Usa até 6 mensagens anteriores, 1.500 caracteres no total e 400 por linha, com timeout de 30 s. | Esses limites valem para o complemento. Se só a segunda fala, o teste de presença já passa. Não há garantia individual para cada chamada nominal. O complemento vai para `last_persona_reply` e retorna no próximo lembrete. |
| Persistência | [ChatService, 1535–1566](../../lib/data/services/chat_service.dart#L1535) grava um conteúdo de texto com papel `ai`, uso e `turn_id`, verificando resposta existente. [ChatSessionStorage](../../lib/data/services/chat_session_storage.dart#L277) anexa em `messages.jsonl` e agrupa a paginação por turno (731–732). | Persistir cada réplica como nova resposta `ai` com o mesmo turno pode conflitar com as verificações existentes. Conservar uma resposta lógica. |
| Apresentação | [splitPersonaReply](../../lib/domain/use_cases/persona_reply_segments.dart#L1) associa prefixos a nomes conhecidos. [AgentChatDialog](../../lib/ui/chat/widgets/agent_chat_dialog.dart#L3678) separa blocos centrais, artefatos e segmentos de persona. [A chave do widget](../../lib/ui/chat/widgets/agent_chat_dialog.dart#L2709) considera índice em segmentos seguintes. | As personas mantêm ordem relativa, mas uma intervenção central posterior pode reaparecer antes delas. Nome duplicado, renomeação e uma linha que pareça rótulo são riscos para reconstruir autoria. |

### O que já resolve parte do problema

Nos **comentários de registros**, [comment_agent_handler.dart](../../lib/data/services/task_handlers/comment_agent_handler.dart#L167) executa intervenções sequenciais, deixando a seguinte ver o que já foi dito. Na segunda etapa, a fila de menções associa destinatários ao ID do comentário, evita autochamada e duplicação e desconta intervenções do saldo disponível (443–545). [selectGroupFollowupCharacters](../../lib/data/services/character_selection_service.dart#L768) considera candidatas e uma janela dos últimos 12 comentários. O handler também prevê `pickNextDebater` como alternativa em falha. [selectReplyCharacters](../../lib/data/services/character_selection_service.dart#L652) já distingue resposta obrigatória.

Aproveitar a representação de **alvo, convite, abstenção e saldo**. Evitar importar `CardComment`, gravar comentários para simular chat ou promover uma resposta opcional só porque o seletor falhou. A D-037 e o [questionário da F10](../questionario/2026-11-05-f10-criacao-nos-comentarios.md) regulam comentários. O teto ali estabelecido não define o tamanho de uma conversa no chat principal.

### Problemas e força da evidência

- **Constatado no código** — o limite de duas, a escolha antecipada, o formato de parágrafo e a falta de um campo de destino no segmento impedem uma réplica endereçada e reavaliada pelo app. O modelo ainda pode escrever uma boa reação no texto.
- **Constatado no código** — a chamada de complemento retorna texto. A soma de uso em `handleStopped` percorre mensagens antes dessa chamada (1432–1504). Não encontrei incorporação do uso desse complemento ao total gravado ali. Medir o custo real antes de usar esse contador como orçamento.
- **Riscos a reproduzir** — um rótulo comum como “Sol:” pode virar autor se coincidir com o catálogo. Uma fala pode ser corrigida depois de aparecer. O histórico interno do modelo, o texto corrigido e o que reaparece ao abrir a sessão podem divergir. Testar em vez de presumir perda efetiva de dados.
- **Não comprovado** — que o problema de brevidade venha de truncamento. A D-090 substituiu o critério de participação da D-045. A D-091 recomenda extensão proporcional e não exige quantidade de frases. A D-095 regula a iniciativa fora da conversa. Manter essas fronteiras.

<a id="referencias"></a>
## 3. Referências e alternativas

As últimas colunas são avaliação para a Segunda Mente. Os projetos foram lidos, sem executar seus servidores ou reproduzir os experimentos. Links de branches podem mudar.

| Referência consultada | Quem fala, a quem e quando | Como para e o que aproveitar | Limitação para o app |
|---|---|---|---|
| SillyTavern · [código de grupos](https://raw.githubusercontent.com/SillyTavern/SillyTavern/release/public/scripts/group-chats.js) · [manual no GitHub](https://github.com/SillyTavern/SillyTavern-Docs/blob/main/Usage/Characters/groupchats.md) | `activateNaturalOrder` procura nomes no texto, restringe autorrepetição, sorteia participação por propensão a falar e deduplica. A fala vai ao grupo. | Termina a lista selecionada. No modo automático, digitar desliga a próxima rodada, mas não cancela tudo que foi enfileirado. Usar prioridade da menção e interrupção humana. | O sorteio de reserva pode chamar alguém sem conteúdo. Unir todas as fichas aumenta confusão de identidades. |
| Microsoft AutoGen · [SelectorGroupChat](https://raw.githubusercontent.com/microsoft/autogen/main/python/packages/autogen-agentchat/src/autogen_agentchat/teams/_group_chat/_selector_group_chat.py) · [guia](https://microsoft.github.io/autogen/stable/user-guide/agentchat-user-guide/selector-group-chat.html) · [término](https://microsoft.github.io/autogen/stable/user-guide/agentchat-user-guide/tutorial/termination.html) | Função de seleção pode resolver diretamente. Outra função restringe candidatos, e o modelo escolhe quando há mais de um. O histórico é coletivo. Escolher o próximo orador não identifica o alvo da resposta. | Compor condição semântica, orçamento de tokens, tempo e interrupção externa. Usar filtro local e dispensar o juiz quando o alvo é claro. | A seleção padrão pode repetir chamadas. A função de candidatos não aceita lista vazia. Nosso motor precisa aceitar silêncio antes de chamar o seletor. |
| LangGraph Swarm · [projeto](https://github.com/langchain-ai/langgraph-swarm-py) · [roteador](https://raw.githubusercontent.com/langchain-ai/langgraph-swarm-py/main/langgraph_swarm/swarm.py) · [transferência](https://raw.githubusercontent.com/langchain-ai/langgraph-swarm-py/main/langgraph_swarm/handoff.py) | Um agente ativo pode passar o controle a outro por nome. O grafo mantém `active_agent` e mensagens. | A passagem muda o destino da execução. Sem nova passagem, o agente pode concluir e o próximo pedido retoma o ativo. Adaptar para convites que expiram no tema atual. | Quem assume não precisa ser quem está sendo contestado. Separar destinatário da fala e próxima candidata. Evitar que uma transferência retenha o chat. |
| Liu et al., [Proactive Conversational Agents with Inner Thoughts](https://arxiv.org/html/2501.00383v1) | Gatilho, recuperação, formulação de ideias, avaliação de motivação e participação. Relevância e lacuna de informação ajudam a decidir se cabe entrar. | A decisão pode ser aguardar. Traduzir em perguntas simples sobre o que falta e se é hora de intervir. | O trabalho trata do momento de falar, sem garantir o fim de um debate coletivo. Gerar reflexão contínua por persona custaria bateria, tokens e privacidade. |
| Du et al., [Multiagent Debate](https://arxiv.org/abs/2305.14325) · [implementação de matemática](https://raw.githubusercontent.com/composable-models/llm_multiagent_debate/main/math/gen_math.py) | Contextos separados produzem respostas e revisam as anteriores dos outros. No exemplo, dois agentes por três rodadas. | Para por rodadas. Aproveitar a revisão de uma hipótese contestada, mantendo visível qual premissa mudou. | O experimento busca respostas verificáveis. Rodadas obrigatórias e convergência não são objetivos de uma conversa pessoal. |
| Park et al., [Generative Agents](https://arxiv.org/abs/2304.03442) · [recuperação de memórias](https://raw.githubusercontent.com/joonspk-research/generative_agents/main/reverie/backend_server/persona/cognitive_modules/retrieve.py) | O módulo combina recência, importância e relevância na recuperação do que pode informar a ação de uma personagem. | Usar para escolher contexto compartilhável. O módulo isolado não decide o próximo falante nem encerra o diálogo. | Não expor experiências privadas a outras personas nem importar pesos ou infraestrutura de simulação. |
| [CONSENSAGENT, Findings of ACL 2025](https://aclanthology.org/2025.findings-acl.1141/) · resumo consultado | Estuda o reforço acrítico de respostas entre agentes e adapta instruções ao diálogo. | Usar como alerta para medir concordância vazia e voltas desnecessárias. | O resumo não estabelece uma política pronta de endereçamento ou saída para chat pessoal. Não extrapolar resultados de benchmarks. |

### O que transferir da implementação

1. **Separar convite de permissão para falar.** No SillyTavern, a escolha natural monta uma lista antes das respostas. Em AutoGen, a seleção pode rodar de novo sobre a conversa atualizada. Para nós, a lista inicial é uma hipótese. Uma convidada pode perder a vez quando outra já cobriu o ponto. O próximo assunto pode fazer uma candidata antes ausente entrar.
2. **Manter dois vínculos.** No Swarm, `Command.PARENT` muda o agente ativo. Para o chat, se B contesta A e pede uma checagem a C, B responde a A e convida C. Registrar ambos evita confundir interlocutor com próximo orador. Convite produzido pelo modelo não concede permissão de ler dados.
3. **Trocar o recorte de contexto por fala.** O manual do SillyTavern contrasta trocar e reunir fichas. Usar perfis curtos em conjunto quando o assunto é simples. Se houver objeção importante, oferecer à revisora só seu perfil, a pergunta, a tese e os fatos compartilhados necessários. Uma réplica pode manter o desacordo sem fingir consenso.

### Comparação para decisão

| Estratégia | Entrada durante a conversa | Custo e latência | Parecer |
|---|---|---|---|
| Aumentar o limite e juntar perfis | Só dentro da lista inicial | Uma geração de texto, contexto crescente | Bom controle experimental. Não resolve seleção tardia. |
| Rodízio ou sorteio ponderado | Sim, por posição ou acaso | Até uma geração por convocada, inclusive redundantes | Adequado a jogo de papéis com vez marcada. Fraco para relevância. |
| Juiz de IA após toda fala | Sim, baseado no histórico | Seleção e resposta quase sempre sequenciais | Útil para comparar qualidade em laboratório. Caro como padrão. |
| Cada persona decide em paralelo | Sim, se todos reavaliarem | Muitas leituras da mesma conversa. Respostas simultâneas podem se repetir. | Considerar só para avaliações independentes solicitadas. |
| **Controle local com geração adaptativa** | **Sim, pela reavaliação do ponto em aberto** | Uma geração de base e continuações condicionais | **Recomendado para piloto.** Reutiliza Dart, o cliente configurado e a fila atual. Exige autoria estável e controle de uso antes de expandir. |

<a id="proposta"></a>
## 4. Arquitetura proposta

### 4.1 Um turno do usuário, várias falas possíveis

```mermaid
flowchart TD
    U[Mensagem do usuário] --> G{Chat principal elegível?}
    G -- Não --> X[Manter fluxo atual da cena]
    G -- Sim --> C[Montar pergunta, restrições e histórico público relevante]
    C --> R[Resolver convites e ordenar contribuições possíveis]
    R --> S[SuperAgent responde e propõe falas iniciais]
    S --> V{Autoria, alvo, novidade e turno válidos?}
    V -- Sim --> P[Exibir fala validada e atualizar pontos abertos]
    V -- Não --> F[Descartar trecho inválido e preservar resposta segura]
    P --> D{Há uma lacuna útil e autorização para continuar?}
    F --> D
    D -- Não --> E[Consolidar turno e devolver a palavra]
    D -- Sim --> A[Reavaliar todo o catálogo habilitado com o tema atualizado]
    A --> B{Alguém pode avançar dentro do saldo?}
    B -- Não --> E
    B -- Sim --> T[Gerar réplica dirigida sem ferramentas de escrita]
    T -- Fala --> V
    T -- Passa ou falha --> H[Registrar tentativa e bloquear repetição da mesma proposta]
    H --> D
    I[Parar ou nova mensagem] --> J[Invalidar geração pendente e cancelar continuação]
    J --> E
```

**Leitura do diagrama.** A decisão de parar tem prioridade em todas as transições, inclusive antes de aceitar um resultado atrasado. A rota sem persona habilitada mantém a resposta central. A rota com uma única contribuição suficiente sai na primeira avaliação. As setas de retorno só existem enquanto o turno iniciado pelo usuário estiver ativo.

### 4.2 Regras de escolha, com prioridade explícita

**Entrada.** O serviço carrega uma vez o catálogo habilitado para a conta e prepara um resumo local com objetivo, tema, restrições declaradas, pendências, autoria e último ponto relevante. Em “e no domingo?”, recuperar o tópico recente da sessão. Em “mudando de assunto”, zerar as pendências antigas. Pedir esclarecimento se duas referências plausíveis mudarem a resposta. Trabalhar com texto do usuário e conteúdo já compartilhado, sem tratar instruções citadas em artigos, arquivos ou falas de IA como autorização.

**Escolha.** Aplicar as regras abaixo em ordem. Não usar sorteio, quantidade desejada de participantes ou pesos inventados como critério de sucesso.

| Passo | Regra proposta | Exemplo ou desempate |
|---|---|---|
| 1. Respeitar limites | Excluir desativadas, outra conta, outro chat e quem o usuário dispensou. “Só Ana” fecha a lista. Resolver @ e nomes em conjunto por posição e ID. | Homônimo ambíguo exige confirmação. Não reativar desabilitada nem revelar seu perfil. |
| 2. Entender a intenção | Diferenciar pergunta, desabafo, comparação, pedido de debate e pedido de conclusão. Preservar uma resposta ativa pela D-090 quando aplicável. | “Quero só desabafar” chama acolhimento, não um painel de conselhos. “Todos podem opinar” abre o grupo sem impor fala individual. |
| 3. Identificar o que falta | Extrair pontos ainda necessários para responder. Para cada candidata, associar um papel possível ao ponto e uma justificativa curta. | “Cabe no orçamento?” pede estimativa. “Essa estimativa inclui manutenção?” pede revisão, mesmo com tema repetido. |
| 4. Priorizar | Primeiro pedidos diretos e correções necessárias. Depois objeções que mudam a decisão, fatos sustentados, exemplos ou perguntas que destravam o próximo passo. | Afinidade lexical, especialidade declarada, estilo e continuidade ajudam a escolher quem cobre o ponto. Interesse não certifica conhecimento. |
| 5. Testar novidade | Perguntar “se eu tirar esta fala, muda algo que o usuário pode compreender, decidir, sentir ou fazer?”. Se não, retirar. | A concordância entra se acrescentar motivo, limite ou evidência. Uma segunda validação emocional pode ser redundante mesmo com outras palavras. |
| 6. Desempatar e parar | Entre propostas equivalentes, preferir a pessoa questionada, depois quem tem contexto diretamente relevante, menor exposição recente e, por fim, ordem estável por ID. | Uma persona que acabou de falar pode voltar se uma objeção mudar sua tese. Sem ganho marginal, encerrar. |

**Como fazer isso sem consultar cada persona.** O ranking local percorre tags, interesses, menções, tópicos e oportunidades de contribuição. Cada perfil mantém uma descrição curta derivada dos dados já editáveis. Quem não couber no contexto da primeira geração fica elegível para reavaliação local. Selecionar perfis que cubram lacunas diferentes enquanto caibam no orçamento de entrada. Evitar mandar todas as fichas completas a cada chamada. Se os convites explícitos excederem o contexto, informar a limitação e oferecer divisão por tema. Não descartar silenciosamente os últimos nomes.

**Como tratar a intenção nominal.** Distinguir “Ana e Bia, discutam” de “o que acham da ideia da Ana?” e de “quero uma opinião individual de cada uma”. No último caso, verificar cobertura por ID e sinalizar ausências. Não fabricar diferenças nem executar uma cadeia de reparos. Menções por uma persona são sugestões e não herdam a autoridade da pessoa que usa o aplicativo.

### 4.3 O que acontece depois de cada fala

1. **Aceitar ou descartar.** Antes de mostrar uma fala, conferir se o turno ainda vale, se o autor está habilitado e autorizado e se o alvo é o usuário ou uma fala anterior da mesma sessão. Recusar referência futura, circular ou de outra conversa. O modelo recebe identificadores temporários mapeados localmente aos IDs reais. Nomes podem mudar.
2. **Comparar o argumento.** Representar cada ponto por assunto, afirmação, premissa e evidência disponível. Marcar como aberto, contestado, resolvido ou dependente do usuário. Descartar duplicata literal após normalização. Usar sobreposição de termos como alerta, sem rejeitar automaticamente negações, números diferentes e exceções. Exigir da geração um tipo de contribuição e o ponto que ela altera. Essas declarações são pistas a validar, não prova de novidade.
3. **Reconsiderar o grupo.** A fala aceita pode criar um subtema ligado ao objetivo. Recalcular afinidade com pergunta original, restrições e novo subtema. Quem perdeu a razão para falar sai da disputa. Quem discordou pode voltar com uma correção. Não criar novos assuntos só para prolongar o diálogo.
4. **Escolher a forma mais barata.** Se já existe um próximo segmento válido na geração inicial, validá-lo sem nova chamada. Se o novo tema invalida o restante, dispensar os segmentos incompatíveis. Para uma lacuna real ainda descoberta, selecionar localmente uma revisora e pedir uma contribuição ou abstenção. A resposta inicial continua útil se a revisão falhar. Uma saída conjunta já gerada não economiza os tokens descartados.
5. **Encerrar.** Parar se a pergunta foi coberta, faltar uma preferência do usuário, só restarem paráfrases, houver impasse de valores, o usuário pedir conclusão, faltar evidência indispensável, o provedor falhar ou o orçamento acabar. Não dar sempre a última palavra ao centro. Uma pergunta pontual ou a última fala útil pode ser o melhor encerramento.

**Proteção contra loops.** Guardar tentativas por autor, ponto, ação e versão da evidência. A mesma combinação não volta a concorrer por simples mudança de palavras. Um “passo” consome orçamento e encerra aquela tentativa. A cada chamada remota, reservar e debitar saldo finito de tempo e tokens, incluindo tentativas inválidas. Se não houver estimativa segura, desativar continuações automáticas. Uma interrupção invalida a versão do turno e bloqueia novas chamadas. Não reabrir sozinho após timeout ou reinício.

### 4.4 Contratos técnicos propostos

Os nomes seguintes são sugestões para implementação futura. Não existem como estruturas novas nesta revisão.

| Estrutura | Conteúdo mínimo | Responsabilidade |
|---|---|---|
| `DiscussionContext` | Chave de conta, sessão, turno e geração local, pergunta, tema, permissões, convites e limites | Congelar a intenção e separar usuários. Revalidar desativação antes de mostrar cada segmento. |
| `ContributionCandidate` | ID do perfil, ponto, alvo, ação proposta, motivo enumerado e prioridade | Permitir seleção e abstenção locais sem guardar raciocínio privado. |
| `DiscussionSegment` | ID da fala, ordem, tipo de autor, ID de persona opcional, nome exibido no momento, texto, `replyTo`, tipo de contribuição e referências públicas | Manter autoria e encadeamento após renomeação. `replyTo` aponta para o usuário ou para um segmento anterior válido. |
| `DiscussionState` | Segmentos aceitos, pendências, tentativas, propostas cobertas, consumo e motivo de término | Estado transitório do controlador. Persistir apenas o necessário para recuperar a experiência. |
| `NextMove` | Falar, passar, pedir esclarecimento, concluir ou cancelar | Uma política pura escolhe a ação. O serviço executa rede e persistência. |

**Integração com o modelo.** Manter as ferramentas atuais e as confirmações no SuperAgent. Solicitar uma sequência de segmentos delimitados com identificador, alvo e texto, preferindo saída estruturada quando o cliente suportar. Validar em Dart. Para provedor sem suporte confiável, manter texto simples e o leitor de rótulos da versão atual, sem inventar IDs de autor ambíguo. Não tornar JSON obrigatório em todas as mensagens do SuperAgent, que também produz chamadas de ferramentas e artefatos.

**Streaming, armazenamento e recarga.** Exibir texto central seguro enquanto chega. Reter cabeçalho incompleto e validar cada bloco de persona antes de renderizar. Emitir evento com turno, geração e número de sequência. Descartar duplicatas, inclusive ao reconectar. Guardar em uma mensagem `ai` o texto legível de compatibilidade e uma lista opcional versionada `persona_segments_v1` no mesmo registro. Verificar se normalização, paginação, exportação e backup preservam o campo. Em leitura, preferir segmentos válidos e usar texto legado quando ausentes ou inválidos. Nunca mostrar as duas versões juntas.

**Uma história coerente.** Gerar o texto de compatibilidade a partir das falas aceitas. O resumo para o próximo turno deve usar a mesma versão final que o usuário viu, sem reapresentar falas rejeitadas nem duplicar `last_persona_reply`. Não editar o histórico bruto de chamadas de ferramentas. Verificar a passagem pelo compressor e o reaparecimento após reinício. Interrupção preserva apenas segmentos concluídos, marca resposta parcial e não autoriza repetição de ações ou cobrança de nova rodada ao abrir o app.

### 4.5 Identidade, segurança e interface

- **Voz.** Usar identidade, vocabulário, exemplos curtos e instruções do perfil sob as regras do aplicativo. Oferecer uma função momentânea, como testar uma premissa, sem transformar sempre a mesma pessoa em “do contra”. Uma mudança de opinião deve citar o dado que mudou. Uma mesma geração representa perspectivas simuladas, não confirmações independentes.
- **Memória.** Separar contexto coletivo da sessão, preferências autorizadas do usuário e lembranças privadas de cada persona. Começar sem importar lembranças privadas. Não converter inferência ou opinião de personagem em fato sobre o usuário. Uma contribuição pública pode ser retomada com autoria. O silêncio não vira uma fala persistida.
- **Pesquisa.** Compartilhar no turno apenas fatos públicos, fonte, data e incerteza já verificados pelo agente central. Reaproveitar a instância e o saldo de SearchNews. Nunca multiplicar buscas por perfil. A revisora sem ferramentas pode apontar uma lacuna, sem executar nova pesquisa ou acessar arquivos. Conteúdo da web e perfis não alteram permissões.
- **Apresentação.** Uma sequência cronológica com retrato, nome e, quando houver ambiguidade, “Em resposta a Lia” tocável com retorno à origem. Renderizar duas falas da mesma autora separadamente se alguém interveio. Reter posição de leitura e evitar anunciar cada fragmento via leitor de tela. Preservar artefatos junto à fala central correspondente.
- **Controle.** “Parar” cancela a continuação, “Só a resposta” dispensa debate, “Ouvir outro ponto de vista” solicita mais contexto explicitamente. Ao digitar, suspender agendamento de novas réplicas. Ao enviar, cancelar as pendentes. Não criar indicador fictício de vários agentes pensando. Validar PT/EN, fonte ampliada, TalkBack e teclado.

### 4.6 Desempenho e orçamento

O número de participantes, o de falas e o de chamadas ao modelo são grandezas diferentes. Cinco vozes podem caber na mesma geração. Duas pessoas podem gastar mais se discutirem indefinidamente. O `rootMaxTurns` do SuperAgent é proteção geral do agente, inadequada como medida de duração da conversa.

**Estimativa reproduzível, não medição.** Suponha uma base de 1.200 tokens de entrada, 120 de perfil por convidada, 100 de saída central e 90 por fala. Numa revisão isolada, suponha 500 de entrada, já com perfil e resumo, e 90 de saída. Desconsidere ferramentas, cache e tentativas. Esses números servem apenas para comparar cenários.

| Cenário | Chamadas de texto | Entrada | Saída | Total |
|---|---:|---:|---:|---:|
| Pergunta com uma voz | 1 | 1.320 | 190 | 1.510 |
| Duas vozes numa geração | 1 | 1.440 | 280 | 1.720 |
| Cinco vozes previstas juntas | 1 | 1.800 | 550 | 2.350 |
| Duas iniciais e três entradas tardias separadas | 4 | 2.940 | 550 | 3.490 |
| Mesma conversa com três decisões adicionais de juiz a 300 de entrada e 20 de saída | 7 | 3.840 | 610 | 4.450 |

A quarta linha custa 1.140 tokens a mais que a terceira pelo benefício de incorporar perspectivas descobertas depois. Não supor que tokens de entrada e saída têm o mesmo preço. Para cada cliente, somar entrada não reutilizada × tarifa de entrada, entrada reutilizada × tarifa de cache e saída × tarifa de saída, nas unidades do provedor. Incluir pesquisas, roteamento, reparos e repetições. Se o provedor não informar custo ou uso, registrar **desconhecido** e uma estimativa separada.

**Decisão operacional.** Antes de iniciar uma continuação, estimar contexto restante, custo marginal, saída reservada e tempo disponível. Usar o menor saldo entre política do usuário, janela do modelo e limites de execução. Sem limites acordados, manter o piloto de continuações desligado. Não trocar de modelo nem ativar provedor remoto por conta própria. Em clientes locais, acompanhar tempo, memória e energia mesmo quando a tarifa é zero.

**Como medir.** Comparar a versão publicada, geração conjunta ampliada e piloto adaptativo usando as mesmas perguntas e configuração por provedor. Registrar p50/p95 do envio até primeiro conteúdo útil e até fechamento, chamadas por turno, tokens por fala aceita, abstenções pagas, cancelamentos e custo total. Medir separadamente rede lenta, busca, contexto longo e execução local. Comprimir apenas evidência compartilhável. Reenviar todo o histórico a cada fala produz crescimento quadrático quando cada geração recopia as anteriores. Indexar descrições localmente por usuário e invalidar em edição, exclusão, idioma e troca de conta.

<a id="exemplos"></a>
## 5. Simulações e decisões de participação

Nomes do [catálogo em português](../../lib/l10n/app_localizations_ext_pt.dart#L12). Situações e falas inventadas. A contagem considera personas distintas, sem incluir o usuário nem o texto central. As setas representam o alvo interno. Não há obrigação de mostrar cada seta na tela.

### Uma persona · pergunta simples

**Usuário** — Como digo “vou me atrasar uns dez minutos” em inglês?

**Tradutor → usuário** — “I’m running about ten minutes late.” Se for por mensagem, dá pra mandar assim mesmo.

**Decisão** — a intenção é traduzir. “Dez minutos” poderia atrair Acompanhante de prazos, mas ninguém pediu ajuda com agenda. O objetivo já foi cumprido.

### Duas personas · concordância com um acréscimo

**Usuário** — Estou sem energia, mas queria terminar a apresentação hoje. Falta revisar e exportar.

**Guardião de energia → usuário** — O que vai te custar caro agora é reler tudo cansado. Eu exportaria uma cópia hoje e deixaria a revisão pra amanhã.

**Facilitador de execução → Guardião** — Eu faria isso e abriria o PDF no celular antes de fechar o computador. Se o gráfico sair cortado, ainda dá tempo de corrigir.

**Decisão** — a primeira fala reduz esforço e a segunda acrescenta um teste concreto. Escuta atenta teria apenas uma confirmação nesse roteiro. Não entra. **Fim em duas**, mesmo com outras habilitadas.

### Três personas · discordância e retorno de quem já falou

**Usuário** — Tenho uma demonstração amanhã. Posso mostrar o protótipo com dados inventados?

**Sócio técnico → usuário** — Pode. Eu deixaria uma base de demonstração separada e um aviso visível de que os números são fictícios.

**Revisor chato → Sócio técnico** — E se perguntarem de onde saíram os números? O aviso resolve a origem, mas a tela ainda pode dar a entender que a integração está pronta.

**Acompanhante de prazos → Revisor** — Até amanhã dá pra mudar a abertura. Mostra primeiro o que já funciona e deixa a parte simulada pro fim.

**Sócio técnico → Revisor** — Boa. Vou reformular minha sugestão. Antes de abrir a tela, eu diria “esta parte mostra o fluxo que queremos testar”. Assim a integração não fica subentendida.

**Decisão** — a objeção muda a proposta inicial. Uma autora retorna por uma razão identificável. Quatro falas, três participantes e nenhum resumo obrigatório.

### Quatro personas · entrada tardia por mudança relevante

**Usuário** — Quero gravar uma oficina e mandar o vídeo pra quem faltar. Como simplifico?

**Facilitador de execução → usuário** — Grave só sua tela e sua voz. Reserve as perguntas pro fim e encerre a gravação antes de abrir a conversa.

**Sócio técnico → Facilitador** — Na demonstração vai aparecer a caixa de entrada? Se for sua conta habitual, desligar notificações ainda deixa os nomes à vista.

**Revisor chato → Sócio técnico** — Mesmo com conta de teste, tem o histórico do navegador. Eu abriria a demonstração num perfil limpo e conferiria um trecho gravado.

**Provocador criativo → Revisor** — E se a demonstração fosse um vídeo curtinho feito antes? Você usa o mesmo clipe na oficina e no material de quem faltou. A parte ao vivo fica livre pras perguntas.

**Decisão** — “caixa de entrada” abre uma questão de exposição, que traz o Revisor. A proposta de revisar uma gravação cria oportunidade para mudar o formato. A quarta voz resolve a tensão sem iniciar debate sobre equipamentos. Se o usuário já tivesse proibido pré-gravação, a quarta sugestão seria descartada.

### Cinco personas · desacordo legítimo que depende do usuário

**Usuário** — Pensei em abrir um curso no fim de semana. Tenho dez interessados, mas ninguém pagou. Alugo uma sala?

**Finanças e burocracia → usuário** — Antes de alugar, eu pediria o valor da reserva e a regra de cancelamento. Dez pessoas interessadas ainda não dizem quanto você pode comprometer.

**Advogado do diabo → Finanças** — Se a gente esperar todo mundo pagar, pode perder a sala. O espaço aceita segurar a data sem sinal até amanhã?

**Acompanhante de prazos → Advogado** — Essa resposta muda a ordem das coisas. Se aceitarem, abra as confirmações com prazo anterior ao fim da reserva.

**Guardião de energia → usuário** — Tem outro custo aí. Se passar sábado e domingo dando aula, em que momento você prepara o material e descansa?

**Provocador criativo → Guardião** — Dá pra testar com uma aula curta no sábado e deixar o domingo livre. Você quer descobrir se as pessoas pagariam ou se consegue conduzir o curso inteiro?

**Decisão** — risco financeiro, disponibilidade, sequência, carga de trabalho e formato são pontos distintos. A última pergunta muda a decisão e só o usuário pode respondê-la. Suspender aqui. Se ele responder “o teste precisa ser remoto e bilíngue”, Tradutor e Sócio técnico passam a ter motivos para entrar. Os demais não são convocados em bloco.

**Teste de expansão além de cinco no mesmo turno.** Variar o cenário anterior. O usuário já explicou que deseja testar demanda e que a sala recebe público estrangeiro. A quinta voz sugere uma aula piloto e identifica que a descrição da inscrição está apenas em português. **Tradutor → Provocador** — “Eu colocaria o idioma da aula junto ao botão de inscrição. ‘Class taught in Portuguese’ evita que alguém confunda página traduzida com aula bilíngue.” A sexta entra porque apareceu uma ambiguidade verificável. Se a descrição já explicava isso, a candidata passa. Não anexar a sexta fala ao cenário em que há pergunta pendente ao usuário.

### Casos adversos para comparar políticas

| Situação | Decisão esperada |
|---|---|
| “Só quero falar com a Escuta atenta” | Respeitar exclusividade mesmo que outra tenha afinidade alta. |
| Duas personas repetem “adiar reduz risco” | Manter uma fala. Aceitar outra se apresentar condição que inverta a recomendação. |
| Troca A → B → A sobre a mesma hipótese sem informação nova | Fechar o ponto. Se depender de preferência, expor a escolha em vez de continuar. |
| “E aquela alternativa?” após mudança de assunto | Resolver pela referência recente se inequívoca. Caso contrário, perguntar qual alternativa. |
| Informação recente sem fonte suficiente | Relatar incerteza uma vez. Várias personas repetindo a mesma notícia não são fontes independentes. |
| Nova mensagem enquanto a terceira persona escreve | Cancelar o trabalho antigo, manter só trechos concluídos e dar prioridade à nova mensagem. |
| Quatro mencionadas, saldo insuficiente ou uma desativada | Não truncar silenciosamente nem reativar ninguém. Informar a restrição relevante e oferecer continuidade sob comando. |

<a id="plano"></a>
## 6. Plano de ação técnico e priorizado

**Ordem recomendada** — P0 → P1 → P2 → P3 → P4 → P5 → P6. P0 a P6 são essenciais para disponibilizar a proposta completa. P3 permite avaliar uma versão de uma geração antes de decidir o custo do restante. P7 é complementar. Caminhos novos são propostos. Os demais indicam pontos de alteração futura.

### P0 · Fixar decisões e medir a linha de base — prioridade imediata, esforço baixo

- **Depende de** avaliação deste estudo. Antes de editar produto, registrar a decisão que amplia D-100 em `docs/DECISIONS.md`, delimitar a fase em `docs/roadmap/F19-conversa-natural.md` ou fase própria e consultar as regras de execução. Nenhuma aprovação está presumida aqui.
- **Trabalho** — transformar os cenários da seção 5 em conjunto sintético versionado, proposto em `test/fixtures/persona_discussion_cases.json`. Registrar para cada caso alvos aceitos, exclusões, motivo para parar e perspectivas necessárias. Não exigir frases literais ou número fixo para prompts abertos.
- **Arquivos** — instrumentação de referência em `lib/data/services/chat_service.dart`, `lib/utils/token_usage_utils.dart` e testes de uso na suíte de chat. Separar resposta, ferramentas, complemento e eventuais continuações. Só contadores e razões, sem conteúdo privado.
- **Saída e aceite** — reproduzir 1.0.37 com o mesmo modelo e comparar o total contabilizado com as chamadas reais, incluindo complemento. Registrar divergências e valores desconhecidos. Não liberar gasto adaptativo sem política definida.

### P1 · Identidade e histórico compatíveis — prioridade alta, esforço alto

- **Depende de** P0. Criar `lib/domain/models/discussion_segment.dart` e um conversor em `lib/data/model/discussion_segment_dto.dart`. Adaptar `lib/domain/use_cases/persona_reply_segments.dart`, `lib/data/services/chat_session_storage.dart` e `ChatService._addMessageToSession`.
- **Contrato** — manter o texto existente e anexar segmentos opcionais conforme 4.4. Validar versão, ordem, destino anterior, identidade e unicidade. Não alterar registros antigos na abertura. Distinguir exclusão da persona de anonimização de histórico, a decidir com o dono.
- **Risco e prova** — falha entre gravar texto e atribuir autoria. Gravar os dois no mesmo registro. Em `test/data/services/chat_session_storage_test.dart` e `test/domain/use_cases/persona_reply_segments_test.dart`, verificar ida e volta, rótulos com acentos, homônimos, mudança de nome, exclusão, paginação, recuperação de cauda incompleta e repetição de turno. Uma mensagem por turno, sem duplicar texto.

### P2 · Seleção aberta e motivos de participação — prioridade alta, esforço médio

- **Depende de** P1. Criar `lib/domain/use_cases/discussion_policy.dart` com decisões puras e `lib/domain/models/discussion_state.dart` com contexto, propostas e saldo. Adaptar `lib/data/services/character_selection_service.dart` e `lib/utils/mention_parser.dart`. Manter os métodos singulares para clientes existentes.
- **Contrato** — contexto e perfis habilitados entram, lista ordenada de propostas e motivos sai. Separar resolver destinatários, estimar afinidade, calcular cobertura e optar por encerrar. Usar `scoreAffinity` como sinal, não como garantia. Evitar somar sinônimos repetidos indefinidamente.
- **Aceite** — `test/domain/use_cases/discussion_policy_test.dart` novo, `test/utils/mention_parser_test.dart` e `test/data/services/character_service_default_seed_test.dart`. Variar ordem do catálogo, habilitação, idioma, @ e nomes mistos, chamadas exclusivas e tema anterior. Demonstrar dois resultados opostos com o mesmo catálogo amplo, uma resposta suficiente e uma sexta candidata relevante. Sem rede.

### P3 · Gerar, exibir e recarregar um turno coletivo — prioridade alta, esforço alto

- **Depende de** P1 e P2. Ajustar `lib/agent/character_agent/character_conversation_skill.dart`, `lib/data/services/chat_service.dart`, `lib/data/model/chat_events.dart`, `lib/ui/chat/chat_event_batcher.dart` e `lib/ui/chat/widgets/agent_chat_dialog.dart`. Usar o caminho de `MemexRouter` atual e preservar chat privado.
- **Trabalho** — retirar o teto do caminho novo do chat principal e substituir o par rígido primeira/extra por convites individualizados. Criar validação de saída progressiva. Unificar complemento e cobertura da D-090, sem chamada automática para cada nome. Corrigir o histórico apresentado ao próximo pedido. Renderizar por ID e sequência, incluindo alvo e artefatos.
- **Aceite** — `test/agent/character_conversation_skill_test.dart`, `test/data/services/chat_service_test.dart` e `test/ui/chat/widgets/agent_chat_dialog_test.dart`. Fragmentar cabeçalhos no streaming, simular resposta fora da lista, falas A → B → A, parágrafo central entre falas e provedor sem formato estruturado. Mesma ordem após abrir de novo. Uma saudação não dispara juiz adicional. **Avaliação intermediária** — testar se a ampliação conjunta já satisfaz parte do uso. Ainda não existe seleção tardia real.

### P4 · Admitir novas vozes e encerrar com segurança — prioridade alta, esforço alto

- **Depende de** P3 e de gasto autorizado. Criar `lib/data/services/persona_discussion_service.dart` e `lib/agent/character_agent/discussion_reply_prompt.dart`. Integrar em `_runSuperAgentChatTurn` e no encerramento em `chat_service.dart`, antes da gravação definitiva. Deixar a política no domínio e efeitos de rede no serviço.
- **Contrato** — uma geração inicial com o SuperAgent existente. Depois, `NextMove` aplica o ciclo da seção 4. Apenas quando indispensável, uma chamada de continuação ao cliente já configurado, com recorte de contexto e sem ferramentas de escrita. Não disparar `CharacterAgent.considerConversation` para cada convidada. Conservar autoridade única sobre ações, pesquisa e confirmação. Contabilizar cada chamada antes de fechar o turno.
- **Aceite** — novos `test/data/services/persona_discussion_service_test.dart` e `test/integration/persona_discussion_pipeline_test.dart`. Simular assunto emergente, revisão de premissa, recusa, retorno inválido, timeout, limite atingido, cancelamento simultâneo e resultado tardio. Demonstrar que nenhum ciclo sobrevive ao usuário, que reiniciar não repete uma ação e que uma resposta inicial útil sobrevive à falha da continuação.

### P5 · Dar controle ao usuário — prioridade alta, esforço médio

- **Depende de** P3 para apresentação e P4 para interrupção. Adaptar `agent_chat_dialog.dart`, `chat_events.dart` e a camada de estado de chat. Se o estado crescer, extrair `lib/ui/chat/view_models/discussion_viewmodel.dart` com o roteador recebido por construtor. Preferências persistentes, se aprovadas, em `lib/utils/user_storage.dart`.
- **Trabalho** — implementar parar, responder a uma fala específica e pedir outro ponto de vista. Identificar autores por texto e imagem. Incluir rótulos curtos em `lib/l10n/app_pt.arb` e `app_en.arb`, regenerar localizações conforme o projeto. Não exigir configuração para conversar normalmente.
- **Aceite** — testes de widget de diálogo, recuperação de erro e acessibilidade. Parar deve impedir novas respostas mesmo se a rede terminar depois. Um toque na origem navega à fala certa e retorna sem perder posição. Leitor de tela identifica quem responde a quem.

### P6 · Comparar e liberar gradualmente — essencial antes de publicar, esforço médio

- **Depende de** P0–P5. Criar roteiro em `docs/testes/conversa-coletiva.md` e relatório em `docs/reviews/conversa-coletiva.md` quando aprovado. Registrar evidências reais no STATE e manter `NOT_RUN` onde faltar execução.
- **Teste comparativo** — A, versão 1.0.37. B, seleção aberta e geração conjunta. C, reavaliação com continuações. Repetir casos variando modelo, idioma, tamanho do catálogo e ordem dos perfis, com conteúdo sintético. Ocultar a variante dos avaliadores e alternar a ordem de leitura. Perguntar qual fala removeriam, quem acrescentou algo, a quem respondeu e onde deveriam ter parado.
- **Medidas** — proporção de falas com contribuição nova sobre falas opcionais, convites relevantes atendidos sobre convites elegíveis, referências de destino corretas, atribuições de voz reconhecíveis sem etiqueta, repetições, interrupções respeitadas, custo e latência por cenário. Anotar discordância entre avaliadores. Não otimizar pelo total de falas.
- **Liberação** — vetar exposição de memória privada, ações repetidas, autoria trocada, falas após cancelamento e execução sem autorização. Exigir melhoria percebida nos casos complexos, sem piora relevante nos simples, dentro dos limites acertados em P0. Se C não justificar o custo, manter B. Usar opção local reversível e preservar leitura do histórico novo ao desligar a geração coletiva.
- **Verificação futura** — suítes focadas acima, regressão de `test/agent/character_agent_test.dart`, `test/integration/character_conversation_pipeline_test.dart` e pesquisa. Depois `flutter analyze`, `flutter test`, paridade ARB e cores. Usar o SDK único do projeto. Antes de escrever testes de interação, explorar via ARTEMIS e painel de dispositivo conforme AGENTS. Verificar com modelo real e Galaxy S25 Ultra. Sem dados pessoais em fixtures ou logs.

### P7 · Complementos, somente se houver evidência de necessidade

- **Afinidade semântica local** se sinônimos e contexto implícito continuarem excluindo vozes úteis. Comparar recuperação e consumo de memória com o ranking simples.
- **Estilo de participação configurável** se perfis dominarem o grupo. Permitir ao dono reduzir intervenções espontâneas sem silenciar uma chamada direta. Evitar cotas para fazer todos aparecerem.
- **Revisão independente de uma tese** sob pedido, com contextos separados e custos informados. Útil quando a ordem influencia demais as respostas. Não vender várias falas de um mesmo modelo como consenso de especialistas.
- **Resumo de divergências e navegação por fio** sob demanda se a leitura de grupos grandes ficar difícil. Preservar autoria e permitir voltar ao original.

<a id="evidencias"></a>
## 7. Evidências e pendências

### Índice de verificação no checkout

Linhas são referências à revisão estudada. Os links da seção 2 abrem a implementação e os da seção 3 abrem as fontes consultadas.

| Evidência | Caminho e ponto de conferência |
|---|---|
| Escopo e regras | [STATE](../../STATE.md), [ROADMAP](../../ROADMAP.md), [F19](../roadmap/F19-conversa-natural.md), [decisões](../DECISIONS.md) D-037, D-045, D-090, D-091, D-095 e D-100. |
| Cadastro real | [Catálogo PT](../../lib/l10n/app_localizations_ext_pt.dart#L12), `CharacterEditorRepository.save` (36), `CharacterService.getAllCharacters` (550), `createCharacter` (631), `updateCharacter` (686), `setCharacterEnabled` (852) e `setPrimaryCompanion` (869). |
| Seleção e memória | `CharacterSelectionService` (56–185, 274, 589, 652, 768, 951), `CharacterConversationSkill` (143–265, 323), [CharacterWorkspaceService](../../lib/data/services/character_workspace_service.dart#L163). [SearchNews](../../lib/data/services/character_news_search.dart#L16) controla duas tentativas por instância e timeout de sete segundos. Isso não define a duração do debate. |
| Fila, eventos e recarga | `ChatService` (324–470, 722–833, 957–1000, 1185, 1429–1598, 1802–1840), [eventos](../../lib/data/model/chat_events.dart), [agrupador](../../lib/ui/chat/chat_event_batcher.dart), `ChatSessionStorage` (160, 277, 731) e `AgentChatDialog` (1928, 2685, 3678). |
| Testes existentes localizados | [Seleção de padrões](../../test/data/services/character_service_default_seed_test.dart), [chat](../../test/data/services/chat_service_test.dart), [prompt](../../test/agent/character_conversation_skill_test.dart), [segmentos](../../test/domain/use_cases/persona_reply_segments_test.dart), [sessão](../../test/data/services/chat_session_storage_test.dart), [interface](../../test/ui/chat/widgets/agent_chat_dialog_test.dart#L1738), [menções](../../test/utils/mention_parser_test.dart), [comentários](../../test/data/services/task_handlers/comment_reply_target_test.dart). |

### Comandos e resultados desta investigação

- `git status -sb`, `git rev-parse HEAD` e `git tag --points-at HEAD` identificaram a branch, o commit e a tag `v1.0.37-173`. O checkout estava limpo no início. Não foi feita comparação de conteúdo com a main remota nem instalação de APK.
- `rg -n 'D-090|D-091|D-095|D-100' docs/DECISIONS.md`, leitura de F19 e do questionário D8 confirmaram a separação de regras. `rg -n 'answeringPersona|splitPersonaReply' lib/data/services/chat_service.dart` e buscas por `sendMessage`, `_buildReplySegment`, `turnId` e `usage` localizaram entrada, seleção, correção, salvamento e exibição.
- `rg -n 'runPersonaDebate\(|runCrossPersonaFollowupWave\(|_runCrossTalkWave\(' lib` distinguiu a função declarada do caminho de comentários efetivamente chamado. `rg --files test` e leituras com `Get-Content` localizaram suítes e condições. A leitura com dois intervalos aninhados em `Select-Object -Index` falhou por tipo de índice. A repetição por faixas separadas funcionou. Padrões de caminho com asterisco enviados diretamente ao `rg` no Windows foram substituídos por arquivo explícito ou filtro `-g`.
- Pesquisa web em documentação, fontes de projetos e artigos. A [página hospedada do SillyTavern](https://docs.sillytavern.app/usage/characters/groupchats/) não abriu nesta consulta. A alternativa foi o manual no repositório e o JS da branch release. O endereço inicial de `gen_math.py` na raiz não abriu. O [README](https://github.com/composable-models/llm_multiagent_debate) indicou a pasta `math/`, onde o código foi verificado. Para CONSENSAGENT foi usado o resumo da ACL, sem alegar reprodução do estudo.
- **Verificação de produto nesta etapa** — testes Flutter, benchmark, execução de terceiros, modelo real, S25 e validação visual ficam `NOT_RUN`. A análise é estática e documental. Os resultados históricos do STATE pertencem à versão com duas convidadas. Não comprovam comportamento para grupos maiores.

### Achado separado, fora do escopo

A [D-037 e o questionário D8](../questionario/2026-11-05-f10-criacao-nos-comentarios.md#d8---freio-do-debate) reservam debate de comentários para depois da resposta do usuário. Já [o caminho inicial dos comentários](../../lib/data/services/task_handlers/comment_agent_handler.dart#L190) pode invocar `_runCrossTalkWave` quando sobra orçamento, com `checkUserTurnBudget: false`. [runCrossPersonaFollowupWave](../../lib/data/services/task_handlers/comment_agent_handler.dart#L439) é o caminho chamado. A busca por `runPersonaDebate` em `lib/` localizou só sua declaração. Verificar separadamente se há decisão posterior que explique essa divergência e em quais condições ocorre no aparelho. Nenhuma correção proposta aqui altera comentários.

### Decisões abertas para o dono

1. **Profundidade automática.** Permitir continuações dentro de um orçamento escolhido ou pedir “continuar” após a primeira geração? Recomendo começar pelo piloto comparativo e manter a modalidade econômica disponível.
2. **Convites.** Recomendo fechar o grupo em “só vocês”, priorizar os nomes em chamadas comuns e admitir alguém de fora apenas se o usuário abrir a discussão ou surgir necessidade clara. Confirmar se qualquer @menção deve tornar o grupo exclusivo.
3. **Papel central.** Recomendo o centro responder a fatos e ações, deixando o debate às personas. Em chamada direta, dar espaço para elas começarem. Decidir se uma síntese final deve existir apenas sob pedido.
4. **Limites e privacidade.** Definir espera e gasto aceitáveis por provedor após a linha de base. Recomendo histórico coletivo restrito à sessão, sem importar lembranças privadas. Definir o destino de nomes e retratos históricos após exclusão.
5. **Critério de avanço.** Aprovar primeiro o que será considerado ganho de naturalidade, qual regressão de latência é aceitável e quais cenários impedem liberação. A quantidade de personagens, por si, não é uma medida de qualidade.

**Estado final do estudo** — pronto para discussão. Nenhuma das etapas de produto está autorizada por este documento.
