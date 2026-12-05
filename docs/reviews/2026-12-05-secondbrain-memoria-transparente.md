# Estudo: preferências explícitas e memória evolutiva do Second Brain

**Decisão proposta:** aproveitar a separação de autoria e a edição visível, sem criar dois arquivos que concorram com a memória existente. O estudo não autoriza mudança no contrato de sync nem ativa aprendizagem.

## O que o projeto de referência realmente faz

- A documentação separa os papéis: `USER.md` guarda preferências declaradas; `MEMORY.md` são notas evolutivas mantidas pelo agente e editáveis pela pessoa. A biblioteca usa arquivos locais e pode sugerir conexões de suporte, repetição ou contradição. [README fixado](https://github.com/ryannli/secondbrain/blob/1fc79eff10d41fd40131adcc9c09b4051cad3418/README.md).
- A rota de perfil limita o nome a USER ou MEMORY, carrega/salva o Markdown e invalida o cache de perfil. O armazenamento grava no diretório local; os papéis descritos não são, por si, um controle de autoria nessa rota. Não se deve inferir que toda nota tenha citação ou que só o usuário possa gravar preferências por contrato. [Endpoint](https://github.com/ryannli/secondbrain/blob/1fc79eff10d41fd40131adcc9c09b4051cad3418/src/app/api/profile/%5Bname%5D/route.ts) · [armazenamento](https://github.com/ryannli/secondbrain/blob/1fc79eff10d41fd40131adcc9c09b4051cad3418/src/lib/storage.ts#L1926-L1952).

## Comparação com Segunda Mente

- [CharacterMemoryService](../../lib/agent/memory/character_memory_service.dart) já particiona memória por usuário/persona com arquivos JSONL e índices; [MemoryManagement](../../lib/agent/memory/memory_management.dart) diferencia busca somente leitura de atualizações e pede deduplicação no contexto. Portanto, a melhoria entregue ao usuário seria **entender e controlar de onde veio cada item**, não ganhar um formato novo.
- Preferências declaradas/editadas ganham prioridade sobre sugestões contraditórias. Memória aprendida fica como sugestão separada até revisão. Para cada sugestão, mostrar origem autorizada, data, escopo e motivo; evidência ausente torna o item não utilizável, em vez de inventar citação. Referência a fonte deve usar identificador local, sem duplicar conteúdo bruto.
- Ajustes da pessoa são explícitos e não são sobrescritos por observação. Mostrar divergências quando houver evidência em ambos os lados e oferecer editar/descartar, sem criar nova preferência silenciosamente. Usar uma projeção do armazenamento existente antes de propor schema, migração ou exportação Markdown.

## MVP recomendado, se aprovado

1. Primeiro, protótipo navegável com preferências fictícias e sugestões fictícias, visualização por escopo e revisão individual. Sem execução de CLI, credenciais, telemetria, RAG novo, extensão, RSS, serviço web ou autoaprendizado ativado. Nada de logs, áudio, dados de clientes, WhatsApp, agenda ou texto importado no piloto.
2. Se houver ganho demonstrável, acrescentar uma projeção local apoiada em caminhos existentes; manter sync e backup inalterados até decisão específica. Não duplicar a memória em `USER.md`/`MEMORY.md` como segunda fonte de verdade. Exportação legível, se útil, fica para outra etapa e exige escolha explícita do usuário.
3. Antes de implementação, alinhar semântica com Lúmen (preferência explícita > inferência; escopo, proveniência e revogação). Esta PR não modifica o Lúmen.

## Critérios de aceite futuro (sintético)

- Uma preferência declarada vence sugestão contraditória, mesmo após reiniciar. Uma sugestão sem autorização para fonte, de outra persona ou removida não aparece no contexto ativo.
- Editar/revogar é reversível quando apropriado e não recria o item numa nova leitura; fontes removidas não deixam citações quebradas apresentadas como válidas.
- Comparar com o fluxo atual no Android: em até três interações, identificar origem e corrigir uma informação fictícia; sem duplicatas após reabertura. Incluir testes de unidade sobre precedência, widget para revisão, integração offline com app reiniciado; só então testar no S25. Nenhum APK é necessário para esta PR de estudo.

**Validação desta PR:** leitura comparativa de documentação e código; nenhum serviço do upstream foi executado. Flutter/app/S25: NOT_RUN (sem código funcional).
