# Assistente Ativo: publicar avisos na central de notificações do Android

**Relato do Rafael:** os avisos do Assistente Ativo aparecem na lista de **Tarefas**, mas não como notificações normais no celular. A lista deve continuar funcionando; o aviso precisa também aparecer na bandeja do Android, inclusive com o app em segundo plano. Não é pedido de push remoto. Base revisada: main `4d1e70d` (1.0.21).

## Comportamento

1. Publicar notificação local quando houver resumo habilitado, tarefa parada elegível ou sugestão do dia que já passou pelas regras do Assistente Ativo. Sem conteúdo inventado e sem aviso vazio. Sugestão continua exigindo confirmação antes de virar tarefa.
2. Um worker local de hora em hora, sem exigir rede nem alarme exato, publica a janela atual. Horário de silêncio, categorias desligadas e adiamento continuam no serviço que monta o estado. Vários itens parados viram um aviso só, para um reinício não despejar a fila vencida. A mesma chave lógica não repete.
3. Canal **Assistente Ativo**, separado dos lembretes manuais. O texto fica oculto na tela bloqueada. A permissão é pedida uma vez, nas configurações do assistente; o bloqueio não apaga a lista.
4. O toque abre Tarefas no item daquele aviso: a tarefa, a sugestão ou o resumo daquela data e período (manhã ou tarde). Cada toque vale uma vez. Se o alvo sumiu ou o payload `aa:` está incompleto, o painel geral abre com a explicação e o app não troca por outro item. Vários itens parados (`aa:assistant`) abrem o painel geral, sem essa explicação.

## O que ficou de fora

- Validação no Galaxy S25 Ultra: `NOT_RUN`.
- O worker pode atrasar em Doze. Não há horário exato.
- Alertas de agentes do PC (D-085) e a conversa da persona não mudaram.
