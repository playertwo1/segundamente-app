# Cobertura Visual — Segunda Mente 3.0

115 unidades de revisão visual (230 PNGs) agrupadas por prefixo `01` a `09`.

| Prefixo | Fatia | Qtd IDs | Estado | Evidência |
|---|---|---|---|---|
| `01` | Base e orientação | 12 | `REVIEW` | `01-01…01-12` implementadas/polidas; S25 `NOT_RUN`; sem commit antes de revisão independente |
| `02` | Planejar e concluir | 11 | `PENDING` | — |
| `03` | Diário e recuperação | 21 | `PENDING` | — |
| `04` | Resultados e entregas | 9 | `PENDING` | — |
| `05` | Contato útil e controlado | 8 | `PENDING` | — |
| `06` | Vínculo confiável | 4 | `PENDING` | — |
| `07` | Conversa local/PC e missão | 13 | `PENDING` | — |
| `08` | Conexões progressivas | 10 | `PENDING` | — |
| `09` | Ajustes, privacidade e dados | 27 | `PENDING` | — |

## Detalhamento V3-01 (`01-01…01-12`)

| ID | Tela | Arquivos principais | Estado | Notas / Lacunas |
|---|---|---|---|---|
| `01-01` | Hoje | `lib/ui/horizonte/widgets/today_tab_screen.dart`, `lib/main.dart`, `horizonte_landscape_banner.dart` | `REVIEW` | `onCapture`, `onOrbitTap`, próxima tarefa real, último registro do Diário e slider *Última luz* ligados. Sem sugestão de persona real (V3-05). |
| `01-02` | Atividade atual | `lib/ui/horizonte/widgets/horizonte_activity_sheet.dart`, `lib/main.dart` | `REVIEW` | Estado ocioso, gravação/transcrição real e recuperação (`Processamento pausado`, `Retomar`/`Fechar`). Nunca simula `%`. |
| `01-03` | Capturar | `lib/ui/horizonte/widgets/horizonte_capture_sheet.dart`, `lib/ui/main_screen/widgets/action_center_sheet.dart` | `REVIEW` | Menu de captura (`Escrever uma nota`, `Gravar áudio`, `Criar tarefa`) separado de `ActionCenterSheet` (anexos/avisos pendentes). Inclui `showHorizonteRecoverySheet`. |
| `01-04` | Nota rápida | `lib/ui/floating_chat/view_models/floating_capture_viewmodel.dart`, `floating_capture_screen.dart` | `REVIEW` | Rascunho persistido em `SharedPreferences`, restaurado na reabertura com aviso `Rascunho preservado`, limpo após salvar. |
| `01-05` | Busca | `lib/ui/search/view_models/global_search_viewmodel.dart`, `global_search_screen.dart`, `lib/routing/router.dart` | `REVIEW` | Busca inclui **Todo** (`SearchSourceScope.todos`) além de Diário e Conhecimento, com `!isTombstoned` e `foldText`. |
| `01-06` | Idioma | `lib/ui/core/widgets/language_picker.dart` | `REVIEW` | Superfície Horizonte (`sheetBackground`, raio `28`), `minTileHeight: 52` e `Semantics(selected: selected)`. |
| `01-07` | Desbloquear | `lib/ui/app_lock/widgets/lock_screen_page.dart` | `REVIEW` | Emblema circular cobre, título serifado, CTA pill `copperSoft` (`inkDark`), fallback para PIN. |
| `01-08` | Biblioteca | `lib/ui/main_screen/widgets/main_menu_drawer.dart` | `REVIEW` | 14 destinos agrupados em **Biblioteca**, **Inteligência** e **Conta**; preserva rótulos e callbacks legados. |
| `01-09` | Início | `lib/main.dart`, `horizonte_bottom_nav_bar.dart`, `horizonte_header.dart`, `inbox_tab_screen.dart` | `REVIEW` | `Diário` abre como aba inicial (`index 2`), `IndexedStack` preserva estado/rolagem, `Órbita` ligada em `Hoje` e `Caixa`. |
| `01-10` | Atalhos | `lib/ui/main_screen/widgets/radial_menu.dart` | `REVIEW` | Respeita `MediaQuery.disableAnimationsOf` no waveform e evita índice inválido quando lista de atalhos está vazia. |
| `01-11` | Voz offline | `lib/ui/main_screen/widgets/speech_model_download_sheet.dart` | `REVIEW` | Superfície Horizonte (`sheetBackground`, raio `28`), botão pill `copperSoft`, progresso real/cancelar/retry preservados. |
| `01-12` | Boas-vindas | `lib/ui/user_setup/widgets/user_setup_screen.dart` | `REVIEW` | Paisagem Horizonte, título serifado, CTA `Continuar` em fluxo **local-first sem IA obrigatória** (`skipAiSetup: true`) + dica local. |
