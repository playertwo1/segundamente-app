# Google Agenda no Android sem renovação semanal

## Onde entra

Desdobramento de [F13-01, F13-02 e F13-04](../roadmap/F13-google.md) e [D-055](../DECISIONS.md#d-055--ferramentas-google-2026-11-13). O calendário hoje consulta cards locais; acrescentar eventos Google identificados como fonte externa, sem substituir cards nem tarefas. Primeira etapa de produto: leitura para agenda, lembretes e resumos conforme autorização. Segunda etapa, com escopo incremental: criar evento a partir de tarefa após prévia e confirmação explícita. Ao cancelar a prévia, não criar nada. Não incluir convidados, exclusão, edição, sincronização bidirecional ou backup Drive nesta entrega.

### Configuração Google sem renovação semanal

D-055 prevê um projeto do proprietário e uso próprio. Se já existir um projeto OAuth Externo dedicado a Segunda Mente/Lumen, reutilizá-lo e o dono selecionar **Público-alvo → Publicar app → Em produção**, ativar a Google Calendar API e autorizar novamente com a conta correta para emitir uma nova autorização fora do modo Teste. A alteração de público/status é do projeto inteiro: não publicar projeto de terceiros ou compartilhado com outros apps sem revisão e autorização explícitas. Se já estiver Em produção, não alterar o público. Não converter Externo/Interno para Pessoal; modo Pessoal só é opção na configuração inicial elegível, com autorização da conta criadora. Se não houver projeto apropriado e a cota estiver cheia, aguardar a liberação ou solicitar aumento de cota, sem improvisar credenciais.

Usar clientes OAuth apropriados e separados por plataforma, mesmo se o projeto e a conta Google forem comuns. Não reutilizar segredo, token, cliente do Orbit nem login Gemini. Identificadores/configuração conforme D-055 ficam fora do Git. Só pedir Calendar; Drive/backup não entra nesta entrega. Google pode exibir aviso de app não verificado ou impor verificação/política; não contornar bloqueios. O prazo de 7 dias é do token de renovação de Externo em Teste para escopos de agenda, não do segredo do cliente; tokens ainda podem ser revogados por outros motivos.

Fontes: [Público-alvo](https://support.google.com/cloud/answer/15549945?hl=pt-BR), [expiração OAuth](https://developers.google.com/identity/protocols/oauth2#expiration), [escopos de Calendar](https://developers.google.com/workspace/calendar/api/auth) e [cota de projetos](https://docs.cloud.google.com/resource-manager/docs/creating-managing-projects#managing_project_quotas).

## Android

Registrar o cliente Android com package e SHA-1 do artefato a validar, distinguindo assinatura de teste e de release. Usar o [fluxo de autorização Android suportado pelo Google](https://developer.android.com/identity/authorization) e comprovar a renovação/reaquisição de acesso sem interação nesse fluxo. Não reaproveitar callback Desktop no Android. Se o fluxo aprovado exigir credencial de servidor para offline access, não embutir segredo no APK: registrar a necessidade e a arquitetura para revisão antes de avançar. Se houver tokens persistentes no dispositivo, proteger com armazenamento seguro respaldado pelo Android Keystore; não guardar em SQLite/backup, replica de dados ou logs. Permitir desvincular com revogação quando suportada, limpeza local e reconexão explícita após revogação.

## Etapas e aceite

1. Detalhar configuração do dono da F13-01 e prototipar F13-02 com conta e agenda de teste. Não marcar bloqueio resolvido sem credenciais apropriadas e teste no S25.
2. Implementar filtro temporal e origem Google, distinguindo offline, dados antigos, agenda vazia e autorização inválida. Cobrir eventos de dia inteiro e recorrências no fuso correto. Escopo de leitura mínimo.
3. Só após leitura validada e dependência de F13-04 satisfeita, solicitar escrita separadamente, mostrar destino/data/fuso e criar por confirmação. Repetição ou retry não pode duplicar; sem convite a terceiros.
4. Rodar testes Flutter de repositório/ViewModel e telas e validar leitura real, criação (quando habilitada), cancelamento, troca de conta, revogação e reabertura após oitavo dia sem autorizar outra vez. Offline, calendário local segue funcionando. Nenhum dado bancário ou credencial real nas fixtures.

Rollback: desconectar a fonte externa sem apagar cards, tarefas ou eventos criados na conta. O gate completo da F13 permanece aberto.
