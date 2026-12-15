# Prompt de execução futura — somente com a fase liberada

Claude, trabalhe no Segunda Mente Android. Leia AGENTS.md, STATE.md, ROADMAP.md, as decisões aplicáveis em docs/DECISIONS.md, docs/WATCHDOG.md e DESIGN.md. Confirme a base remota, as alterações locais e se a fase está autorizada na ordem vigente. O planejamento foi aprovado em 15/12/2026 (D-086 a D-089). Se a fatia não estiver READY na ordem vigente, reporte os pré-requisitos e não implemente.

Leia docs/roadmap/F18-assistente-android/README.md e a ficha corrente. Respeite as decisões registradas depois da proposta. Comece pela primeira fatia liberada. Na 00, entregue um inventário comparando código, versão publicada e evidência real no S25. Confira F12, F14 e F15, as diferenças do Memex e o que existe de AP00–AP06 no Lumen. Não reabra fases pausadas, não altere dados reais e não inclua ESP32, Bento ou MQTT.

Aproveite o FlutterEngine compartilhado, o chat principal, o Todo e o Assistente Ativo. Preserve Inter, AMOLED, âmbar e pt-BR/en. Use orbita.md como hipótese a validar no S25. A bolha oficial continua sendo o acesso externo de conversa. Não habilite sobreposição de produção por conta própria.

Para a ponte, leia relay.md e o contrato F12. Execute primeiro uma prova de chat ao vivo, sem misturar histórico com comandos. Depois valide capacidade, despacho único da caixa, idempotência, expiração, revogação e downgrade. Nenhuma ferramenta local do Windows recebe permissão de telefone por herança. Se uma mudança no outro repositório for necessária, descreva a dependência e implemente apenas dentro do escopo autorizado. Não publique Worker, APK ou release por iniciativa própria.

Use dados sintéticos, identifique o executor e preserve as aprovações para gravar ou enviar. Não treine memória no período privado. Use validacao.md e as cinco rodadas de Impeccable Mobile por etapa. Se delegar, siga a política de cotas e use somente agentes locais elegíveis, com tarefas pequenas e revisão independente. Nenhuma vinculação remota.

Ao concluir, reporte fatia, prova, risco, estado do S25, rollback e próxima ação. Não marque DONE sem evidência em STATE. Pare na validação humana se essa for a condição exigida.
