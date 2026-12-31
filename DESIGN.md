# Segunda Mente — direção visual móvel

**Estado:** direção "Horizonte vivo" aprovada pelo dono em 2026-12-30 ([D-104](docs/DECISIONS.md#d-104--horizonte-vivo-direção-visual-e-movimento-2026-12-30)). Substitui a parte visual da D-017. **Implementação em Flutter:** código e testes de widget prontos em todas as famílias de tela ([D-105](docs/DECISIONS.md#d-105--implementação-do-horizonte-vivo-2026-12-31)); S25, TalkBack e 120 Hz `NOT_RUN`. Este arquivo descreve o alvo; o que já existe no app está em `STATE.md`.

**Protótipo de referência:** [Segunda Mente — protótipo de telas](https://claude.ai/artifact/6uScpzyUX5VxsUUzJKXUWQ) (privado do dono, dados fictícios). Vale como direção de composição e movimento. Se divergir deste arquivo, este arquivo manda.

## Ideia central

O app é uma paisagem ao longo do dia. A luz acompanha a hora, o conteúdo fica sobre preto e a interface aparece quando é útil. Deve parecer um diário pessoal: calmo, editorial e fácil de percorrer.

## Cor

| Token | Valor | Uso |
|---|---|---|
| Fundo | `#000000` | Todas as telas |
| Superfície | `#141312` | Barra inferior e áreas de apoio |
| Superfície elevada | `#1B1A18` | Campos, balões das personas, botões secundários. Token `HorizonteTokens.surfaceRaised` |
| Superfície de folha | `#22211F` | Folhas inferiores |
| Marfim | `#F3EEE6` | Texto principal |
| Cinza quente | `#AAA6A0` | Texto secundário |
| Divisor | `#33312E` | Linhas de 1 dp |
| Cobre | `#E99A3D` | Seleção e estado ativo |
| Cobre claro | `#FFB26E` | Ação principal, links e rótulos de seção |
| Tinta | `#17120C` | Texto e ícone sobre cobre ou marfim |

- Um só botão cobre cheio por decisão. As outras ações são texto ou superfície.
- Gradiente só na paisagem, no eclipse do Foco e na prioridade das tarefas (D-075).
- As cores de persona identificam quem fala, junto do nome. Cor sozinha nunca define um estado.
- O azul fica no ícone do app e na prioridade baixa (D-075).
- As cores vêm de `HorizontePalette` e `AppColors`. Não criar outro sistema de tokens.

## Tipografia

- **Gelasio** para o que se lê com calma: título de tela, título de registro, conclusão de insight, nome de persona. **Inter** para o resto. As duas já estão no projeto.
- Título de tela 34–40sp; destaque 24–30sp; corpo 16–17sp; linha secundária 14–15sp; mínimo de 13sp para qualquer texto que a pessoa precise ler.
- Respeitar a escala de texto do sistema. Horas e números em listas usam algarismos tabulares.
- Rótulos em frase normal, sem caixa alta.

## Espaço e forma

- Telas internas usam `EditorialScaffold` ou, quando têm abas ou `Scaffold` próprio, `EditorialAppBar`: voltar e ações em cima, título grande à esquerda embaixo. Mapa, visor de fotos, leitor de QR, pagamento e buscas mantêm a barra compacta.
- Avisos curtos usam a superfície elevada com ícone cobre, cinza ou de erro; nunca fundo azul ou verde.
- Margem lateral de 24 dp, listas abertas com divisores finos. Cartão só para o que pede decisão (confirmação de mudança) e nas exceções já aceitas.
- Raio: 28 dp em pílulas e campos, 24 dp em folhas e cartões de decisão.
- Alvo de toque de pelo menos 48 dp, mesmo quando o glifo é pequeno.

## Navegação

- Barra inferior em pílula com quatro abas rotuladas: **Hoje, Tarefas, Diário e Caixa**. Ao lado, o botão **Capturar**, sempre no mesmo lugar: abre a folha com texto, voz, foto e conversa. Em Tarefas, o mesmo lugar traz "Adicionar tarefa".
- Menu lateral em grupos: *Ir para* (Conversar, Agenda), *Biblioteca*, *Inteligência* (Insights, Memória, Personas, Conversas) e *Conta*. Todo destino do menu abre uma tela; nenhum fica acessível só por gesto ou filtro.
- "Conversar com a Segunda Mente" aparece como linha acionável em Hoje.
- Telas internas usam voltar, e voltar leva à tela de onde a pessoa veio.

## Movimento

O movimento explica de onde algo veio, para onde foi ou o que a IA está fazendo. Não há animação de enfeite em repouso.

| Situação | O que acontece | Duração | Curva Flutter |
|---|---|---:|---|
| Troca de aba | Indicador desliza; conteúdo troca com deslocamento curto | 180–320 ms | `easeOutCubic` |
| Abrir registro ou conversa | O item cresce até virar a tela; voltar desfaz o caminho | 500 ms | `HorizonteTokens.sheetCurve` |
| Abrir tela interna ou folha | Entra pela borda de onde veio | 420 ms | `HorizonteTokens.sheetCurve` |
| Concluir tarefa | Visto em tinta e linha que se recolhe | 320 ms + 350 ms | `easeOutCubic` |
| Expandir uma linha | A altura abre no lugar | 340–420 ms | `easeOutCubic` |
| Mudar a hora da paisagem | O sol percorre o arco e a luz acompanha | contínuo com o dedo | linear |
| IA trabalhando | O sol da marca oscila no horizonte enquanto há trabalho | 1,5 s por ida | `easeInOut` |
| Entrar no Foco | O eclipse se forma | até 900 ms | `easeInOutCubic` |

- **Movimento reduzido:** com `MediaQuery.disableAnimationsOf(context)`, ir direto ao estado final. Nenhuma informação depende da animação.
- Uma animação principal por vez. Toque durante a animação é aceito e a interrompe.
- Nada anima com a tela parada, em segundo plano ou com a tela apagada.
- Usar `HorizonteTokens` para durações e curvas. Valor novo entra lá antes de ser usado.

## Telas

### Hoje, Tarefas, Diário e Caixa
- **Hoje:** paisagem, uma frase sobre o dia, a próxima tarefa e o que aconteceu. Arrastar o sol mostra o dia em outra hora; "Voltar para agora" desfaz.
- **Tarefas:** semana no topo e lista do dia. Valem os cartões e cores da D-075, com a conclusão no tempo da tabela de Movimento.
- **Diário:** fotos grandes quando existem e texto quando não existem. O registro abre a partir do item tocado.
- **Registro:** foto de borda a borda, data, hora e local antes do título, texto e conversa. Mudar data, mudar local e apagar ficam em "Mais ações".
- **Caixa:** o que ainda precisa de destino, com a origem escrita. Filtros: Todos, Não lidos, Personas e PC. Um item sai quando é lido, respondido ou dispensado.

### Conversa com a Segunda Mente
- O cabeçalho tem voltar, o nome, o sol e as conversas anteriores. "Atualizar estado" e detalhes técnicos vão para um menu.
- **Vazia:** uma pergunta e até três sugestões tiradas do dia da pessoa, que já podem ser tocadas.
- **Trabalho da IA:** uma linha em linguagem comum ("Li 2 notas e 4 tarefas"), que abre o que foi lido. Nome de ferramenta, tokens e raciocínio só em "Detalhes técnicos", na própria linha.
- **Resposta:** texto aberto, sem balão, com os registros usados logo abaixo. O balão da pessoa é cobre escuro (`#744629`); nos comentários do registro continua marfim (D-076).
- **Personas:** retrato, nome na cor dela e fala em ordem. "Parar" enquanto respondem e "Ouvir outro ponto de vista" no fim (D-101, D-102).
- **Modo ativo** escrito por extenso junto do campo: Automático, Perguntar antes ou Somente leitura. Tocar explica cada um.
- **Campo:** anexos num único "+". O microfone continua visível com texto, e enviar só aparece quando há o que enviar.
- O que depende de confirmação fica à vista, e só ele recebe o botão cobre cheio.

### Conversas
- Busca no topo, retrato de quem participou, última fala, data e origem ("somente leitura" por extenso).
- Resumo e apagar ficam em "Mais ações" da linha. Apagar oferece desfazer.

### Insights
- Um insight em destaque e os outros em lista. O **título é a conclusão**, nunca o tipo do gráfico.
- **Base sempre escrita:** período e quantidade, com denominador ("9 dos 14 registros"). Sem amostra suficiente, dizer isso em vez de mostrar zero.
- Um gráfico por conclusão, com uma cor em destaque e o resto recuado. Tocar ou arrastar mostra o valor. O leitor de tela recebe a mesma informação em texto.
- O detalhe mostra **de onde veio**, com registros tocáveis, e depois Fixar, Não ajuda e Conversar sobre isto. Essas ações não dependem de toque longo.
- Descrever o que os registros mostram. Não transformar coincidência em causa nem em conselho.
- A situação da análise ocupa uma linha no fim da tela.

### Memória
- Uma lembrança por linha, com o registro de origem e a data. Tocar mostra Ver origem, Corrigir e Esquecer.
- Quando algo muda, o texto novo já passa a valer e a tela mostra o antigo, o novo e o motivo, com "Ficar com o novo" ou "Voltar ao anterior". O que a pessoa corrigiu nunca é descartado por um resumo.
- Lembrança resumida sem origem guardada diz "Resumo de vários registros".

### Conhecimento
- Primeiro o que mudou há pouco, com o registro mais recente que a nota cita. Depois as pastas, com uma frase que explica cada uma. As Notas do Lumen seguem a D-099.

### Personas
- Uma persona por vez, com papel, assuntos e uma frase dela. Os retratos embaixo trocam a persona.
- "Participa das conversas" é o único interruptor. Editar abre os detalhes, e excluir fica lá dentro.

### Agenda
- O tamanho do sol no dia mostra quantos registros há; um ponto mostra tarefa aberta. O número vai no rótulo do leitor de tela.
- A lista do dia escreve o tipo de cada linha: Registro, Tarefa ou Feita. Os eventos ficam na seção Google Agenda.

### Configurações
- Busca no topo e dez grupos, cada um com o estado atual na segunda linha. Diagnósticos, consumo e agentes ficam em Avançado.

### Estados vazios, erros e espera
- Uma frase que diz a situação e, se houver, uma ação. Erro diz o que aconteceu e o que fazer.

## Exceções que continuam valendo

- Cartões e prioridades do Todo (D-075). Balões dos comentários do registro (D-076).
- Bolha e chat flutuante do Android (D-078, D-079) e a Órbita (F18).
- Limites de conteúdo e de confirmação da IA em `AGENTS.md`.

## Acessibilidade e implementação

- Contraste de 4,5:1 no texto e 3:1 em ícones e bordas funcionais, também sobre a paisagem. Se a luz da hora reduzir o contraste, escurecer a paisagem.
- Rótulo semântico em cada ícone funcional, ordem de foco igual à visual e fontes ampliadas sem corte.
- Todo gesto (arrastar, deslizar, toque longo) tem um caminho por toque simples.
- A direção não altera dados, serviços nem rotas. Conservar MVVM e as fábricas de cartões, e implementar por família de tela com teste de widget, conforme `AGENTS.md`.
- Antes de fechar uma família: capturas antes e depois no S25 Ultra, texto ampliado, TalkBack, movimento reduzido e fluidez a 120 Hz. Até lá, `NOT_RUN`.

## Referências anteriores

As vinte e três pranchas AMOLED v3 em [`.impeccable-mobile/references/amoled-v3-ios/`](.impeccable-mobile/references/amoled-v3-ios/README.md) continuam úteis para fluxos que o protótipo não cobre. Onde divergirem (barra inferior, tipografia, paisagem), vale este arquivo.

Inspirações: [Apple Journal](https://www.apple.com/newsroom/2023/12/apple-launches-journal-app-a-new-app-for-reflecting-on-everyday-moments/), [Day One](https://dayoneapp.com/releases/new-improved-journal-headers/) e [Things para iOS 26](https://culturedcode.com/things/blog/2025/09/things-for-os-26/).
