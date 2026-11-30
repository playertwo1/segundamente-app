# Diagnóstico deve mostrar presença na bandeja

## Problema e evidência

Na [v1.0.23](https://github.com/playertwo1/segundamente-app/releases/tag/v1.0.23), em **Tarefas → Conferir lembretes**, um lembrete que chegou mas foi dispensado pode aparecer como **A notificação ainda não foi entregue**. A consulta não mede entrega histórica: [getActiveNotifications](https://developer.android.com/reference/android/app/NotificationManager#getActiveNotifications()) retorna apenas notificações publicadas e ainda ativas, excluindo dispensadas ou canceladas.

O [serviço](https://github.com/playertwo1/segundamente-app/blob/v1.0.23/lib/data/services/todo_alarm_service.dart#L593-L612) filtra IDs ativos do canal. O [use case](https://github.com/playertwo1/segundamente-app/blob/v1.0.23/lib/domain/use_cases/reminder_diagnosis.dart#L128-L136) classifica um ID ausente como `no`. A [tela](https://github.com/playertwo1/segundamente-app/blob/v1.0.23/lib/ui/todo/widgets/reminder_diagnosis_page.dart#L226-L231) exibe a frase histórica para esse caso. Confirmado no código e no contrato Android, sem teste físico.

## Alteração

- Se o Android conseguiu consultar a bandeja, mostre **A notificação está na bandeja** quando o ID estiver presente e **A notificação não está na bandeja** quando estiver ausente. Se a consulta falhar ou não for suportada, mantenha **Não foi possível verificar a bandeja**.
- Alinhe nomes internos ou documentação do modelo ao significado de presença atual, e atualize as traduções PT e EN pelos ARBs e pelo gerador já usado pelo projeto. Não invente histórico de entrega ou leitura. Não mude agendamento, canal, teste sintético ou navegação do Assistente Ativo.

## Aceite

1. Com tarefa pendente e aviso visível, o diagnóstico diz que está na bandeja. Depois de dispensar o aviso (sem concluir a tarefa), o diagnóstico informa ausência atual, não falha de entrega.
2. Em teste automatizado, cubra ID ativo, lista vazia legível e consulta indisponível. Mantenha separados o estado de alarme agendado e a presença na bandeja.
3. Execute os testes pertinentes e a checagem de paridade das traduções; se possível, repita o fluxo real no S25 com um lembrete sintético. Registre separadamente a checagem no aparelho.
