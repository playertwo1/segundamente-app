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

## Configuração que continua com o dono

A leitura acima não publica o projeto Google nem liga a escrita. Se já existir um projeto OAuth externo só da Segunda Mente e do Lumen, o dono publica em **Público-alvo → Publicar app → Em produção**, ativa a Calendar API e autoriza de novo na conta certa. Projeto de terceiro ou compartilhado com outro app não se publica sem revisão. Se já estiver em produção, o público não muda. Não converter externo ou interno em pessoal. Sem projeto livre na cota, esperar a liberação. Sem improvisar credencial.

Cliente Android separado do desktop, do Orbit e do login Gemini. Package e SHA-1 do APK que vai ser testado, com assinatura de teste e de release distintas. Fluxo Android do Google Play Services, sem callback de desktop. Segredo de servidor, se o fluxo offline exigir, não entra no APK: a arquitetura volta para revisão antes. Token no aparelho fica no armazenamento do Android Keystore, fora de SQLite, backup, réplica e log. Desvincular limpa a sessão local e revoga quando a API permitir.

A escrita de evento a partir de tarefa só começa depois da leitura real no S25. Prévia com destino, data e fuso, e nada é criado se a prévia for cancelada. Sem convite, edição, exclusão ou Drive. Repetir o envio não pode duplicar. O gate da F13 segue aberto.
