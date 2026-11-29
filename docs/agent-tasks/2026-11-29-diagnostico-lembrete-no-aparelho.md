# Segunda Mente: testar e diagnosticar lembretes no celular

**Prioridade:** Melhoria. Especificação para o agente implementar; não é uma correção já entregue.

**Referência:** [diagnóstico do Tasks.org](https://tasks.org/docs/troubleshooting_notifications/). Hoje é difícil distinguir tarefa que não chegou, alarme não agendado e canal bloqueado. O pedido é por diagnóstico local do lembrete de tarefa, separado do Assistente Ativo horário (#3) e da Agenda do Google.

### Implementação
1. Localize TodoAlarmService, estado de sync e canal todo_reminders. Em Tarefas/Configurações, mostre separadamente: se a tarefa foi recebida ou é local, se existe agendamento conhecido e em qual horário, e estado da permissão/canal Android. Use “Não foi possível verificar” quando a plataforma não permitir afirmar o estado; distinguir alarme agendado de notificação entregue.
2. Crie “Testar lembrete” explícito com evento local e sintético, cancelável, sem gerar tarefa real, sync, chamada de IA ou permissão automática. Identifique aviso de teste na bandeja. Oriente ajustes só para o bloqueio detectado, sem pedir exceção geral de bateria.
3. Preserve deduplicação, privacidade na tela bloqueada, alarmes reais e comportamento do Assistente Ativo. Não adicionar serviço nem biblioteca de sync.

### Aceite
- [ ] Testar permitido, bloqueio de permissão/canal, sem agendamento, falha de sync e aparelho sem capacidade de revelar um estado. Teste não cria/edita tarefa de produção.
- [ ] No Android real, confirmar o aviso de teste com a tela bloqueada. Em caso separado, criar tarefa fictícia no Lumen com prazo em 30 min e aviso 20 min antes, sincronizar no S25, desligar notebook e verificar uma notificação no horário. Registrar versões, horário esperado/observado e limpeza; nunca mexer em compromissos reais.
- [ ] Relatar testes automatizados e distinguir emulador de aparelho real. Não marcar o S25 como validado se não testado.

### Entrega do agente

Antes de editar, confirme o comportamento na base atual e leia as orientações do repositório. Mantenha o escopo, apresente diff, comandos/resultados e limites da validação. Não faça merge, release ou alterações em contas reais.
