# Google Agenda e Google Tasks com o Bento

Definição de integração encerrada em 29/11/2026. Implementação e aceite entre os três produtos pendentes. Extensão futura ao [fluxo F13](F13-google-agenda-oauth.md).

## Contrato entre os três produtos

- O Google Agenda é a fonte de eventos. Cada produto consulta o Google Agenda para a conta autorizada. O Bento permite criar, editar e apagar eventos, inclusive recorrentes, e sincroniza com o PC desligado. A autorização inicial do Bento começa em Lumen → Ajustes → Placa.
- Uma lista única do Google Tasks é a fonte de identidade, título, descrição, data e conclusão das tarefas. Um serviço compartilhado guarda hora, fuso, lembrete e regra de recorrência, vinculados à identidade da tarefa. A API do Google Tasks descarta a hora e não expõe lembretes ou recorrência. [Referência da API](https://developers.google.com/workspace/tasks/reference/rest/v1/tasks#Task)
- Importar apenas tarefas locais pendentes dos três produtos. Unificar automaticamente cópias com mesmo título, descrição e data. A migração deve poder ser repetida sem duplicar tarefas e precisa preservar dados de origem até verificar o resultado.
- Os três produtos permitem criar, editar, concluir e apagar tarefas offline. Reenvios precisam ser idempotentes. Em conflito de versões, pedir revisão mesmo quando os campos alterados forem diferentes. A resolução ocorre no Segunda Mente ou no Lumen e é propagada aos três. O Bento mantém a última versão sincronizada e exibe “Revisar no Segunda Mente ou Lumen”.
- Cada ocorrência recorrente é concluída separadamente. Uma ocorrência atrasada fica em Atrasados enquanto a próxima é criada normalmente. Editar ou apagar oferece esta ocorrência, esta e as próximas ou toda a série, preservando o histórico de ocorrências concluídas.
- Validar com os três produtos: migração repetida, edição offline, conflito e resolução, recorrência e exclusão. Validar também Bento sincronizando com o PC desligado. Definir na implementação como versionar alterações, proteger credenciais e impedir a criação duplicada de ocorrências.

## Segunda Mente

Consultar eventos diretamente no Google Agenda. Usar a mesma conta e a mesma lista do Google Tasks que Bento e Lumen. Exibir dados complementares de tarefas, inclusive recorrência, e oferecer tela de revisão de conflitos com as duas versões. Os alarmes criados no Bento ficam na placa. A migração de tarefas deve ter aceite antes da troca do fluxo MQTT existente.
