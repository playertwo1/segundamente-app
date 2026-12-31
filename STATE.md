# STATE — ponto de retomada

**31/12/2026 · Resumos do Assistente Ativo no horário (F14-01, D-109).** Os resumos da manhã e da tarde dependiam de uma checagem por hora, que o Android também segura com o app sem uso. O alarme da mensagem diária virou um componente comum (`TaskAlarm`) e acorda os dois. Mudar horário, desligar ou silenciar refaz o alarme. Testes locais das áreas do assistente ativo e da mensagem diária: 281 passaram; o único que falhou, por falta do canal nativo no teste, foi ajustado e o arquivo passou (8/8). APK do commit `56238aee` (SHA-256 `cc72083c…ce15`) instalado no S25 por cima; os dois alarmes ficaram armados para 01/01 às 09:00. Entrega: `NOT_RUN`.

**31/12/2026 · Textos cortados com letra grande (F5V-05).** Os testes de tela existentes foram rodados com letra a 200%, fontes reais e tela de 360×800. O quadro Antes/Depois tinha altura fixa e cortava texto longo até com letra normal (histórico do relatório, correções, memória e restauração); agora acompanha o texto. Mais 11 telas foram ajustadas. Resta um estouro de 46 px na edição do modelo. Testes locais das telas alteradas, com letra normal: 478 passaram e 9 falharam por um erro na janela de restaurar backup; corrigido, os três arquivos passaram (14/14). `dart analyze` nos 18 arquivos: sem apontamentos. S25: `NOT_RUN`. **Retomada:** [HANDOFF.md](HANDOFF.md).

**31/12/2026 · Conferência no S25 fecha a F20 e acha três defeitos.** APK `global` 1.0.40+176 do commit `e6c9738a`, assinado (`216c29ff…ee05f`), SHA-256 `f9d13864…b4eb`, instalado por cima, dados preservados. (1) "Cria uma tarefa" falhava sempre: as três ferramentas de tarefa da IA recebiam os campos fora de ordem. Corrigido; no S25, uma proposta, gravada só após confirmar. (2) Avisos com botão (Desfazer, Tentar de novo) não saíam da tela e cobriam a barra de navegação; corrigido em seis lugares e conferido no S25. (3) A mensagem diária das 9h só saiu às 16:27, ao abrir o app; um alarme do sistema passa a acordá-la (D-109). Alarme armado para 01/01 às 09:00; a entrega em si está `NOT_RUN`. F20-07 DONE; F21-06 em REVIEW; F5V-05 parcial. Testes locais: 88, 118 e 44 passaram nas áreas alteradas. Próxima ação: em 01/01, não abrir o app antes das 9h e ver se a mensagem chega (F14-09, F19-05).

**31/12/2026 · Vozes mais fortes na conversa coletiva (F21-06, D-108).** Com o tom novo ligado, cada persona do piloto segue as próprias regras de tamanho, forma e final também em grupo, nas réplicas e na recuperação de fala. Perigo físico virou assunto grave: sem piada nem desafio. Amostra sintética com `claude-haiku-5-5`, lida pelo agente: respostas do Provocador que brincavam com perigo caíram de 6/18 para 0/18; "o argumento mais forte é" no Advogado, de 3/9 para 1/9. Os 54 prompts comparados com o tom desligado ficaram idênticos; prompt coletivo +8,2%. Testes: 64 passaram. S25: conversa coletiva **PASS** com ressalva, nas duas ordens, com a chave ligada e desligada; faltam Parar, comentário, "Testar aviso" e offline ([roteiro](docs/testes/F21-vozes-das-personas-s25.md)). APK `global` 1.0.40+176 do commit `10882763`, assinado (`216c29ff…ee05f`), SHA-256 `f498eb05…4cfb`. Tag e release: `NOT_RUN`. Ressalva: o Advogado ainda sugere solução às vezes. [Detalhes](docs/reviews/F21.md).

**31/12/2026 · 1.0.40+176 no S25 e F21-06 parcial.** APK `global` gerado da `main` (`e2c6e3ed`), assinado (`216c29ff…ee05f`), SHA-256 `63597bcd…0708`, instalado por cima da 1.0.39 sem perder dados. Com o tom novo ligado por padrão, as cinco personas passaram no chat privado; na conversa coletiva as vozes saem mais fracas (Advogado com piada, Escuta com clichê). Falta o resto do [roteiro](docs/testes/F21-vozes-das-personas-s25.md). Tag e release 1.0.40: `NOT_RUN`. **Ambiente:** o build falha com `AccessDeniedException` quando pastas de `build/` ficam somente leitura; contorno: `attrib -R build\* /S /D`. Causa provável, não provada: backup do Google Drive sobre `projetos`.

**31/12/2026 · Prova cega das vozes: CP1 aprovado pelo dono com 22/30 (F21-05, D-106).** A meta de 24/30 não foi atingida; o dono dispensou a rodada 3. O dono avaliou 30 falas do piloto com frases novas: 22/30 (meta 24/30; rodada 1: 13/30). `amigo_bar` 6/6, `escuta_atenta` 5/6 e `calmo_crise` 5/6 passaram; `advogado_diabo` e `provocador_criativo` ficaram em 3/6 (meta 4/6). Utilidade 30/30, nenhum erro grave, tokens de entrada +1,23%. As duas foram reescritas depois da prova e não têm nova avaliação cega (`NOT_RUN`); controles 10/10 adequados na leitura do agente. A chave passa a vir **ligada por padrão** (D-107). Próxima ação: F21-06 no S25, com um APK desta versão. [Resultado](docs/reviews/F21.md). Testes: 180 de personas e vozes (8 + 52 + 116 + 4) e `test_avaliar_f21.py` 15/15 passaram. Suíte completa, `flutter analyze` (travou localmente e foi encerrado) e S25 para a branch `feat/f21-regra-comum-rodada-2`: `NOT_RUN`.

**31/12/2026 · Prova cega das vozes: CP1 reprovado (F21-05, rodada 1).** O dono avaliou 60 falas do `claude-haiku-5-5`. Identificação: piloto 13/30 (meta 24/30), atual 8/30. Só `calmo_crise` passou da meta por voz (5/6). Utilidade 30/30 nas duas versões, nenhum erro grave e tokens de entrada -2,85%. Chave do piloto continua desligada; F21-06 e F21-07 seguem `BLOCKED`. Próxima ação: ajustar a regra comum e repetir a prova. [Resultado](docs/reviews/F21.md). O coletor passou a refazer saída técnica no lugar da fala (`test_avaliar_f21.py`: 14/14). APK `global` 1.0.40+176 gerado e assinado (`216c29ff…ee05f`) a partir da `main`; instalação no S25, tag e release: `NOT_RUN`.

**31/12/2026 · CI da `main` corrigido.** O `flutter analyze` parava em três apontamentos antigos e havia três testes falhando desde antes da PR #147. Corrigidos: cores do `MetricCard` (verde e roxo; o laranja e o azul antigos também voltaram, a pedido do dono) e a Central de ações vazia, que ficava invisível com movimento reduzido. `flutter analyze`: nenhum apontamento; `test/ui/core`, `test/ui/main_screen` e o teste de vozes da F21 passaram. S25 `NOT_RUN`.

**31/12/2026 · Horizonte vivo implementado (D-105, F5V em IN_PROGRESS, PR #147).** Conversa geral, Conversas, Insights, menu, Personas, Agenda, Configurações, Memória, Conhecimento, Hoje, Foco, Caixa, Capturar, Tarefas, Diário e Registro seguem o [DESIGN.md](DESIGN.md). Movimento do contrato e texto de no mínimo 13sp nas telas. `flutter test --no-pub` em 538 arquivos (três partes): 3.720 passaram, 7 falharam e 2 foram pulados (já eram). Três das falhas vinham do aumento para 13sp, foram corrigidas e passaram ao rodar de novo os três arquivos. As outras quatro já falham na `main`: duas de cor do `MetricCard`, "empty state fades in" da Central de ações e a de permissão de arquivo do `json_sync_state_store` (o ambiente roda como root). `flutter analyze`: nenhum erro; restam 2 avisos antigos em `action_center_sheet.dart`. Paridade de traduções, cores, formatação e `pr_policy_check` sem rejeição. S25, TalkBack, 120 Hz e build Android: `NOT_RUN`.

**29/12/2026 · Vozes distintas das personas (D-103, F21-01 a F21-04 DONE na branch `feat/f21-vozes-personas`).** Rastreamento nos 4 canais identificou os gargalos que empurravam todas as personas para tom animado/bajulatório (`conversation_voice.dart`, regra 3/4 de comentários em `prompts.dart` e regra de reação coletiva em `character_conversation_skill.dart`). Implementado `VoiceComposer` puro e reversível desligado por padrão (`persona_voice_pilot_enabled`, local do aparelho fora de backup/sync), interruptor nas Configurações (`PersonaVoicePilotSetting` + busca `settings.persona_voice_pilot` PT/EN), `pilotPersonaVoiceRules`, sobreposição em memória dos 5 perfis piloto calibrados (D3 sincericida + sobriedade em assunto grave + nomes reais D4 + proteção exata a campos/seções `AGENTS.md` editados pelo dono), complementaridade na conversa coletiva F20/D-102, coletor `tools/f21_voz/rodar_f21.py`, avaliador cego `tools/f21_voz/avaliar_f21.py` e roteiro físico [F21-vozes-das-personas-s25.md](docs/testes/F21-vozes-das-personas-s25.md). **Auditoria externa independente (Codex `gpt-6-luna`, só leitura, 4 rodadas):** `F21-01`, `F21-02`, `F21-03`, `F21-04` e Interruptor/Coletor **APROVADAS** ([F21.md](docs/reviews/F21.md)). Commits: `4166f56e`, `d389a66a`, `54402ec0`, `df09750c`, `c75a14ca`, `59fe13d9`, `80a15d99`. **Validações locais:** `flutter test --no-pub` passou em **85/85** testes na base, **46/46** após `c75a14ca` (incluindo `settings_search_service_test` com 30 itens e `persona_voice_pilot_setting_test`), **35/35** após `59fe13d9` e **9/9** (`voice_composer_test` + `f21_voice_characterization_test`) em `80a15d99`; `python -m unittest discover -s tests -p "test_*.py"` **87/87** aprovados; `check_arb_key_parity.py` OK (`1 locales`); `check_hardcoded_colors.py` OK (`0 violations; 0 literals`). Custo nos 60 prompts exportados (`build/f21/prompts.json`): média `8.792,4` → `8.347,2` caracteres (**-5,1%**, meta ≤ +25%), 0 chamadas extras. **Pendentes (`NOT_RUN`):** coleta com modelo real + avaliação humana de `cego.csv` pelo dono (`F21-05` / `CP1`), validação física no Galaxy S25 Ultra (`F21-06`) e `flutter analyze` global (CI). `F21-07` segue `BLOCKED` até aprovação de `CP1` + S25.

**29/12/2026 · Chat principal (D-102, F20 em REVIEW).** Na 1.0.39+175, o S25 mostrou uma persona e dois comprovantes extensos. O log do processo não identificava os convites. Dois testes sintéticos reproduziram a seleção de uma única voz sem assunto reconhecido e a falta de recuperação quando só uma de duas convidadas falava. A abertura agora pede duas vozes disponíveis e recupera as ausentes em até uma chamada sem ferramentas. O atalho de outra perspectiva usa acesso somente de leitura. Cartão e documento ocupam uma faixa recolhível com altura mínima de 48 dp e animações distintas para criação e atualização. A redução de movimento pula as transições.

**Verificações locais.** `flutter test --no-pub -r expanded` passou em 166/166 nas suítes discussion_policy, character_conversation_skill, chat_service, agent_chat_dialog, agent_chat_dialog_discussion, persona_discussion_service, persona_reply_segments e chat_saved_results. `dart analyze` nos dez arquivos Dart alterados retornou `No issues found!`. `dart format --output=none --set-exit-if-changed` (10 arquivos), `python scripts/check_hardcoded_colors.py`, `python scripts/check_arb_key_parity.py` e `git diff --check` passaram. Suíte completa e análise global NOT_RUN.

**28/12/2026 · Diálogo entre personas (D-100, REVIEW).** Implementação em `8af54040`. O subagente registrou 74 testes aprovados com `flutter test --no-pub -r expanded` nas suítes persona_reply_segments, character_conversation_skill, chat_service, character_service_default_seed, character_news_search e character_agent. Após corrigir a ordem das falas, os 11 testes de character_conversation_skill passaram novamente. A busca bloqueia números pessoais formatados e prioriza as cinco manchetes distintas mais recentes. No S25, verificar duas chamadas nominais, reação ao assunto, recarga da conversa e busca com o modelo real (NOT_RUN).

**28/12/2026 · Pesquisa das personas (F19, REVIEW).** SearchNews disponível em conversas privadas e no chat principal com persona. Google Notícias via RSS, sem chave, limitado a manchetes. A decisão de consultar depende do modelo. `flutter test --no-pub -r expanded` em character_news_search_test, character_conversation_skill_test, character_agent_test e character_conversation_pipeline_test passou (18/18), incluindo SearchNews → Speak e saudação sem consulta com modelo e HTTP simulados. Sonda Dart com CharacterNewsSearch retornou notícias de 28/12 para NASA e Brasil futebol. Próxima validação no S25 (NOT_RUN, sem aparelho conectado) é observar SearchNews antes de Speak em pergunta atual, conferir fonte e data e comparar com uma saudação sem busca.

**20/12/2026 · Horizonte** — 15 artes substituídas sem mudar caminhos. [Plano e prompt V3](docs/v3/agy.md). Flutter test --no-pub via snapshot do SDK em character_service_default_seed_test, persona_avatar_button_test, avatar_widgets_test e persona_avatar_viewmodel_test passou com 30 testes. python docs/v3/verificar.py conferiu 115 entradas e 230 PNGs. Próximo passo visual é conferir recortes no S25 (NOT_RUN). Sem alteração de estado das fases.

**Atualizado:** 2026-12-28 · **MVP:** pronto (portão da F5 fechado em 2026-11-05, `docs/reviews/F5.md`: AUDIT RESULT: PASS) · **Última release:** 1.0.38 (2026-12-29, [notas](docs/releases/v1.0.38.md)) · **Fase ativa:** F19 — Conversa natural (`REVIEW`); F14 — Assistente ativo (`REVIEW`, `D-074`, falta S25); F12 — Sync com o Lumen (`IN_PROGRESS`, `D-066`)

**20/12/2026 · Personas (QA consolidado F14 + Release 1.0.29)** — Implementação local de `F14-05` a `F14-08` em `REVIEW`; `F14-04` (diagnóstico físico) e `F14-09` seguem `NOT_RUN` (Galaxy S25 Ultra desconectado, apenas emuladores disponíveis). Validações no checkout compartilhado: `flutter analyze --no-pub` (código 0, `No issues found!`), suíte F14 em 13 arquivos sem duplicação (`flutter test --no-pub`, código 0, `+130: All tests passed!`), `git diff --check` (código 0), `python scripts/check_arb_key_parity.py` (código 0, `ARB key parity OK across 1 locales.`) e build release `1.0.29+165` (`segundamente_global_1.0.29_165.apk`, `130082619` bytes, SHA-256 `6d59fe4dc3962c70528d3eff78023bc36919a1ea6c182e8e440d06dd55cfb00b`, notas em [docs/releases/v1.0.29.md](docs/releases/v1.0.29.md)). Próxima ação: executar `F14-04` e `F14-09` no S25 conforme [docs/testes/F14-personas-s25.md](docs/testes/F14-personas-s25.md).

Este arquivo guarda só o estado atual, a próxima ação e as evidências recentes. O estado de cada fase está no [ROADMAP](ROADMAP.md). Evidências antigas ficam em [docs/arquivadas/state/](docs/arquivadas/state/).

**F18 · 15/12/2026.** [Planejamento aprovado](docs/roadmap/F18-assistente-android/README.md) (D-086–D-089). São 12 entregas e 36 fatias. F18-00 `IN_PROGRESS`: [inventário](docs/fases/F18-00-inventario.md) feito e falhas de proteção corrigidas (anexos, restauração, troca e exclusão de conta). F15 e repouso medidos no S25; faltam F14 e tela bloqueada. Correções publicadas na 1.0.28. As demais seguem em BACKLOG. O protótipo HTML usa dados fictícios. Implementação, chat real entre S25 e Lumen, missões e validação física da Órbita seguem NOT_RUN. As prioridades ativas permanecem.

**S25 Ultra · 29/12/2026.** `flutter build apk --flavor global --release --no-pub --build-name=1.0.39-f20 --build-number=175` passou. APK local, SHA-256 `d9eb757074de0baf7fdc7db09437b3bcdac3a914949c82b60b04510db1916257`. Assinatura conferida com `apksigner verify --print-certs` e instalação por Wi-Fi com `adb install -r` sobre a 1.0.39 confirmada. No chat principal, uma mensagem fictícia sem nomes recebeu Amigo de bar e Escuta atenta no mesmo turno. A segunda retomou um detalhe da primeira. Mesmas falas, ordem e autores após fechar e reabrir. O cartão de teste permaneceu no diário. Um comprovante anterior com dois resultados abriu e recolheu, com dois links e sem marcador interno. Nenhum erro fatal, falha de persistência de persona ou estouro de layout encontrado no log disponível. Não foi possível distinguir geração inicial de recuperação pelo log.

## Fases em andamento

- **F21 — Vozes distintas das personas:** `IN_PROGRESS` (D-103). `F21-01` a `F21-04` + Interruptor/Coletor **DONE** na branch `feat/f21-vozes-personas` com auditoria externa aprovada ([F21.md](docs/reviews/F21.md), chave ligada por padrão desde a D-107, -5,1% no tamanho médio de prompt). `F21-05` (`CP1`) **DONE** por decisão do dono com 22/30 (D-106); `F21-06` conferida no S25 e em `REVIEW`; `F21-07` segue `BLOCKED`.
- **F20 — Conversa coletiva:** `DONE` em 2026-12-31 (D-101 e D-102), com os 14 passos no S25.
- **F14 — Assistente ativo:** `REVIEW` (D-074). F14-01 a F14-03 com código e testes no celular; S25 `NOT_RUN`. Calendar (F13-04) e Lumen (F12-06) entram depois.
- **F19 — Conversa natural:** `REVIEW`. O dono mandou fechar com os comentários empatados (D-094). [Só a F19-05](docs/roadmap/F19-conversa-natural.md) espera o S25. Auditoria: [F19.md](docs/reviews/F19.md).
- **F15 — Widget e atalhos:** F15-02 a F15-08 com código na `main`. Bolha da versão pública em `REVIEW` (D-078). Widgets médio e grande e painel rápido conferidos no S25 em 2026-12-23; itens restantes no arquivo da fase.
- **F12 — Sync com o Lumen:** `IN_PROGRESS` (D-066). F12-02 a F12-05 DONE; F12-06 com código completo e ligado nos dois apps, falta S25 + notebook; F12-07 IN_PROGRESS (celular coberto por teste; falta S25 com o Lumen).

## Próxima ação

- **Release 1.0.40+176:** gerar e assinar o APK `global` no computador do dono, a partir da `main`, e então criar a tag. [Notas](docs/releases/v1.0.40.md).
- **F5V-05:** instalar a versão da PR #147 no S25 e conferir cada tela com texto ampliado, TalkBack, movimento reduzido e fluidez a 120 Hz.
- **F20-07:** completar o [roteiro no S25](docs/testes/F20-conversa-coletiva-s25.md), incluindo continuidade curta, atalho de outra perspectiva e interrupção com réplicas habilitadas.
0. **Conferir a mensagem real da persona no S25 (1.0.35 instalada), às 9h de 2026-12-25:** o aviso da persona chegou às 9:33 de 2026-12-24 (previsto 9h), com texto genérico. Corrigido na D-096. Conferir no histórico qual mensagem foi, o tom do texto e o toque; se passar, marcar a F19-05 como DONE e arquivar a F19.
   Depois, conferir o aviso com a mensagem e o retrato, "Planejar para hoje" (continua após fechar o app), "Só esta ocorrência" e a F14-10 (sem aviso de madrugada, no máximo três por dia, tokens antes e depois).
1. **Validar no S25 o Todo e a tela do registro:** confirmar cartão com subtarefas em “Tarefas deste registro”, conferir a lista e Desfazer, verificar o estado das permissões e disparar um lembrete. Conferir também balões, deslizar para responder e citação.
2. **Validar a F14 no S25:** executar a fila autorizada `F14-04` a `F14-09` (roteiro de `F14-04` e `F14-09` em [docs/testes/F14-personas-s25.md](docs/testes/F14-personas-s25.md), S25 `NOT_RUN`) e, na aba Todo, validar o painel do Assistente Ativo (resumo manhã/tarde, tarefas paradas, sugestões das personas pelo `TodoProposalCard`, silêncio).
3. **Validar F15-02 a F15-08 no S25:** chat flutuante pelos atalhos, continuidade da conversa ao alternar entre o app e a bolha, widgets pequeno, médio e grande, painel rápido e **Configurações → Bolha do chat**. Também os pontos R01, R02, R04 e R05 de `docs/reviews/F15.md`. O texto do limite de Falar (R03) aguarda decisão do dono.
4. **F12:** F12-06a a F12-06f DONE e caos automatizado da F12-06g integrado na `main` dos dois apps (D-098; 30/30 testes v1.1 + 43/43 v1 no celular; 48/48 `tasks::sync` no Lumen). F12-06h ligou os quatro tipos nos dois apps e passou por auditoria independente. Falta só o checkpoint físico no S25 + notebook, que depende de versões novas nos dois aparelhos (`NOT_RUN`: AC-04, T10, T20, AC-02, AC-08). O S25 dev está revogado: parear de novo antes da sessão física e conferir o rótulo "sem conexão" com o modo avião. Abertos no Lumen: QR maior e edição de horário que não salva.
5. **Conferir no S25:** confirmar no `logcat` que o erro de cold start do `FlutterSecureStorage` (`Could not decrypt key`) não aparece mais após o ajuste de `AndroidOptions` e exclusão do Auto Backup.
6. **Validar F2-11 no S25:** baixar o Whisper turbo, gravar em português e medir qualidade, latência e memória em gravação longa.

## Pendências do dono

- **Melhorias do Memex (2026-11-29):** [plano registrado no backlog](docs/roadmap/melhorias-memex.md). A sequência proposta começa pela proteção de anexos e pela captura offline. Implementação, testes e medições no S25 estão `NOT_RUN`.

- Criar o projeto Google Cloud em produção sem verificação (F13-01, D-055).
- Escolher o visual do Lumen no protótipo (Fase L1 do fork).
- Apagar a `PONTE 6` e a `PONTE 7` no Lumen, e o link `coucou://pair…` do histórico da área de transferência do teclado do S25.

## Ambiente (fora do repositório)

- Flutter 3.47.9 em `C:\Users\notefael\tools\flutter`, único da máquina, no PATH e em `FLUTTER_ROOT`: usar `C:\Users\notefael\tools\flutter\bin\flutter`. Não baixar outro nem apagar; a pasta é travada por ACL (`tools\flutter-trava.ps1`, com `-Destravar` e `-Status`). `flutter config --jdk-dir` aponta para o JDK 17 em `C:\Users\notefael\AppData\Local\Programs\jdk-17` (o Java 25 padrão quebra o Gradle 8.14).
- O Flutter 3.47 reescreve `analysis_options.yaml` e `android/gradle.properties` ao rodar `pub get`, build ou test: reverter com `git checkout` antes de commitar. Usar `flutter pub get --enforce-lockfile`.
- Aparelho de prova: Samsung Galaxy S25 Ultra (Android 17). Keystore de release local em `android/key-global.properties`, fora do git.

## Linha de base de qualidade

- `main` `91feef7e` (2026-11-15, F15 integrada): `flutter test --no-pub --reporter compact` com 1.972 aprovados, 4 ignorados e 0 falhas; `flutter analyze --no-pub` com 170 issues (11 errors, todos em `tools/f610_probe`, sonda fora do app sem `pub get`; os outros 159 são a linha de base).

## Evidências recentes

### F20-01 a F20-06 — Conversa coletiva entre personas (2026-12-29)

No chat principal, quantas personas o assunto pedir falam no mesmo turno. As falas extras, em que uma responde à outra, vêm desligadas por padrão (0, 1, 3 ou 5 nas Configurações).

- **CI:** `ci-main.yml` run `52616644101` em `9be057c2`: Flutter Analyze and Test (3.575 aprovados, 4 ignorados, analyze sem avisos), Android Unit Tests e Python Tests aprovados.
- **Auditoria externa (Grok, só leitura):** F20-02 a F20-06 aprovadas após quatro rodadas e duas confirmações. A F20-01 (casos sintéticos e contagem de tokens) é coberta por testes, sem veredito próprio. Achados, correções e limites em [F20.md](docs/reviews/F20.md).
- **Windows:** três testes de `agent_chat_dialog_error_recovery_test.dart` falham por arquivo em uso (`errno 32`); passam no CI.
- **S25 e modelo real (F20-07):** `NOT_RUN`. [Roteiro](docs/testes/F20-conversa-coletiva-s25.md).

### F12-06h — Ligação final do sync v1.1 nos dois apps (2026-12-28)

Preferências, personas, notas e comentários ligados no app e no Lumen, com a tela "Notas do Lumen" na aba Conhecimento (D-099). Auditoria independente (Gemini, um agente por repositório) conferida achado por achado; os reais foram corrigidos com teste, exceto a recriação de nota apagada no Lumen, que depende de corrida com o disco.

- **Celular:** CI `ci-main.yml` run `52298968548` na branch já com a `main`: Flutter Analyze and Test, Android Unit Tests e Python Tests aprovados. A `main` estava vermelha por um aviso do analyze em `persona_sync_handler_test.dart`, corrigido aqui.
- **Lumen ([PR #895](https://github.com/playertwo1/lumen/pull/895)), local, já com a `main`:** biblioteca Rust com 4.069 testes aprovados e 2 falhas (busca de conversas com limite de tempo e consulta Stripe em paralelo), que passaram isolados; 17 ignorados; 3.038 testes da interface aprovados; `tsc`, lint e formato sem erro.
- **Limite conhecido:** persona ou comentário acima de 64 KiB cifrados não sincroniza; sai da fila com erro registrado, sem prender os demais.
- **S25 + notebook:** `NOT_RUN`. Exige versão nova nos dois aparelhos e novo pareamento.

### F12-06g — Testes de caos v1.1 nos dois apps (2026-12-26)

Parte automatizada da F12-06g integrada na `main` dos dois repositórios, exercitando os quatro tipos novos (`preference`, `persona`, `note` em partes e `note_comment`) junto com `task` sob quedas de rede, HTTP 500/507, replay, entrega fora de ordem, relógio errado (±400 dias), crash antes do `ack` e troca de sala.

- Segunda Mente: `test/data/services/sync_v11_chaos_test.dart`. `flutter test --no-pub` nas 6 suítes v1.1 (`sync_v11_chaos`, `sync_motor_comum`, `preference_sync`, `persona_sync`, `note_sync`, `note_comment_sync`): 30/30 aprovados. `dart format` sem avisos.
- Lumen: `windows/src-tauri/src/tasks/sync_v11_chaos.rs`. `cargo test --lib tasks::sync`: 48/48 aprovados (44 anteriores + 4 de caos).
- S25 e notebook (AC-04, T10, T20, AC-02, AC-08): `NOT_RUN`.

### F12-06f — Comentários das notas e resposta pelo celular (2026-12-25)

Implementado e integrado na `main` dos dois repositórios, sem nenhuma chamada de IA ao receber.

- Segunda Mente: `note_comment_sync_handler.dart` (`sync_note_comments_state.json`, dedup por `id`, órfãos com TTL 30d + `onNoteStored`, cascata `deleteAllForNote`, resposta sempre `author_kind: "user"` com ISO UTC ms) e conversa na `LumenNoteDetailScreen` (fallback para 1º nível em `reply_to_id` ausente, sem cores hardcoded). Testes: 17/17 (`note_sync`, `note_comment_sync`, `lumen_notes_screen`, `sync_motor_comum`), `dart format`, `check_hardcoded_colors.py` e `check_arb_key_parity.py` sem avisos.
- Lumen: `windows/src-tauri/src/tasks/sync_note_comments.rs` (`sync_note_comments_v11.json`, envio só de nota sincronizada, conversão `"character"`→`"persona"` e ms→ISO, rejeição de `"persona"` vinda do celular, tombstones >= 90d, zero chamadas de IA). `cargo test --lib tasks::sync`: 44/44 aprovados.
- S25 e notebook: `NOT_RUN` (validação física na F12-06g).

### F12-06e — Notas do Lumen no celular, só leitura, em partes (2026-12-25)

Implementado e integrado na `main` dos dois repositórios.

- Segunda Mente: `getLumenNotesPath` em `file_system_service.dart` (`LumenNotes/`), `note_sync_handler.dart` (reassembly persistente em partes com SHA-256, expiração 30d e tombstones), suporte a `chunk` em `todo_sync_service.dart` e tela só leitura `lumen_notes_screen.dart` (sem cores hardcoded). Testes: 13/13 (`sync_motor_comum` + `note_sync_handler` + `lumen_notes_screen`) e 43/43 (`todo_sync_service` + `todo_sync_chaos`). `dart format`, `check_hardcoded_colors.py` e `check_arb_key_parity.py` sem avisos.
- Lumen: `windows/src-tauri/src/tasks/sync_notes.rs` (janela 30d, botão de anteriores, chunking <= 45.000B / max 64 partes, tombstone curto) + suporte a múltiplas partes por entidade na outbox em `tasks/sync_v11.rs`. `cargo test --lib tasks::sync`: 40/40 aprovados.
- S25 e notebook: `NOT_RUN` (validação física entra na F12-06g).

### F12-06d — Personas (`persona`, exclusão e primeiro encontro) (2026-12-25)

Implementado em `feat/f12-06d-personas` nos dois repositórios, com celular como fonte da verdade e estado separado.

- Segunda Mente: `persona_sync_handler.dart` (`sync_personas_state.json`) + UUID v4, hooks e respeito a tombstones na semente em `character_service.dart`. `flutter test --no-pub` em `character_service_default_seed_test`, `preference_sync_handler_test` e `persona_sync_handler_test`: 40 aprovados. `dart format`, `check_arb_key_parity.py` e `check_hardcoded_colors.py` sem avisos.
- Lumen (worktree `lumen-personas`): `windows/src-tauri/src/tasks/sync_personas.rs` (`sync_personas_v11.json`), backup pré-sync, recálculo de `identity`/`rules`, proteção de personas sincronizadas/apagadas em `notes/personas.rs` e `notes/mod.rs`, e renomeação `pc-<uuid>` em colisão de ID. `cargo test --lib tasks::sync`: 36 aprovados; `cargo test --lib notes::personas`: 13 aprovados, 1 ignorado (ADB real).
- S25 e notebook: `NOT_RUN` (validação física entra na F12-06g).

### F12-06c — Preferências (`todo.shortcuts` e `comment.settings`) (2026-12-25)

Implementado em `feat/f12-06c-preferencias` nos dois repositórios, com estado separado dos arquivos locais de configuração.

- Segunda Mente: `preference_sync_handler.dart` + `preference_sync_handler_test.dart` (`sync_preferences_state.json`). `flutter test --no-pub` nos 4 arquivos (`todo_sync_service_test`, `todo_sync_chaos_test`, `sync_motor_comum_test`, `preference_sync_handler_test`): 56 aprovados (49 existentes sem alteração + 7 novos). `dart format`, `check_arb_key_parity.py` e `check_hardcoded_colors.py` sem avisos.
- Lumen (worktree `lumen-preferencias`): `windows/src-tauri/src/tasks/sync_preferences.rs` (`sync_preferences_v11.json`) + suporte em `tasks/sync_v11.rs`. `cargo test --lib tasks::sync`: 31 aprovados, 0 falhas (26 existentes sem alteração + 5 novos).
- S25 e notebook: `NOT_RUN` (validação física entra na F12-06g).

### F12-06b — Motor comum de sync v1.1 (2026-12-25)

Implementado em `feat/f12-06b-motor-comum` nos dois repositórios (sem ligar tipos novos por padrão; apenas `task` ativo).

- Segunda Mente: `sync_entity_router.dart` e `sync_v11_state_store.dart` (`sync_v11_state.json` separado de `todo-sync-v1.json`) + integração em `todo_sync_service.dart`. `flutter test --no-pub` nos 3 arquivos (`todo_sync_service_test`, `todo_sync_chaos_test`, `sync_motor_comum_test`): 49 aprovados (43 existentes sem alteração + 6 novos). `dart format`, `check_arb_key_parity.py` e `check_hardcoded_colors.py` sem avisos.
- Lumen (worktree `lumen-motor-comum`): `windows/src-tauri/src/tasks/sync_v11.rs` (`sync_v11.json` separado de `sync.json`) + hooks em `tasks/sync.rs`. `cargo test --lib tasks::sync`: 26 aprovados, 0 falhas, 0 warnings (20 existentes sem alteração + 6 novos).
- S25 e notebook: `NOT_RUN` (motor pronto para F12-06c; tarefas seguem inalteradas).

### F12-06a — Contrato de sync v1.1 integrado (2026-12-25)

Contrato v1.1 (§9 de `docs/lumen/CONTRATO-SYNC.md`) aceito pelo dono (D-098) e integrado na `main` da Segunda Mente e do Lumen.

- Segunda Mente: `CI Main` verde na branch `feat/f12-06a-contrato-v11` (run `51682442503`), 47 testes do contrato aprovados e análise sem avisos.
- Lumen: 14 exemplos do contrato validados em Rust (`sync_contract`), suíte e clippy sem erros.
- S25 e notebook: `NOT_RUN` (camada de formato ainda sem ligação com o sync).

### Release 1.0.35 (2026-12-24)

Corrige as três falhas do teste da 1.0.34 no S25 e uma perda de conflito no sync, achada pela F12-07.

- S25, 1.0.35 por cima da 1.0.34: processo encerrado (`am kill`) e reaberto pelo ícone e pelo aviso, sem `FATAL EXCEPTION` → PASS. Hora digitada 06:28 e 19:05 gravadas iguais → PASS. Lembrete das 19:05 chegou às 19:05 com o app encerrado e abriu a entrada de texto → PASS. Dias lado a lado → PASS. Lembrete devolvido a 21:00 desligado.
- Emulador (o já aberto): duas voltas após `am kill`, sem erro.
- `todo_sync_chaos_test.dart`: rede caindo antes e depois da resposta, erro 500, mensagem repetida, relógio errado em 400 dias e 10 sequências aleatórias entre dois aparelhos simulados. Com `todo_sync_service_test.dart`: 43 aprovados. Falhava antes da correção: a metade do outro aparelho da mesma mesclagem apagava o conflito de texto.
- A ordem de criação do motor tem checagem em `tests/`, que falha sem a correção. O teste instrumentado não roda no emulador (debug ARM traduzido dá ANR) e não foi mantido.
- `NOT_RUN`: F12-07 com o S25 e o Lumen reais; mensagem real de persona no aviso.

### Release 1.0.34 (2026-12-24)

PR #121 (lembrete do diário, exportação, tela de backup) mais a correção do fuso do lembrete. S25: testada, com falhas (abaixo).

- O lembrete usava `tz.local`, que é UTC no app: 21h tocaria às 18h. Agora usa `todoTimeZone`, com teste novo.
- `flutter test --no-pub -j 6` nos seis arquivos de lembrete, backup, exportação e busca de ajustes: 58 aprovados.
- Emulador (GMT): 1.0.34 por cima da 1.0.33 manteve o perfil; lembrete das 21h agendou sete alarmes às 00:00 GMT, com janela de 1 h do Android. Chegada do aviso e toque: `NOT_RUN`.
- S25 (24/12, 18h23): 1.0.34 por cima da 1.0.31, dados mantidos → PASS. Lembrete das 18:28 chegou 18:28:06 com o app em segundo plano, e o das 18:32 chegou até 18:32:50 com o processo encerrado → PASS. Toque com o app vivo abriu a entrada de texto → PASS. Aviso de teste da persona com retrato, e o toque abriu a conversa dela → PASS.
- **FAIL, prioridade:** com o processo encerrado em segundo plano (`am kill`), voltar ao app fecha com `IllegalStateException: cached FlutterEngine did not exist`, pelo aviso ou pelo ícone. Existe desde a F15-02 (`d787e85d`): o `super.onCreate` restaura o fragmento antes de `SharedFlutterEngine.ensure`. A segunda abertura funciona. Corrigir em `MainActivity` e `FloatingChatActivity`.
- **FAIL:** com o Android em 12 h e o app em português, digitar a hora no seletor recusa 13 a 23 e soma 12 às demais quando o horário atual é da tarde (06 virou 18). Afeta os quatro `showTimePicker` do app.
- **Visual:** na tela do lembrete, os dias da semana ocupam uma linha inteira cada.
- `NOT_RUN` no S25: conteúdo de uma mensagem real de persona no aviso, exportação e backup.

### Junção com a 1.0.32 e release 1.0.33 (2026-12-24)

Branch das personas unida à `main` (PDF, mapa, estatísticas). S25: `NOT_RUN`.

- No ritmo das personas valem a D-093 e a D-095; as métricas e as exclusões de tarefas adiadas ou dispensadas, vindas da `main`, foram mantidas. A recuperação de avisos ficou com uma só implementação.
- `flutter analyze --no-pub`: `No issues found!`.
- `flutter test --no-pub -j 8` no Windows: 3.273 aprovados, 2 ignorados, 14 falhas. Doze já eram conhecidas nesta máquina. Das outras, o teste do player foi ajustado e passou; `journal_map_service_test` passa de 500 ms na máquina ocupada (889 ms isolado), sem mudança no código do mapa.
- CI no Linux: das falhas do Windows só quatro se repetiram, todas de testes de voz desatualizados (prévia do modelo de voz e microfone falso que fechava sozinho). Corrigidas nos testes. Restam no Windows as de caminho com `\` e de arquivo em uso.

### Motor das personas e aviso com a mensagem (2026-12-24)

F14-10 (D-095) e D-096 no código. S25 e economia real de tokens: `NOT_RUN`.

- `flutter test --no-pub -r failures-only`, sobre a D-095: 3.150 aprovados, 2 ignorados, 15 falhas. Doze já eram conhecidas. `character_conversation_pipeline_test` caía no silêncio e esperava o intervalo antigo: ajustado, PASS. `super_agent_child_test` passou isolado. `file_lock_test` falhou de novo isolado: no Windows a trava não era apagada enquanto outro isolate a lia; corrigido, PASS.
- D-096: testes de aviso, mensagem diária, iniciativa, recuperação e métricas aprovados. A suíte completa não foi repetida depois dela.
- `flutter analyze --no-pub`: `No issues found!` (antes do ajuste em `file_lock.dart`, analisado à parte sem problemas).

### Correções da revisão geral (2026-12-23)

D1 a D4, B1 e B2 de [2026-12-23-revisao-geral.md](docs/reviews/2026-12-23-revisao-geral.md) corrigidos em `8db5948a`, `6af033f0`, `b6f57a84` e `be8ee5e5`.

- `flutter analyze --no-pub`: `No issues found!` (antes de um último ajuste, só em arquivo de teste).
- `flutter test --no-pub`: suíte rodada em partes; os testes novos passaram. Restam falhas já conhecidas do ambiente Windows (`pkm_single_pass_search_test`, `agent_chat_dialog_error_recovery_test`, ditado em `agent_chat_dialog_test`, `settings_page_test`, `skills_management_page_test`). A de `backup_service_test` (`fresh-install null-user`) também ocorre no código anterior. `agent_tool_error_result_test` e `media_library_cache_regression_test` falharam com a máquina carregada e passaram duas vezes isolados. `character_initiative_background_worker_test` falhou uma vez e passou na repetição.
- S25: `NOT_RUN`.

### F14, F15 e silêncio no S25 (2026-12-23)

APK release local com `a8b41d47`, instalado por cima. Dados de teste, widgets e painel rápido removidos ou restaurados no fim.

| Item | Resultado |
|---|---|
| Widget médio: Anotar e Guardar | PASS |
| Widget grande: concluir pelo círculo e atualizar a lista | PASS |
| Painel rápido: "Conversar" sobre outro app | PASS; com tela bloqueada, `NOT_RUN` |
| Botão "Registrar" cobria "Adicionar tarefa" na aba Tarefas | corrigido em `a8b41d47`, PASS |
| Silêncio de 00:00 a 08:00 | ligado |
| App fora dos recentes | 7 trabalhos continuam agendados |
| Parada forçada | 0 trabalhos; voltam ao abrir o app |
| Reinício às 19:04 | após o desbloqueio e sem abrir o app, os 7 trabalhos voltaram, com o das 9h (PASS); entrega `NOT_RUN` |

Testes: `flutter analyze` sem problemas. Suíte em duas partes: 1.786 e 1.299 aprovados, com 5 e 8 falhas. Uma era o teste do silêncio às 21h, já corrigido; as outras 12 já eram conhecidas ou do ambiente Windows, sem relação com a F19 (lista em [F19.md](docs/reviews/F19.md)).

### F19 no S25: três correções conferidas (2026-12-23)

APK release do commit `7b942199`, instalado por cima (mesma assinatura, dados mantidos).

| Fluxo | Antes | Depois |
|---|---|---|
| Aba Tarefas em abertura a frio | erro em 3 de 3 | sem erro em 3 de 3 (PASS) |
| Curador chamado pelo nome | só dizia que não achou nota | responde com opinião e razão (PASS); ainda termina citando que não há material guardado |
| Balões da conversa direta | todos juntos | um a um, 6,0 / 7,8 / 9,6 s, em vídeo (PASS) |
| “Testar aviso” da mensagem diária | — | publicado, texto neutro (PASS) |
| Comentário em registro novo | — | tom natural (PASS); as duas personas supuseram um detalhe que o registro não dizia |
| “Mudanças recentes” sem a nota apagada | — | PASS |
| Registro excluído pelo chat some da linha do tempo | ficava até a lista atualizar | corrigido em `61295304`, 170 testes da área passaram; S25 `NOT_RUN` (aparelho desconectou antes de instalar) |

- **A investigar:** em uma pergunta com “não registre”, a central ainda acionou o trabalhador de cartão, que não gravou nada. A tela mostrou 983.891 tokens e cache de 0%; não foi medido se é o total do turno ou da sessão.

### F19-09: 1ª prova reprovada e 2ª redação (2026-12-23)

- Prova `30775cc2`: o dono preferiu a versão nova em 12 de 30 pares (40%; meta 70%). Ficou seca em conquista, ideia, opinião e conversa direta.
- Prova `caf6b85e`, com a 2ª redação: 20 de 30 pares (66,7%), um a menos que a meta. Chat principal 12 de 13; conversa direta 5 de 8; comentários em registros 1 de 5.
- Comentários refeitos a pedido do dono e silêncio do Assistente Ativo a partir de 00:00 (D-093). Testes de agentes, Todo e Assistente Ativo com `flutter test --no-pub`: `+400: All tests passed!`.
- 2ª redação medida com `claude-haiku-5-5`, 60/60 respostas: 179 caracteres por fala (era 139; base 236), bastidor 3, persona repete a central em 20%. [Comparação](docs/medicoes/f19/README.md).
- `flutter test --no-pub` em `character_conversation_skill_test` e `conversation_voice_test`: `+10: All tests passed!`. A suíte completa não foi repetida depois da 2ª redação.
- S25 com o APK da 2ª redação: atualização por cima e pergunta sobre prazo → PASS. Com `@Advogado do diabo`, outra persona falou junto, e em "Curador, …" a resposta central respondeu no lugar dele → FAIL. Corrigido: o app corta a fala de persona não convidada e o prompt afirma quando a persona foi chamada. Conferência da correção no S25: `NOT_RUN`.
- Testes da correção (prompt, segmentos, chat e seleção de persona): 227 passaram e 4 falharam, as mesmas já conhecidas de `agent_chat_dialog_error_recovery_test` (3) e do ditado. `test/agent` e `test/domain` antes dela: 610 passaram e 2 falharam (silêncio 22:00 × 21:00 e pasta temporária no Windows).

### F19-07, F19-08, remoção da F17 e suíte completa (2026-12-23)

- **F19:** D-091 (3 a 6 frases como sugestão), regra que acompanha o jeito de escrever do dono, balões um a um e página da prova às cegas. [Medição](docs/medicoes/f19/README.md).
- **F17:** removida do app e do roadmap (D-092). As chaves da placa são apagadas uma vez na abertura.
- `dart analyze lib test` → `No issues found!`. `python scripts/check_arb_key_parity.py` → OK. `python -m unittest tests.tools.test_prova_cega tests.tools.test_contar_vicios` → 21 testes OK.
- `flutter test --no-pub` em três partes → 2.950 passaram, 2 pulados, 17 falharam:
  - 7 repetem na `main` (291fe9e0): três da recuperação de erro do chat, três de `pkm_single_pass_search_test` e um de Skills, os quatro últimos por `\` no caminho do Windows.
  - 5 vêm do Horizonte (`96ef0633`): três do modelo de fala em `settings_page_test`, um do ditado em `agent_chat_dialog_test` e o do silêncio em `active_assistant_settings_test`, que espera 22:00 e o app usa 21:00. Não corrigidos.
  - 4 falharam ao apagar pasta temporária no Windows (backup, persona, relatório e SuperAgent).
  - 1 em `backup_restore_workspace_reset_test`: o backup listou um `AGENTS.md.tmp` que sumiu antes da leitura. Não se repetiu. É uma corrida possível também no app, sem correção ainda.
- APK release `127950908` bytes, mesma assinatura, sem `esp32` no manifest. `flutter build apk --release` **sem** `--no-pub`: com ele, um plugin só de desenvolvimento entra no registro e o build quebra.
- S25, com o APK anterior: atualização por cima, conversa principal e direta, comentários nos registros e chamada pelo nome sem `@` → PASS. Com o APK final: `NOT_RUN` (aparelho desconectado).

### F19-03 a F19-06: voz por superfície (2026-12-23)

- Testes das áreas com `flutter test --no-pub`: `+160: All tests passed!`. Medição com `claude-haiku-5-5`, 60/60: bastidor 16 → 2, oferta padrão 16 → 5, tamanho médio 236 → 130 caracteres. [Comparação](docs/medicoes/f19/README.md).
- A migração do seed 7 só troca texto padrão nunca editado e preserva ativo, principal, avatar e fundo.

### F19-02: regras de voz num lugar só (2026-12-23)

- Bloco único nos seis prompts, em PT e EN. Testes das áreas (prompts, chat e mensagem diária) com `flutter test --no-pub`: `+102: All tests passed!`. `dart analyze` em `lib/agent`, `lib/domain/use_cases` e `test/agent`: sem problemas.
- Medição com `claude-haiku-5-5`, 60/60 respostas: bastidor 16 → 5, oferta padrão 16 → 10, "vale + verbo" 11 → 6. [Comparação](docs/medicoes/f19/README.md).
- Quatro testes de tela já falhavam em `96ef0633`, sem relação com a F19: três em `agent_chat_dialog_error_recovery_test.dart` e o do ditado (F15-02) em `agent_chat_dialog_test.dart`.
- `NOT_RUN`: suíte Flutter completa e S25.

### F19-01: linha de base da voz (2026-12-23)

- 30 situações sintéticas × 2 rodadas com `claude-haiku-5-5`: 60/60 respostas, sem dado pessoal (busca por nome, apelido e `@`: 0). [Resultado e limites](docs/medicoes/f19/README.md).
- `flutter test --no-pub tools/f19_voz/exportar_prompts_test.dart`: `+1: All tests passed!`. `python -m unittest discover -s tests -p "test_*.py"`: suíte Python inteira OK, com 6 testes novos do contador.
- Nenhum código do app mudou. `NOT_RUN`: modelo usado pelo dono no app, chamada extra da D-090 e S25.

### F18-00: F15 no S25 e microfone preso (2026-12-16)

- **Defeito de privacidade, também na 1.0.27 publicada:** fechar a conversa durante o "Falar" deixava a gravação aberta. Corrigido em `e8adab98`; no S25 ela para em até 2 s por voltar, Fechar e Início.
- `a840e8e0`: teclado ao abrir, cabeçalho visível, voltar recolhe a bolha e a bolha volta após "Abrir no app".
- Testes do chat e da folha: 106 aprovados; os dois novos falham sem a correção. Suíte completa em `a840e8e0`: 2.624 aprovados, 2 ignorados, 6 falhas (5 de ambiente e 1 intermitente); em `e8adab98`: 2.627 aprovados, 2 ignorados e só as 5 falhas de ambiente.
- Release 1.0.28+164 ([notas](docs/releases/v1.0.28.md)). Tabela do S25 e achados no [inventário](docs/fases/F18-00-inventario.md).

### F18-00: troca de conta (2026-12-15)

- **Antes (reproduzido com dados sintéticos):** ao trocar de conta com uma tarefa em curso, ela gravava no banco da conta nova e rodava de novo na volta.
- **Depois:** a troca espera a tarefa e fecha o banco antes; se passar de 30 s, falha e mantém a conta atual. Publicado na 1.0.27.
- `flutter analyze --no-pub`: 162 issues, 0 erros. Suíte completa: 2.615 aprovados (3 novos), 2 ignorados e as mesmas 6 falhas de ambiente.
- **Excluir conta:** apagava a pasta inteira, com outras contas; agora só a conta ativa. **Restauração:** agora espera o banco fechar de verdade. Suíte da [1.0.27](docs/releases/v1.0.27.md): 2.623 aprovados e 5 falhas de ambiente conhecidas.
- 1.0.27 instalada no S25 sobre a 1.0.26, sem crash em três aberturas; tela `NOT_RUN` (aparelho bloqueado).
- S25 com a 1.0.26: fotos PASS; F14 NOT_RUN (nenhuma tarefa aberta); bolha BLOCKED (balões desligados no Android). Detalhes no [inventário](docs/fases/F18-00-inventario.md).

### F18-00: servidor de anexos e restauração (2026-12-15)

- **Antes (reproduzido com dados sintéticos):** `..%2f` na URL de anexo lia o diário, inclusive de outra conta; uma falha no fim da restauração deixava o diário trocado e apagava notas posteriores ao backup.
- **Depois:** só a conta ativa e só `Facts/assets`; restauração interrompida devolve diário, banco e preferências, inclusive na próxima abertura. Branch `fix/anexos-e-restauracao`.
- `flutter analyze --no-pub`: 162 issues, 0 erros, igual à base. Suíte completa: 2.612 aprovados (19 novos), 2 ignorados e as mesmas 6 falhas de ambiente da base. Rodada em duas partes (277 e 134 arquivos), porque a primeira atingiu o limite de tempo.
- APK release 1.0.26+162 ([notas](docs/releases/v1.0.26.md), publicado em `11d123a0`) instalado no S25 sobre a 1.0.23, com dados preservados: abre sem crash nem ANR.
- `NOT_RUN`: anexos na tela, F14, F15, repouso e restauração interrompida no aparelho. Detalhes e limites no [inventário](docs/fases/F18-00-inventario.md).

### Release 1.0.25: mensagem diária das personas e revisão de memória (2026-12-07)

- APK `segundamente_global_1.0.25_161.apk` (`129623619` bytes, SHA-256 `97b7475ea1499579a61bd671e92c8d6e66e271f1f8405cff16da38aa2051c0e`), `versionCode` `161` / `versionName` `1.0.25`, pacote `app.segundamente`. Certificado `216c29ff…ee05f`, igual ao da `1.0.24`.
- Validações: `python scripts/check_arb_key_parity.py` (`ARB key parity OK across 1 locales.`), `flutter analyze --no-pub --no-fatal-infos` (`163 issues found`, 0 erros), `flutter test --no-pub --reporter compact` (`+2449 ~2: All other tests passed!`, 0 falhas), `flutter build apk --flavor global --release` (`123.6MB`). Notas em [docs/releases/v1.0.25.md](docs/releases/v1.0.25.md).
- `NOT_RUN`: validação física no Galaxy S25 Ultra (mensagem diária das personas em horário aproximado com app em segundo plano, saudação em modo avião, toque com tela bloqueada/app fechado após autenticação local, notificação atrasada e parada forçada; protótipo de memória fora da navegação do app).

### Mensagem diária das personas (2026-12-07, PR #17)

- Implementação da spec [docs/spec-mensagem-diaria-das-personas.md](docs/spec-mensagem-diaria-das-personas.md):
  - **Domínio e agendamento:** `lib/domain/models/persona_daily_message.dart`, `lib/domain/use_cases/persona_daily_scheduler.dart` e `lib/data/services/persona_daily_message_service.dart` (WorkManager offline `persona_daily_message`, chave única `userId:YYYY-MM-DD`, reconciliação entre gravação no histórico e publicação da notificação, reavaliação de fuso/reabertura sem backlog de dias passados).
  - **Prioridade e fallback local:** quando há contexto local elegível e IA disponível, gera pergunta com link `memex://card/<factId>`; sem contexto elegível, com falha da IA, sem rede ou sem Lúmen, grava saudação local breve da persona sem chamada de IA e sem motivo inventado. Máximo 1 mensagem diária no total.
  - **Notificação e conversa:** canal separado `persona_messages` ("Mensagens das personas"), estilo `MessagingStyleInformation` com nome e avatar quando disponível, `NotificationVisibility.private` e corpo neutro na tela bloqueada; toque roteado via `AppActionService` para `/persona-chat/<characterId>?messageId=<id>` respeitando autenticação local e sem tocar `todo_notification_route.dart`.
  - **Ajustes → Personas:** entrada em `CharacterConfigScreen` abrindo `PersonaDailyMessageSettingsCard` (desativado por padrão, escolha de persona remetente, horário local aproximado, pedido contextual de permissão sem alarme exato, aviso de canal/permissão bloqueados e botão "Testar aviso").
  - **Localização (D-012):** 19 chaves adicionadas em `lib/l10n/app_en.arb` e `lib/l10n/app_pt.arb`, `flutter gen-l10n` e `python scripts/check_arb_key_parity.py` → `ARB key parity OK across 1 locales.`
- `flutter test --no-pub --reporter compact test/ui/character/widgets/character_config_screen_test.dart test/data/services/persona_daily_message_service_test.dart test/ui/character/persona_daily_message_settings_card_test.dart` → `+14: All tests passed!` (6 de `character_config_screen_test`, 6 do serviço com relógio falso, 2 de widget/roteamento).
- `flutter analyze --no-pub` nos 12 arquivos da PR #17 → `No issues found!`.
- Suíte completa: `flutter test --no-pub --reporter compact` → `+2449 ~2: All other tests passed!` (0 falhas).
- `NOT_RUN`: validação física no Galaxy S25 Ultra (alerta nativo em horário aproximado com app em segundo plano, saudação em modo avião, toque com tela bloqueada/app fechado após autenticação local, notificação atrasada e parada forçada).

### Protótipo de revisão transparente da memória (2026-12-07, PR #16)

- Primeiro passo do MVP do estudo `docs/reviews/2026-12-05-secondbrain-memoria-transparente.md`: tela com abas por escopo (Geral, Aria, Theo), origem, data e motivo por linha, e revisão individual (aceitar, editar, descartar/revogar, usar a sugestão no lugar da declarada, remover fonte), tudo com Desfazer. **Dados fictícios, armazenamento em memória, fora da navegação do app.** Ponto de entrada próprio: `lib/ui/memory_review/memory_review_prototype_main.dart`. Detalhes em `docs/fases/memoria-transparente-prototipo.md`.
- Regras (função pura em `lib/domain/use_cases/memory_precedence.dart`): preferência declarada vence sugestão contraditória, inclusive após reiniciar; sugestão sem motivo, sem fonte, de fonte removida, de outra persona ou descartada não entra no contexto; nada vira declarada sem ação explícita; descartar deixa tombstone e não é recriado.
- `flutter test --no-pub --reporter compact test/domain/use_cases/memory_precedence_test.dart test/ui/memory_review` → `+25: All tests passed!` (8 de precedência, 9 do ViewModel, 8 de widget, incluindo "corrigir um item em 3 interações" e rótulos em português). `flutter analyze --no-pub` → `163 issues found` (0 nos arquivos da PR #16).
- O teste de widget achou um defeito real do protótipo (controller do diálogo descartado antes da animação de saída); o diálogo passou a ser um widget com estado próprio.
- Suíte completa: `flutter test --no-pub --reporter compact` → `+2441 ~2: All other tests passed!` (0 falhas).
- `NOT_RUN`: S25 e o fluxo real; ligação a `CharacterMemoryService`; alinhamento com o Lúmen; strings em ARB (ficaram no próprio arquivo, EN/PT).

### Release 1.0.23: toque do assistente e diagnóstico de lembrete (2026-11-29)

- APK `segundamente_global_1.0.23_159.apk` (`129427011` bytes, SHA-256 `d6914b085696268dcb8e5bb11a8f4078231a8452a67e09a7778b1fb391c7e580`), `versionCode` `159` / `versionName` `1.0.23`. Certificado `216c29ff…ee05f`, igual ao da `1.0.22`. `flutter test --no-pub` +2368 ~2, 0 falhas. Notas em [docs/releases/v1.0.23.md](docs/releases/v1.0.23.md).
- A pasta `secrets/segundamente-app` não apareceu no Drive e `COMPILEDRIVEGIT_SECRETS_PASSWORD` não estava definida. A assinatura usou a keystore local já conferida nas releases anteriores (`C:/Users/notefael/.segundamente-signing/segundamente.jks`). O backup dessa chave no Drive continua pendente.
- `NOT_RUN`: S25 (toque na bandeja e aviso de teste com a tela bloqueada), leitura real da Google, oitavo dia e escrita. F13 segue `BLOCKED`. F14 segue `REVIEW`.

### Toque do Assistente Ativo e diagnóstico de lembrete (2026-11-29)

- O toque de `aa:task`, `aa:suggestion` e `aa:briefing:{data}:{manhã|tarde}` abre o painel naquele item. `ActiveAssistantLaunch.take()` consome o payload uma vez. Alvo ausente, concluído, dispensado ou payload `aa:` incompleto abre o painel geral com a explicação e não substitui outro item. `aa:assistant` abre o painel geral sem essa explicação. Canal, worker e alertas de agentes do PC (D-085) não mudaram.
- Em Tarefas, **Conferir lembretes** lista origem (local ou recebida), horário conhecido, alarme agendado e notificação já entregue. O que a plataforma não afirma fica "Não foi possível verificar". **Testar lembrete** publica um aviso sintético no canal `todo_reminders` (id 7, payload `todoAlarmTest`), cancelável, sem criar tarefa, sem sync, sem IA e sem pedir permissão. A orientação cita só o bloqueio lido (notificação, canal ou alarme exato).
- `flutter test --no-pub` nos arquivos desta entrega: foco do assistente, diagnóstico, alarme, sync e a página de diagnóstico. S25 `NOT_RUN` (toque na bandeja e aviso de teste na tela bloqueada).
- A configuração OAuth que continua com o dono foi acrescentada em `docs/fases/F13-google-agenda-oauth.md`. A F13 segue `BLOCKED`. Escrita, leitura no S25 e oitavo dia: `NOT_RUN`. O estudo do Memex em `docs/upstream/review-memex.md` já estava na `main` e é mais completo que o rascunho; nenhum commit do upstream entrou.

### Release 1.0.22: avisos, Google Agenda só leitura e revisão Memex (2026-11-28)

- APK `segundamente_global_1.0.22_158.apk` (`129427007` bytes, SHA-256 `334f7fa304351144f938365fd4b01f311a71a70f2734e900b5ab8a34363837f5`), `versionCode` `158` / `versionName` `1.0.22`. Certificado `216c29ff…ee05f`, igual ao da `1.0.21`. `flutter test` +2355 ~2, 0 falhas. Notas em [docs/releases/v1.0.22.md](docs/releases/v1.0.22.md).
- `NOT_RUN`: S25 (notificação com a tela bloqueada), leitura real da Google, oitavo dia e escrita. F13 segue `BLOCKED`. F14 segue `REVIEW`.

### Assistente Ativo na bandeja, Google Agenda só leitura e revisão Memex (2026-11-28)

- Avisos do Assistente Ativo vão para o canal `active_assistant`, além da lista. Worker de hora em hora sem rede. Várias tarefas paradas viram um aviso. Toque abre o painel; item ausente explica e abre a lista. S25 `NOT_RUN`.
- Google Agenda aparece no calendário, separado dos cards, só leitura do calendário principal. Sem client id no Git. Escrita, Drive e mudança na conta Google ficaram de fora. F13 continua `BLOCKED`. Leitura real e oitavo dia: `NOT_RUN`.
- A revisão do Memex ficou em `docs/upstream/review-memex.md`. Nenhum commit do upstream entrou: a captura local já não depende de rede, e os outros dois itens mudariam fila, servidor ou navegação.

### Release 1.0.21: placa por MQTT (F17) (2026-11-28)

- Pedido do dono ("Lançar a 1.0.21") para parear o celular com o broker real (EMQX) depois do Lumen 0.7.33. Entram F17-01 a F17-06 e F17-08 (D-082, D-083, D-084, D-085).
- APK `segundamente_global_1.0.21_157.apk` (`129243427` bytes, SHA-256 `85f60309aa97a5bfec6b3e432ce7ea8b1ec4aff796084b353c5283570964c445`), `versionCode` `157` / `versionName` `1.0.21`. Certificado `216c29ff…ee05f`, igual ao da `1.0.20`. `flutter test` +2348 ~2, 0 falhas. Notas em [docs/releases/v1.0.21.md](docs/releases/v1.0.21.md).
- `NOT_RUN`: F17-07 no S25.

### Release 1.0.20: correção do Conectar da placa BLE (2026-11-27)

- APK `segundamente_global_1.0.20_156.apk` (`129046583` bytes, SHA-256 `0547a8d9a77c4fafd8ee1a68f3861969bf883b80b3fd9133f2417a738ab5f9ae`), `versionCode` `156` / `versionName` `1.0.20`. Certificado `216c29ff…ee05f`, igual ao da `1.0.15`. Notas em [docs/releases/v1.0.20.md](docs/releases/v1.0.20.md).
- `flutter test --no-pub` → `+2222 ~2: All other tests passed!`. `flutter build apk --flavor global --release --no-pub` → OK.
- `NOT_RUN`: S25 com a placa física.

### Release 1.0.15 + Ponte BLE F16 (2026-11-27)

- APK `segundamente_global_1.0.15_154.apk` (`129046583` bytes, SHA-256 `f8e44d4405a63d21792d4c979f7c81ec3cc631bb2b04c9b995fe667230a3fdc7`), `versionCode` `154` / `versionName` `1.0.15`, pacote `app.segundamente`. Certificado `216c29ff…ee05f`, igual ao da `1.0.14`. Notas em [docs/releases/v1.0.15.md](docs/releases/v1.0.15.md).
- `flutter test --no-pub --reporter compact` → `+2219 ~2: All other tests passed!` (0 falhas). `flutter analyze --no-pub` nos arquivos da F16 → `No issues found!`. `flutter build apk --flavor global --release` → `BUILD_EXIT=0` (Kotlin + Gradle + R8 OK).
- `NOT_RUN`: validação presencial da F16 no Galaxy S25 Ultra com a placa física (pareamento PIN 6 dígitos, sync bidirecional de tarefas, WhatsApp em ≤ 5 s 3x, Wi-Fi/cidade/personagem, revogação e conferência de logs).

### Assistente Ativo: despertar da persona com o app em segundo plano (2026-11-25, PR #2)

- Publicada na release 1.0.14 (+153), junto com o PR #1, ver [docs/releases/v1.0.14.md](docs/releases/v1.0.14.md).

- Causa confirmada no código: ao terminar com trabalho futuro (o despertar da persona), o `AgentQueueBackgroundWorker` se reagendava sob o mesmo nome único `agent_queue_drain` com `KEEP`. Para o WorkManager, o worker em execução ainda é trabalho pendente, então o pedido era descartado. Fora do app, o despertar só rodava quando o app abria, e aí o aviso é suprimido porque o chat está visível.
- Correção: o reagendamento vai para `agent_queue_drain_follow_up`. Ele usa `REPLACE` vindo do dreno imediato e `APPEND_OR_REPLACE` vindo do próprio follow-up. Quando outra instância é dona da fila e nada está devido, o adiamento espera o próximo trabalho em vez de 30 s, para o app aberto não acordar um dreno a cada 30 s.
- CI: `subosito/flutter-action` fixado em `3.47.9`. O stable flutuante (3.50.1) quebrava o `pub get`.
- `flutter test --no-pub --reporter compact` → `+2210 ~2: All other tests passed!`. `flutter analyze --no-pub` nos arquivos alterados → só o aviso antigo `unawaited_return_in_try_block` em `health_service.dart:352`.
- Não alterado, falta decisão do dono: persona principal marcada e desativada não restaura o despertar (`getPrimaryCompanion`); com 3 erros temporários seguidos, o laço só volta na próxima abertura do app.
- `NOT_RUN`: S25. Roteiro: instalar, ligar uma persona principal, fechar o app pelo gesto de recentes (não “Forçar parada”), esperar o despertar fora do silêncio e conferir o aviso; `adb shell dumpsys jobscheduler | grep agent_queue` deve listar o follow-up.

### Relatório: citação ausente descarta só o item (2026-11-25, PR #1)

- `sessionReportFromModelJson`: `excerpt` ausente, nulo ou em branco agora vira descarte do item via `onSkip` (`excerpt missing`), em vez de abortar o relatório. Continua lançando quando nenhum item sobra.
- `flutter test --no-pub test/domain/models/session_report_test.dart` → `+26: All tests passed!` (2 testes novos, as duas ordens). `flutter analyze --no-pub` nos dois arquivos → só 10 `prefer_const` da linha de base.
- `NOT_RUN`: suíte completa e S25.

### Release 1.0.11 (2026-11-25)

- APK `segundamente_global_1.0.11_150.apk` (`128980779` bytes, SHA-256 `0ee054b64afbdcedb0c458d1d668d2d4614b06602216623068044dd978ea8d20`), `versionCode` `150` / `versionName` `1.0.11`, pacote `app.segundamente`. Certificado `216c29ff…ee05f`, igual ao da `1.0.10`. Notas em [docs/releases/v1.0.11.md](docs/releases/v1.0.11.md).
- Bolha do chat (`cbc1bb50`, integrada à `main` pelo commit `586c6e85`): se a bolha estiver ligada, ela volta sozinha ao abrir o app, mesmo após fechar a conversa ou o Android encerrar o app. Desligar nas configurações continua removendo.
- `gradlew.bat :app:testGlobalDebugUnitTest` (JDK 17) → `BUILD SUCCESSFUL in 28s`; `ChatBubbleTest` `tests=1 failures=0 errors=0`.
- Inclui tudo da `1.0.10`.
- `NOT_RUN`: instalação/validação física da bolha no Galaxy S25 Ultra; suíte Flutter completa nesta release.

### Release 1.0.10 (2026-11-24)

- APK `segundamente_global_1.0.10_149.apk` (`128980779` bytes, SHA-256 `82cec81bd2134b750cf320adad1eb51fce1e5e241e6a63ce670a08d024ec89d9`), `versionCode` `149` / `versionName` `1.0.10`, pacote `app.segundamente`. Certificado `216c29ff…ee05f`, igual ao da `1.0.9`. Notas em [docs/releases/v1.0.10.md](docs/releases/v1.0.10.md).
- Inclui a conferência de citação por item (F3-07) e tudo da `1.0.9`.
- `NOT_RUN`: instalação/validação física no Galaxy S25 Ultra.

### F3-07: citação conferida por item (2026-11-24)

- **Mudança:** item com trecho fora do segmento, segmento desconhecido ou relógio errado é descartado sozinho e registrado em log (`report item skipped`); a resposta sem nenhum item válido continua falhando. Aspas tipográficas e espaços diferentes não derrubam mais o item, e a citação guardada é sempre o trecho exato do original. Ideia do ontosmith (MIT), reimplementada sem copiar código.
- `flutter test --no-pub test/domain/models/session_report_test.dart` → `+24: All tests passed!` (inclui 4 testes novos: aspas e espaços, item inventado, segmento desconhecido com relógio errado, resposta toda inválida).
- `pdf_import_service_test.dart`, "a quote from the wrong page is refused": a resposta continua recusada, agora com `items empty`, porque o item da página errada é descartado sozinho e nada sobra. Só a mensagem esperada mudou.
- `flutter test --no-pub --reporter compact` (suíte inteira) → `+2206 ~2: All other tests passed!`.
- `flutter analyze --no-pub` → `176 issues found` no repositório; nos 4 arquivos alterados, `10 issues found`, todos `prefer_const_constructors` (info) em linhas que já existiam, nenhum nas linhas novas.
- Validação no S25: NOT_RUN.

### Release 1.0.9 (2026-11-23)

- APK `segundamente_global_1.0.9_148.apk` (`128980775` bytes, SHA-256 `0e2d69ab802ef4d1369b8b5529a409edec993214859683e5b88249c8f935c69d`), `versionCode` `148` / `versionName` `1.0.9`, pacote `app.segundamente`. Certificado `216c29ff…ee05f`, igual ao das anteriores. Notas em [docs/releases/v1.0.9.md](docs/releases/v1.0.9.md).
- A release `1.0.8` no GitHub continua como rascunho, sem APK; a última publicada antes desta era a `1.0.7`.
- `NOT_RUN`: instalação/validação física no Galaxy S25 Ultra e suíte completa do repositório.

### Personas não avisavam durante o dia (2026-11-25, branch `fix/persona-notificacao`)

- **Relato do dono:** as personas não falam nem mandam notificação durante o dia.
- **Causa (código):** a fala espontânea existe ([character_initiative_handler.dart](lib/data/services/task_handlers/character_initiative_handler.dart), laço de despertar em [character_initiative_service.dart](lib/data/services/character_initiative_service.dart), reagendado pelo próprio modelo via `wakeAt`). Mas, ao gravar a mensagem, só emitia evento interno de UI: nenhum código no repositório publicava notificação do sistema para mensagem de persona (`flutter_local_notifications` só era usado por [todo_alarm_service.dart](lib/data/services/todo_alarm_service.dart)). A mensagem ficava no chat, sem aviso.
- **Correção:** [persona_message_notifier.dart](lib/data/services/persona_message_notifier.dart) (canal `persona_messages`, só Android, não notifica com o app em primeiro plano), chamado pelo handler depois de gravar a mensagem. Teste em `character_initiative_handler_test.dart`.
- `flutter test --no-pub test/data/services/character_initiative_handler_test.dart` → `+8: All tests passed!`; `flutter analyze --no-pub` nos 2 arquivos de lib → `No issues found!`.
- `NOT_RUN`: validação no S25. Pendente de confirmar no aparelho: (1) permissão de notificação do app ligada e canal "Persona messages" não silenciado; (2) bateria do app em "Sem restrições" (o despertar em segundo plano depende do WorkManager, sujeito a Doze); (3) o toque na notificação ainda não abre o chat da persona (só abre o app). Frequência/horário continuam decididos pelo modelo; sem decisão D-xxx nova.
- Publicada na release 1.0.12 (+151), ver [docs/releases/v1.0.12.md](docs/releases/v1.0.12.md).
- **Toque abre o chat (branch `fix/persona-notificacao-abre-chat`):** o payload `persona:<id>` chega pelo mesmo tratador do plugin em [main.dart](lib/main.dart), vira a ação `open_persona_chat:<id>` no [AppActionService](lib/data/services/app_action_service.dart) e a tela principal abre `/persona_chat/<id>` (vale também com o app fechado, pela resposta de abertura). `flutter test --no-pub test/data/services/app_action_service_test.dart` → `+16: All tests passed!`; `flutter analyze --no-pub` em `main.dart` e `app_action_service.dart` → `No issues found!`. Sem teste de widget da navegação (a tela principal não tem teste de ações). S25 `NOT_RUN`.
- Publicada na release 1.0.13 (+152), ver [docs/releases/v1.0.13.md](docs/releases/v1.0.13.md).

### Bolha só aparecia pelas Configurações (2026-11-25, branch `fix/bolha-volta-ao-abrir-app`)

- **Relato do dono (S25):** a bolha só aparece se ele abre Configurações e toca nela; fechar a conversa não a traz de volta. Causa: a bolha só era publicada por ação explícita nas Configurações e `close` apagava a notificação sem lembrar a escolha.
- **Correção:** [ChatBubble.kt](android/app/src/main/kotlin/com/memexlab/memex/ChatBubble.kt) grava a escolha (`wanted`) em `show`, apaga só no desligar explícito (`hide`), e `MainActivity.onResume` chama `ChatBubble.restore` (republica se desejada e sem notificação ativa). Fechar a conversa mantém a escolha (`hide(forget = false)`).
- `gradlew :app:testGlobalDebugUnitTest --tests ChatBubbleTest` (JDK 17) → `BUILD SUCCESSFUL`.
- `NOT_RUN`: validação no S25. Não coberto: personas comentando sozinhas durante o dia (assunto à parte, F14); bolha não reaparece sem abrir o app (sem receiver de boot).

### Bolha do chat, captura flutuante e snapshot do widget (2026-11-23, não commitado)

- **Bolha:** canal `chat_bubble_v2` com `IMPORTANCE_HIGH` e `setAllowBubbles(true)` (o canal antigo é apagado), notificação sempre suprimida, ícone `launcher_icon`, `ChatBubbleActivity` com modo padrão `bubble`, fechar remove a bolha, abrir no app com `CLEAR_TOP` e cascata de telas de configuração. Ao voltar das configurações do Android, a tela de Configurações publica a bolha de novo ([chat_bubble_setting.dart](lib/ui/settings/widgets/chat_bubble_setting.dart)).
- **Captura flutuante:** dá para remover a foto escolhida (`clearImage`) e escolher outra. Durante o salvamento, a folha mostra progresso e fica travada.
- **Widget Todo:** tarefas sem data são ordenadas por prioridade, snapshots idênticos não são reenviados e um JSON inválido no lado nativo vira lista vazia.
- `flutter.bat test --no-pub --timeout 30s --reporter compact test/data/services/todo_widget_snapshot_service_test.dart test/ui/floating_chat/ test/ui/settings/widgets/chat_bubble_setting_test.dart` → `+62: All tests passed!`; `flutter.bat analyze --no-pub` nos 7 itens alterados → `No issues found!`.
- `gradlew :app:testGlobalDebugUnitTest` (JDK 17) → `BUILD SUCCESSFUL`, `WidgetLayoutsTest` 7/7. Corrigido antes um erro de compilação: `Settings.EXTRA_APP_UID` não é API pública.
- `NOT_RUN`: bolha, widget e captura no Galaxy S25 Ultra; suíte completa.

### Release 1.0.8 (2026-11-22)

- APK `segundamente_global_1.0.8_147.apk` (`128980775` bytes, SHA-256 `442e7b730e190e241564177baa7153891c02681a7f9cddff6372884b6d21353d`), `versionCode` `147` / `versionName` `1.0.8`, pacote `app.segundamente`. Notas em [docs/releases/v1.0.8.md](docs/releases/v1.0.8.md).
- Certificado `V2 Signer: CN=Segunda Mente, O=Segunda Mente, C=BR` com SHA-256 `216c29ff2c784b10b6bdf60a792a00e2d96c46ccafd9e4cb986f3a5f2c1ee05f` (idêntico ao da `1.0.7`).
- `python scripts/check_arb_key_parity.py` → `ARB key parity OK across 1 locales.`; `flutter.bat test --no-pub --timeout 30s --reporter compact test/data/services/app_update_service_test.dart` → `+25: All tests passed!`.
- `NOT_RUN`: instalação/validação física no Galaxy S25 Ultra e suíte completa do repositório.

### Polimento completo pós-auditoria (2026-11-22)

- **Timeline e Detalhe:** suprimido o modal bloqueante de `companion` + `default` no cold start ([main.dart](lib/main.dart), `shouldSuppressInvalidModelDialog`), suprimido o template `snapshot` duplicado quando há imagem no cabeçalho ([timeline_card_detail_screen.dart](lib/ui/timeline/widgets/timeline_card_detail_screen.dart)) e elevados os botões do cabeçalho para `48x48` com `tooltip` semântico e `Icons.arrow_back`.
- **Chat e Tokens:** migrados os tokens `_persona*` em [persona_chat_screen.dart](lib/ui/character/widgets/persona_chat_screen.dart) para `AppColors` (mantidas as bolhas âmbar/grafite testadas); corrigidos o contraste de botão/spinner em [system_action_card.dart](lib/ui/card_attachments/widgets/system_action_card.dart) (`AppColors.onPrimary`), o fundo/divisor de ferramenta em [agent_chat_dialog.dart](lib/ui/chat/widgets/agent_chat_dialog.dart) (`AppColors.surface` / `AppColors.divider`, `12sp`), o botão voltar de [editorial_scaffold.dart](lib/ui/core/widgets/editorial_scaffold.dart) (`Icons.arrow_back`), o `tooltip` e cores do visualizador em [media_library_screen.dart](lib/ui/media_library/widgets/media_library_screen.dart) e a exclusão de `FlutterSecureKeyStorage.xml` / `FlutterSecureStorageConfiguration.xml` no Auto Backup Android.
- **Auditoria e testes:** após apontamento do subagente `general-auditor` e correção de todos os achados HIGH e MEDIUM, `flutter.bat analyze --no-pub` nos 7 arquivos/diretórios tocados → `No issues found! (14.2s)`; `flutter.bat test --no-pub --timeout 30s --reporter compact` em `main_invalid_model_dialog_test.dart`, `floating_chat_flow_test.dart`, `test/ui/media_library/` (incluindo `media_library_viewmodel_test.dart`), `main_menu_drawer_test.dart`, `system_action_card_test.dart`, `timeline_card_detail_body_section_test.dart`, `persona_chat_screen_test.dart` e `agent_chat_dialog_test.dart` → `+89: All tests passed!`.
- `NOT_RUN`: nova captura no emulador/S25 após o segundo ciclo de polimento e suíte completa do repositório.

### Polimento após Impeccable Critique (2026-11-21)

- [main_menu_drawer.dart](lib/ui/main_screen/widgets/main_menu_drawer.dart): 14 destinos organizados em 3 grupos (Principal, Organização, Sistema) com divisores.
- [system_action_card.dart](lib/ui/card_attachments/widgets/system_action_card.dart) e [classic_card.dart](lib/ui/core/cards/templates/classic_card.dart): removidos azul iOS (`0xFF007AFF`) e gradiente roxo (`0xFF8B5CF6`) em favor de `AppColors`.
- [calendar_screen.dart](lib/ui/calendar/widgets/calendar_screen.dart): textos de `9`–`10sp` elevados para `12sp`.
- [media_library_screen.dart](lib/ui/media_library/widgets/media_library_screen.dart): subtítulo simplificado (`data · tamanho`).
- [widget_task_row.xml](android/app/src/main/res/layout/widget_task_row.xml): título em `maxLines="1"` com `ellipsize="end"`.
- [app_en.arb](lib/l10n/app_en.arb) e [app_pt.arb](lib/l10n/app_pt.arb): reescrita de `invalidModelConfigDetailed` sem jargão técnico.
- `python scripts/check_arb_key_parity.py` → `ARB key parity OK across 1 locales.`
- `flutter.bat analyze --no-pub` nos 5 arquivos Dart alterados → 0 erros/warnings (apenas 4 `info` preexistentes).
- `flutter.bat test --no-pub --timeout 30s --reporter compact test/ui/main_screen/widgets/main_menu_drawer_test.dart test/ui/calendar/ test/ui/media_library/ test/l10n/ test/ui/rtl/arabic_layout_smoke_test.dart` → `+18: All tests passed!`.
- `NOT_RUN`: nova captura no emulador/S25 após o polimento, testes JVM do widget Kotlin e suíte completa do repositório.

### Biblioteca agregada de fotos, PDFs e áudios (2026-11-21, D-081)

- Criados [media_library_item.dart](lib/domain/models/media_library_item.dart), [media_library_service.dart](lib/data/services/media_library_service.dart), [media_library_viewmodel.dart](lib/ui/media_library/view_models/media_library_viewmodel.dart) e [media_library_screen.dart](lib/ui/media_library/widgets/media_library_screen.dart), com filtro por tipo (`Todos`, `Fotos`, `PDFs`, `Áudios`), busca, visualização in-app (`PhotoView`, `pdfrx`, `AudioPlayerWidget`), compartilhamento e atalho para o registro de origem quando vinculado.
- Integrada em [memex_router.dart](lib/data/repositories/memex_router.dart), [routes.dart](lib/routing/routes.dart), [router.dart](lib/routing/router.dart), [main_menu_drawer.dart](lib/ui/main_screen/widgets/main_menu_drawer.dart), [main.dart](lib/main.dart), [knowledge_base_screen.dart](lib/ui/knowledge/widgets/knowledge_base_screen.dart) e localizações EN/PT (`app_en.arb`, `app_pt.arb`, `app_localizations*.dart`).
- `python scripts/check_arb_key_parity.py` → `ARB key parity OK across 1 locales.`
- `flutter.bat analyze --no-pub` nos 10 arquivos/diretórios alterados e criados → `No issues found! (17.7s)`.
- `flutter.bat test --no-pub --timeout 30s --reporter compact test/data/services/media_library_service_test.dart test/ui/media_library/widgets/media_library_screen_test.dart test/ui/main_screen/widgets/main_menu_drawer_test.dart test/l10n/` → `+15: All tests passed!`.
- `NOT_RUN`: validação visual/toque no Galaxy S25 Ultra e no emulador (visualizador `pdfrx`, `PhotoView` e `AudioPlayerWidget` com arquivos reais), e suíte completa do repositório.

### Correção do cold start do FlutterSecureStorage (2026-11-20)

- Causa raiz: o `flutter_secure_storage` `10.3.4` tenta inicializar `EncryptedSharedPreferences` na partida quando `migrateWithBackup` é `false` e não há marcador de migração, falhando com `SecurityException: Could not decrypt key` quando o arquivo vem restaurado sem a chave do KeyStore.
- Ajuste em [secret_storage.dart](lib/utils/secret_storage.dart) (`AndroidOptions(resetOnError: true, migrateWithBackup: true)`), exclusão de `FlutterSecureStorage.xml` do Auto Backup em [AndroidManifest.xml](android/app/src/main/AndroidManifest.xml), [backup_rules.xml](android/app/src/main/res/xml/backup_rules.xml) e [data_extraction_rules.xml](android/app/src/main/res/xml/data_extraction_rules.xml), e proteção de leitura em `UserStorage.getLLMConfigs()` e `getSavedTokens()` (`OpenAiAuthService`, `ClaudeAuthService`, `GeminiAuthService`).
- `flutter.bat analyze --no-pub` nos 6 arquivos Dart alterados → `No issues found! (79.1s)`.
- `flutter.bat test --no-pub --reporter compact test/utils/secret_storage_test.dart` → `+7: All tests passed!`.
- `flutter.bat build apk --flavor globalDev --debug --no-pub` → `Built build\app\outputs\flutter-apk\app-globaldev-debug.apk`. Instalado e iniciado no emulador `CoreFlow_API36_Clean` (`pidof app.segundamente.dev` = `4470`); `logcat` sem ocorrências de `FlutterSecureStorage`, `Could not decrypt` ou `EncryptedSharedPreferences`.
- `NOT_RUN`: Galaxy S25 Ultra (aparelho ausente) e suíte completa do repositório.

### Release 1.0.7 (2026-11-19)

- Nome público e tela de atualizações usam a versão sem o contador. APK com `versionCode` 146 para atualizar a instalação da v1.0.60, de código 145. Evidências em [docs/releases/v1.0.7.md](docs/releases/v1.0.7.md).
- 37 testes direcionados aprovados. Instalação via ADB sobre a 1.0.60 confirmada no Galaxy S25 Ultra. A validação dos fluxos da F15 no aparelho continua pendente.

### Release v1.0.60+145 (2026-11-19)

- O widget grande mostra tarefas sem data nas vagas. Capturar, Tarefas e Linha do tempo abrem seus destinos. A bolha retoma a conversa escolhida no histórico e, se não houver sessão, oferece **Abrir no app**.
- 53 testes Flutter direcionados aprovados no ajuste final. Evidências e assinatura em [docs/releases/v1.0.60.md](docs/releases/v1.0.60.md). Galaxy S25 Ultra `NOT_RUN`.

### Widget Android e continuidade do chat (2026-11-19, D-079)

- O widget grande inclui pendências sem data nas vagas, depois das atrasadas e de hoje. A barra abre Anotar, Todo e linha do tempo pelos respectivos atalhos.
- Conversar, Falar e a bolha carregam a sessão principal pelo mesmo resolvedor do chat do app. O código do atalho anterior abria sem sessão e não chamava exclusão de histórico.
- 49 testes direcionados Flutter e 6 testes Kotlin do widget aprovados. `flutter analyze --no-pub` nos 10 arquivos Dart alterados sem diagnósticos. A suíte completa teve 2.181 aprovações, 2 ignorados e um erro de remoção de arquivo temporário no Windows. O arquivo de teste afetado passou integralmente na repetição isolada (16 testes).
- `flutter build apk --flavor global --release --no-pub` gerou o APK de teste assinado. No Android 16 emulado, a tarefa sintética sem data existia no Todo e ficava ausente no widget da v1.0.59. Após atualizar sobre a instalação e abrir o app, a mesma tarefa apareceu no widget. O emulador perdeu o ADB durante a prova dos três atalhos. Galaxy S25 Ultra `NOT_RUN`.

### Release v1.0.59+144 (2026-11-18)

- Bolha nativa em **Configurações → Bolha do chat**. Transições polidas no chat e na linha do tempo, com redução de movimento, e ajustes na hierarquia da Inter.
- `flutter test --no-pub` com 2.178 aprovados, 2 ignorados e 0 falhas. Analyze direcionado com 2 infos já existentes na linha do tempo. Paridade EN/PT confirmada.
- APK global release assinado com o mesmo certificado da v1.0.58. No emulador Android 16, o APK assinado mostrou o pedido de notificação, abriu as permissões de bolha, abriu o chat sobre outro app e removeu a bolha ao desativar o controle. S25 `NOT_RUN`. Detalhes em [docs/releases/v1.0.59.md](docs/releases/v1.0.59.md).

### Release v1.0.58+143 (2026-11-18)

- Inclui cartões marcáveis no Todo, correção da leitura de permissões de lembretes e Whisper turbo em português. O README traz o download público e os passos de instalação.
- Suíte completa com 2.172 aprovados, 2 ignorados e 0 falhas. APK conferido, com o mesmo certificado da v1.0.57. Evidências e SHA-256 em [docs/releases/v1.0.58.md](docs/releases/v1.0.58.md). Galaxy S25 Ultra `NOT_RUN`.

### Prévia da bolha nativa no emulador (2026-11-18)

- F15-07, `globalDev`: antes da correção, o Android 16 publicava uma notificação comum (`mAllowBubble=false`) porque o atalho de conversa tinha só o bot. Incluído o usuário local como participante, o Android passou a marcar a notificação como `BUBBLE` e apresentou a janela nativa.
- `flutter build apk --flavor globalDev --debug --no-pub` → APK compilado. No emulador `CoreFlow_API36_Clean`, via ADB e Maestro Viewer: chat visível na bolha, recolhimento sobre Configurações e reabertura pelo ícone observados. S25 e critérios de autonomia `NOT_RUN`. F15-07 segue em andamento.

### Whisper turbo no lugar do Parakeet (2026-11-18, D-077)

- A opção de transcrição no aparelho usa Whisper large-v3 turbo int8 em português (`pt`). Mantém blocos de até 30 s com cortes nas pausas. O download fica nas Configurações e o Parakeet só é removido depois de extrair os arquivos do Whisper.
- A URL do release oficial do sherpa-onnx respondeu HTTP 200 após redirecionamento, com 563.790.207 bytes (~538 MiB).
- `flutter test --no-pub -r expanded --concurrency=4 test/data/services/whisper_service_test.dart test/data/services/speech_model_source_test.dart test/l10n/ test/ui/settings/widgets/settings_page_test.dart test/ui/chat/` → 174 passaram. O teste de migração preserva a pasta do Parakeet no download incompleto e a remove no download completo.
- `flutter test --no-pub --concurrency=3 -r expanded test/data/services/speech_transcription_chatgpt_test.dart test/data/services/duplex_voice_service_test.dart test/integration/duplex_voice_pipeline_test.dart` → 11 passaram.
- `flutter analyze --no-pub` nos 7 arquivos Dart alterados de código e teste → 2 infos preexistentes de imports transitivos em `whisper_service_test.dart`. `python scripts/check_arb_key_parity.py` → paridade confirmada.
- `flutter build apk --flavor global --release --no-pub` → APK local compilado. Conferidos os nomes do modelo no binário empacotado, o ícone de lembrete do Todo e a assinatura com o certificado da v1.0.57.
- S25 `NOT_RUN`: aparelho ausente no ADB. F2-11 segue `IN_PROGRESS`.

### Cartões de tarefa e permissões de lembrete no Todo (2026-11-18)

- Os cartões marcáveis da linha do tempo passam a ser oferecidos em “Tarefas deste registro”. Ao confirmar, o Todo salva o título e as subtarefas com suas marcações, sem data. Itens do texto que repetem uma subtarefa do cartão não viram tarefas avulsas.
- O APK publicado da v1.0.57 não continha `drawable/ic_todo_notification`, exigido na inicialização de `flutter_local_notifications`. O Android agora mantém esse recurso no empacotamento com redução de recursos.
- `flutter test --no-pub -r expanded --concurrency=4 test/domain/use_cases/card_task_extractor_test.dart test/domain/models/card_props_test.dart test/ui/core/cards/templates/temporal/task_card_test.dart test/ui/timeline/view_models/card_tasks_viewmodel_test.dart test/ui/timeline/widgets/card_tasks_section_test.dart test/integration/todo_undo_flow_test.dart test/ui/todo/ test/data/services/todo_alarm_service_test.dart` → `+152: All tests passed!`
- `flutter analyze --no-pub` nos 9 arquivos Dart alterados → `No issues found!`
- `flutter build apk --flavor global --release --no-pub` gerou o APK local. `aapt dump resources` confirmou `drawable/ic_todo_notification` e `aapt dump badging` mostrou as permissões de notificação e alarme exato. `apksigner verify --print-certs` confirmou a assinatura com o mesmo certificado da v1.0.57 publicada.
- S25 `NOT_RUN`: aparelho ausente no ADB. F11 permanece arquivada.

### Reorganização dos documentos (2026-11-17)
- `ROADMAP.md` virou índice com um resumo por fase. F0, F4, F5, F6 e F11 e os documentos de trabalho delas foram para `docs/arquivadas/`. Estados e prioridades foram para `docs/WATCHDOG.md` e as ideias futuras para `docs/roadmap/IDEIAS-FUTURAS.md`.
- Evidências até 2026-11-15 foram para `docs/arquivadas/state/`. Decisões superadas ou já cumpridas (D-003, D-009, D-010, D-013, D-019, D-021, D-022, D-031, D-034, D-040, D-046, D-047, D-048, D-056, D-058, D-060 e D-063) foram para `docs/arquivadas/decisoes/`. Notas de release até a v1.0.52 foram para `docs/arquivadas/releases/`.
- Removidas as regras herdadas do Memex para Cursor e Windsurf. As pastas locais de agentes (`.agent/`, `.agents/`, `.codex/`, `.gemini/`) agora são ignoradas pelo git.
- Conferência: script de links relativos em todos os `.md` (exceto `docs/upstream/`) com 0 quebrados. Nenhum código mudou, então os testes do app ficaram `NOT_RUN`.

### v1.0.57: comentários em chat e tarefas do registro (2026-11-17, D-076)
- Tela do registro: comentários em balões (personas à esquerda, usuário em marfim à direita), citação da resposta com ida à original, deslizar para responder e prévia no compositor; bloco "Tarefas deste registro" cria tarefas sem data só após o toque em "Adicionar N ao Todo", com Desfazer e "Agora não" por registro. Maquetes aprovadas pelo dono no chat.
- `flutter.bat test --no-pub --reporter compact test/ui/timeline/ test/l10n/ test/domain/use_cases/card_task_extractor_test.dart test/domain/models/card_task_state_test.dart test/utils/user_storage_card_task_state_test.dart test/ui/todo/`: `+227: All tests passed!`; analyze dos arquivos novos: `No issues found!` (7 `info` antigos em `timeline_card_detail_screen.dart`).
- Merge `7739c290`, release `dddc46ff`; APK `1.0.57+142` assinado com o certificado de sempre; [GitHub Release v1.0.57](https://github.com/playertwo1/segundamente-app/releases/tag/v1.0.57). Detalhes em `docs/releases/v1.0.57.md`.
- S25: `NOT_RUN` (deslizar, vibração, TalkBack, animações). Sem teste de widget da tela do registro inteira.

### Correção das 3 falhas antigas de teste (2026-11-17)
- Assistente ativo: "Silenciar hoje" trocava a página por um carregamento e voltava ao topo (bug real, agora atualiza no lugar); a página julgava o silêncio pelo relógio real e o serviço pelo dele (`ActiveAssistantService.now()`). Configurações: os testes passam a rolar até itens que saíram da área de 800×600.
- `flutter test --no-pub test/ui/settings/ test/ui/todo/ test/data/services/active_assistant_service_test.dart` → `+208: All tests passed!`; analyze nos 3 arquivos → `No issues found!`. Integrado na `main` em `2392f562`. Ainda não está em release.

### Release v1.0.56+141 — Todo redesenhado (D-075) (2026-11-17)
- Notas completas em [docs/releases/v1.0.56.md](docs/releases/v1.0.56.md). Commits `a5bc309a`, `fcdcbef4`, `59c9ae30`, `c87561e8` e D-075 (`04dc360f`), integrados na `main` em `1acd0c76`.
- Testes do Todo, l10n, integração, chat flutuante, modelos e sync: `+472 -1`; a falha (`ActiveAssistantSettingsPage persists toggles…`) já existia na `main`, assim como as duas de `settings_page_test.dart`. Analyze nos arquivos alterados: `No issues found!`. Paridade das ARB: OK.
- APK `segundamente_global_1.0.56_141.apk`, `128058887` bytes, SHA-256 `160ad10565c39d7ae2cc5bec57755e11f1d4bc38f913dfb990b8d1bac3319757`; certificado `216c29ff…ee05f`, igual ao das anteriores.
- `NOT_RUN`: esta versão no S25 (fora do `adb`), câmera/galeria, "remover animações" e TalkBack. Pendência nova: as 3 falhas antigas de teste (Configurações e Assistente ativo) precisam de correção própria.

### Release v1.0.55+140 — Correção do widget v3 recusado pelo launcher (2026-11-16)
- Notas completas em [docs/releases/v1.0.55.md](docs/releases/v1.0.55.md).
- Causa: `<View>` em cinco layouts do widget v3; `RemoteViews` não aceita essa classe e o launcher mostrava "não foi possível adicionar widget". Troca por `<FrameLayout>` e teste JVM (`WidgetLayoutsTest`: 5 testes, 0 falhas).
- S25 (`RQCY10934YV`): no pacote dev, o widget falhava antes e foi adicionado depois da correção (relato do dono). A 1.0.55 global foi instalada (`adb install -r` → `Success`) e o dono adicionou o widget nela com sucesso (PASS).
- Build: `segundamente_global_1.0.55_140.apk`, `127993351` bytes, SHA-256 `20853ebcc2fdef4a7a062285e6377d15a56ea2b373f07764e589e4f609fbe6f8`; certificado `216c29ff…ee05f`, igual ao das anteriores.

### Release v1.0.54+139 — Widget Android v3 (2026-11-16)
- Notas completas em [docs/releases/v1.0.54.md](docs/releases/v1.0.54.md).
- Widget reconstruído em `RemoteViews` nativo (`widget_small`, `widget_medium`, `widget_large` + variantes compactas) seguindo o mockup aprovado pelo dono, com roteamento em [WidgetLayouts.kt](android/app/src/main/kotlin/com/memexlab/memex/widget/WidgetLayouts.kt) e `com.memexlab.memex.widget.WidgetLayoutsTest` (`4` testes, `0` falhas, `0` erros, `0` ignorados em `testGlobalDevDebugUnitTest`).
- Build e assinatura: `flutter.bat build apk --flavor global --release --no-pub` gerou `segundamente_global_1.0.54_139.apk` (`127993347` bytes, SHA-256 `ef9d48df52ead4bace44c2fc4bfa4b8ad4d9e28e4a4275ede79965c5f1fc1e7b`). `aapt.exe dump badging` confirmou `app.segundamente`, `versionCode='139'`, `versionName='1.0.54'`, `sdkVersion='26'`, `targetSdkVersion='36'`. `apksigner.bat verify --print-certs` confirmou `V2 Signer: certificate DN: CN=Segunda Mente, O=Segunda Mente, C=BR` com SHA-256 `216c29ff2c784b10b6bdf60a792a00e2d96c46ccafd9e4cb986f3a5f2c1ee05f` (igual ao das releases anteriores). Galaxy S25 Ultra: `NOT_RUN`.

### Release v1.0.53+138 — Assistente ativo F14-01 a F14-03 no celular (2026-11-16)
- Notas completas em [docs/releases/v1.0.53.md](docs/releases/v1.0.53.md).
- Build e assinatura: `flutter.bat build apk --flavor global --release` gerou `segundamente_global_1.0.53_138.apk` (`127974975` bytes, SHA-256 `6140fb71a34479d480ca6c6cd3f793e520c5faf1c9fc47e8c4cf77b9b6d9cbbe`). `aapt.exe dump badging` confirmou `app.segundamente`, `versionCode='138'`, `versionName='1.0.53'`, `sdkVersion='26'`, `targetSdkVersion='36'`. `apksigner.bat verify --print-certs` confirmou `V2 Signer: certificate DN: CN=Segunda Mente, O=Segunda Mente, C=BR` com SHA-256 `216c29ff2c784b10b6bdf60a792a00e2d96c46ccafd9e4cb986f3a5f2c1ee05f` (igual ao das releases anteriores).
- Gates da F14 (`+142: All tests passed!`, ARB parity OK e `flutter analyze` zerado nos módulos da F14) executados antes do bump de versão; Galaxy S25 Ultra e suítes integrais seguem `NOT_RUN`.

### F14-01 a F14-03 — Assistente ativo no celular (`D-074`, 2026-11-16)
- **F14-01 (Configurações e Resumo Manhã/Tarde):** criados [active_assistant_settings.dart](lib/domain/models/active_assistant_settings.dart) (horários configuráveis, limites e faixa de silêncio cruzando meia-noite/temporária), [daily_briefing_builder.dart](lib/domain/use_cases/daily_briefing_builder.dart) (atrasadas, compromissos com hora e prioridades ordenadas exclusivamente a partir dos registros confirmados, sem LLM nem ocultação), persistência em [user_storage.dart](lib/utils/user_storage.dart) e [active_assistant_service.dart](lib/data/services/active_assistant_service.dart), e exposição em [todo_repository.dart](lib/data/repositories/todo_repository.dart) / [memex_router.dart](lib/data/repositories/memex_router.dart).
- **F14-02 (Cobrança de tarefas paradas há dias):** criado [stalled_task_detector.dart](lib/domain/use_cases/stalled_task_detector.dart) com limiar configurável, cálculo no fuso local, soneca individual da cobrança e ação opcional "Fazer hoje" via confirmação sem esconder a tarefa na lista ([todo_viewmodel.dart](lib/ui/todo/view_models/todo_viewmodel.dart)).
- **F14-03 (Sugestões das personas com limite de frequência + UI/l10n):** criados [persona_task_suggestion.dart](lib/domain/models/persona_task_suggestion.dart) e [persona_suggestion_governor.dart](lib/domain/use_cases/persona_suggestion_governor.dart) (limite diário, espaçamento mínimo e respeito ao silêncio), ferramenta opcional `SuggestTask` na iniciativa das personas ([character_initiative.dart](lib/domain/models/character_initiative.dart), [character_initiative_action_tools.dart](lib/agent/character_agent/character_initiative_action_tools.dart), [character_initiative_skill.dart](lib/agent/character_agent/character_initiative_skill.dart), [character_initiative_handler.dart](lib/data/services/task_handlers/character_initiative_handler.dart)) gerando apenas `TodoProposal` para revisão no [TodoProposalCard](lib/ui/todo/widgets/todo_proposal_card.dart), mais as telas [active_assistant_sheet.dart](lib/ui/todo/widgets/active_assistant_sheet.dart), [active_assistant_settings_page.dart](lib/ui/todo/widgets/active_assistant_settings_page.dart), botão/barra no [todo_screen.dart](lib/ui/todo/widgets/todo_screen.dart), entrada em [settings_page.dart](lib/ui/settings/widgets/settings_page.dart), busca em [settings_registry.dart](lib/data/services/settings_registry.dart) e localizações EN/PT (`app_en.arb`, `app_pt.arb`, `app_localizations*.dart`).
- **Verificações executadas após a edição final:**
  - `python scripts/check_arb_key_parity.py` → `ARB key parity OK across 1 locales.`
  - `flutter.bat analyze --no-pub lib/domain/models/active_assistant_settings.dart lib/domain/models/persona_task_suggestion.dart lib/domain/use_cases/daily_briefing_builder.dart lib/domain/use_cases/stalled_task_detector.dart lib/domain/use_cases/persona_suggestion_governor.dart lib/data/services/active_assistant_service.dart lib/ui/todo/ lib/agent/character_agent/ lib/data/services/task_handlers/character_initiative_handler.dart` → `No issues found! (9.8s)`
  - `flutter.bat analyze --no-pub lib/utils/user_storage.dart lib/data/repositories/todo_repository.dart lib/data/repositories/memex_router.dart lib/data/services/settings_registry.dart lib/domain/models/character_initiative.dart lib/ui/settings/widgets/settings_page.dart` → `No issues found! (28.1s)`
  - `flutter.bat test --no-pub --reporter compact test/domain/models/active_assistant_settings_test.dart test/domain/use_cases/daily_briefing_builder_test.dart test/domain/use_cases/stalled_task_detector_test.dart test/domain/use_cases/persona_suggestion_governor_test.dart test/data/services/active_assistant_service_test.dart test/ui/todo/ test/agent/character_initiative_skill_test.dart test/data/services/character_initiative_handler_test.dart test/data/services/settings_registry_todo_test.dart test/integration/floating_todo_flow_test.dart test/integration/todo_undo_flow_test.dart` → `+142: All tests passed!`
- **Não executado nesta rodada (`NOT_RUN`):** validação no Galaxy S25 Ultra, suíte completa do repositório e `flutter analyze` integral; integrações dependentes de `F13-04` (Calendar) e `F12-06` (Lumen).

## Como registrar evidência

Adicione uma subseção datada em "Evidências recentes" com o comando, a saída, o aparelho e o que ficou `NOT_RUN`. Quando uma fase fechar ou a seção passar de umas 15 entradas, mova as evidências antigas para um novo arquivo em `docs/arquivadas/state/` e deixe aqui só o link.
