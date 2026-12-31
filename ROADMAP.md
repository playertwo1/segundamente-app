# ROADMAP — Segunda Mente

Índice das fases. Cada fase tem o próprio documento, com subfases, critérios e portão: as abertas ficam em [docs/roadmap/](docs/roadmap/) e as concluídas em [docs/arquivadas/roadmap/](docs/arquivadas/roadmap/). Abra só o arquivo da fase em que estiver trabalhando.

**Leia também:** [STATE.md](STATE.md) (estado e próxima ação) · [docs/DECISIONS.md](docs/DECISIONS.md) (decisões) · [docs/WATCHDOG.md](docs/WATCHDOG.md) (regras, estados e prioridades) · [PROJECT.md](PROJECT.md) (escopo)

**Atualizado:** 2026-12-29. Se este resumo divergir do arquivo da fase ou de uma evidência posterior em STATE.md, valem o arquivo da fase e a evidência.

## Ordem de trabalho

1. **F14 e F15:** executar a fila `F14-04` a `F14-09` (priorizada e autorizada pelo dono em 2026-12-20, em ordem sequencial `04 → 05 → 06 → 07 → 08 → 09`) e validar no Galaxy S25 Ultra o que já tem código (assistente ativo, chat flutuante, widgets, painel rápido, bolha).
2. **F19:** conversa natural, em REVIEW. O dono mandou fechar com os comentários empatados (D-094). Falta conferir no S25 a mensagem diária das 9h de 2026-12-24 (F19-05).
3. **F20:** conversa coletiva entre personas, em REVIEW (D-101 e D-102). Falta concluir interrupções e réplicas da F20-07 no S25.
4. **F21:** vozes distintas das personas, aprovada pelo dono em 2026-12-29 (D-103). Piloto de 5 personas nos 4 canais liberado para começar em branch própria logo após commitar a D-102.
5. **F12:** sync com o Lumen. Depois do checkpoint da ponte, segue a tabela da fase.
6. **F13:** Google, quando o dono criar o projeto Google Cloud.
7. **Pausadas por D-050:** F9 e F10, sem perda; retomar exige nova decisão. A F5V foi retomada (D-105) e espera o S25. F8 segue BLOCKED.

O lado desktop (Lumen) tem [roadmap próprio](https://github.com/playertwo1/lumen/blob/main/docs/ROADMAP-FORK.md).

## Fases abertas

| Fase | O que faz | Estado |
|---|---|---|
| [F1 — Registro de modelos](docs/roadmap/F1-registro-de-modelos.md) | Catálogo de modelos, provedores e troca de modelo | IN_PROGRESS: critério do MVP cumprido, 4 subfases extras abertas |
| [F2 — Chat, voz e importação](docs/roadmap/F2-chat-voz-e-importacao.md) | Conversa persistente, voz e arquivos importados com consentimento | IN_PROGRESS: critérios do MVP cumpridos, 8 subfases extras abertas |
| [F3 — Extração e relatório](docs/roadmap/F3-extracao-e-relatorio.md) | Relatório editável e fiel às fontes, com itens não confirmados por padrão | IN_PROGRESS: critério do MVP cumprido, 3 subfases extras abertas |
| [F5V — Redesign visual](docs/roadmap/F5V-redesign-visual.md) | Direção Horizonte vivo aplicada nas telas existentes | IN_PROGRESS (D-105) |
| [F7 — Voz contínua e ponte CLI](docs/roadmap/F7-voz-continua-e-ponte-para-clis-oficiais.md) | Voz full duplex, modelo local e integração com CLIs oficiais | IN_PROGRESS: F7-03 DONE; F7-02 adiada (D-041); F7-06 BLOCKED |
| [F8 — NotebookLM](docs/roadmap/F8-notebooklm.md) | Exportar conteúdo escolhido para o NotebookLM via Google Doc | BLOCKED: pós-MVP sem previsão (D-055) |
| [F9 — Meeting Decoder](docs/roadmap/F9-meeting-decoder.md) | Conversas e PDFs viram relatórios revisáveis, tarefas e encaminhamentos | PAUSED (D-050) |
| [F10 — Criação nos comentários](docs/roadmap/F10-criacao-a-partir-das-conversas-nos-comentarios.md) | Conversas com personas desenvolvem documentos e imagens | PAUSED (D-050) |
| [F12 — Sync com o Lumen](docs/roadmap/F12-sync-com-o-lumen.md) | Celular e Lumen trocam tarefas, notas, conversas e personas por relay e caixa de correio | IN_PROGRESS (D-066): F12-02 a F12-05 DONE |
| [F13 — Google](docs/roadmap/F13-google.md) | Login Google, backup semanal no Drive e Google Calendar | BLOCKED: falta o projeto Google Cloud do dono (D-055) |
| [F14 — Assistente ativo](docs/roadmap/F14-assistente-ativo.md) | Resumos de manhã e de tarde, cobrança de tarefas paradas e sugestões das personas | REVIEW (D-074) · `F14-05` a `F14-08` em REVIEW (130 testes F14 + `flutter analyze` OK em 2026-12-20); `F14-04` e `F14-09`: agendamento conferido no S25; entrega automática NOT_RUN |
| [F15 — Widget e atalhos Android](docs/roadmap/F15-widget-e-atalhos-android.md) | Widget redimensionável, chat flutuante, painel rápido e minicápsula | F15-01 DONE; F15-02 a F15-08 com código; fluxos principais dos widgets e do painel rápido PASS no S25 em 2026-12-23, com itens NOT_RUN |
| [F16 — Ponte Bluetooth LE com a placa ESP32-S3 AMOLED](docs/roadmap/F16-ponte-placa-esp32.md) | Pareamento PIN, sync de tarefas, notificações e config da placa via BLE GATT | CANCELLED (D-082): a placa saiu do BLE; a F17, que a substituiu, foi removida em 2026-12-23 (D-092) |
| [F19 — Conversa natural](docs/roadmap/F19-conversa-natural.md) | Assistente e personas escrevem sem vícios de texto de IA, com regras adaptadas do Humanizer | REVIEW (D-094): só falta a F19-05, que depende da mensagem diária no S25 |
| [F20 — Conversa coletiva](docs/roadmap/F20-conversa-coletiva.md) | Quantas personas o assunto pedir falam, respondem umas às outras e param sozinhas | REVIEW (D-101, D-102): F20-01 a F20-06 DONE; F20-07 em validação no S25 |
| [F21 — Vozes distintas das personas](docs/roadmap/F21-vozes-das-personas.md) | Piloto de 5 personas sem bajulação nos 4 canais, atrás de chave reversível e prova cega curta | READY (D-103): F21-01 liberada após commit local da D-102; expansão (F21-07) condicional a CP1 |

## Backlog planejado

| Plano | Estado e sequência proposta |
|---|---|
| [Melhorias selecionadas do Memex](docs/roadmap/melhorias-memex.md) | BACKLOG. Primeiro proteger o acesso local a anexos, depois tratar captura offline. Medir a linha do tempo antes de decidir sobre a otimização e reavaliar fixados quando houver demanda. |

## Definições concluídas com implementação pendente

| Plano | Estado |
|---|---|
| [F18 — Assistente pessoal Android](docs/roadmap/F18-assistente-android/README.md) | F18-00 IN_PROGRESS ([inventário](docs/fases/F18-00-inventario.md)); demais em BACKLOG · Planejamento aprovado em 15/12/2026 (D-086–D-089). Piloto 00–06 após os pré-requisitos de F14, F15 e F12. Expansão 07–11 condicionada ao aceite no S25 e Windows. |
| [Google Agenda e Google Tasks com o Bento](docs/fases/google-agenda-tasks-bento.md) | Definição de integração encerrada em 29/11/2026. Implementação e aceite entre os três produtos pendentes. |

Ideias aprovadas para pensar depois, sem autorização de implementação: [docs/roadmap/IDEIAS-FUTURAS.md](docs/roadmap/IDEIAS-FUTURAS.md).

## Fases concluídas (arquivadas)

| Fase | O que fez | Fechada em |
|---|---|---|
| [F0 — Fundação](docs/arquivadas/roadmap/F0-fundacao.md) | Fork do Memex, identidade, licença e ambiente | 2026-11-03 |
| [F4 — Exportação](docs/arquivadas/roadmap/F4-exportacao.md) | O mesmo relatório em Markdown, PDF e DOCX, com compartilhamento | 2026-11-04 |
| [F5 — Fechamento do MVP](docs/arquivadas/roadmap/F5-fechamento-do-mvp.md) | Aceite dos sete critérios no S25, privacidade, desempenho e auditoria | 2026-11-05 |
| [F6 — Memória longitudinal](docs/arquivadas/roadmap/F6-memoria-longitudinal.md) | Busca semântica, tópicos, histórico de mudanças e encaminhamentos | 2026-11-06 |
| [F11 — Todo robusto](docs/arquivadas/roadmap/F11-todo-robusto-celular.md) | Lista única com Hoje/Próximas/Atrasadas, repetição, subtarefas, alarmes e confirmação da IA | 2026-11-14 |

Histórico das mudanças de escopo do roadmap: [docs/arquivadas/roadmap/historico-de-escopo.md](docs/arquivadas/roadmap/historico-de-escopo.md).
