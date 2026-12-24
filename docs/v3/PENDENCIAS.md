# Pendências e Bloqueios — Segunda Mente 3.0

- **S25 Ultra físico:** validações de notificação, voz, segundo plano, F14-04/F14-09, Órbita e recortes visuais ficam `NOT_RUN` (não controlar dispositivo nesta tarefa).
- **V3-01 — Tipografia serifada embarcada:** `TodayTabScreen`, `InboxTabScreen`, `HorizonteActivitySheet`, `HorizonteCaptureSheet`, `LockScreen` e `UserSetupScreen` usam `fontFamily: 'Georgia'` com fallback do sistema Android até eventual fonte serifada licenciada ser adicionada em `pubspec.yaml`.
- **V3-01 — Commit/push:** pendente de revisão independente antes de commitar ou enviar.
- **V3-02 — Semana elástica:** `HorizonteWeekStrip` testado isoladamente; ainda precisa ser ligado como **filtro funcional** real no `TodoScreen` (não apenas exibição visual).
- **V3-04 — `EngineRunRecorder`:** implementação atual é privada/volátil em memória sem consumidor de UI real ligado em Atividade, Diagnóstico, Insights ou `Caixa`.
- **V3-05 — Dispensas e falhas de conversa:** falta persistir/incrementar dispensas reais no fluxo produtivo (ligar `isPausedByDismissals`) e tratar falhas da conversa ponta a ponta.
- **Remoção dos dois atlas antigos:** sob responsabilidade de outro agente; esta execução usa exclusivamente `docs/v3/atlas.html` e `docs/v3/palco.html`.
- **OAuth externo (V3-08):** Outlook, Gmail, Drive e GitHub dependem de credenciais/consentimento do dono; implementar com fakes e interfaces limpas.
