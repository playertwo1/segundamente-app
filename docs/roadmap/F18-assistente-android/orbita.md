# Órbita — presença Android da Segunda Mente

[Índice](README.md) · [Estudo interativo em HTML](orbita.html) · [Direção visual do app](../../../DESIGN.md) · [Limites Android](pesquisa.md)

Nome de trabalho apenas para o componente. Manter Segunda Mente como nome do app. A ideia é mostrar uma atividade importante com um ponto e um arco sob a câmera. O usuário acompanha o que pediu sem abrir um painel permanente. A timeline continua sendo a tela principal.

## Forma e comportamento

- Na tela do app, desenhar um traço âmbar fino que desce no centro e volta ao nível do cabeçalho. O ponto marfim fica em uma das posições discretas do arco. Exibir texto de estado logo abaixo. Não simular porcentagem sem progresso real. Ao ficar ocioso, remover o traço sem deixar faixa vazia.
- Medir recorte, área segura e barras em cada mudança de janela. Se o recorte não for central, não existir ou houver pouco espaço, alinhar ao título. Em paisagem e tela dividida, usar uma linha compacta no fluxo da tela. Sem coordenadas fixas para o S25.
- Toque abre um detalhe ancorado, com origem, estado, última atualização e uma ação principal. Voltar fecha o detalhe antes de sair da tela. Em fonte grande, usar folha rolável. Com mais de uma missão, destacar a que precisa do dono e oferecer a lista. Nunca empilhar cápsulas.
- O gesto de puxar a cortina pertence ao Android. Não capturar gestos de borda. Uma transição curta acompanha mudança de estado, sem pulso infinito. Com movimento reduzido, trocar o texto imediatamente. O mockup é ilustrativo e não mede desempenho.
- Flutter usa tema e Inter existentes, preto #000000, marfim #F3EEE6, cinza #AAA6A0, divisor #33312E e âmbar #E99A3D. Alvos de pelo menos 48 dp. Estado em texto e semântica TalkBack. Rótulos em pt-BR e en. Manter “Conversar” visível e nenhuma barra inferior nova.

## O que aparece em cada lugar

| Situação | Retorno | Ação |
|---|---|---|
| Sem missão | Cabeçalho habitual | Conversar, capturar ou abrir Hoje |
| Pergunta em curso | “Lumen · Respondendo” ou “Neste celular” | Ver a conversa e interromper |
| Pedido aceito apenas pelo relay | “Aguardando o PC” com hora do último envio | Ver fila e solicitar cancelamento |
| Revisão necessária | “Sua vez” sem expor texto na superfície externa | Abrir, desbloquear, conferir conta e versão |
| Resultado recebido | Resumo do que chegou e origem | Ver fontes ou preparar nota |
| Confirmação local | “Salvo no celular” | Abrir o item. Só informar sincronização após confirmação correspondente |
| Erro ou expiração | Motivo legível e última informação válida | Reconectar ou revisar manualmente, sem repetir efeito |
| Bloqueado, privado ou em concentração | Omitir conteúdo ou silenciar conforme o controle | Recuperar somente o que continua válido |

## Três superfícies para testar

1. **Dentro do app.** Órbita em Flutter alimentada por uma projeção local do estado da missão. O toque abre o detalhe da missão existente, sem iniciar nova execução.
2. **Fora do app.** Bolha nativa só para conversa, atalho do painel rápido, widget e notificação apropriada para o restante. D-065 mantém um FlutterEngine e um host por vez. D-073, D-078 e D-079 preservam a bolha oficial e continuidade do chat. Não confundir com a forma livre do arco.
3. **Experimento opcional.** Comparar no globalDev a sobreposição própria já existente em F15-07, abaixo da área protegida. Exigir autorização específica, saída simples e ocultação em situações sensíveis. Não permitir aprovações na sobreposição. Só considerar produção com decisão que reveja D-073/D-078 e evidência de benefício no S25. Se atrapalhar teclado, status, gestos, privacidade ou bateria, abandonar a sobreposição e manter os dois primeiros caminhos.

## Critérios de escolha

No mesmo build de teste e com o mesmo conteúdo, repetir abrir, minimizar, girar, alternar aplicativo, bloquear, voltar pelo widget e negar a permissão. Medir ações até retomar, latência, perda de contexto, leitura a 200%, consumo em repouso e durante sessão. Registrar o ambiente e a versão da One UI. Nenhum desvio de foco, conteúdo no bloqueio, botão inacessível ou tarefa duplicada é aceitável. O aceite estético e funcional final é do dono no aparelho.
