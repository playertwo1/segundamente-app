# Conversa e missões pelo relay do Lumen

[Índice](README.md) · [Conversa](02.md) · [Caixa persistente](03.md) · Proposta bilateral. Requer revisão em ambos os repositórios.

## O que já existe

| Evidência fixada | Consequência |
|---|---|
| [F12 no Android](https://github.com/playertwo1/segundamente-app/blob/bd0eb3cb103575155705a0a8cdc8338ea348fb88/docs/roadmap/F12-sync-com-o-lumen.md), [contrato](https://github.com/playertwo1/segundamente-app/blob/bd0eb3cb103575155705a0a8cdc8338ea348fb88/docs/lumen/CONTRATO-SYNC.md) e [ponte](https://github.com/playertwo1/segundamente-app/blob/bd0eb3cb103575155705a0a8cdc8338ea348fb88/docs/lumen/PONTE.md) | O projeto registra teste S25 e notebook em 15/11 para tarefas e revogação. Pareamento por link funcionou. O tamanho do QR prejudicou a câmera. Repetir com QR ampliado e alternativa por link. Não expor o link em logs. |
| [Android, tratamento e ACK](https://github.com/playertwo1/segundamente-app/blob/bd0eb3cb103575155705a0a8cdc8338ea348fb88/lib/data/services/todo_sync_service.dart#L1257-L1375) e [seletor de tipo](https://github.com/playertwo1/segundamente-app/blob/bd0eb3cb103575155705a0a8cdc8338ea348fb88/lib/data/services/todo_sync_service.dart#L1420-L1445) | O consumidor de tarefas v1 coloca outros tipos em quarentena. Persistir e confirmar a fila não prova que o comando foi aceito. |
| [Rust, processamento](https://github.com/playertwo1/lumen/blob/d16f23d0804dc3e1ef17431b3af1c385c75c82ee/windows/src-tauri/src/tasks/sync.rs#L764-L814) e [filtro](https://github.com/playertwo1/lumen/blob/d16f23d0804dc3e1ef17431b3af1c385c75c82ee/windows/src-tauri/src/tasks/sync.rs#L1035-L1046) | O Windows também trata task como entidade válida nesse caminho. Escrever chat no payload de tarefa quebraria o contrato. |
| [Servidor](https://github.com/playertwo1/lumen/blob/d16f23d0804dc3e1ef17431b3af1c385c75c82ee/windows/src-tauri/src/phone_link/server.rs#L330-L350), [chat](https://github.com/playertwo1/lumen/blob/d16f23d0804dc3e1ef17431b3af1c385c75c82ee/windows/src-tauri/src/phone_link/chat.rs#L1-L15) e [integração](https://github.com/playertwo1/lumen/blob/d16f23d0804dc3e1ef17431b3af1c385c75c82ee/windows/src-tauri/src/phone_link/mod.rs#L248) | O Windows tem chat com negociação de capacidade, lista de modelos e cancelamento. Falta demonstrar interoperabilidade ao vivo do cliente Flutter. Esse chat usa o provedor do PC, sem provar acesso ao executor completo do assistente. |
| [Protocolo](https://github.com/playertwo1/lumen/blob/d16f23d0804dc3e1ef17431b3af1c385c75c82ee/docs/RELAY_LINK.md#10-l61-persistent-e2ee-mailbox-androidrelay) e [Worker](https://github.com/playertwo1/lumen/blob/d16f23d0804dc3e1ef17431b3af1c385c75c82ee/android/relay/src/mailbox.ts) | Mesmo serviço oferece sala ao vivo e caixa persistente cifrada. Respeitar limites documentados de 66.000 bytes por corpo, 500 pendências por destinatário, 16 MiB por sala e retenção de 30 dias. Verificar a implantação antes do piloto. A validade de um pedido deve ser muito menor que a retenção. |

## A. Conversar agora

1. Reusar [pareamento](https://github.com/playertwo1/segundamente-app/blob/bd0eb3cb103575155705a0a8cdc8338ea348fb88/lib/data/services/lumen_pairing_service.dart), sem importar credenciais do modelo. Verificar se a credencial existente serve ao handshake ao vivo. Não derivar uma nova identidade ou substituir a sala de tarefas silenciosamente.
2. Abrir apenas com o chat em uso pelo dono. Priorizar o relay autenticado para testar redes distintas. LAN TLS fica como otimização após medir. Negociar chat no protocolo existente. Sem capacidade, manter chat do celular e explicar a limitação.
3. A interface identifica o executor e o escopo. Enviar apenas texto escolhido e permitido. Usar fragmentos de resposta e a resposta final do protocolo. Não converter chat em comando de automação. O histórico local de persona e a conversa do PC conservam IDs e limites próprios.
4. Ao perder o canal, marcar interrompido. O comportamento atual do servidor cancela a geração. Não reemitir silenciosamente pela caixa. Oferecer nova tentativa explícita ou nova missão, com custo e contexto visíveis.

## B. Continuar depois

Recomendação para o primeiro piloto — uma missão persistente de leitura, por exemplo resumir um trecho sintético enviado pelo dono. Não depende do Agent Browser. Pesquisa na internet só quando AP02 existir no PC. O exemplo visual de pauta é uma meta de produto.

| Passo | Responsável e evidência |
|---|---|
| Negociar | Publicar suporte de ambos os lados por capacidade autenticada, por exemplo `mission.v1`, vinculada à sala e ao dispositivo. Exigir o primeiro teste online. Sem capacidade prévia válida, guardar o rascunho local e nunca injetar novos tipos no fluxo v1. |
| Enfileirar | Persistir intenção e identificador único antes de POST. O recibo do Worker significa “Na fila”. Ordem de rede não define o estado da missão. |
| Receber | Um único consumidor por papel lê cada lote. Encaminhar tarefa, histórico, missão e recibo aos respectivos manipuladores. ACK até o último prefixo duravelmente tratado, incluindo quarentena registrada. Não iniciar um segundo consumidor que apague itens do primeiro. |
| Aceitar | PC verifica pareamento, conta, escopo, validade, pausa e versão. Registra aceitação ou recusa antes de emitir recibo funcional. “Recebido pelo PC” não significa “Em execução”. |
| Executar | Reservar no executor responsável antes da primeira ação. Só ferramentas declaradas e autorizadas para a origem. Usar estado confirmado, sem passar por chat local falsificado. Um fechamento de app não equivale a autorização de continuidade. |
| Responder | Entregar transições relevantes e resultado mínimo permitido em vez de gravar cada token. Repetição de evento não chama modelo nem notifica de novo. Ao mudar a versão, rejeitar respostas antigas. |
| Cancelar | Se ainda local, cancelar o envio. Após entrega à caixa, exibir “Cancelamento solicitado” até o PC confirmar. Se o efeito ocorreu, informar o resultado real. Expiração veda nova execução. |

### Compatibilidade e formato candidato

Preservar os campos do [envelope F12](https://github.com/playertwo1/segundamente-app/blob/bd0eb3cb103575155705a0a8cdc8338ea348fb88/docs/lumen/CONTRATO-SYNC.md). O exemplo representa apenas o conteúdo lógico interno de uma capacidade futura. Não é um pacote v1 válido nem uma instrução para implantação.

```json
{
  "mission_id": "demo-0001",
  "revision": 1,
  "event_id": "demo-event-01",
  "event": "request",
  "operation": "summarize_selected_text",
  "executor": "pc",
  "scope": ["selected_text"],
  "expires_at": "2030-03-01T12:10:00Z",
  "input": {"text": "Comparar os horários da reunião de teste."}
}
```

- O rascunho `conversation_turn` da F12 representa histórico recebido sem inferência. Proibir sua interpretação como ordem. Definir pedido, recibo, progresso, cancelamento e resultado separadamente. Deduplicar mensagens por mutation_id e trabalho por missão, versão e passo, inclusive após remoção do Worker.
- Antes de liberar a fila compartilhada, testar downgrade de uma ponta entre envio e recebimento. Se não for possível preservar e reprocessar a quarentena sem repetir efeitos, separar a fila por capacidade com cursor e ACK próprios no Worker. Manter o pareamento e a criptografia auditados. Não publicar um protocolo improvisado.
- Usar vetores de [caixa](https://github.com/playertwo1/segundamente-app/blob/bd0eb3cb103575155705a0a8cdc8338ea348fb88/test/fixtures/lumen_mailbox_test_vectors.json) e [relay](https://github.com/playertwo1/segundamente-app/blob/bd0eb3cb103575155705a0a8cdc8338ea348fb88/test/fixtures/lumen_relay_test_vectors.json), acrescentando equivalentes Dart, Rust e TypeScript. Nenhum segredo real. Tratar relógio divergente como bloqueio de ação com validade incerta.
- Códigos de transporte — 401/403 suspendem acesso, 410 invalida a relação sem apagar o diário, 413 pede redução explícita, 429 recua, 507 conserva a fila local. Com falha após início de efeito, reconciliar antes de transferir ou repetir. Não alegar garantia geral de execução única.
- A cifra protege o trânsito e a caixa. O PC e o provedor autorizado podem ver o texto selecionado. O relay observa metadados de entrega. Não sincronizar imagens de tela, credenciais, fotos, áudios, timeline integral ou conteúdo privado vedado. Nunca registrar o corpo de uma conversa em logs.
- Com Android fechado, a [agenda atual](https://github.com/playertwo1/segundamente-app/blob/bd0eb3cb103575155705a0a8cdc8338ea348fb88/lib/main.dart#L159-L175) configura uma hora com WorkManager. Não prometer resposta imediata. O aplicativo consulta ao retornar, e a conversa visível usa o canal ao vivo. Push opcional posterior transporta apenas sinal genérico. Sem servidor adicional obrigatório no MVP.

## Ordem de integração e retorno

Publicar primeiro contrato de teste e leitores compatíveis desativados. Testar combinações celular antigo/novo × PC antigo/novo, incluindo perda de rede entre gravação e ACK. Só então habilitar emissão por capacidade, um par de teste de cada vez. Entregar as mudanças do Worker apenas se a compatibilidade requerer. Para voltar, desativar emissão, reconciliar a fila, preservar os IDs e manter a sincronização de tarefas. Nunca apagar a sala para “corrigir” uma atualização.
