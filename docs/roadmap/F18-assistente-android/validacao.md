# Validação e critérios para aprovar a passagem de fase

[Índice](README.md) · Todos os cenários de produto a seguir estão NOT_RUN na aprovação do planejamento. As evidências históricas da F12 não foram reproduzidas.

## Quatro jornadas no mesmo Android e Windows

| Caso | Passos no Galaxy S25 Ultra e PC | Resultado observável |
|---|---|---|
| A · Dia | Preparar tarefas sintéticas para hoje, uma parada e uma concluída no PC. Abrir resumo e voltar pelo widget. | Um resumo coerente, compromisso indisponível sinalizado e item concluído removido após sync. Em concentração absoluta, zero interrupção. |
| B · Conversa | Celular em 5G e notebook em Wi-Fi. Compartilhar texto sintético, selecionar Lumen, conferir prévia, enviar e alternar entre app e bolha. | Mesmo contexto visível, resposta identificada do PC e nenhuma inferência local duplicada. Negar chat no PC impede a próxima resposta. |
| C · Continuidade | Desligar PC, escolher missão válida, reenviar o mesmo ID, alternar de rede e reabrir o PC. Depois repetir com prazo vencido e pareamento revogado. | Fila, recebimento e execução distinguíveis. Um resultado válido. Nenhum trabalho vencido ou revogado. Tarefas legadas passam nos dois sentidos. |
| D · Ação | Retomar o resultado pela Órbita, revisar, cancelar uma criação de nota e depois confirmar uma única vez. Trocar conta durante uma prévia. | Nenhuma gravação sem confirmação. Um registro local após confirmação. Outra conta não recebe prévia, notificação nem memória. |

Para a expansão, repetir B com um link de pesquisa, C com suspensão após efeito e D com uma automação versionada. Medir com a sessão de teste autorizada, sem enviar dados de trabalho.

## Casos que impedem o avanço

- Um app antigo quebra o sync v1, um ACK perde itens, uma troca de rede repete a execução, uma segunda persona responde ao histórico importado ou o diário original desaparece.
- Um pedido de fora da lista executa ferramenta, qualquer dado pessoal aparece no bloqueio ou um link compartilhado obtém permissão por conter instruções.
- A sessão antiga volta após revogação, um anexo cru atravessa a ponte, um resultado de outra conta aparece ou a bolha abre a conversa errada.
- O celular precisa do PC para registrar tarefa ou capturar ideia local. O modo econômico depende de serviço sempre ligado. A interface trata fila aceita como trabalho concluído.

## Provas por camada

1. **Domínio e dados.** Relógio e provedores falsos, armazenamento sintético, retomada com o mesmo identificador, falha antes e após persistência e restauração de backup. Executar os testes novos e regressões dos serviços de sync, pareamento, assistente ativo, personas, App Lock e captura.
2. **Flutter.** Consultar o ambiente do STATE e os comandos do projeto antes de chamar Flutter. Rodar análise, testes focados e suíte aplicável. Confirmar pt-BR e en, modo escuro, fonte 100/150/200%, TalkBack, rotação, teclado e área de toque. Verificar mudanças involuntárias em configurações do SDK.
3. **Ponte.** Comparar vetores Dart, Rust e Worker, exercitar pares antigo/novo e downgrade. Rodar testes focados do phone_link e tasks/sync, cargo test --lib no backend Windows e, se houver alteração no Worker, typecheck, testes e vetores do relay. Não implantar para provar uma hipótese.
4. **Android real.** Usar o fluxo de testes móveis do ambiente e validar no S25 Ultra. Comparar build instalado, variante dev e protótipo com os mesmos dados. Simular app em primeiro plano, fechado, parado à força, tela bloqueada, bateria restrita, notificações recusadas e sem acesso ao PC. Não exigir resposta instantânea em segundo plano.
5. **Medição.** Registrar SHA de cada ponta, One UI, Android, canal e condição de rede. Comparar em condições iguais com e sem a função. Separar tempo até estado local, recibo do relay, aceite no PC e resultado. Usar pelo menos dez repetições por perfil para expor faixa e mediana, sem inferir latência de tempo de observação. Medir repouso em períodos equivalentes, consumo de dados, quantidade de ativações e memória. Registrar tamanho da amostra e incerteza.
6. **Revisão visual por fase.** Impeccable Mobile com critique → polish → layout → typeset → animate. Registrar o mesmo caminho antes/depois, problemas e correções. Em fase sem superfície afetada justificar N/A por dimensão. Ferramenta ausente é NOT_RUN. Repetir os cenários afetados pelas correções.

## Registro

| Fase e caso | SHA e ambiente | Esperado e observado | Prova sanitizada | Resultado | Pendência e reversão |
|---|---|---|---|---|---|
| Modelo | — | — | — | NOT_RUN | — |

PASS exige a evidência prevista. FAIL impede avanço do fluxo afetado. NOT_VERIFIED indica hipótese sem comprovação. Registrar implementação, testes sintéticos, S25 real e aprovação humana separadamente. Seguir WATCHDOG, AUDIT e STATE. Nenhum checkpoint é fechado apenas por compilação.
