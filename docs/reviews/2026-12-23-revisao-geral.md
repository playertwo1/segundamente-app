# Revisão geral do app

**Data:** 2026-12-23 · **Base:** `d3ee24b7` · **Método:** onze revisores Gemini Helium (medium), só leitura, por área, em duas rodadas. O agente principal releu no código os itens marcados "confirmado". Só o N1 foi reproduzido em execução.

**Corrigidos em 2026-12-23, com teste:** D1 (`8db5948a`), D2 (`6af033f0`), B2 (`b6f57a84`), D3, D4 e B1 (`be8ee5e5`). Instalação e conferência no S25: `NOT_RUN`.

Cobertura parcial: depois da segunda rodada, ainda faltam a maioria das telas de conhecimento, os gráficos de insight, parte das telas de ajustes, modelos pequenos e os canais Kotlin.

## 1. Risco de perder dados

| # | Grav. | Problema | Local |
|---|---|---|---|
| D1 | HIGH | Erro ao ler `memory.json` vira memória vazia, e a próxima gravação apaga a memória longa. A escrita não é atômica. Confirmado | `lib/agent/memory/memory_management.dart:95-119` |
| D2 | HIGH | Backup inteiro falha se um `.tmp` some durante a cópia. Confirmado; é a falha conhecida do teste de backup | `lib/data/services/backup_service.dart` (`_addDirectoryToBackupArchive`) |
| D3 | HIGH | "Planejar para hoje" só existe em memória e some ao fechar o app. Confirmado | `lib/ui/todo/view_models/todo_viewmodel.dart:135,237` |
| D4 | HIGH | Edição vinda do PC apaga o dia planejado. Só aparece depois de corrigir D3. Confirmado | `lib/data/services/todo_sync_service.dart` (`reconcileThreeWay` e fast-forward) |
| D5 | HIGH | Qualquer erro de leitura zera o estado do sync, com os envios pendentes. Confirmado | `todo_sync_service.dart` (`_readOrInitState`) |
| D6 | HIGH | App e WorkManager gravam tarefas em isolates diferentes com lock só em memória. Confirmado | `todo_service.dart:25`, `todo_sync_service.dart:288`, `health_service.dart` |
| D7 | MEDIUM | Fila da memória com corrida e escrita não atômica. Confirmado | `memory_sync_service.dart:38-60` |
| D8 | MEDIUM | Falha ao guardar conversa colada ainda marca o texto como tratado. Confirmado | `lib/main.dart:2245-2252` |
| D9 | MEDIUM | `createBackup` roda sem o lock da restauração. Confirmado | `backup_service.dart` |
| D10 | MEDIUM | Cartões gravados sem `flush` antes do `rename`; diário JSONL apaga o original antes do segundo `rename`. Não relido | `file_system_service.dart`, `jsonl_conversation_journal.dart:142` |

## 2. Comportamento errado

| # | Grav. | Problema | Local |
|---|---|---|---|
| B1 | HIGH | "Só esta ocorrência" na tarefa repetida não tem efeito. Confirmado | `todo_editor_page.dart:242,1319` |
| B2 | HIGH | Falha da mensagem diária agenda para o dia seguinte; resta o trabalho periódico de 6 h. Confirmado | `persona_daily_message_service.dart` (`catch` final) |
| B3 | MEDIUM | Avisos: `_PrefsPostedStore` lê cache antigo; a recuperação da iniciativa ignora o limite de um por dia. Confirmado | `active_assistant_notifier.dart:306`, `character_initiative_notification_recovery.dart:300` |
| B4 | MEDIUM | Sugestão de tarefa some quando o comentário é resposta a outro. Confirmado | `lib/data/repositories/card.dart:595` |
| B5 | MEDIUM | Busca devolve etiquetas no lugar do trecho do texto. Confirmado | `lib/db/daos/search_dao.dart:245` |
| B6 | MEDIUM | Fim do stream não descarrega o último pedaço do texto antes de fechar a resposta. Confirmado | `agent_chat_dialog.dart:1525` |
| B7 | MEDIUM | Trocar de persona duas vezes rápido pode deixar a errada. Confirmado | `persona_chat_viewmodel.dart:308` |
| B8 | MEDIUM | Histórico do chat tira a conversa da lista mesmo se a exclusão falhar. Confirmado | `chat_viewmodel.dart:31` |
| B9 | MEDIUM | Aceitar sugestão de persona com erro não avisa. Confirmado | `active_assistant_sheet.dart:743` |
| B10 | MEDIUM | Um `ScrollController` serve a várias páginas do `PageView`. Confirmado | `timeline_screen.dart:649,811` |
| B11 | MEDIUM | Gravação rápida sem limite de memória nem liberação ao sair. Confirmado | `lib/main.dart:1608,1710` |
| B12 | MEDIUM | Salvar modelo sem trava de toque duplo. Confirmado | `model_config_edit_page.dart:996` |
| B13 | LOW | Controllers, listeners e reconhecedores de toque sem `dispose`; `setState` sem `mounted`. Não relido, exceto `_editTime` | `character_config_screen.dart`, `memex_auth_section.dart`, `timeline_card_detail_screen.dart` |

## 3. Custo, desempenho e segurança

| # | Grav. | Problema | Local |
|---|---|---|---|
| C1 | MEDIUM | O contador soma a conversa inteira e mostra o cache só do último turno. Explica os 983.891 tokens, mas não o cache de 0%. Confirmado | `chat_session_storage.dart:320`, `chat_service.dart:1534` |
| C2 | MEDIUM | Cache de 0%: hipótese é o prompt de sistema mudar com a persona. Falta medir | `chat_service.dart` |
| C3 | MEDIUM | Até 80 chamadas por resposta, sem teto de tokens; gasto dos agentes filhos fora da conta. Teto confirmado | `super_agent.dart:62` |
| C4 | MEDIUM | Fila repete a cada 30 s fixos e consulta o banco a cada segundo. Confirmado | `local_task_executor.dart:287,1493` |
| C5 | MEDIUM | Tela de chat inteira se redesenha a cada 32 ms durante a resposta. Não relido | `agent_chat_dialog.dart` |
| C6 | MEDIUM | HTML da IA roda JavaScript e navega para qualquer endereço. Confirmado | `html_webview_card.dart:1137` |
| C7 | MEDIUM | Token do Memex Cloud em texto puro e dentro do backup, para quem usa o serviço. Confirmado | `memex_cloud_service.dart` (`_saveAuth`) |
| C8 | MEDIUM | Restauração usa o `user_id` do arquivo sem validar. Risco só com backup adulterado. Não relido por inteiro | `backup_service.dart` |
| C9 | LOW | Atualização confere só o tamanho do APK. O Android já exige a mesma assinatura | `app_update_service.dart` |

## 4. Código a reduzir

| Item | Linhas |
|---|---:|
| Seis telas usadas só por testes (quatro `horizonte_v3_*`, `persona_why_received_sheet`, `persona_weekly_metrics_card`) | 1.464 |
| Código desligado no chat e na linha do tempo (sugestão de fotos, modo de execução, banner de saúde); estimativa do revisor | ~425 |
| `icon_map.dart`, com um único consumidor: trocar por lista curada | ~8.800 |
| Métodos do `MemexRouter` sem chamador: 13 confirmados por contagem | a medir |
| Textos sem uso: 86 de 1.873 chaves | a medir |

O ganho do `icon_map.dart` é mais de código que de APK: a fonte de ícones ocupa 0,47 MB. Uma lista curada pode fazer cartões antigos caírem no ícone neutro; conferir os nomes já usados antes.

Arquivos a dividir, sem mudar comportamento: `agent_chat_dialog.dart` (5.263), `main.dart` (2.959), `memex_router.dart` (2.858), `timeline_card_detail_screen.dart` (2.625), `todo_screen.dart` (2.157), `model_config_edit_page.dart` (2.141) e `todo_editor_page.dart` (2.055).

## 5. Segunda varredura

| # | Grav. | Problema | Local |
|---|---|---|---|
| N1 | HIGH | Abrir registro pela biblioteca de mídia, pelo link no chat da persona e por outros atalhos falha: o identificador tem `/` e `#` e não casa com a rota. Reproduzido com o `go_router`; codificar o identificador resolve | `router.dart:158`, `media_library_screen.dart:669,708`, `persona_chat_screen.dart:935`, `main.dart:2408` |
| N2 | HIGH | Skill baixada em `.zip` pode gravar fora da pasta dela (caminhos com `..`). Exige um arquivo malicioso. Confirmado | `skills_management_page.dart` (`_downloadAndExtract`) |
| N3 | HIGH | Um `report.json` corrompido impede abrir todos os relatórios; a gravação não é atômica. Confirmado | `session_report_service.dart` (`_readReportsInIsolate`) |
| N4 | MEDIUM | Ditado interrompido pelo Android descarta o áudio já gravado. Confirmado | `voice_dictation_viewmodel.dart` (`onDone`) |
| N5 | MEDIUM | Erro atrasado do microfone derruba a conversa por voz nova. Confirmado | `duplex_voice_viewmodel.dart` (`_openMic`) |
| N6 | MEDIUM | Tocar na onda do áudio pula para o ponto errado. Confirmado | `voice_waveform_bar.dart` |
| N7 | MEDIUM | Pedido de revisão de documento some se o envio falhar. Confirmado | `thread_document_screen.dart` |
| N8 | MEDIUM | Insight é apagado sem confirmação nem Desfazer. Confirmado | `insight_screen.dart` (`_onDeleteCard`) |
| N9 | MEDIUM | Cartão da IA com tipo inesperado (`lat` inteiro, item nulo) não aparece. Confirmado em dois modelos | `place_card.dart`, `metric_card.dart`; outros não relidos |
| N10 | MEDIUM | Resposta a comentário pode usar a persona `0`, vazia. Confirmado | `post_comment.dart:231` |
| N11 | MEDIUM | A IA pode gravar resposta ligada a comentário que não existe. Confirmado | `comment_tools.dart` (`resolveEffectiveReplyToId`) |
| N12 | MEDIUM | Ver imagem não consulta as permissões do agente. Confirmado | `file_tools.dart` (`buildViewImageTool`) |
| N13 | MEDIUM | WAV temporário nunca é apagado na transcrição pela conta ChatGPT, e o cliente HTTP não é fechado. Confirmado | `speech_transcription_service.dart` |
| N14 | MEDIUM | Leitura de texto em fotos usa o reconhecedor chinês. Confirmado; efeito na qualidade não medido | `photo_suggestion_service.dart` |
| N15 | MEDIUM | Cartões em HTML recalculam a altura a cada segundo, sem parar. Confirmado | `html_webview_card.dart` |
| N16 | MEDIUM | Salvar modelo de cartão lê todos os registros; salvar insights relê todos a cada item. Confirmado | `dynamic_timeline_ui_skill.dart`, `knowledge_insight_skill.dart` |
| N17 | MEDIUM | Perfil da persona vai repetido no prompt de cada comentário. Não relido | `comment_agent_skill.dart` |
| N18 | LOW | No iOS, os dados de saúde vão inteiros para o log. Confirmado | `health_strategies.dart:77` |
| N19 | LOW | Calendário trava em fuso com horário de verão. O Brasil não usa hoje. Confirmado por leitura | `get_calendar_data.dart:103` |
| N20 | LOW | IDs entre aspas simples não são reconhecidos na escolha de persona. Confirmado | `character_selection_service.dart` (`_parseIdList`) |
| N21 | LOW | Mais código sem uso: `HorizonReveal` e `LivingMarginProposal` (~310 linhas), confirmados; memória antiga das personas (~840), não relida | `horizonte_gestos_extra.dart`, `character_memory_service.dart` |

Descartado: toque duplo em "Adicionar ao Todo" não duplica tarefa, porque o serviço já confere a origem. A prévia nos Recentes só importa com o bloqueio do app ligado, que o dono não usa. Os demais achados leves (caches sem limite, `dispose`, conversões de tipo) não foram relidos.

## Ordem proposta

1. ~~D1, D2, D3 e B1.~~ Feito, com D4 e B2.
2. N1, N3, N4 e N8; depois N2.
3. B3 a B9, N5 a N7 e N9 a N14.
4. C1 e medição de C2; N15 a N17.
5. D5 e D6, antes de religar o sync com o Lumen (F12).
6. Remover código morto; depois dividir um arquivo gigante por vez.
