# Execução — Segunda Mente 3.0 / Horizonte

**Início:** 2026-12-20
**Branch base:** `feat/horizonte-personas-v3`
**Referências atuais:** `docs/v3/atlas.html` e `docs/v3/palco.html` (remoção dos dois atlas antigos e correção de links sob responsabilidade de outro agente).

## Matriz de Fatias (Estado Real Auditado)

| Fatia | Escopo | Estado | O que existe / O que falta |
|---|---|---|---|
| V3-01 | Base e orientação (`01-01…12`) | `REVIEW` | Shell 4 abas (`Hoje`, `Tarefas`, `Diário` [inicial], `Caixa`), `HorizonteBottomNavBar`, `HorizonteHeader`, `HorizonteLandscapeBanner` (*Última luz* interativo), `HorizonteActivitySheet` (`01-02`), `HorizonteCaptureSheet` (`01-03`), `showHorizonteRecoverySheet`, rascunho preservado em `FloatingCaptureScreen`/`FloatingCaptureViewModel` (`01-04`), busca de **Todo** em `GlobalSearchScreen`/`GlobalSearchViewModel` (`01-05`), `MainMenuDrawer` agrupado em **Biblioteca / Inteligência / Conta** (`01-08`), `LockScreen` (`01-07`), `LanguagePickerSheet` (`01-06`), `RadialMenu` com respeito a movimento reduzido e índice seguro (`01-10`), `SpeechModelDownloadSheet` (`01-11`), `UserSetupScreen` com onboarding local sem IA obrigatória (`01-12`). Faltam: validação no S25 Ultra, fonte serifada embarcada (hoje usa `Georgia` com fallback do sistema), e integração de stages reais de V3-04/V3-05 em `Hoje`/`Caixa`. |
| V3-02 | Planejar e concluir (`02-01…11`) | `PARTIAL` | `plannedDay` em `TodoItem`, `HorizonteWeekStrip` e `InkCheckmark` criados e testados isoladamente. **Atenção:** `HorizonteWeekStrip` ainda não está ligado como filtro funcional no `TodoScreen` (distinguir visual de filtro real). Falta desfazer conclusão, repetição, troca de trilho e Eclipse. |
| V3-03 | Diário e recuperação (`03-01…21`) | `PENDING` | `VoiceWaveformBar` criado isoladamente. Falta ligar no player real do Diário, Tinta sonora, Revelação, correções, glossário, memória, versões e compartilhar. |
| V3-04 | Resultados e entregas (`04-01…09`) | `PARTIAL` | `EngineRun`, `EngineRunRecorder`, `EventTrailIndicator` e `ConstellationLinks` criados. **Lacuna registrada:** `EngineRunRecorder` é hoje um gravador privado em memória/volátil sem consumidor de UI real ligado em Atividade, Diagnóstico, Insights ou `Caixa`. |
| V3-05 | Contato útil e controlado (`05-01…08`) | `PARTIAL` | Silêncio padrão `21:00–08:00`, `isPausedByDismissals`, `showHorizonteSuggestionSheet` e `PrivacyCurtain` criados. **Lacunas registradas:** dispensas sem incremento/persistência real no fluxo produtivo e falhas de conversa não tratadas ponta a ponta; falta Margem viva e Roda de personas. |
| V3-06 | Vínculo confiável (`06-01…04`) | `PENDING` | Depende de validação bilateral / S25. |
| V3-07 | Conversa local/PC, voz e missão (`07-01…13`) | `PENDING` | Depende de F12/S25. |
| V3-08 | Conexões progressivas (`08-01…10`) | `PENDING` | Depende de cadastro OAuth do dono. |
| V3-09 | Ajustes e regressão (`09-01…27`) | `PENDING` | Pendente revisão das telas de ajustes e validação completa no S25. |
