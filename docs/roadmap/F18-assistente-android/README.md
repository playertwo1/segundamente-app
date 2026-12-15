# F18 · Segunda Mente como assistente pessoal Android

**BACKLOG · Planejamento aprovado pelo dono em 15/12/2026.** [D-086 a D-089](../../DECISIONS.md) · [Roadmap](../../../ROADMAP.md). A aprovação abrange a documentação. Código, implantação e validação física continuam pendentes. ESP32, Bento e MQTT ficam fora da F18.

[Órbita](orbita.md) · [Prévia interativa](orbita.html) · [Conversa e relay](relay.md) · [Pesquisa de referências](pesquisa.md) · [Validação](validacao.md) · [Prompt futuro](prompt-claude.md)

## Recomendação

Manter um único app Flutter com diário, Todo, memória, voz e assistente ativo próprios. O celular resolve o que puder localmente, mostra o destino de cada pedido e chama o Lumen quando precisar do PC. Uma missão tem um único executor por etapa. A interface segue o contexto da conversa até o resultado. Não criar outro diário, outra lista de tarefas, outro agente residente ou uma segunda conta.

**Primeiro valor entregue.** Compartilhar um texto no S25, escolher “Perguntar ao Lumen”, receber uma resposta pela rede móvel e transformar o resultado em nota com confirmação. Se o PC estiver fora do ar, oferecer “Enviar como missão” e mostrar a fila. O usuário continua trabalhando no telefone sem depender do PC.

## Índice por entrega

| Ficha | Grupo | Dependência principal |
|---|---|---|
| [F18-00 · Base segura e inventário](00.md) | Fundação | Entrada formal na ordem do projeto após conferir as dependências |
| [F18-01 · Órbita e acessos rápidos](01.md) | Piloto | 00 e autorização para o estudo visual de F15 |
| [F18-02 · Conversa ao vivo com o Lumen](02.md) | Piloto | 00, pareamento F12 e acesso a um PC de teste com chat autorizado |
| [F18-03 · Missões persistentes e relay](03.md) | Piloto | 02 e contrato bilateral em F12-01, com testes de caos F12-07 para o recorte |
| [F18-04 · Hoje, pendências e atenção](04.md) | Piloto | 01, 03 e evidências da F14 local. Agenda Google somente após F13-04 |
| [F18-05 · Captura, contexto e voz Android](05.md) | Piloto | 01, 02 e autorização explícita do conteúdo selecionado |
| [F18-06 · Piloto S25 Ultra e Windows](06.md) | Portão do MVP | 00–05 aprovadas no recorte. Fonte local e PC pareado de teste |
| [F18-07 · Memória, personas e biblioteca](07.md) | Expansão | 06, F12-06 para qualquer entidade adicional e controles de privacidade comprovados |
| [F18-08 · Radar e pesquisa assistida](08.md) | Expansão | 06, controles de fonte de 07 e capacidades efetivamente disponíveis da AP02 do Lumen |
| [F18-09 · Rotinas e execução entre dispositivos](09.md) | Expansão | 06, 08 e suporte comprovado das AP04 e AP05c no PC |
| [F18-10 · Modelos, agentes e Mission Control](10.md) | Expansão | 06 e interfaces comprovadas em F1, AP05d e Mission Control |
| [F18-11 · Entrega fora do app e publicação](11.md) | Expansão | 06 e módulos escolhidos de 07–10 validados |

Começar por 00. Depois, 01 e 02 podem avançar sem dependência mútua. A primeira prova entre aparelhos é 02. Não investir numa fila nova até verificar a conversa ao vivo. 03 habilita 04. 05 aproveita 01 e 02. Só passar de 06 após o aceite físico do recorte. Na expansão, 07 → 08 → 09 e 10 conforme disponibilidade do PC. 11 encerra a avaliação da entrega em segundo plano.

## Correspondência com as 17 decisões do Lumen

A [entrevista no Windows](https://github.com/playertwo1/lumen/blob/d16f23d0804dc3e1ef17431b3af1c385c75c82ee/docs/questionario/2026-12-14-lumen-proativo.md) é referência de produto. As permissões do desktop não migram para o telefone. O [plano de execução do PC](https://github.com/playertwo1/lumen/blob/d16f23d0804dc3e1ef17431b3af1c385c75c82ee/docs/superpowers/plans/proativo/plano.md) ainda depende de implementação e aceite.

| Decisões | Equivalente recomendado no Android | Etapas |
|---|---|---|
| D1 e D2 | Dia, pesquisa, contexto e rotina. O contexto vem da tela do próprio app e de conteúdo compartilhado expressamente. Observação global de outros apps fica fora. | 01, 04, 05, 08 |
| D3, D4 e D17 | Destino explícito, versão, escopo e um executor por etapa. Diferenciar conversa ao vivo de missão persistente. Sem continuidade remota presumida. | 02, 03, 09 |
| D5 e D6 | Memória pessoal local, revisão por origem, correção e esquecimento. Compartilhar só informações permitidas e confirmadas. | 00, 07 |
| D7, D8 e D16 | Um aviso por fato quando houver coordenação, modo privado, concentração absoluta, resumo e canal adequado ao contexto. | 01, 04, 11 |
| D9 | Nenhuma placa ou integração física nesta proposta. | Todas |
| D10 | Rotinas a partir de pedidos e demonstrações internas, simulação, edição e confirmação. | 05, 09 |
| D11–D13 | Catálogo móvel separado do roteador do PC. Seleção efetiva, custo e reserva vêm do executor autorizado. | 10 |
| D14 e D15 | Pesquisa por link, comparação de fontes, leitura isolada de sites desconhecidos no PC quando suportada. | 05, 08 |

## Ordem existente que deve ser preservada

- [F14](https://github.com/playertwo1/segundamente-app/blob/bd0eb3cb103575155705a0a8cdc8338ea348fb88/docs/roadmap/F14-assistente-ativo.md) tem resumo, tarefas paradas e iniciativas de personas. [F15](https://github.com/playertwo1/segundamente-app/blob/bd0eb3cb103575155705a0a8cdc8338ea348fb88/docs/roadmap/F15-widget-e-atalhos-android.md) tem widgets, atalhos e chat flutuante. Validar o que já existe no S25 antes de substituir uma superfície.
- [F12](https://github.com/playertwo1/segundamente-app/blob/bd0eb3cb103575155705a0a8cdc8338ea348fb88/docs/roadmap/F12-sync-com-o-lumen.md) continua dona do contrato e da sincronização. Conduzir os trabalhos de interoperabilidade como extensão coordenada das duas pontas, sem segundo consumidor da mesma fila.
- F13 permanece bloqueada conforme o registro atual. O MVP funciona com tarefas locais. Não reabrir Google, F7-04, F9, F10 ou qualquer frente pausada por efeito colateral. Não depender de F17.

## Escopo aprovado e próxima ação

Planejar primeiro 00–06 e iniciar o inventário somente quando a frente estiver liberada na ordem vigente. Manter 07–11 condicionadas às evidências. Órbita dentro do app e bolha oficial fora dele. Sobreposição de produção e push adicional ficam adiados. Exigir nova revisão para controle de aplicativos externos, autorização de operações sensíveis pelo celular ou ampliação dos dados sincronizados. O [prompt de execução](prompt-claude.md) respeita essas condições.
