# F18-00 · Inventário e linha de base

[Ficha](../roadmap/F18-assistente-android/00.md) · [Índice da F18](../roadmap/F18-assistente-android/README.md) · 2026-12-15

Bases lidas: Segunda Mente `c30f2054`; Lumen `origin/main` `f69b75f2` (a árvore local do Lumen está 59 commits atrás e tem edições de outra sessão, não tocadas); Memex `upstream/main`, merge-base `6143923e` (2026-10-30), 26 commits à frente. Leitura de código e sondas com dados sintéticos. As falhas 1 e 2 foram corrigidas em seguida, a pedido do dono (seção Correções).

## Resultado

| Critério da F18-00 | Resultado | Prova |
|---|---|---|
| Nenhuma leitura entre contas | FAIL na base; corrigido no servidor de anexos e na troca de conta, com testes sintéticos. Troca de conta no S25 NOT_RUN | Sondas, `local_asset_server_path_test.dart` e `account_switch_test.dart` |
| Falha de restauração não perde o diário anterior | FAIL na base; corrigido, com testes sintéticos. S25 NOT_RUN | Sonda e `backup_service_test.dart` |
| 00.1 versão instalada no S25 | PASS | 1.0.23+159 oficial, sem os pacotes dev e early; atualizada para 1.0.26+162 (seção S25) |
| 00.2 estado de F12, F14 e F15 reproduzido | NOT_RUN no S25 | Só código e testes |
| 00.3 abertura, repouso e chamadas sem missão | Parcial: abertura observada; repouso e chamadas NOT_RUN | Seção S25 |

A ficha manda corrigir as proteções que faltam como P0 antes de cruzar dados. O que falta da sessão no S25 (F14, F15 e 00.3) ainda segura 02, 03 e 05.

## Falhas na base `c30f2054`

### 1. Servidor local de anexos sai do diretório da conta

`lib/data/services/local_asset_server.dart:187-206` decodifica cada segmento da URL e junta ao caminho sem conferir o limite. Com token válido e duas contas sintéticas:

| Pedido | Resposta |
|---|---|
| `/assets/ana/same.txt` | 200, anexo de ana (correto) |
| `/assets/ana/..%2fdiary.md` | 200, arquivo do diário de ana |
| `/assets/ana/..%2f..%2f..%2f_bia%2fFacts%2fdiary.md` | 200, **diário de bia** |
| `/assets/ana/..%2f..%2f..%2f..%2foutside.txt` | 200, arquivo fora do workspace |
| `/assets/bia/same.txt` | 200, **anexo de bia** com a sessão de ana |
| sem token | 403 (correto) |

- Atenua: escuta só em loopback e exige token aleatório por sessão. Agrava: o token vai nas URLs do HTML dos cartões, aberto em WebView com JavaScript irrestrito (`html_webview_card.dart:1131`). A exploração a partir de um cartão não foi demonstrada.
- O token também é escrito no log (`local_asset_server.dart:80` e `:177`).
- O [Memex #492](https://github.com/memex-lab/memex/pull/492) fecha a travessia e os links simbólicos, mas **não** o último caso de bia: aceita qualquer `userId`. A correção daqui precisa também prender o servidor à conta ativa.

### 2. Restauração interrompida deixa o diário trocado

Falha injetada em `rebuildingCache`, depois de aplicar os arquivos: `restoreBackup` lança erro, mas o cartão atual já virou a versão do backup e a nota criada depois do backup foi apagada. Resta um snapshot de segurança, de recuperação manual. O [Memex #507](https://github.com/memex-lab/memex/pull/507) registra cada troca e desfaz, inclusive na abertura seguinte.

### 3. Troca de conta grava na conta errada

`MemexRouter.resetForLogout` (`memex_router.dart:553`) para a fila com `unawaited`, sem esperar o trabalho em curso. O [Memex #500](https://github.com/memex-lab/memex/pull/500) trata esse ponto.

Reproduzido em `55624d7f` com contas sintéticas: ana sai com uma tarefa em curso e bia entra. A tarefa de ana gravou **no banco de bia**, e na volta de ana rodou pela segunda vez.

## Correções

Branch `fix/anexos-e-restauracao`.

- **Anexos:** caminho decodificado uma vez, segmentos e links que saem da pasta recusados, só a conta ativa atendida e token fora dos três logs que o gravavam. O teste expôs outro defeito, também corrigido: ao reiniciar, o encerramento do servidor antigo derrubava o novo.
- **Restauração:** `restore_journal.dart` grava o plano inteiro antes da primeira mudança e guarda os arquivos antigos até a confirmação. Falha ou morte do processo devolve diário, banco e preferências, na hora ou na próxima abertura. Não é o porte literal do #507, que exige `sqlite3` 3.x e sincroniza o disco a cada arquivo.
- **Troca de conta** (branch `fix/troca-de-conta`): `MemexRouter.changeLocalUser` espera a tarefa em curso, fecha o banco e só então troca a conta. Se a tarefa passar de 30 s, a troca falha e a conta atual continua aberta. Não é o porte literal do #500: lá, uma tarefa que chama o roteador durante a saída trava até o limite de tempo, e o limite estourado deixa a conta sem inicializar (lido, não reproduzido).
- **Revisão independente (Haiku, leitura; só anexos e restauração):** sem CRITICAL ou HIGH. Dois MEDIUM corrigidos (terceiro log com token; backup automático durante a restauração).
- **Excluir conta** (`e0f82787`): apagava a pasta de dados inteira, com todas as contas, sem esperar a tarefa em curso. Agora apaga só o diário e o banco da conta ativa. Os backups ficam.
- **Fechamento do banco** (`ce4b47eb`): o `close()` do drift voltava antes de o SQLite remover o WAL, e a restauração da 1.0.26 podia falhar (e ser desfeita). Reproduzido em `app_database_close_test.dart`; agora o fechamento espera.
- **Limites que continuam:** uma tarefa em segundo plano iniciada durante a cópia de segurança, ou uma gravação feita pelo próprio app durante a restauração, ainda pode concorrer com a troca dos arquivos. Desfazer não recria pastas vazias. Já era assim antes.

## Conversa ao vivo com o Lumen (entrada da 02)

| Peça | Estado |
|---|---|
| Material de pareamento | Suficiente: sala, chave, acesso, URL e token já guardados (`lumen_pairing.dart`, `toJson`). Não exige parear de novo por falta de dado, mas o S25 dev está revogado e precisa de novo pareamento |
| Cliente ao vivo no Android | **Não existe.** Só a caixa HTTP. `web_socket_channel` está no `pubspec.yaml` sem uso. Faltam handshake, quadros, contadores e chaves de sessão |
| Servidor no PC | Existe: `chatModels`, `chatSend`, `chatDelta`, `chatDone`, `chatError`, `chatCancel`. `phone_link` e `phone_chat` vêm **desligados** (`settings.rs:243-244`) |
| Negociação | Pronta: só oferece `chat` se o telefone pedir e o interruptor estiver ligado (`server.rs:332-356`) |
| Ferramentas do Windows | O chat do telefone não passa contexto local. O caminho Claude Code recebe só `WebSearch` e `WebFetch` (`cli_relay.rs`). Lido, não testado |
| Alteração no Lumen para a 02 | Nenhuma identificada até aqui |

A 02 é, portanto, um cliente Dart novo contra um protocolo que já existe.

## Missões (entrada da 03)

- `mission.v1` não existe em nenhuma ponta.
- As duas pontas põem `entity_type` desconhecido em quarentena **e confirmam** a mensagem (`sync.rs:1038`, `todo_sync_service.dart:1438`). Uma missão enviada a um PC antigo sairia da fila sem rodar. Confirma a regra de negociar antes de emitir.
- A quarentena do Android descarta os mais antigos acima de 500. Não serve como fila de reprocessamento.
- Limites do Worker conferem com `relay.md`: 66.000 bytes, 500 pendentes, 16 MiB, 30 dias.
- Revogar fecha os sockets e faz a caixa responder 410.

## AP00–AP06 no Lumen

Todas, inclusive AP05a–d, estão "Não iniciada". Existem módulos anteriores ao plano (`proativo/`, `rotinas/`, `web/`, `computer_use/`), que não equivalem ao aceite das etapas. 08 e 09 não podem contar com elas.

## O que já existe e não deve ser duplicado

| Necessidade da F18 | Reaproveitar |
|---|---|
| Segundo plano | WorkManager de 1 h em `main.dart` (sync e assistente ativo) |
| Silêncio e limite | `ActiveAssistantSettings.isSilencedAt` (22h–8h) e `PersonaSuggestionGovernor` (2 por dia, 2 h) |
| Notificação | `ActiveAssistantNotifier`, canal `active_assistant` |
| Menu Compartilhar (05.1) | `ShareIntentHandler`, que já recebe texto e imagem e abre rascunho. Faltam destino e ocultar trechos |
| Motor e janela | `SharedFlutterEngine`, único do app; bolha oficial em `ChatBubble.kt` |
| Tarefas e envio | `TodoService` e a outbox do `TodoSyncService` |

A sobreposição própria existe só em `globalDev`. Os avisos de hora em hora não chamam modelo. Chamadas sem pedido direto: mensagem diária da persona (desligada por padrão), iniciativa de personagem após uma captura e a fila de agentes.

## Versões e linha de base

- Publicada: 1.0.25+161 (2026-12-07). O `pubspec.yaml` da `main` repete esse número, mas há 19 commits de app depois da tag. Uma compilação local e a publicada se confundem pela versão: conferir pelo SHA.
- `flutter analyze --no-pub`: 162 issues, 0 erros.
- Suíte completa no Windows: 2.593 aprovados, 2 ignorados, 6 falhas na base. As 6 são do ambiente Windows (separador `\` e arquivo preso ao apagar pasta temporária), em `pkm_single_pass_search_test.dart` e `agent_chat_dialog_error_recovery_test.dart`. Com as correções: 2.612 aprovados (19 novos), 2 ignorados e as mesmas 6 falhas de ambiente da base. Rodada em duas partes (277 e 134 arquivos), porque a primeira atingiu o limite de tempo.
- Evidência no S25: F12-02 a F12-05 (2026-11-15, dev 1.0.50). F14 e F15-02 a F15-08 seguem NOT_RUN.

## S25 (2026-12-15, Android 17, One UI 9)

- APK release assinado `segundamente_global_1.0.26_162.apk`, da `main` em `36006fe2` com `--build-name 1.0.26 --build-number 162`. Publicado no mesmo dia como v1.0.26 (`11d123a0`, que só muda versão e notas). SHA-256 `c6b938127aa7661d809d7459709f01c5836bd06d131368d3e37e25bf4a8d2e97`, 129.754.755 bytes, mesmo certificado do app instalado.
- `adb install -r` sobre a 1.0.23: `Success`, com a data da primeira instalação preservada. PASS.
- Três aberturas: 0 crash, 0 ANR e nenhum token no `logcat`. Primeira janela em 470 ms e 777 ms (só duas amostras registradas; não mede o conteúdo pronto). Memória após abrir: 389 MB PSS. Não é uma linha de base: faltam as dez repetições da matriz.
- NOT_RUN: anexos conferidos na tela, F14, F15, consumo em repouso e restauração interrompida. Esta última não será feita no app oficial, que guarda o diário real; o dono não quer o app dev.

## Impeccable

N/A nas cinco rodadas: a 00 não altera nenhuma superfície.

## Ordem proposta antes da 02

1. ~~Servidor de anexos~~ e ~~restauração~~: corrigidos.
2. Troca de conta: teste que reproduza a corrida e, se falhar, porte do trecho do #500.
3. Sessão no S25: F14, F15 e o resto das medições da 00.3.

01.1 (protótipo da Órbita com dados fictícios) não cruza dados, mas depende do aceite da 00.

**Reversão:** reverter os dois commits da branch. Nenhum formato de dado mudou. Antes de voltar a uma versão sem o diário, abrir o app uma vez para concluir uma restauração pendente.

## S25 · conferência da 1.0.26 (2026-12-15)

Só leitura no app oficial; a conta não foi trocada, porque o diário é real. A correção da troca de conta saiu depois, na 1.0.27.

| Item | Resultado |
|---|---|
| Fotos | PASS: um registro com foto aberto e as 10 miniaturas da Biblioteca de mídia visíveis. Anexo dentro de cartão HTML NOT_RUN |
| Áudio | NOT_RUN: a biblioteca tem 0 áudios (a fala vira só texto, D-011) |
| F14 | NOT_RUN: 0 tarefas abertas, sem resumo nem cobrança a mostrar |
| F15 bolha | BLOCKED: o app publica a notificação, mas os balões estão desligados no Android (`notification_bubbles=0`). Chave devolvida desligada |
| F15 widgets e painel rápido | NOT_RUN: widget e botão não foram adicionados |
| Estabilidade | 0 crash, 0 ANR e 0 token no logcat da sessão |

**1.0.27+163 instalada em 2026-12-15** sobre a 1.0.26 com `adb install -r` (Success). Três aberturas com o processo ativo, 0 crash, 0 ANR e 0 token no logcat. Tela NOT_RUN: o aparelho estava bloqueado e foi desconectado em seguida.

## S25 · F15 e repouso (2026-12-15 e 16)

App oficial com APK release de teste da branch `fix/folha-flutuante` (`a840e8e0` no dia 15, `e8adab98` no dia 16), que ainda mostra 1.0.27+163. Nada foi salvo no diário. Android 17, One UI 9.

| Item | Resultado |
|---|---|
| Abertura a frio do app | Mediana 259 ms até a primeira janela (11 medições, 1.0.27 publicada) |
| Folha com o app fechado | PASS 3/3: primeira janela em 140 a 173 ms, com teclado |
| Painel rápido | PASS: abre com teclado 5/5 |
| Widget médio | PASS: Anotar com teclado 5/5; Capturar, Falar, Foto e Colar abrem a tela certa; Colar com texto 4/4, uma delas com o app fechado |
| Widget grande (7x2) | PASS: todos os botões abrem. Lista só no estado vazio; concluir tarefa NOT_RUN (0 tarefas abertas) |
| Widget pequeno | NOT_RUN: nesta grade uma linha já tem 155 dp, então o menor tamanho usa o desenho médio |
| Bolha | PASS: abre, recolhe com voltar, arrasta, volta após "Abrir no app" e funciona sobre outro app |
| Atalhos do ícone | PASS: os três abrem |
| Microfone ao sair de Falar | FAIL em `a840e8e0`; PASS em `e8adab98` por voltar, Fechar e Início (parado em até 2 s) |
| Repouso, 5 min, tela ligada | 1,6 s de CPU (0,5% de um núcleo) e 316 MB PSS, uma medição. Com o microfone preso eram 14,3 s |
| Tela bloqueada, F14, gasto de bateria | NOT_RUN |

**Defeitos corrigidos na branch:** teclado que não abria, cabeçalho sob o relógio, bolha removida pelo voltar, bolha perdida após "Abrir no app" e microfone que continuava ligado depois de fechar a conversa. O último também existe na 1.0.27 publicada: a folha some antes do quadro seguinte, e o `dispose` que desligava a gravação só rodava ao reabrir o app. O Android silenciou o áudio cerca de 10 s depois; a gravação seguiu aberta por mais de 7 min.

**Achados sem correção:**

- "Mais opções" (⋯) do widget grande só abre o app, igual aos dois botões ao lado.
- O atalho "Nota rápida" abre o chat no app, não a folha Anotar, e os três atalhos usam o mesmo ícone.
- Uma escuta de 28 s terminou em "Não deu para ouvir agora". Causa não investigada.

Painel rápido, widget, balões e chave da bolha voltaram ao estado anterior aos testes.
