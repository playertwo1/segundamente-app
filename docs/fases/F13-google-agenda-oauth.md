# Google Agenda no Android sem renovação semanal

Desdobramento de F13-01/02/04 e D-055. Os cards locais continuam na agenda. O Google Agenda entra como fonte separada, só leitura, no calendário principal.

## O que esta entrega faz

- Login pelo fluxo Android do Google Play Services, escopo `calendar.events.readonly`. O cliente é o do pacote e do certificado de assinatura. Nenhum client id, segredo ou token entra no Git, no SQLite, no backup ou na interface.
- Estados separados: não configurado, não conectado, reconectar, sem conexão, sem eventos e pronto. Sem rede, a última leitura da mesma conta permanece só na memória e é marcada como antiga. Outra conta não herda esses eventos.
- Dia inteiro fica `YYYY-MM-DD`. Horário com fuso mantém o relógio do evento, sem converter.
- Desvincular limpa a memória e a sessão local. Cards e tarefas não são apagados.

## O que não entra

- Criar evento a partir de tarefa, convite, edição, exclusão e Drive. A escrita espera a leitura real no S25 (F13-04).
- Mudança no projeto Google Cloud. Sem o SHA-1 do APK `app.segundamente` autorizado pelo dono, o estado fica "não configurado".
- A F13 continua `BLOCKED`. Leitura no S25 e leitura depois do oitavo dia: `NOT_RUN`.
