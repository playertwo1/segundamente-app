# Decisões (ADR leve)

Só escolhas caras de desfazer ou que outro agente poderia contestar. Nova decisão = próximo número. Decisão substituída não é apagada: marcar `SUPERSEDED` e apontar a nova. Registro completo das perguntas: [questionario/2026-11-02-segunda-memoria.md](questionario/2026-11-02-segunda-memoria.md).

Decisões substituídas (`SUPERSEDED`) ou já cumpridas, que só abriam, ordenavam ou fechavam fases e subfases encerradas, ficam em [arquivadas/decisoes/DECISIONS-arquivadas.md](arquivadas/decisoes/DECISIONS-arquivadas.md). Os números não são reutilizados.

| ID | Data | Assunto | Estado |
|---|---|---|---|
| D-001 | 2026-11-02 | Base: fork do Memex (Flutter) com F0 como portão | ACCEPTED |
| D-002 | 2026-11-02 | MVP = escopo "Prioridade atual"; full duplex, NotebookLM, grafo, ponte CLI fora | ACCEPTED |
| D-004 | 2026-11-02 | Provedores: OpenAI e Gemini via OAuth existente; Claude por chave de API opcional | ACCEPTED |
| D-005 | 2026-11-02 | Sem login Claude.ai por assinatura (termos da Anthropic); só via Claude Code oficial no PC (F7) | ACCEPTED |
| D-006 | 2026-11-02 | Nome do app e applicationId: "Segunda Mente" | ACCEPTED |
| D-007 | 2026-11-02 | Voz do MVP: STT na nuvem pelo modelo configurado; TTS do Android na F2; SenseVoice não cobre pt-BR | ACCEPTED |
| D-008 | 2026-11-02 | Docs de planejamento vivem na `main` do fork; só os arquivos úteis do kit ideias_standard | ACCEPTED |
| D-011 | 2026-11-03 | Áudio: transcrição pelo endpoint do ChatGPT; o canal de chat nunca recebe áudio | ACCEPTED |
| D-012 | 2026-11-03 | O app tem só inglês e português | ACCEPTED |
| D-014 | 2026-11-03 | Ideias do Memos: quatro entram na F6 (F6-05 a F6-08); o resto fica fora | ACCEPTED |
| D-015 | 2026-11-03 | Login OAuth Claude (PKCE local) e Claude Sonnet/Opus 5.5 High via Google OAuth | ACCEPTED |
| D-016 | 2026-11-03 | Ideias do Daedalus Echo: Whisper local multilíngue, extrator de tarefas robusto, recuperação por tópicos, agenda; o resto fica fora | ACCEPTED |
| D-017 | 2026-11-03 | Direção visual móvel AMOLED, editorial e sem barra inferior persistente | SUPERSEDED em parte por D-104 |
| D-018 | 2026-11-03 | Ideias do anarlog: prompts de resumo, correção conservadora, dicionário, legenda SRT/VTT e transparência dos provedores; o resto fica fora | ACCEPTED |
| D-020 | 2026-11-03 | Mecanismo de fallback resiliente entre modelos e provedores (FallbackLLMClient) | ACCEPTED |
| D-023 | 2026-11-04 | Sem espelho chinês no download do modelo de voz | ACCEPTED |
| D-024 | 2026-11-04 | Remover tudo que é da China: provedores, sabores `cn*`, geocoding Amap e transcrição local SenseVoice | ACCEPTED |
| D-025 | 2026-11-04 | Revisar as pranchas 17, 19, 20 e 22 sem inventar capacidades | ACCEPTED |
| D-026 | 2026-11-04 | Implementar parcialmente as pranchas 17, 19, 20 e 22 na F5V | ACCEPTED |
| D-027 | 2026-11-04 | Ajustes encontrados na revisão das pranchas e decisão sobre bloqueio por PIN | ACCEPTED |
| D-028 | 2026-11-04 | Microfone explícito na conversa, transcrevendo para revisão | ACCEPTED |
| D-029 | 2026-11-04 | Planejar F9 — Meeting Decoder, sem abrir o MVP nem autorizar código | ACCEPTED |
| D-030 | 2026-11-04 | Ampliar F9 com PDFs, Todo, destinos de tarefas e relatórios PDF/DOCX | ACCEPTED |
| D-032 | 2026-11-05 | F7 sem ponte para CLIs: o login ChatGPT/Codex já existente basta | ACCEPTED |
| D-033 | 2026-11-05 | `daedalus-echo` só como referência; F7-02 passa a medir IA no aparelho, não Ollama | ACCEPTED |
| D-037 | 2026-11-05 | F10 detalhada por questionário; exportador com biblioteca de PDF entra já na F4 | ACCEPTED |
| D-038 | 2026-11-05 | Critério 7 sem segunda confirmação para anexos do chat; critério 6 sem prova de troca de modelo | ACCEPTED |
| D-039 | 2026-11-06 | Busca semântica local com MiniLM-L12 int8, opcional e baixada sob demanda | ACCEPTED |
| D-041 | 2026-11-06 | Adiar a F7-02 (modelo local) e guardar como reserva; nada implementado | ACCEPTED |
| D-042 | 2026-11-06 | F9 aberta: PDF lido pelo modelo (ChatGPT), Todo própria, só imagens do dono, JSON sim e ICS só sob pedido, só Android | ACCEPTED; lembretes e "só Android" substituídos por D-052/D-053 |
| D-043 | 2026-11-07 | Follow-up e tarefa viram uma coisa só | ACCEPTED |
| D-044 | 2026-11-07 | Retirar a exportação em JSON do relatório | ACCEPTED |
| D-049 | 2026-11-11 | Voz duplex: interrupção por toque, microfone fechado enquanto o app fala | ACCEPTED |
| D-050 | 2026-11-13 | Expansão: Todo robusto no celular + Lumen no notebook; ordem, pausas e assistente ativo | ACCEPTED |
| D-051 | 2026-11-13 | Todo robusto: lista única, recursos, atalhos de dia/hora e IA que propõe com confirmação | ACCEPTED |
| D-052 | 2026-11-13 | Lembretes de tarefa disparados pelo próprio app (substitui D-042 no item lembretes) | ACCEPTED |
| D-053 | 2026-11-13 | Desktop: fork do Coucou renomeado Lumen, no repositório do fork, com IA própria e e-mail pessoal | ACCEPTED |
| D-054 | 2026-11-13 | Sync: relay do Coucou + caixa de correio no Cloudflare; escopo, avisos e backup semanal | ACCEPTED |
| D-055 | 2026-11-13 | Google: login próprio, Drive (backup) e Calendar; NotebookLM pós-MVP sem previsão | ACCEPTED |
| D-067 | 2026-11-15 | Repositório `playertwo1/segundamente-app` público; atualizador Android sem token GitHub (substitui D-046) | ACCEPTED |
| D-077 | 2026-11-18 | Whisper large-v3 turbo em português substitui o Parakeet na transcrição local | ACCEPTED |
| D-078 | 2026-11-18 | Bolha nativa nas Configurações da versão pública e refinamento de movimento e tipografia | ACCEPTED |
| D-079 | 2026-11-19 | Widget mostra tarefas sem data nas vagas e atalhos retomam a conversa principal | ACCEPTED |
| D-080 | 2026-11-19 | Nome público 1.0.7 e número de compilação somente para controle de atualizações | ACCEPTED |
| D-104 | 2026-12-30 | Horizonte vivo: paisagem, barra em pílula, Gelasio e contrato de movimento | ACCEPTED |
| D-105 | 2026-12-31 | Implementação do Horizonte vivo | ACCEPTED |
| D-106 | 2026-12-31 | CP1 das vozes aprovado pelo dono com 22/30, sem rodada 3 | ACCEPTED |
| D-107 | 2026-12-31 | Vozes distintas ligadas por padrão | ACCEPTED |
| D-108 | 2026-12-31 | Na conversa coletiva, a regra de cada persona manda na forma da fala | ACCEPTED |

## D-001 — Base: fork do Memex
- Contexto: Memex já traz diário/chat, banco local (Drift/SQLite), provedores e OAuth. Licença GPL-3.0.
- Decisão e motivo: usar o fork; app pessoal, então a GPL só pesa se distribuir o APK. Se build, licença ou teste no S25 falharem, reavaliar.
- Descartado: comparar 3 bases antes; app novo do zero.

## D-004 / D-005 — Autenticação
- Contexto: o usuário não usa chave de API. O fork reaproveita o `client_id` dos CLIs oficiais (Codex e Gemini) para OAuth.
- Decisão e motivo: manter esses dois logins no MVP, com risco registrado (podem quebrar ou violar termos; testar na F1-04). A Anthropic não permite login Claude.ai em apps de terceiros (code.claude.com/docs/en/legal-and-compliance, lido em 2026-11-02), então Claude fica com chave de API opcional.
- Descartado: fluxo próprio de login Claude.ai.
- Risco de termos, registrado na F1-04 em 2026-11-02: o login da OpenAI é PKCE com o client_id público do Codex CLI (`app_EMoamEEZ73f0CkXaXp7hrann`), emissor `https://auth.openai.com` e redirect `http://localhost:1455/auth/callback`. O do Gemini usa o client do Gemini CLI e o redirect `http://localhost:8085/oauth2callback`. Esses clientes pertencem aos CLIs oficiais. A OpenAI e o Google podem revogar o fluxo, trocar o client ou tratar o uso fora do CLI como fora dos termos. A Segunda Mente não tem um client OAuth próprio. Se o login quebrar, a alternativa do MVP é chave de API.
- `gemini_auth_service.dart` também traz um client secret. Esse valor não entra em documento, log, estado nem chat.
- O login em si não foi executado, nem no emulador nem no S25. Esta nota não prova que o login funciona.

## D-007 — Voz do MVP
- Contexto: o fork tem STT local por sherpa-onnx (SenseVoice zh/en/ja/ko/yue) e STT na nuvem, que envia o áudio ao modelo configurado. Não há TTS.
- Decisão e motivo: no MVP, a fala em português usa a transcrição na nuvem (`SpeechTranscriptionService`), no modelo que o usuário já escolheu. A resposta em áudio, opcional, usa o TTS do Android na F2-02. O modelo local SenseVoice fica disponível, mas não é o caminho do pt-BR.
- Descartado: trocar o SenseVoice por outro modelo nesta fase; voz full duplex (continua na F7).

## D-006 — Identidade de instalação
- Decisão e motivo: o app se chama Segunda Mente. Os `applicationId` passam a ser `app.segundamente`, `app.segundamente.cn`, `app.segundamente.early`, `app.segundamente.cn.early`, `app.segundamente.dev` e `app.segundamente.cn.dev`.
- O namespace Kotlin e os method channels continuam `com.memexlab.memex`. Eles identificam código nativo, não o pacote instalado. Renomeá-los fica fora da F0-03.
- Assinatura de debug usa o keystore de debug do Android SDK, fora do repositório. `android/key-*.properties`, `*.jks` e `*.keystore` já estão no `.gitignore` e não há nenhum desses arquivos versionado. Keystore de release não foi criado.

## D-011 — Áudio pelo ChatGPT
- Contexto: em 2026-11-03, no S25, o canal `chatgpt.com/backend-api/codex` respondeu `400 Audio input is not available` com `gpt-5.6-sol` e com `gpt-6-luna`. Um áudio gravado no histórico da conversa repetia o erro em todas as chamadas seguintes.
- Decisão e motivo: o canal de chat nunca recebe áudio (`CodexResponsesClient` troca por uma nota de texto). A transcrição usa `POST chatgpt.com/backend-api/transcribe` com o mesmo token do OAuth, e só o texto vai ao modelo. Testado em 2026-11-03 com um áudio pt-BR sintético: devolveu a frase correta. Isso cumpre D-007 (STT na nuvem pelo modelo configurado) sem depender do SenseVoice.
- Risco: o endpoint não é documentado e pode mudar ou ser bloqueado. Duração e tamanho máximos não foram medidos; a gravação de ~50 min é `NOT_RUN`.
- Descartado: enviar o áudio no canal de chat; chave de API do Gemini só para áudio (fica como reserva se o endpoint cair).

## D-012 — Idiomas
- Decisão e motivo: o app tem só inglês (`en`) e português (`pt`). As outras 16 línguas, incluindo o chinês, saíram do código, das galerias de cartão e dos testes (commit `73feb20`). Texto em outro idioma cai no inglês. Pedido do dono, que usa só pt-BR.
- As buscas de local pedem nomes no idioma do app, e não mais em chinês.
- Descartado: manter as demais línguas como reserva.

## D-014 — Ideias do Memos
- Contexto: `usememos/memos` (MIT, Go e React, self-hosted, 64 mil estrelas) foi comparado com o app em 2026-11-03. Só o README, o CONTEXT.md e os arquivos `.proto` foram lidos.
- Decisão e motivo: entram na F6 quatro ideias que cabem no produto local de uma pessoa: tags hierárquicas (F6-05), filtros por propriedade e visões salvas (F6-06), prévia de links (F6-07) e mapa de atividade (F6-08). Só as ideias são aproveitadas, nenhum código.
- Fora: espaços e colaboração, comentários, reações, links públicos, vários usuários, servidor/Docker/API/webhooks/MCP, Web Clipper e bot do Telegram (o Compartilhar do Android cobre o mesmo uso). Biblioteca de anexos fica em Ideias futuras.

## D-015 — Login OAuth do Claude e acesso a Claude 5.5
- Contexto: O usuário solicitou explicitamente suporte a Claude por OAuth e aos modelos Claude Haiku 5.5, Sonnet 5.5 e Opus 5.5.
- Decisão e motivo: Integrado serviço OAuth para Claude com PKCE e servidor local de callback na porta 1455 e deep link `memex://`. Além disso, os modelos Claude Sonnet 5.5 High e Claude Opus 5.5 High foram adicionados diretamente pelo provedor Google OAuth (Vertex), com cota de 100% e sem o bloqueio de rate-limit de 5 horas do Claude OAuth direto. Validado com resposta real no Galaxy S25 Ultra em 1484ms.

## D-016 — Ideias do Daedalus Echo
- Contexto: `DaedalusApps/daedalus-echo` (MIT, Kotlin e Compose, 12 estrelas, último push em 2026-08-25) é um gravador 100% local: Whisper por sherpa-onnx, Gemma 3 1B por MediaPipe, embeddings com Universal Sentence Encoder, busca por significado, tarefas extraídas e mapa de tópicos. Foram lidos o README, o CHANGELOG, `ModelConfig.kt`, `TranscriptionService.kt`, `EmbeddingService.kt`, `GraphRetrieval.kt`, `TodoExtraction.kt` e `CalendarIntegration.kt`. Nada foi executado.
- Decisão e motivo: entram só ideias, nenhum código (outra linguagem e outra arquitetura). Entram: Whisper multilíngue local (F2-11), extrator de tarefas robusto com deduplicação (F3-07), recuperação por tópicos com piso de relevância (F6-09) e "adicionar à agenda" (F6-11). Os embeddings no aparelho ficam como F6-10 `BACKLOG`.
- Cuidado que o Echo mostra: o Whisper dele é `base.en`, só inglês, com o idioma fixo em `en`, e o Universal Sentence Encoder é centrado em inglês. Para português é preciso um modelo Whisper multilíngue e um embedder que cubra português. Nenhum dos dois foi medido.
- Fora do MVP: Gemma 3 1B local (555 MB, qualidade em pt-BR desconhecida; fica na F7 com Ollama), conversa por voz mãos-livres (F7), mapa global de tópicos (Ideias futuras).
- Descartado: copiar a arquitetura offline total. O nosso produto usa o modelo que o dono escolheu (D-002, D-004).

## D-017 — Direção visual móvel
- **Substituída em parte pela [D-104](#d-104--horizonte-vivo-direção-visual-e-movimento-2026-12-30)** (barra inferior, tipografia, paisagem e movimento).
- Contexto: em 2026-11-03 o dono aprovou a versão v3 das referências AMOLED após comparar com interfaces oficiais do Apple Journal, Day One e Things.
- Decisão: usar fundo preto AMOLED, texto marfim e cinza, âmbar/cobre como acento, composição editorial com listas abertas e divisores finos, tipografia compacta com escala do sistema preservada e ícones coerentes com rótulos. A navegação global não terá barra inferior persistente; os destinos ficam no menu do cabeçalho e em ações contextuais. O chat terá acesso explícito com “Conversar” e “Conversar com a Segunda Mente”.
- Fonte de implementação: [DESIGN.md](../DESIGN.md) e as dez pranchas em `.impeccable-mobile/references/amoled-v3-ios/`.
- Limite: a decisão aprova a direção visual, não declara a implementação pronta. Antes de mudar o roteamento, mapear o menu às rotas existentes; manter acessibilidade, fluxos atuais e testes de widget. F5-04 conclui apenas a documentação; a implementação e suas evidências ficam na fase F5V (D-021).
- Descartado: a exploração v1/v2 com paleta azul e navegação inferior pesada.


## D-018 — Ideias do anarlog
- Contexto: `fastrepl/anarlog` (antes Hyprnote; MIT; Tauri, React e Rust; ~9,8 mil estrelas; último push em 2026-11-01) é um bloco de notas de reunião local, alternativa ao Granola. Foram lidos o README, a documentação (`docs/*.mdx`), a lista de crates e os prompts de `crates/template-app/assets` (`enhance`, `title`, `transcript-patch`, `chat`). Nada foi executado.
- Decisão e motivo: entram só ideias; o código é Rust e Tauri para desktop, e o nosso é Flutter. Entram: tela que mostra qual provedor transcreve e qual resume (F1-09), importação de legenda `.srt` e `.vtt` (F2-12), dicionário de termos (F2-13), regras de prompt do resumo com regenerar (F3-08) e correção conservadora da transcrição (F3-09).
- Licença: o anarlog é MIT e o nosso fork é GPL-3.0, então copiar texto de prompt é permitido com o aviso de licença. Preferimos reescrever em português e testar com as nossas amostras. O diretório `enterprise/` tem licença comercial e não pode ser usado.
- Fora: captura do áudio do sistema e do PC (o Android não permite), calendário e contatos do Google e do Outlook, sincronização, compartilhamento e cobrança (Supabase e Stripe), importação do histórico de outros apps, ditado global e a licença enterprise. O app de celular deles não foi lido.
- Ficam em ideias futuras: separar falantes (diarização e voiceprint, modelos pesados), CLI e servidor MCP (F7) e detecção do idioma do resumo (hoje o app tem só en e pt).

## D-020 — Fallback resiliente entre modelos e provedores
- Contexto: se o provedor ativo falhar (HTTP 429 rate limit, 500/503/529 sobrecarga, timeout de rede ou falta de cota), os agentes ou chats do usuário falhavam diretamente. O usuário pediu um fallback automático (ex.: se o ChatGPT parar de responder, vai para o Claude; se o Claude parar de responder, vai para o Gemini).
- Decisão: criar `FallbackLLMClient` implementando `LLMClient`, operando em cascata ordenada. Se o provedor primário falhar, tenta sequencialmente os próximos candidatos autorizados com seus respectivos `ModelConfig`. Em streams, realiza failover transparente antes da emissão de dados. Adicionada chave de ativação e tela de reordenação de prioridade por drag-and-drop nas configurações de IA.
- Limite: se um modelo já começou a emitir texto em streaming antes de falhar, a transmissão parcial é encerrada com erro para não duplicar texto já exibido na UI.

## D-023 — Sem espelho chinês
- Contexto: em 2026-11-04 o dono viu o botão "China Mirror (Faster in CN)" no download do modelo de voz e pediu: "retire esse china, não vamos usar nada da China".
- Decisão: o download do modelo de voz vem só da release do GitHub (`k2-fsa/sherpa-onnx`). O caminho `hf-mirror.com`, a escolha de fonte e os textos dela saíram do app. Guarda em `test/data/services/speech_model_source_test.dart`.
- Em aberto (não alterado, depende do dono): o próprio modelo de voz é o SenseVoice (Alibaba/FunAudioLLM), que a F2-11 já planeja trocar por Whisper; os sabores Android `cn*` (`AppFlavor.isCN`, com Kimi como modelo padrão); os provedores Kimi, Qwen, DeepSeek, Zhipu, MiniMax, Seed e Mimo na lista de modelos.

## D-024 — Remover tudo da China
- Contexto: em 2026-11-04 o dono pediu "Retire tudo que tiver de China do aplicativo".
- Decisão: saíram os provedores Kimi, Qwen, Seed, Zhipu, DeepSeek, MiniMax e Mimo (tipos, textos, listas de modelos, parser de listagem), os modelos chineses das listas do OpenRouter e do Ollama, os sabores Android `cn`, `cnEarly` e `cnDev` (Gradle, `AppFlavor`, atualizador, CI, esquema `cn` do iOS), o geocoding Amap (fica só o OpenStreetMap; a config gravada com `amap` cai no OpenStreetMap) e a transcrição local SenseVoice (Alibaba).
- Configs gravadas com os provedores removidos são descartadas ao carregar, junto com as chaves no cofre (`LLMConfig.removedTypes`; teste em `test/utils/secret_storage_test.dart`). Agentes que apontavam para elas caem no padrão.
- Transcrição: sem modelo local até a F2-11 (Whisper multilíngue). `getUseLocalSpeechToText()` devolve sempre `false` e o interruptor saiu das configurações; a fala vai ao endpoint do ChatGPT (D-011). O código do `WhisperService`/`StreamingTranscriber` com SenseVoice continua no repositório, sem caminho de uso; a F2-11 o troca.
- Em aberto, depende do dono: serviço Memex AI (`typeMemex`, upstream); bibliotecas de autores chineses (`wechat_assets_picker`, `photo_manager`, necessárias ao seletor de fotos); comentários e palavras-chave de busca em chinês que permanecem no código (os aliases chineses do item de idioma foram removidos nesta retomada); `cn.xcconfig` e as configurações `cn` do `project.pbxproj` do iOS (não dá para validar no Windows); `state_util` ainda repara sessões antigas do DeepSeek.
- Continuação (2026-11-04): as galerias de exemplo e o prompt de transações agora usam locais/moedas fora da China; saíram também os aliases de busca em chinês da preferência de idioma. Comentários, dependências e dados existentes foram preservados.

## D-025 — Pranchas 15–23: redesenho do que existe, sem funções novas (2026-11-04)
- Contexto: as pranchas 15–23 mostram telas inteiras; parte delas pede funções que o sistema não tem.
- Decisão: implementar só o que tem suporte real (bloqueio com PIN e espera de 30 s após 3 erros; busca sobre `searchCards`/`searchPkmFiles`; atividade lida de `Tasks`; leitor; revisão antes de enviar; localização). Ficaram de fora, sem dado inventado: grupo "Memória" na busca, etapas/cancelar/tentar de novo em tarefas, Editar/Favoritar no leitor, mapa com tiles, compartilhar por proximidade.
- Pranchas 17, 19 e 20 e o import de DOCX seguem para as fases seguintes da F5V (e F2 para DOCX).

## D-026 — Implementação parcial das pranchas 17, 19, 20 e 22 (2026-11-04)
- Contexto: o dono pediu implementar o que faltava nas referências 17, 19, 20 e 22 sem criar capacidades que o app ainda não tem.
- Decisão de fase: 17 (insights) e 20 (tour/GUIAS) entram na F5V-02; 22 (importação de TXT) entra na F5V-03; 19 (prévia/compartilhamento) entra na F5V-04. As subfases continuam `IN_PROGRESS`; F5V-05 fica `NOT_RUN` sem validação e acessibilidade no S25.
- Limites: insights reutilizam as fábricas existentes; o mapa é geográfico e depende de coordenadas reais, sem grafo de conexões. O tour reaproveita `DemoOverlay`; `Memex Guide.md` é dado do usuário e não foi editado. O compartilhamento usa `ShareService` e a folha nativa sem opções não suportadas. A importação oferece lista, prévia, confirmação, progresso e falha para TXT; DOCX fica adiado porque F2-03 só cobre TXT.
- Evidência de testes: `flutter test test/ui test/l10n` teve 356 aprovações e 5 falhas; a base limpa reproduziu as mesmas cinco. A suíte completa teve 1.112 aprovações, 1 ignorado e 33 falhas, contra 1.074/1/34 na base. As falhas variaram entre duas execuções do mesmo teste de notificações no Windows; não houve nova área de falha nos componentes destas pranchas.

## D-027 — Revisão das pranchas 17/19/20/22 (2026-11-04)
- Corrigido: GUIAS escondia dos Recentes qualquer arquivo com "guia"/"guide" no caminho, mesmo fora da lista GUIAS; agora só some o que a lista já mostra (teste novo). "deepseek" saiu do exemplo de `keyIdHelper` (visível em Editar modelo), de duas strings sem uso e das palavras-chave da busca de configurações.
- Não alterado: `typeMemex` e as ~40 strings "Memex" do serviço oficial (aparecem com o flavor global; depende do dono), `state_util` (reparo de sessões antigas), caminhos reais `.memex`/iCloud nas strings de backup.
- Dispositivo (S25): bloqueio e pôster tinham defeitos que os testes não mostravam (sem Overlay/Navigator acima do app; texto na cor do divisor). Corrigidos; teste do bloqueio agora usa o mesmo posicionamento. Decisão do dono (2026-11-04): não quer PIN nem senha para entrar no app. O bloqueio fica desativado e sem entrada nas configurações (`AppLockSettingsPage` segue sem rota); o código da prancha 15 permanece, testado, mas fora do uso.

## D-028 — Microfone explícito na conversa (2026-11-04)
- Contexto: a gravação rápida só existia como toque longo no botão "+" da timeline; o dono não achou como mandar áudio.
- Decisão: o microfone da conversa grava e transcreve, devolvendo o texto ao campo para revisão (escolha do dono entre gravar-e-transcrever, gravar-e-enviar-arquivo e só expor o "Áudio" do menu). Não envia o arquivo de áudio ao modelo. Sem limite de duração: o transcritor na nuvem rejeita áudio longo (`shortcut:` no código).

## D-029 — Planejar F9 — Meeting Decoder (2026-11-04)
- Contexto: o dono pediu transformar a ideia Meeting Decoder numa fase estruturada, com subetapas, evidência, checklist e referências visuais quando necessárias.
- Decisão: incluir F9 como fase futura `BLOCKED`, fora do MVP. Ela reaproveita F3/F4/F6, começa por texto próprio ou transcrição já importada, exige evidência e confirmação individual, e planeja resumo, ideias, oportunidades, decisões, dúvidas, follow-ups, tarefas, imagens relacionadas e exportações JSON/ICS. IA fica opcional: sem ela, o app não inventa síntese semântica.
- Limites: o plano não autoriza implementação nem altera F5V/F6. Não acrescenta gravação de terceiros, transcrição de áudio na nuvem, inferência de responsável/prazo ou mensagens automáticas. Busca/geração de imagens e o sistema operacional desktop são decisões pendentes de F9-01; referência visual existente é reaproveitada quando suficiente.

## D-030 — Ampliar F9 — Meeting Decoder (2026-11-04)
- Contexto: o dono acrescentou resumos de conversas e PDFs, envio de tarefas/follow-ups para agenda/Todo, uma lista Todo própria e relatórios organizados em PDF/DOCX.
- Decisão: atualizar o plano F9 com PDF como entrada inicial, evidências por página, uma página Todo pessoal no menu existente, encaminhamento confirmado para Todo/calendário/lembretes e exportação PDF/DOCX reutilizando F4. Definir formatos adicionais, PDF escaneado/OCR, regras de destino e sistema desktop em F9-01.
- Limites: F9 continua `BLOCKED` e fora do MVP; esta decisão autoriza o planejamento, não código. A lista Todo do usuário fica separada da fila interna dos agentes. Criar tarefa/evento exige confirmação individual e as permissões necessárias.

## D-032 — F7 sem ponte para CLIs (2026-11-05)
- Contexto: `docs/fases/F7-01-viabilidade.md` propunha uma ponte opcional para Claude Code e Codex CLI. O dono respondeu que o acesso ao ChatGPT por OAuth via Codex, que o app já tem, "já está bom".
- Decisão: não haverá ponte desktop (F7-04) nem interface MCP (F7-05). O app segue com o login ChatGPT já existente; nenhum fluxo novo de credenciais. O limite dos termos permanece: sem login Claude.ai por assinatura (D-005).
- Em aberto, sem decisão: voz full duplex (F7-03) e Ollama (F7-02). Seguem `BLOCKED` até o dono pedir, e só com medição no S25/PC.
- F7-01 cumpre o objetivo (escopo decidido antes de código).

## D-033 — daedalus-echo como referência (2026-11-05)
- Contexto: o dono propôs https://github.com/DaedalusApps/daedalus-echo (MIT, Kotlin) como exemplo de conversa duplex. Pelo README e pela árvore de arquivos, ele é gravador + transcrição Whisper + resumo Gemma 3 1B + busca por embeddings; não tem voz sintetizada, VAD contínuo, cancelamento de eco nem interrupção (busca por `TextToSpeech`, `AcousticEchoCanceler`, `VOICE_COMMUNICATION` sem resultado).
- Decisão (escolha do dono): usar só como referência de IA no aparelho e embeddings. F7-02 passa de "Ollama no PC" para "medir modelo local no S25" (ex.: Gemma 3 1B, qualidade em pt-BR, RAM, latência, tamanho). Para F6-10, o Universal Sentence Encoder do projeto não está comprovado para português; candidatos a medir: USE multilingual (16 idiomas, inclui português) e EmbeddingGemma (100+ idiomas; tamanhos a confirmar). O Whisper `base.en` dele é só inglês e não serve.
- Limites: nenhum código, dependência ou download de modelo é autorizado; nada foi medido. O duplex (F7-03) continua sem exemplo e sem teste.

## D-035 — Serviço pago do Memex fora da interface; GPS de foto sob o interruptor de localização (2026-11-05)
- Contexto: o dono pediu "retire conectar pelo Memex e serviço oficial Memex, troque tudo por Segunda Mente" e deixou o GPS a meu critério. A auditoria da F5 achou que o GPS do EXIF de foto ia ao Nominatim e ao prompt do modelo sem passar pelo interruptor de localização.
- Decisão: `AppConfig.enableMemexModelService` passa a `false`; as rotas de configuração de modelo abrem sempre `AiServiceSetupPage`; 12 textos (pt e en) foram reescritos sem citar o serviço do Memex. O GPS de foto só é lido e enviado quando `LocationContextConfig.enabled` está ligado (padrão: desligado); sem ele a foto informa só a data.
- Limites: o código do serviço (`MemexAuthSection`, `MemexCloudService`) continua no repositório, inativo, para facilitar mesclar o upstream; apagar é decisão futura. Quem já tinha tag de local vinda de foto mantém o que foi gravado.
- Evidência: `test/data/services/image_exif_context_test.dart` (falha sem a trava), `test/ui/settings/widgets/ai_service_setup_page_test.dart`, `test/config/app_config_test.dart`.

## D-036 — Enriquecer conversas nos comentários e produzir materiais (2026-11-05)
- Contexto: o dono confirmou que quer desenvolver as conversas que surgem dos comentários das personas em documentos e registros, respondendo quando quiser e transformando o que foi construído em novos materiais.
- Decisão de produto: preservar esse ponto de entrada; permitir aprofundamento, criação e revisão por pedido na própria conversa, com saídas MD/PDF/DOCX, imagens e relatório ilustrado. Original, fontes, hipóteses, decisões e versões permanecem distinguíveis.
- Planejamento: F10 em BACKLOG, detalhada em [F10-criacao-nos-comentarios.md](fases/F10-criacao-nos-comentarios.md). Primeiro conversa/rascunho/exportação textual; depois imagens e relatório ilustrado. Reutilizar F3/F4/F6/F9 onde compatível, sem exigir Todo, NotebookLM ou desktop.
- Limites: este pedido autoriza estruturar a ideia no projeto. Não abre implementação, não altera a fase ativa nem amplia o MVP fechado. Prioridade de execução após MVP ou exceção explícita ainda precisa ser registrada. Provedor/custo de imagem e contratos persistidos ainda não estão decididos.
- Evidência: plano com mapa de código, contratos, etapas e casos de aceite. Funcionalidade e revisão independente: NOT_RUN.

## D-037 — Desenho da F10 e exportador compartilhado na F4 (2026-11-05)
- Contexto: avaliação crítica da F10 mostrou que o PDF anexado não fica no workspace (a persona vê só o resumo do cartão), que o prompt de resposta limita a persona a 1-2 frases e que o exportador da F4 troca aspas curvas, travessão e reticências por "?" no PDF e corta palavras no meio. O dono respondeu ao questionário [2026-11-05-f10-criacao-nos-comentarios.md](questionario/2026-11-05-f10-criacao-nos-comentarios.md) (D1–D24).
- Decisão de produto (F10): textos curtos e longos; PDF guardado no registro e transcrito por página pelo modelo do chat só quando o registro é discutido, com confirmação acima de um limite de páginas; respostas proporcionais ao usuário; outras personas podem entrar e debater entre si só depois de uma resposta do usuário, com no máximo 4 falas por mensagem dele; documento pedido por texto ou botão, a partir do fio do pedido, em voz neutra com créditos (outra voz sob pedido); busca automática de registros relacionados só envia o que o usuário confirmar na lista; cartão do documento no fio com tela própria, versões, revisão pelo fio ou pela tela e edição manual sem sobrescrita; exclusão da origem pergunta se apaga os documentos; modelo que não lê PDF gera aviso e documento com a limitação escrita.
- Mudança de regra: substitui, no plano da F10, "comentar não autoriza debate autônomo entre personas" pelo debate com o freio acima. Envio remoto continua exigindo escolha explícita (PROJECT.md).
- Prioridade: a F10 só começa depois do fechamento do MVP, na ordem conversa → PDF guardado → documento. Exceção: o exportador novo (pacote `pdf`, Apache-2.0, compatível com GPL-3.0, com a fonte Inter já empacotada) entra agora como F4-05 e passa a servir relatório de sessão, F10 e F9.
- Evidência: questionário concluído. Implementação da F10: NOT_RUN. F4-05: ver STATE.md.

## D-038 — Critérios 6 e 7 do MVP sem passos extras (2026-11-05)
- Contexto: no checklist da F5-01, o critério 7 esperava prévia "isto vai sair do telefone" também para anexos do chat, e o critério 6 esperava trocar o modelo do chat no S25 e reabrir conversas antigas.
- Decisão do dono: anexos do chat (foto, PDF, áudio) não precisam de segunda confirmação; vê-los na caixa de mensagem e tocar em enviar é a escolha explícita. A troca de modelo não precisa ser provada no aparelho.
- Mantido: prévia e confirmação na importação de TXT/arquivos e no "Gerar com o modelo" do relatório; itens nascem não confirmados; histórico em arquivo local, independente do provedor.
- Efeito: critérios 6 e 7 passam com a evidência já registrada no S25; F2-07 deixa de exigir prévia para anexos do chat.

## D-039 — Busca semântica local com MiniLM-L12 int8 (2026-11-06)
- Contexto: a medição da F6-10 (`docs/arquivadas/fases/F6-10-medicao.md`) mostrou ganho dos embeddings sobre a busca textual nas consultas reformuladas. Com as 24 notas reais do dono: acerto@3 de 0,83 (texto) para 0,92 (e5-small) e 1,00 (MiniLM); o MiniLM também recusou melhor o que está fora do tema (94% contra 67% de acertos acima do corte).
- Decisão do dono: usar o `paraphrase-multilingual-MiniLM-L12-v2` quantizado (int8, Apache-2.0, 118 MB).
- Desenho aceito para a F6-01: busca textual primeiro; a semântica só complementa quando o texto acha pouco, com corte de nota; recurso opcional e desligado por padrão. O modelo não vai no repositório nem no APK: é baixado sob demanda do repositório público `sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2`, em revisão fixa, com conferência de SHA-256; depois disso roda só no aparelho, sem enviar texto a ninguém. Dependência nova: `flutter_onnxruntime` (MIT, compatível com GPL-3.0).
- Limites: o corte de nota depende do corpus (no corpus sintético da F6-10 o resultado dos dois modelos foi o inverso), então o valor inicial é só um ponto de partida e precisa ser conferido no S25 com as notas do dono. O índice fica em memória no início (sem persistência). Bateria, tokenizador sobre texto fora do ASCII/NFKC e notas muito longas (truncadas em 128 tokens) seguem como limites conhecidos.
- Evidência: implementação e testes locais em STATE.md; convivência dos runtimes, busca no app e calibração do corte no S25 permanecem `NOT_RUN`.

## D-041 — Adiar o modelo local (2026-11-06)
- Contexto: a medição no PC mostrou o Gemma 3 1B fraco (8/40) e o Gemma 4 E2B melhor (até 23/40 no corpus da F9-02), ainda abaixo do que serve para classificar sozinho. O dono: "vamos deixar esse negocio para depois, coloque no rollback, nao vamos implementar isso agora".
- Decisão: a F7-02 volta a `BLOCKED` e vira reserva em "Ideias futuras". Nenhum código, dependência, sonda ou instalação no S25. Os arquivos baixados ficam só em `%TEMP%702` (fora do repositório).
- Reavaliar quando: o modelo remoto ficar caro/indisponível, ou o dono quiser voz/resumo sem nuvem. Antes, rodar o E4B com os dois prompts, comparar com o modelo remoto + regra da F3-07 e medir velocidade e RAM no S25.

## D-042 — Decisões da F9-01 e abertura da F9 (2026-11-06)
- Contexto: o dono pediu "vamos para o f09" e respondeu às perguntas de `docs/fases/F9-01-mapeamento.md` (seção 3). MVP e F6 estão fechados.
- Decisão (escolha do dono): (1) PDF é lido pelo **modelo configurado (ChatGPT)**, não por biblioteca local; não entra OCR local nem DOCX nesta fase. (2) Todo pessoal em **lista própria**, alimentada só por itens aprovados e ligada ao relatório de origem; lembretes e agenda pelas ações nativas existentes, um item por vez. (3) Imagens: **só as do dono**, com origem registrada; JSON de exportação sim (guarda a proveniência); ICS só quando houver pedido real. (4) **Só Android** agora; desktop fica para depois. Lembretes pelo `SystemActionService`, sem permissão antecipada (recomendação aceita por falta de objeção).
- Consequências: o cliente `codex_responses_client.dart` já envia PDF (`input_file`, base64); o `gemini_oauth_client.dart` descarta PDF, então o app deve avisar quando o modelo ativo não lê PDF. O PDF sai do aparelho para o provedor, então exige o consentimento de envio já existente, com aviso de tamanho e de páginas. Página de evidência vem do modelo e precisa ser conferida no corpus. Sem IA, PDF não gera síntese.
- Limites: nenhuma implementação autorizada além da F9-02 (fixtures de PDF) e da F9-03 em diante conforme o ROADMAP; limite de páginas e tamanho do PDF e a conferência de página pelo modelo ficam para medir na F9-02/F9-03.

## D-043 — Follow-up e tarefa viram uma coisa só (2026-11-07)
- Contexto: a série F9-03 pelo app no S25 reprovou só no critério de tarefas falsas (≤ 1 por rodada): quase todas as falsas eram follow-up classificado como tarefa (`c34`, `c35`). O dono apontou que as duas ideias se confundem no produto.
- Decisão (escolha do dono, recomendação aceita): o modelo passa a emitir só `task`; "perguntar a alguém, checar ou voltar depois" é tarefa. O tipo `followUp` fica no código apenas para ler dados antigos: relatórios salvos e respostas do modelo com follow-up são lidos como tarefa. A tela "Encaminhamentos" e o botão no histórico de chat foram removidos; a lista de tarefas (busca, agenda, lembrete) cobre o uso.
- Consequências: o corpus F9-02 passa a esperar `tarefa` em `c34` e `c35` (o motivo é de produto, não de passar no critério); a série F9-03 foi refeita com o app novo. Itens `follow_up` antigos aprovados viram tarefas aprovadas ao abrir o relatório; o arquivo em disco só muda se o item for editado.
- Limites: o critério de aceitação aprovado em 2026-11-07 não foi alterado.

## D-044 — Retirar a exportação em JSON do relatório (2026-11-07)
- Contexto: D-042 aceitou "JSON sim" porque mantém a proveniência e era barato. O dono perguntou para que servia; nenhuma tela lê o JSON de volta e ele não tem uso hoje.
- Decisão (escolha do dono): remover o formato JSON do menu e do código de exportação do relatório. Ficam Markdown, PDF e DOCX; ICS segue dispensado.
- Consequências: menos um formato a provar na F9-07; a origem de cada item continua visível no relatório e nos formatos de documento. Exportações JSON já feitas em disco não são tocadas. Se um uso aparecer (backup, ferramenta externa), reabrir como pedido novo.

## D-045 — Vozes de personas no chat principal (2026-11-10)
- Contexto: o dono pediu respostas de persona mais desenvolvidas e que elas participem do chat principal quando o assunto combinar.
- Decisão: no chat principal normal, a persona habilitada com maior afinidade clara com a mensagem pode acrescentar um parágrafo próprio, identificado pelo nome, depois da resposta central da Segunda Mente. A persona só entra se tiver algo distinto a acrescentar; saudações ficam curtas e assuntos substantivos recebem cerca de 3–6 frases. Sem afinidade clara não há fallback para a persona principal. Quick Query e outras cenas ficam fora.
- Implementação: o mesmo SuperAgent e modelo configurado produzem a resposta central e a fala identificada, mantendo-a no histórico da conversa e sem chamada adicional ao modelo.
- Limite de validação: testes focados locais; resposta de modelo real e visualização no S25: `NOT_RUN`.

## D-049 — Interrupção por toque na voz duplex (2026-11-11)
- Contexto: horas depois de aceitar o eco (D-048), o dono escolheu a opção A oferecida na medição: "então vamos por esse caminho".
- Decisão: enquanto o app fala, o microfone fica **fechado** (o fluxo é encerrado, não só ignorado) e o indicador mostra desligado. O botão "Interromper e falar" cala a resposta e reabre o microfone; ao fim da resposta ele reabre sozinho. Deixa de existir o "falar por cima". Substitui D-048 no comportamento; a entrada no chat continua ligada.
- Consequência: some o risco de o app ouvir a própria voz, cortar a resposta e mandar eco ao modelo. A conversa passa a ser em turnos com interrupção manual, não full duplex no sentido estrito. Cada resposta custa um fechar/abrir do microfone (tempo não medido no aparelho).
- Reserva: falar por cima só com fone (opção B) depende de medir o eco com fone; não implementado.
- Evidência: testes em STATE.md; `docs/fases/F7-03-voz-duplex.md`. Tela no aparelho: `NOT_RUN`.

## D-050 — Expansão: Todo robusto no celular e Lumen no notebook (2026-11-13)
- Contexto: o dono quer ampliar o escopo para um assistente pessoal de trabalho que lembre o que fazer, ajude nas tarefas e troque ideias, com um Todo robusto no celular e uma parte no notebook que converse com ele. Base: o pacote de planejamento salvo em `docs/lumen/pacote-v1/` e o questionário [questionario/2026-11-13-lumen-desktop-e-todo.md](questionario/2026-11-13-lumen-desktop-e-todo.md) (D1–D27 do questionário).
- Decisão:
  - **Frentes:** o Todo robusto (F11) e o desktop Lumen (no fork, D-053) andam **em paralelo**; o sync (F12) vem depois dos dois. A frente desktop começa pelo que não depende do modelo de tarefas; as telas de tarefas do Lumen só começam depois que a F11-01 fixar o modelo.
  - **Fases atuais:** a F7-03 é fechada, porque só falta validar a tela no S25. A F9, a F5V e a F10 ficam `PAUSED`, sem apagar nada.
  - **Conteúdo do trabalho:** uso real, só com a agenda, as tarefas e as ideias do dono. Dados de clientes, contas, valores e documentos internos do banco não entram, e o app avisa sobre isso.
  - **Assistente "mais ativo"** (F14): resumo de manhã e de tarde, cobrança de tarefas paradas e sugestões das personas. Só entra depois que o núcleo estiver estável: alarmes, sync sem perda e Lumen abrindo nota.
- Notebook: pessoal, de uso livre (não é corporativo).
- Supera: a parte "desktop fica para depois" da D-042.
- Evidência: questionário citado; ROADMAP (F11–F14).

## D-051 — Todo robusto (2026-11-13)
- Decisão do dono: **lista única, sem grupos/listas/projetos**. Entram:
  - telas Hoje, Próximas e Atrasadas, com hora e alerta antes;
  - repetição: diária, semanal com dias escolhidos e mensal; concluir uma ocorrência mantém o histórico em Concluídas e cria a próxima ocorrência ativa sem apagar a série; no mensal, dia 31 vira o último dia do mês;
  - ao concluir após ciclos já vencidos, preservar a cadência e avançar para a primeira ocorrência futura; uma tarefa sem horário continua válida até o fim do dia local atual;
  - subtarefas/checklist;
  - prioridade com quatro níveis: baixa, normal, alta e urgente;
  - filtros e busca, que incluem as tarefas concluídas; cada resultado mostra o estado e a data.
  - tarefas sem data aparecem em Hoje, numa seção “Sem data”, sem receber um prazo.
- Atalhos prontos, editáveis nas configurações:
  - horários: Manhã 9h, Tarde 14h e Noite 20h;
  - dias: Hoje, Amanhã, Daqui a 3 dias e Semana que vem (= próxima segunda);
  - alerta padrão: 20 min antes;
  - tarefa sem hora é tarefa do dia, sem alarme; a explicação aparece apenas quando o campo de hora está vazio;
  - ao excluir, a tarefa sai da lista e aparece a ação temporária “Tarefa excluída · Desfazer”.
- Fuso das datas e horas: `America/Sao_Paulo`.
- IA: propõe e o dono confirma. Texto ou voz viram um cartão pré-preenchido (título, dia, hora, alerta) que o dono ajusta e confirma. Data ou hora ambígua nunca é inventada. Vale no chat, na captura rápida e nos comentários das personas.
- Regras que valem como estão no pacote: o domínio calcula as datas e o SO dispara, nunca a IA; IDs estáveis e tombstones.
- Descartado: listas/projetos; a IA criar a tarefa direto.

## D-052 — Lembretes disparados pelo próprio app (2026-11-13)
- Contexto: pela D-042, o lembrete de uma tarefa era enviado ao app nativo de lembretes, um por vez. Assim não há como adiar ou concluir com estado conhecido, nem como avisar com o notebook desligado de forma controlada.
- Decisão: a Segunda Mente agenda a própria notificação local como alarme exato, com as ações Adiar, Concluir e Abrir. Ela sobrevive ao reinício e funciona offline. As tarefas deixam de ir para o app nativo de lembretes. Substitui a D-042 só nesse item; o resto da D-042 continua.
- Custo conhecido: exige a permissão de alarme exato e a de notificações. Se uma permissão for negada, a interface mostra que o disparo não está garantido. Exige teste físico no S25 com Doze, reinício e economia de bateria. A biblioteca é escolhida na F11-04.

## D-053 — Desktop: fork do Coucou como Lumen (2026-11-13)
- Contexto: o dono pediu "usar o Coucou como base para o Windows, pois ele já tem conversação, enviar documentos, chat, ver e-mails etc. [...] transformando em um só". Ele já mantém o fork público `playertwo1/coucou`: Tauri 2 com Rust e TypeScript, código MIT, releases `windows-v0.6.x` e roadmap próprio.
- Decisão:
  1. O fork `playertwo1/coucou` vira o app desktop inteiro, renomeado **Lumen**, e continua no próprio repositório. Não vira monorepo: o histórico, os merges do upstream e o atualizador ficam. O Flutter fica só no celular. O plano do pacote com Flutter Windows e Tauri como casca (T-002) foi descartado.
  2. A primeira etapa é renomear, com personagem, ícone e sons próprios. O `LICENSE-ASSETS.md` do Coucou não permite distribuir um fork com o nome e os assets Coucou/Mochi sem autorização escrita. O visual se escolhe por protótipo.
  3. O desktop chama o LLM direto, com o mesmo login OAuth do celular, começando pelo ChatGPT, sem chave de API paga. As personas e a memória resumida chegam pelo sync como dados. Em TypeScript/Rust só se reescreve o mínimo: comentar nota e conversar com persona.
  4. Ficam todos os recursos do Coucou: ditado offline, captura rápida, chat, e-mail e monitorar agentes. O Notetaker passa a ser um **anotador de pensamentos e ideias**, comentado pelas personas com as mesmas regras do celular. Só o aparelho que criou a nota pede o comentário, e o outro recebe pelo sync.
  5. E-mail: só a conta pessoal, e nada é enviado sozinho. O e-mail principal é o **MailCraft**, ligado pelo servidor MCP ou pelo canal de controle (`UCS-Care-Group/mailcraft`, MIT OR Apache-2.0). O Outlook clássico fica como secundário. A agenda vem do Google Calendar (D-055).
  6. O trabalho do Lumen vai na frente da fila do fork. Das fases 0/1/2 fecha-se só o que está quase pronto; a 2B e a 2C pausam. O plano "Mochi assistente" (M0–M10) vira "Lumen assistente" e vem depois.
  7. Interface do Lumen só em pt-BR. A regra das 13 línguas do fork deixa de valer para o trabalho do Lumen.
- Difícil de reverter: a base e a linguagem do desktop.

## D-054 — Sync entre celular e Lumen (2026-11-13)
- Decisão:
  - **Transporte:** reaproveitar o pareamento por QR, a criptografia e o relay do Coucou (`docs/ANDROID_LINK.md` e `docs/RELAY_LINK.md` do fork). O Worker do dono no Cloudflare passa a guardar as mudanças cifradas até o outro aparelho buscar (caixa de correio em Durable Objects/SQLite). O Wi-Fi local continua o caminho rápido.
  - **Custo:** conferido em 2026-11-13 nas páginas oficiais de preço. Plano Free: 100 mil requisições por dia e 100 mil gravações por dia nos Durable Objects. Estourar bloqueia e não cobra.
  - **Escopo:** tarefas, notas (inclusive do anotador), conversas e comentários das personas, personas, preferências confirmadas e memória resumida. Timeline, fotos e áudios ficam só no celular; o espelho completo é futuro sem previsão.
  - **Avisos:** com os dois ligados, os dois avisam. Concluir ou adiar num aparelho cancela o aviso no outro.
  - **Backup:** semanal no Google Drive, numa pasta própria, feito pelos dois aparelhos, cada um na sua subpasta. O celular faz o backup completo.
  - **Regras do pacote mantidas:** `mutation_id` idempotente, tombstones, conflito de texto visível, e "salvo no aparelho" diferente de "sincronizado".
- Difícil de reverter: o formato das mensagens e o pareamento.

## D-055 — Ferramentas Google (2026-11-13)
- Decisão:
  - **Login:** um login Google próprio, num projeto Google Cloud do dono, em produção sem verificação e só para uso próprio. O aviso de "app não verificado" é aceito uma vez por aparelho. O modo teste foi descartado porque expira o login a cada 7 dias. Os escopos são os mínimos: Drive para arquivos do app e eventos do Calendar. O login do Gemini (D-013) não serve de base. Credenciais e client IDs ficam fora do repositório.
  - **Google Calendar:** lê os eventos, que entram nos lembretes e resumos, e cria um evento a partir de uma tarefa confirmada. Nunca apaga ou altera evento sem confirmação e nunca convida terceiros.
  - **NotebookLM:** o caminho escolhido é a via B da F8-01, criar ou atualizar um Google Doc do conteúdo escolhido, com prévia. Fica **pós-MVP, sem previsão**, e a F8 continua `BLOCKED`. Plano do dono: NotebookLM Pro.
- Descartado agora: Gmail (o e-mail é o MailCraft, D-053), Google Tasks, Drive como fonte de leitura das personas.

## D-057 — Adiar notificação do Todo (2026-11-13)
- Decisão do dono: a ação **Adiar** reagenda o aviso para 10 minutos depois.

## D-059 — Aviso do Todo quando o alerta já passou (2026-11-13)
- Decisão do dono, vinda da auditoria da F11 (`docs/reviews/F11.md`): se o horário do alerta já passou e o prazo da tarefa ainda não chegou, o lembrete dispara na hora do prazo. Tarefa com prazo já vencido continua sem lembrete.

## D-061 — Abrir a F11-06: aviso de conteúdo (2026-11-13)
- Contexto: o dono aprovou seguir com a F11-06, que estava `BLOCKED` na ordem de trabalho da F11. Ela depende da F11-03, já `DONE`.
- Decisão: abrir somente a F11-06. O aviso "não registre dados de clientes, contas ou documentos do banco" aparece como legenda fixa na captura e como linha em Configurações, em pt-BR e en. Não é diálogo, não bloqueia e não exige toque extra. Nada mais é desbloqueado: F11-04 segue pendente do S25 e a F12 segue bloqueada.

## D-062 — Fase F15: widget e atalhos Android (2026-11-14)
- Contexto: o dono respondeu o [questionário](questionario/2026-11-14-widget-e-capsula.md) e confirmou a abertura da F15 em 2026-11-14. O app não tem widget hoje; os atalhos do ícone e os deep links já passam pelo `AppActionService`.
- Decisão:
  - Abrir a **F15 — Widget e atalhos Android** (`docs/roadmap/F15-widget-e-atalhos-android.md`), com as subfases F15-01 a F15-07. A fase começa depois do portão da F11 e roda em paralelo à fase L do fork.
  - Escopo: um widget redimensionável (pequeno: Conversar e Falar; médio: + captura; grande: + tarefas de hoje), um chat flutuante, o botão "Conversar" no painel de configurações rápidas e protótipos da minicápsula.
  - A forma da minicápsula (bolha oficial ou sobreposição própria) só é decidida depois dos protótipos no S25 (F15-07).
  - Vão para "Ideias futuras": resumo e próximo evento no widget (depende de F13 e F14); captura sem sair do app pela minicápsula; assistente que vê a tela (risco alto de privacidade; exige decisão própria antes de qualquer trabalho).
  - Widget, microfone, painel rápido e minicápsula só se validam no S25.
  - Não desbloqueia F12, F13 nem F14.

## D-064 — Composição do widget da F15: teclas no pequeno, linhas no grande (2026-11-14)
- Contexto: D-063 pediu a escolha do dono entre as opções A (linhas), B (teclas) ou a combinação, em [F15-01-maquetes.md](fases/F15-01-maquetes.md). Em 2026-11-14 o dono respondeu "Combinação" no chat.
- Decisão:
  - **Pequeno:** teclas. Conversar preenchido em âmbar e Falar em contorno, na mesma faixa.
  - **Médio:** teclas mais a faixa de captura (Anotar, Foto e Colar), como o médio da opção B. O dono não disse nada sobre o médio; esta é a leitura adotada, e ele pode trocá-la sem nova fase.
  - **Grande:** linhas, com Conversar e Falar em linha, captura e até três tarefas de hoje.
  - **Comum:** chat flutuante, folha de Anotar e estados compartilhados como nas maquetes.
- Limite: não abre a F15-02. O portão da F11 continua exigido (D-062). Os tamanhos em células seguem estimativa até medir a grade One UI no S25. A mudança de forma entre o médio e o grande, ao redimensionar, precisa ser conferida no aparelho na F15-05.

## D-065 — Chat flutuante com um motor Flutter compartilhado (2026-11-14)
- Contexto: a F15-02 abre o chat por cima da tela inicial numa Activity translúcida (`FloatingChatActivity`). Desenho em `docs/fases/F15-02-chat-flutuante.md`.
- Decisão:
  - A `MainActivity` e a `FloatingChatActivity` usam o mesmo `FlutterEngine`, guardado no `FlutterEngineCache` com o ID `segundamente_main` (`SharedFlutterEngine`). Dois motores seriam dois isolates Dart no mesmo processo, cada um com seu executor de tarefas, sua conexão SQLite e seus singletons, com risco de tarefa duplicada e gravação concorrente.
  - Um host por vez: ao nascer, uma Activity solta o fragmento Flutter da outra de forma síncrona e a encerra. O estado Dart fica no motor.
  - Os channels são registrados antes do `main()` do Dart rodar.
  - Fechar o app pelo voltar não destrói mais o motor: a próxima abertura é morna e volta para onde o usuário estava.
  - A folha é uma rota do mesmo app (`/floating-chat`), com o `AgentChatDialog` em modo flutuante. Conversar abre o teclado; Falar ouve uma fala, transcreve e envia. Nada é gravado sem confirmação (D-051).
  - Até existir o widget (F15-03), a folha abre por dois atalhos do ícone: "Conversar" e "Falar".
- Limite: a troca de host, a abertura a frio e a transparência só se validam no S25. Se a troca de host falhar no aparelho, a alternativa registrada é um segundo motor com `FlutterEngineGroup` e um ponto de entrada leve, o que exige nova decisão por causa do risco de dois isolates.

## D-066 — Abrir a F12 pela trilha única da ponte (2026-11-14)
- Contexto: a L6.1 do Lumen (caixa de correio no Worker) está pronta, e a auditoria do rascunho `docs/lumen/CONTRATO-SYNC.md` mostrou que tarefa e transporte batem com o código, mas nota, persona, memória, conversa e preferência não. Decisões tomadas pelo dono no questionário [questionario/2026-11-14-sync-contrato-e-roadmaps.md](questionario/2026-11-14-sync-contrato-e-roadmaps.md) (D1–D13).
- Decisão:
  - **Abre a F12.** O transporte continua o relay (D-054); o Google Drive como meio de sync fica descartado de novo.
  - **Trilha única da ponte:** até o checkpoint da ponte, uma lista só em `docs/lumen/PONTE.md`, alternando passos da Segunda Mente e do Lumen. Funcionalidades novas pausam nos dois lados (F15-03 em diante aqui; etapas novas do fork lá); validações de uso real já pendentes continuam (inclusive a F15-02 no S25).
  - **Fatia vertical:** a ponte começa só com tarefas e só pela caixa de correio. O contrato v1 fixa envelope, cifra da caixa de correio e a entidade `task`. LAN TLS e WebSocket ao vivo entram logo depois do checkpoint, sem mudar o envelope.
  - **Checkpoint da ponte:** uma tarefa criada no PC chega uma vez ao celular na primeira consulta, e o alarme toca se ela chegou antes do horário; concluir num lado cancela o aviso no outro depois da consulta.
  - **Consulta do celular:** ao abrir o app e a cada 1 hora em segundo plano. Custo aceito: até 1 hora de atraso com o app fechado.
  - **Cliente no celular em Dart.** O Kotlin MIT do Coucou fica como referência.
  - **v1.1 (depois da ponte):** notas do Lumen guardadas 1:1 numa pasta própria do celular, só para receber e comentar; nota acima de 64 KiB dividida em partes; o celular é a fonte das personas e da memória, e o Lumen só lê (e liga ou desliga personas); a memória espelha o que existe e as 4 ações ficam para fase própria; conversas do Lumen sincronizam e entram na memória do celular pelo processo normal, sem chamar a IA ao receber; preferências só `todo.shortcuts` e `comment.settings`.
  - **Depois do checkpoint**, os dois roadmaps voltam a andar separados. Etapas que dependem dos dois lados (v1.1, testes de caos, Google, assistente ativo) seguem por dependência e, quando precisarem de passos alternados, entram na `PONTE.md` como nova etapa.
- Difícil de reverter: o formato do envelope e da cifra da caixa de correio.

## D-067 — Repositório público e atualizador Android sem token GitHub (2026-11-15)
- Contexto: o dono tornou o repositório `playertwo1/segundamente-app` público no GitHub e pediu que o atualizador no app deixe de exigir token/senha.
- Decisão:
  - `playertwo1/segundamente-app` passa a público (`AGENTS.md` atualizado); não há mais necessidade de token fine-grained para consultar releases ou baixar APKs.
  - `AppUpdateService` passa a consultar `https://api.github.com/repos/playertwo1/segundamente-app/releases?per_page=20` sem cabeçalho `Authorization` e prioriza `browser_download_url` (`https://github.com/playertwo1/segundamente-app/releases/download/...`) com fallback para `asset['url']`, também sem autenticação.
  - A UI de configurações (`EarlyUpdateSettingsCard`) remove o campo de token e os botões/mensagens de cadastro de token; `shouldRunAutoCheck()` depende apenas da preferência automática e do intervalo de 12h.
- Supera: D-046 (exigência de token e menção a repositório privado).
- Limite: instalações antigas que já gravaram token local param de usá-lo ao atualizar; validação física do download automático no Galaxy S25 Ultra segue dependente de nova release publicada após esta mudança.
## D-068 — Abrir a F15-03 (widget pequeno) antes do S25 da F15-02 (2026-11-14)
- Contexto: a linha da F15-03 estava BLOCKED pela F15-02, cujo código está em `main` (d787e85d) mas ainda não foi validado no S25. O dono pediu a implementação da F15-03 hoje. AGENTS.md exige decisão registrada para abrir uma subfase BLOCKED.
- Decisão:
  - Abrir a **F15-03** com o widget pequeno em código: duas teclas (Conversar em âmbar, Falar em contorno), `AppWidgetProvider` nativo, home screen apenas, sem rede e sem atualização periódica. Estado: REVIEW. A validação no S25 fica como `NOT_RUN` até o validador rodar o checklist em `docs/fases/F15-03-widget-pequeno.md`.
  - As teclas abrem a `FloatingChatActivity` com o mesmo alvo e o mesmo extra (`floating_chat_mode` = `type` ou `talk`) dos atalhos da F15-02 (D-065). A linha da F15 falava em `AppActionService`; isso não existe para o chat flutuante, e uma segunda rota não se justifica.
  - Médio e grande continuam fora (F15-04 e F15-05, BLOCKED).
- Limite: o aceite da F15-03 (tocar o widget no S25) depende do S25 da F15-02, que ainda não foi feito. Não fecha a F15-02 nem o portão da F15.

## D-069 — Abrir a F15-04 (widget médio) antes do S25 da F15-03 (2026-11-14)
- Contexto: a linha da F15-04 estava BLOCKED pela F15-03, cujo código está em REVIEW (D-068) e cujo S25 ainda está `NOT_RUN`. O dono pediu toda a F15 hoje. AGENTS.md exige decisão registrada para abrir uma subfase BLOCKED.
- Decisão:
  - Abrir a **F15-04** com o tamanho médio em código: a faixa de teclas do pequeno (Conversar e Falar) mais a faixa de captura (Anotar, Foto e Colar), em `widget_medium.xml`. Faixa mínima 200×120 dp no Android 12+ (chave do mapa de `RemoteViews`); no Android 8 a 11 o provider escolhe o layout por `OPTION_APPWIDGET_MIN_HEIGHT`.
  - As três teclas de captura abrem a `FloatingChatActivity` com o mesmo alvo e o extra `floating_chat_mode` = `note`, `photo` ou `paste` (estende D-065 e D-068). O Dart roteia esses modos para uma folha compacta de captura (`/floating-capture`), não para o chat.
  - Guardar envia a captura pelo mesmo caminho do Registrar: `MemexRouter.sendMessage` com a cena `super_agent_home` e a sessão mais recente. Esse é o único caminho que grava. Fechar, o toque fora e o voltar descartam. Colar só pré-preenche o campo; Foto só escolhe a imagem.
  - Confirmação: o toque em Guardar, com o texto ou a foto visível, é a confirmação de D-051. A IA organiza o registro depois, como já faz no Registrar.
- Limite: o aceite da F15-04 depende do S25 (adicionar e redimensionar o widget, cada tecla, Guardar contra Fechar, Colar com a área de transferência, Foto com câmera e galeria) e continua `NOT_RUN`. F15-03 segue REVIEW até o próprio S25. Não fecha a F15 nem o portão da F15.

## D-070 — Abrir a F15-06 (botão no painel rápido) antes da validação da F15-02 (2026-11-14)
- Contexto: a F15-06 depende da F15-02 (BLOCKED na tabela da F15). A F15-02 tem código e testes prontos (D-065), mas a validação no S25 ainda não aconteceu. O dono pediu para fazer toda a F15 hoje.
- Decisão:
  - Abrir a F15-06 em código: `ConversarTileService` (`TileService`) que abre a `FloatingChatActivity` em modo `type`, com o caminho de API 34+ (`PendingIntent`) e o de API 26 a 33 (`Intent`).
  - A F15-06 fica em REVIEW com o device `NOT_RUN`. Não vira DONE sem o toque no painel rápido do S25.
  - A F15-02 segue IN_PROGRESS até a validação no S25. Esta decisão não muda o estado dela.
- Limite: se a F15-02 falhar no aparelho (abertura a frio, volta para a tela de origem), o botão do painel rápido herda a falha e fica sem efeito até a correção. A ordem das subfases e o portão F15 não mudam.

## D-071 — Abrir a F15-07 (protótipos da cápsula) em código antes da validação da F15-02 no S25 (2026-11-14)
- Contexto: o dono pediu para fazer toda a F15 hoje. A tabela da F15 põe a F15-07 depois da F15-02, e a F15-02 ainda espera a validação no S25 (D-065).
- Decisão:
  - Abrir o código dos dois protótipos da F15-07 (bolha oficial do Android e sobreposição própria), só no build `globalDev`. Desenho e passos de uso em `docs/fases/F15-07-prototipos-capsula.md`. Estado: IN_PROGRESS.
  - Nada vai para `src/main`, `global` ou `globalEarly`. As permissões `SYSTEM_ALERT_WINDOW` e `FOREGROUND_SERVICE_SPECIAL_USE` ficam só no manifesto do flavor dev.
  - A forma da cápsula (D11) só se decide com a comparação no S25. F15-07 não vira DONE antes disso.
  - F15-03 a F15-06 seguem BLOCKED; o portão da F11 continua exigido (D-062); a F15-02 não é dispensada de validação no S25.
- Limite: os protótipos não foram medidos no aparelho. Os critérios de decisão são os cinco da D11.

## D-072 — Widget grande: tarefas de hoje, concluir e "+ tarefa" (2026-11-14)
- Contexto: a F15-05 entrega o tamanho grande do widget (D-064: linhas). Ao implementar, três escolhas de produto e de mecanismo ficaram por decidir; esta decisão as registra.
- Decisão:
  - **Quais tarefas aparecem:** até três tarefas abertas com data: atrasadas primeiro (por data e hora), depois as de hoje por horário. Tarefas sem data e as de dias futuros ficam fora do widget e continuam no Todo. Motivo: sem data não há ordem nem virada do dia, e a lista fica previsível. A aba "Hoje" do Todo mostra as sem data; o widget não. Reversível.
  - **Concluir pelo círculo:** abre a `FloatingChatActivity` no modo `todo_complete:<id>`; o Dart chama `MemexRouter.setTodoDone` (caminho normal do Todo) e fecha sem folha. Funciona com o app fechado, porque o motor compartilhado (D-065) sobe com a janela. O nativo não edita o arquivo do Todo.
  - **Título:** abre a lista de tarefas pelo `memex://open_todo`. Abrir uma tarefa específica não existe no app; fica para depois.
  - **"+ tarefa":** abre o editor do Todo por cima da tela inicial; Salvar grava pelo router; Cancelar e toque fora não gravam.
  - **Dados ao widget:** só id, título, data, hora, status informativo e fuso das dez primeiras tarefas abertas com data, em `SharedPreferences` privado do app (D8).
- Limite: a validação é no S25 (F15-05 fica REVIEW). A altura mínima do grande (270 dp) é estimativa. Se o dono quiser tarefas sem data no widget, é uma nova decisão.

## D-073 — Forma da minicápsula: bolha oficial do Android (2026-11-15)
- Contexto: a D11 de `docs/questionario/2026-11-14-widget-e-capsula.md` pede comparar a bolha oficial do Android e a sobreposição própria. Os dois protótipos estão no build `globalDev` (D-071; `docs/fases/F15-07-prototipos-capsula.md`). Ainda não há medição no aparelho.
- Decisão:
  - A forma da minicápsula é a **bolha oficial do Android** (protótipo A). O dono escolheu o padrão oficial: usa a API de bolhas, sem permissão especial nem serviço próprio. Ele disse que, se sentir falta de algo, muda.
  - A sobreposição própria (protótipo B) fica como **plano B**. Volta a ser avaliada se a bolha não atender; a troca não exige fase nova.
  - Nada vai para `src/main`. A cápsula de produção ainda não existe: uma subfase futura levaria a bolha do protótipo dev para `src/main`, com decisão própria. Não foi aberta agora.
- Limite: a escolha foi por preferência e pelos trade-offs documentados, **não por medição no S25**. Os cinco critérios da D11 (abre de qualquer app, minimiza mantendo a conversa, sobrevive à economia de bateria, custo de bateria, facilidade de esconder) seguem `NOT_RUN` para a bolha. A F15-07 não vira DONE antes dessa medição.
- Limites conhecidos da bolha, a medir no S25: abrir a bolha fecha a `MainActivity` aberta (um host por vez); com a bolha viva, abrir o app depois pode fazer os dois hosts compartilharem o motor; precisa do canal de notificação e da opção de bolhas do One UI ligados; a bolha nasce de uma notificação.
- Consequência: a escolha da forma deixa de ser pendência do dono. Passa a ser medir a bolha no S25 (F15-07). Reversível: trocar para B é uma decisão nova registrada, sem fase nova.

## D-074 — Abrir a F14 (Assistente ativo) antes dos portões da F12 e da F13-04 (2026-11-15)
- Contexto: a F14 estava `BLOCKED` pela D-050 até o fechamento dos portões da F11 (já `DONE`), da F12 (`IN_PROGRESS`) e da F13-04 (`BLOCKED`, Google Calendar). Em 2026-11-15, o dono aprovou explicitamente começar a F14 antes dessas fases.
- Decisão:
  - A **F14** deixa o estado `BLOCKED` e passa a `READY` por exceção aprovada pelo dono:
    - **F14-02** (cobrança de tarefas paradas há dias): `READY` sobre a F11 já concluída.
    - **F14-01** (resumo de manhã e de tarde): `READY` inicialmente com dados locais (Todo da F11 e registros existentes); eventos do Google Calendar entram quando a F13-04 for aberta e concluída.
    - **F14-03** (sugestões das personas ao longo do dia): `READY` no celular com o sistema local de personas e cartões de confirmação; participação/sync no Lumen fica para quando a F12-06 fechar.
  - Limites mantidos (`D-051` e `F14-assistente-ativo.md`): horários e silêncio configuráveis, nada que o usuário confirmou é escondido, o resumo nunca inventa fatos e nenhuma sugestão vira tarefa ou data sem confirmação explícita.
- Consequência: os testes unitários e de widget/serviço exigidos por `AGENTS.md` acompanham cada entrega; o fechamento das integrações dependentes de Calendar (`F13-04`) e Lumen (`F12-06`) e a validação no Galaxy S25 Ultra continuam necessários para o portão final.


## D-075 — Tarefas em cartões com cor de prioridade, editor em tela cheia e fotos locais (2026-11-17)
- Contexto: o dono mandou capturas do app Lembretes da Samsung como referência para o Todo e aprovou por maquete, em 2026-11-16/17, o editor, a lista e as animações. O DESIGN.md pede evitar cartões repetidos e gradientes e restringe o azul ao ícone do app.
- Decisão (exceção ao DESIGN.md, só na aba Todo):
  - **Lista em cartões** (superfície `#161412`, raio 18, sem borda). Prioridade por gradiente diagonal a partir do canto superior esquerdo: urgente vermelho, alta amarelo, **baixa azul**; normal sem cor. O nome da prioridade aparece numa pílula, então a cor nunca fica sozinha. Atraso usa âmbar e ícone de relógio, separado do vermelho de urgente.
  - **Abas** Todas, Hoje, Atrasadas e Concluídas; em Todas, seções recolhíveis na ordem Atrasadas, Hoje, Próximas e Concluídas.
  - **Botão +** da tela inicial no canto inferior direito.
  - **Editor em tela cheia**: calendário de mês embutido, hora em roda com atalhos, página de alerta antecipado e pílula Cancelar | Salvar.
  - **Animações**: concluir (círculo enche, ✓ desenhado, risco no título, cartão recolhe) e tarefa nova (cartão entra com uma faixa de luz). Com "remover animações" do Android, só fade curto. A conclusão grava no toque, antes da animação.
  - **Fotos na tarefa** (galeria ou câmera) ficam **só no celular**: não entram no envelope de sync v1 e são preservadas quando a tarefa chega atualizada do Lumen. Sincronizar fotos fica para o contrato v1.1 (L6.5 no roadmap do Lumen).
- Fora: Local, estilo de notificação, estrela/favorito e microfone na barra; o modelo não guarda esses dados.
- Consequência: o resto do app segue o DESIGN.md. Reverter é trabalho só de UI; o campo `attachments` do `TodoItem` fica, pois guarda dados do usuário.

## D-076 — Comentários do registro em formato de chat e ideias do registro como tarefas (2026-11-17)
- Contexto: o dono aprovou por maquete, em 2026-11-17, a conversa das personas em balões (estilo WhatsApp) e um bloco que transforma as ideias em lista de um registro em tarefas. O DESIGN.md pede conversa alinhada por autor, mas não define balões nem cores por persona.
- Decisão (exceção ao DESIGN.md, só nos comentários da tela do registro):
  - **Balões**: personas à esquerda em `#1B1A18`, com avatar e nome numa cor fixa por persona (paleta de seis tons quentes, com variante escura para citações dentro do balão do usuário); o usuário à direita em balão **marfim** `#F3EEE6` com texto escuro. Mensagens seguidas do mesmo autor em até 10 min são agrupadas; uma etiqueta de data separa os dias.
  - **Resposta**: a mensagem respondida aparece citada dentro do balão (barra na cor do autor, nome e trecho); tocar na citação rola até a original e a destaca. Responder por deslize para a direita (com vibração ao passar do ponto) ou por toque, que continua valendo para o TalkBack.
  - **Tarefas do registro**: itens de lista (marcadores, números ou checklist) do registro aparecem como "Tarefas deste registro", todos marcados e sem data. Nada é gravado sem o toque em "Adicionar N ao Todo", que é a confirmação do usuário (regra "a IA propõe, o usuário confirma"). Depois do toque o bloco vira "N tarefas no Todo · Abrir", com Desfazer por 5 s; "Agora não" esconde o bloco daquele registro. O estado fica por registro em `UserStorage`.
  - **Animações** com a curva `Cubic(0.16, 1, 0.3, 1)`; com "remover animações" do Android, só fades curtos.
- Fora: indicador de "persona escrevendo" (o app não expõe um sinal por registro); o pôster de compartilhamento continua no formato antigo.
- Consequência: reverter é trabalho só de UI; o estado salvo do bloco de tarefas é um mapa local que pode ser ignorado.

## D-077 — Whisper turbo na transcrição local em português (2026-11-18)

- Contexto: o dono relatou melhor reconhecimento em português com Whisper e pediu a troca do Parakeet. Na comparação anterior da F2-11, o turbo ficou mais perto da transcrição de referência do Whisper large-v3 (17% de diferença contra 31% do Parakeet, em três áudios no PC). O turbo levou mais tempo nessa medição.
- Decisão: Whisper large-v3 turbo multilíngue, quantizado em int8, com idioma `pt` e tarefa `transcribe` no sherpa-onnx. A transcrição local continua opcional e mantém os cortes nas pausas em blocos de até 30 s. O caminho em nuvem continua disponível ao desligar a transcrição no aparelho.
- Migração: baixar cerca de 538 MB nas Configurações. A pasta do Parakeet é removida após extrair os três arquivos do Whisper. Um download incompleto preserva a pasta antiga.

## D-078 — Bolha nativa na versão pública e refinamento visual

- O dono aprovou levar a bolha oficial do protótipo à versão pública e pediu duas passadas do Impeccable, primeiro de movimento e depois de polimento visual.
- A F15-08 disponibiliza **Bolha do chat** nas Configurações do Android 11 ou superior. O usuário controla a postagem e a remoção da bolha. O Android controla a exibição e oferece a opção de ativá-la pelo painel de notificações ou pelas configurações do sistema. A janela usa o chat existente e ocupa todo o espaço da bolha.
- D-073 continua valendo para a escolha da bolha oficial e para os critérios de medição no S25. Esta decisão habilita a implementação em produção e mantém a sobreposição própria como protótipo dev.
- O polimento preserva Inter, AMOLED e a composição existente. O escopo inclui tipografia compartilhada, transições das janelas flutuantes, feedback no chat e rolagem por seleção na linha do tempo.

## D-079 — Tarefas sem data no widget e continuidade do chat

- O dono relatou que tarefas da lista sumiam do widget, o chat flutuante abria vazio e as ações da barra pareciam abrir o mesmo destino.
- No widget grande, tarefas abertas sem data ocupam as linhas que sobrarem depois das atrasadas e das de hoje. Mantêm o rótulo **Sem data** e o limite de dez tarefas no snapshot privado. Isso atualiza o filtro da D-072.
- **Capturar** abre a folha de anotação, **Tarefas** abre o Todo e **Linha do tempo** seleciona a aba da linha do tempo. Os atalhos do chat retomam a mesma conversa principal que o botão de chat dentro do app. Conversas antigas continuam disponíveis no histórico.
- Na v1.0.60, abrir uma conversa principal pelo histórico passa a selecioná-la para os atalhos do chat e para a bolha. Sem uma conversa para retomar, a bolha oferece abrir o app e mantém o início da conversa sob controle do usuário.

## D-080 — Nome público 1.0.7

- A release que sucede a v1.0.60 usa o nome público **1.0.7**. Configurações mostra somente o nome da versão disponível.
- O `versionCode` continua crescente. O APK mantém o código no nome do arquivo para compatibilidade com a seleção de atualizações nas versões anteriores.

## D-081 — Biblioteca agregada de fotos, PDFs e áudios (2026-11-21)

- Autorizada pelo dono a implementação da biblioteca agregada de fotos, PDFs e áudios (antes em `IDEIAS-FUTURAS.md`).
- Acessível pelo menu principal (`MainMenuDrawer`) e pela aba Conhecimento (`KnowledgeBaseScreen`), listando os arquivos locais de `Facts/assets/` com filtro por tipo, busca, visualização in-app e link para o registro de origem quando existir.

## D-082 — Placa ESP32 por MQTT em vez de Bluetooth (2026-11-27)

- O dono decidiu tirar a ponte Bluetooth LE com a placa ESP32-S3 AMOLED (F16) e ligar celular, Lumen e placa por um broker MQTT na nuvem, que funciona dentro e fora de casa e com os três ao mesmo tempo.
- A placa já removeu o BLE e fala MQTT (firmware Q1 do `esp32-s3-amoled-2-16`, 2026-11-27). O contrato é `esp32-s3-amoled-2-16/docs/roadmap/mqtt/PROTOCOLO.md`.
- A F16 passa a `CANCELLED`: o protocolo BLE dela não existe mais na placa. O que serve continua na F17: o listener de notificações, o filtro de apps e o modelo de tarefas.
- A F17 implementa o cliente MQTT, o pareamento por QR, as tarefas pelo `SyncEnvelope` v1 e as notificações, e remove o código BLE do app. A configuração de Wi-Fi, cidade e personagem pelo app sai: a placa tem portal próprio e só um personagem.

## D-083 — Alerta de agentes do PC no celular (2026-11-27)

- O dono pediu para trazer ao projeto as ideias do VibePulse (MIT): ver quais agentes estão trabalhando, saber quando um precisa de atenção e responder sem ir ao terminal.
- O Lumen segura as perguntas e permissões do Claude Code e do Codex (L11 do `coucou`) e publica o pedido no MQTT; a placa (etapa P do `esp32-s3-amoled-2-16`) e o celular podem responder, e a primeira resposta vence.
- No app: F17-08 (notificação com Aprovar/Negar/Deixar no PC) e F17-09 (como o alerta chega com o app fechado). Aprovar só aparece quando o Lumen marca `can_approve` (opção recomendada pelo próprio agente ou comando na faixa segura); silêncio nunca aprova.

## D-084 — Cliente MQTT da F17 e regras locais do sync com a placa (2026-11-27)

- **Dependência:** `mqtt_client` 10.14.0 (MIT, Dart puro, MQTT 3.1.1 com TLS), com `event_bus` 2.0.1 (MIT) como transitiva. A cifra AES-256-GCM usa o `pointycastle` que o app já tinha, e o QR usa o `mobile_scanner` do pareamento do Lumen. Nada de cliente MQTT nativo no Kotlin.
- **Notificações em segundo plano:** o listener nativo entrega a notificação ao Dart pelo motor Flutter compartilhado (`SharedFlutterEngine`), que vive enquanto o processo vive. O Dart conecta, publica e desconecta depois de um tempo ocioso se o app não estiver aberto. Se o Android matar o processo e só o listener voltar, a notificação daquele momento se perde. Isso é aceito até a validação no S25 mostrar o contrário.
- **Segredos:** o texto inteiro do QR fica numa só chave do `SecretStorage` (`esp32_mqtt_pairing_v1`). As preferências guardam só metadados das tarefas (id, `updated_at`, resumo do conteúdo) e os apps permitidos.
- **Tarefas:** o celular publica `{"id","text","done","due_ts"}` dentro do envelope. Prioridade, subtarefas e repetição não vão para a placa. `updated_at` é a hora da edição local, registrada quando o `TodoService` grava a mudança. Tarefa concluída há mais de 14 dias e nunca publicada não é enviada. Na limpeza ao reconectar, uma tarefa com edição local ainda não publicada é republicada em vez de apagada.

## D-085 — Como o alerta de agente chega com o app fechado (F17-09) (2026-11-28) — ACCEPTED

> **Estado: ACCEPTED em 2026-11-28. O dono escolheu a opção (a), só com o app aberto.**
> - **Por quê:** não gasta bateria nem rede a mais, não exige notificação fixa, Firebase nem trabalho novo no Lumen.
> - **Limite aceito:** com o app fechado, o alerta não chega. O pedido fica retido no broker e aparece ao abrir o app, enquanto não vencer (`expires_at`). Até 60 s depois de o app sair da tela, a conexão ainda está aberta e o alerta chega. Depois disso, o terminal do PC continua sendo o caminho. Silêncio nunca aprova (D-083).
> - **Código:** nenhum código novo. É o comportamento da F17-08 com o `Esp32MqttBootstrap` (D-084).
> - **Opções futuras:** (b) e (c) ficam registradas abaixo como alternativas. Para reabrir, é preciso uma decisão nova.
>
> O texto abaixo é a proposta original. Os números são estimativas de projeto, não medições.

**Problema.** A F17-08 só recebe `pc/agentes/pedido` enquanto o MQTT está ligado, isto é, com o app aberto e por até 60 s depois de ele sair da tela (D-084). Com o app fechado, o Android 15+ corta a rede de apps em segundo plano (Doze, App Standby e, no S25, o "Apps em suspensão" da Samsung). O pedido fica retido no broker e só aparece quando o app volta. O critério da F17-09 é o alerta chegar em ≤ 10 s com o app fechado. Observação: o STATE registra o S25 com Android 17. As restrições abaixo valem desde o Android 15 e continuam valendo nele.

### (a) Só com o app aberto (o que existe hoje)

- **Bateria:** zero a mais. A conexão já existe com o app na tela.
- **Rede:** zero a mais. São a conexão TLS ao abrir (~5–10 KB) e o keepalive enquanto o app está aberto.
- **Alcance:** não cumpre o critério de ≤ 10 s com o app fechado. Serve quando o dono está com o app aberto ou abre o app para conferir.
- **Custo de código:** nenhum.

### (b) Serviço em primeiro plano

- **Como seria:** o app não sabe que existe pedido sem estar conectado. Na prática, o serviço fica ligado o tempo todo enquanto a placa está pareada, ou numa janela que o dono liga ("sessão no PC"). Ele mantém o MQTT aberto e assina só `pc/agentes/pedido`. O `pc/agentes/status` muda até 1 vez por segundo enquanto os agentes trabalham, então ficaria de fora.
- **Bateria:** é a opção mais cara. A conexão TLS fica aberta com keepalive.
  - Com 60 s de keepalive, o rádio acorda ~1.440 vezes por dia: algo como **2–5 %/dia** no 5G/LTE e menos no Wi-Fi.
  - Com 300 s, cai para ~288 vezes por dia, mas a queda do link é detectada mais devagar.
  - Precisa da bateria do app em "Sem restrições" no S25.
- **Rede:** ~0,3–1 MB/dia só de keepalive e reconexões (60 s), mais cada pedido (< 1 KB).
- **Android 15:**
  - Notificação fixa obrigatória.
  - O tipo de serviço tem de ser declarado. `dataSync` tem limite de 6 h a cada 24 h no Android 15, então não serve para ficar ligado o dia todo. O que serve é `remoteMessaging` ou `specialUse`, que fora da Play Store não exige justificativa, mas mesmo assim pode ser morto pela Samsung.
  - Não pode ser iniciado a partir do segundo plano: só ao abrir o app ou por uma ação do usuário.
- **Custo de código:** serviço Kotlin e motor Flutter em segundo plano (ou cliente MQTT nativo, que a D-084 descartou), permissão `FOREGROUND_SERVICE_*`, notificação fixa e validação longa no S25.

### (c) Push (FCM ou ntfy) disparado pelo Lumen, sem conteúdo sensível

- **Como seria:** quando há pedido novo, o Lumen (ou o Worker do relay, que já existe) manda um push só para acordar o app. O push leva um id opaco, sem projeto, pergunta ou opções. O app acorda, conecta ao MQTT por ~60 s, recebe o pedido retido cifrado e mostra a notificação da F17-08. Se não conseguir conectar a tempo, mostra um aviso genérico ("Um agente do PC precisa de você").
- **Bateria:**
  - **FCM:** ~0 a mais. Usa a conexão que o Google Play Services já mantém, e a mensagem de alta prioridade fura o Doze.
  - **ntfy:** depende de como chega. Pelo app ntfy, há uma conexão própria, que custa como (b) só que dividida. Pelo UnifiedPush, o custo é o do distribuidor.
- **Rede:** ~1 KB por push, mais uma conexão TLS ao MQTT (~5–15 KB) por pedido. Com dezenas de pedidos por dia, fica abaixo de 1 MB/dia.
- **Latência esperada:** FCM de alta prioridade em ~1–3 s, mais ~1–3 s para conectar ao MQTT. Cabe nos ≤ 10 s, a confirmar no S25.
- **Custo e risco:**
  - **FCM:**
    - Exige um projeto Firebase e o `google-services.json` no app (não é segredo, mas é identificador do projeto). Também exige uma credencial de envio no Lumen ou no Worker, que é segredo e fica fora do repositório.
    - Traz a dependência `firebase_messaging` (BSD-3) e o Google Play Services.
    - O Android rebaixa a prioridade se o push não gerar notificação visível.
  - **ntfy:**
    - Não depende do Google, mas precisa do app ntfy instalado ou de um distribuidor UnifiedPush.
    - No `ntfy.sh`, o tópico é público por obscuridade. Por isso o conteúdo não pode ser sensível, o que já é regra aqui.
  - Nos dois casos, dá trabalho no Lumen ou no Worker (etapa L11 do `coucou`).

### Recomendação do agente (não é decisão)

(c) com FCM, só para acordar o app, mantendo (a) como base. É a única opção com custo de bateria próximo de zero que cumpre os ≤ 10 s com o app fechado. A (b) cumpre o tempo, mas com notificação fixa e o maior gasto de bateria. Se o dono não quiser Google no caminho, a alternativa é (c) com ntfy pelo UnifiedPush.

## D-086 — F18, assistente pessoal Android (2026-12-15)

**ACCEPTED.** O dono aprovou a opção A e a publicação do [plano completo](roadmap/F18-assistente-android/README.md). Preservar a ordem de trabalho. Planejar primeiro 00–06 e condicionar 07–11 ao aceite do piloto no S25 Ultra e Windows. O celular mantém diário, memória, tarefas e captura sem o PC. Nenhuma dependência de placa, Bento ou MQTT na F18. A F17 anterior permanece separada. Esta aprovação não libera implementação, implantação de Worker nem release.

## D-087 — Órbita e acessos Android (2026-12-15)

**ACCEPTED.** Adotar a [Órbita](roadmap/F18-assistente-android/orbita.md) como direção visual no app, com arco no cabeçalho, área segura, Inter, AMOLED e âmbar. Preservar D-065, D-073, D-078 e D-079. Usar a bolha oficial para conversa fora do app. A sobreposição permanece apenas no protótipo de desenvolvimento. Produção depende de nova decisão após medição no S25. O desenho e a interação finais ainda exigem aceite no aparelho.

## D-088 — Conversa e missões com o Lumen (2026-12-15)

**ACCEPTED.** Estender F12 por [contrato bilateral](roadmap/F18-assistente-android/relay.md). Provar primeiro chat ao vivo com o PC autorizado. Separar histórico sem execução, conversa interrompível e missão persistente solicitada explicitamente. O recibo da caixa não representa execução. Negociar capacidades, garantir compatibilidade com tarefas v1, deduplicar e testar revogação e downgrade antes de habilitar emissão. Não reabrir a ponte de CLI cancelada. O formato técnico ainda precisa de revisão nas duas pontas.

## D-089 — Dados, autonomia e entrega da F18 (2026-12-15)

**ACCEPTED.** Contexto do app e conteúdo compartilhado explicitamente, com prévia e destino visível. Manter D-051 e D-054, sem espelhamento integral da timeline, fotos ou áudios. Permissões para consultar, aprender, iniciar contato e sincronizar são independentes. Sem controle global de outros apps. Manter operações sensíveis no PC com confirmação. Ampliar dados sincronizados ou aprovar operações sensíveis no celular exige nova decisão. Usar consulta manual e periódica e sessão ao vivo em primeiro plano. Push adicional fica para avaliação posterior. Aplicar a [matriz de validação](roadmap/F18-assistente-android/validacao.md) e as cinco rodadas de qualidade por etapa.

## D-090 — Personas sempre respondem ao dono (2026-12-22)

**ACCEPTED.** O dono relatou que as personas não respondiam ("As personas ainda nao estao me respondendo resolva isso"). Substitui a D-045 no critério de participação.
- **Chat principal:** toda mensagem com texto recebe a fala de uma persona ativa: a mencionada com `@` ou chamada pelo nome escrito (complemento de 2026-12-23), a de maior afinidade (mesmo sem folga), a principal, a Escuta Atenta ou a primeira ativa. Se o modelo devolver a resposta sem a fala, o app faz **uma chamada extra** ao modelo só para ela. Consulta rápida e outras cenas seguem fora.
- **Comentários:** com os comentários automáticos ligados, ao menos uma persona comenta cada registro. As demais ainda podem se abster. Falha na percepção privada da persona principal deixa de cancelar os comentários.
- **Conversa direta:** a persona não pode mais adiar nem ficar em silêncio diante de uma mensagem do dono.
- Custo: até uma chamada a mais por mensagem no chat e menos abstenções por registro.

## D-091 — Tamanho das falas das personas é sugestão (2026-12-23)

**ACCEPTED.** Perguntado se 3–6 frases seriam teto ou meta, o dono respondeu: nem teto nem meta, uma sugestão. Ajusta a D-045 no tamanho das falas.
- Em assunto substantivo, cerca de 3–6 frases é só referência. A persona usa menos ou mais conforme o que tem a dizer, e cada frase precisa acrescentar algo.
- Saudação e comentário de passagem continuam com 1 ou 2 frases.
- Vale para chat principal, chamada extra, conversa direta, iniciativa e comentários. Nenhum corte é feito no código.

## D-092 — Remover a placa por MQTT, F17 (2026-12-23)

**ACCEPTED.** O dono pediu para apagar tudo da F17. Substitui a D-082, a D-083, a D-084 e a D-085, que ficam aqui só como histórico.
- Saem do app o cliente MQTT, a tela da placa, o encaminhamento de notificações do Android, os alertas de agentes do PC, o sync de tarefas pela placa e o monitor em `tools/mqtt_monitor`.
- Na primeira abertura, o app apaga do aparelho as credenciais e preferências da placa. As tarefas do usuário não mudam.
- O sync com o Lumen pelo relay (F12) não depende da F17 e continua.
- Tópicos retidos no broker e o lado da placa e do Lumen não são alterados por este repositório.
- O código e o documento da fase continuam no histórico do Git.

## D-093 — Silêncio dos avisos começa à meia-noite (2026-12-23)

**ACCEPTED.** O dono escolheu 00:00. O padrão do Assistente Ativo passa de 21:00–08:00 para 00:00–08:00.
- Vale para quem nunca salvou essas configurações. Horário já salvo no aparelho não muda sozinho: ajusta-se em Todo → Assistente ativo.
- Os horários da mensagem diária das personas são outra configuração e não mudam.

## D-094 — Fechar a F19 com os comentários empatados (2026-12-23)

**ACCEPTED.** O dono decidiu fechar a F19 mesmo sem a meta de 70% na prova às cegas.
- Na 2ª prova, a versão nova ganhou 20 de 30 pares (66,7%). Sem os comentários em registros, foram 19 de 25 (76%).
- Na 3ª, só de comentários refeitos, houve empate: 5 de 10. Desabafos e cansaço ficaram entre os pares perdidos.
- Vale a redação atual dos comentários. Refazer exige novo pedido.
- O silêncio dos avisos de 00:00 a 08:00 (D-093) fica ligado no aparelho do dono, a pedido dele. Conferido no S25 em 2026-12-23.

## D-095 — Personas tomam a iniciativa com menos chamadas ao modelo (2026-12-24)

**ACCEPTED.** O dono pediu para melhorar "o motor das personas como elas agem, mais pro atividade, custo de token". Os números abaixo foram escolhidos na implementação e ficam em `PersonaOutreachPolicy`; ele pode mudá-los.
- **Iniciativa com assunto:** a persona principal vê até três tarefas em aberto do dono e puxa conversa quando há algo concreto. Só comenta: não conclui, move nem cria tarefa. Uma tarefa já citada por ela ou pela mensagem diária espera 7 dias, salvo se mudar.
- **Avisos:** até três por dia, contando a mensagem diária, com 3 horas entre eles. Antes era um. Depois de dois contatos seguidos sem resposta, volta a um por dia.
- **Ritmo:** no silêncio do Assistente Ativo a persona não pensa nem gasta tokens; retoma 4 horas depois do fim, para a mensagem diária vir antes. Entre dois pensamentos passam ao menos 2 horas (6 sem resposta). Registros em sequência dividem um só.
- **Memória:** o que a persona lembra vai pronto no pedido, em até cerca de 5 mil caracteres, na conversa direta, na iniciativa, na percepção e nos comentários. Ela só usa ferramenta de arquivo para uma nota que não apareceu.

## D-096 — O aviso da persona mostra a mensagem (2026-12-24)

**ACCEPTED.** O dono viu no S25 o aviso com "Você recebeu uma nova mensagem" e pediu para ver a mensagem e a conversa. Substitui a regra anterior de texto sempre neutro no aviso das personas.
- **Conteúdo:** o texto da mensagem, até seis falas das últimas 24 horas (as dele aparecem como "Você") e o retrato da persona. Marcas de Markdown e o link "Ver origem" saem do aviso, não do chat.
- **Tela bloqueada:** o aviso continua privado para o Android. O celular mostra ou esconde o texto conforme o ajuste dele para conteúdo sensível.
- **Limites:** o texto não vai para logs nem diagnósticos. Se a mensagem não for encontrada no histórico, aparece a frase neutra. O widget e os avisos do Assistente Ativo não mudam.

## D-097 — F12-06 em sete fatias, com notas no celular (2026-12-24)

**ACCEPTED.** O dono aprovou o [plano da F12-06](fases/F12-06-personas-comentarios-preferencias.md).
- **Escopo:** preferências, personas, notas só para leitura e comentários das notas. Conversas e memória passam para a F12-08.
- **Notas antigas:** o Lumen envia as dos últimos 30 dias; as anteriores só por um botão.
- **Persona criada só no Lumen:** fica local, com o rótulo "só neste PC".
- **Resposta pelo celular:** não faz a persona responder sozinha. Receber dados do sync nunca chama a IA.

## D-098 — Contrato de sync v1.1 (§9) aceito (2026-12-25)

**ACCEPTED.** O dono mandou commitar, integrar e publicar a F12-06a, aceitando a seção 9 de [CONTRATO-SYNC.md](lumen/CONTRATO-SYNC.md).
- **Personas:** o celular manda; o Lumen só liga e desliga, sem sobrescrever persona vinda do celular em atualização ou "restaurar padrão". Foto não viaja; no PC aparecem iniciais.
- **Notas:** vão do PC para o celular só para leitura (incluindo arquivadas), sem entrar na timeline nem virar tarefa sozinhas.
- **Comentários:** só o PC gera comentário de persona; o usuário pode responder e apagar nos dois lados.
- **Preferências:** vale a última alteração (no primeiro encontro, vale o celular); atalhos de horário só sincronizam com exatamente 3 horários diferentes.
- **Backup:** restaurar backup em qualquer lado pede novo pareamento para evitar que edições posteriores sejam ignoradas pelo outro aparelho.

## D-099 — Onde ficam as notas do Lumen e o que muda ao restaurar (2026-12-27)

**ACCEPTED.** O dono deixou a escolha do lugar com o agente ("coloque onde achar melhor").
- **Lugar:** aba Conhecimento, linha "Notas do Lumen" logo abaixo das pastas. Só aparece com o Lumen pareado ou com notas já guardadas.
- **Puxar a lista** troca dados com o Lumen na hora, em vez de só reler o que está no aparelho.
- **Parear de novo** reenvia as respostas do dono e as marcas de exclusão; as notas já recebidas ficam.
- **Atalhos de horário:** a tela avisa quando os três horários não são diferentes, porque nesse caso eles não sincronizam.

## D-100 — Conversa entre personas no chat principal (2026-12-28)

**ACCEPTED.** O dono pediu que os personagens conversem entre si e desenvolvam respostas quando o assunto pedir. No chat principal, uma segunda persona habilitada pode reagir ao que a primeira disse. A participação depende do assunto e de quem foi chamado. Saudações podem continuar breves. O chat privado mantém um interlocutor. A troca deve caber na resposta do turno, sem iniciar um ciclo de mensagens autônomas.

## D-101 — Conversa coletiva sem teto de personas (2026-12-29)

**ACCEPTED.** O dono aprovou o [plano](planos/2026-12-28-conversas-dinamicas-entre-personas.md) e mandou implementar. Amplia a D-100 na [F20](roadmap/F20-conversa-coletiva.md). Valem as recomendações do plano:
- **Quem fala:** quem o dono chamou e quem cobre um ponto do assunto que ninguém cobriu. Sem número máximo. "Só a Ana" fecha o grupo; "sem a Ana" a deixa de fora.
- **Assistente central:** responde fatos e ações. A opinião e o debate ficam com as personas. Resumo final só se o dono pedir.
- **Custo:** a conversa inicial cabe em uma chamada ao modelo. Entradas tardias usam chamadas extras. O automático começa desligado, com um limite por mensagem, e o botão "Ouvir outro ponto de vista" pede uma por vez.
- **Privacidade:** a conversa coletiva usa só o que já apareceu naquele chat. Memória privada de persona não entra.
- **Histórico:** a fala guarda o nome de quem falou, mesmo que a persona seja renomeada ou excluída depois.

## D-102 — Duas vozes para comentários no chat principal (2026-12-29)

**ACCEPTED.** Após usar a 1.0.39, o dono pediu que duas personas falem quando ele comenta algo. A abertura da D-101 passa a pedir duas vozes distintas se houver duas disponíveis. Sem assunto reconhecido, a companhia principal ou a Escuta atenta pode conversar com o Amigo de bar. O grupo pode ser maior quando vários assuntos pedirem isso. Respostas curtas podem retomar o tema recente.

Saudações, comandos simples, traduções, desabafos explícitos e pedidos dirigidos continuam respeitando a intenção do dono. Exclusões e personas desabilitadas continuam valendo. A Consulta rápida, o chat privado e os comentários da linha do tempo ficam fora.

A abertura usa a chamada principal. Se faltarem falas, cabe **uma** tentativa de recuperação sem ferramentas, com consumo contabilizado, mesmo com réplicas automáticas desligadas. Uma falha mantém a resposta existente. O atalho “Ouvir outro ponto de vista” pede uma voz por vez, sem ferramentas de escrita. Os comprovantes de cartão e documento ficam recolhidos, com detalhes acessíveis por toque. Ações que dependem de confirmação continuam à vista.

## D-103 — Piloto de vozes distintas das personas sem bajulação (2026-12-29)

**ACCEPTED.** Após o [questionário da F21](questionario/2026-12-29-f21-vozes-das-personas.md), o dono aprovou a fase [F21](roadmap/F21-vozes-das-personas.md) para atacar o tom padronizado e bajulador das personas:
- **Piloto fechado:** começa em 5 personas (`amigo_bar`, `advogado_diabo`, `escuta_atenta`, `calmo_crise`, `provocador_criativo`) atrás de chave local reversível desligada por padrão, cobrindo os 4 canais (chat principal F20/D-102, chat privado, comentários e mensagem diária/iniciativa).
- **Calibragem de tom:** personas diretas adotam postura seca e sem filtro ("amigo sincericida"), cortando contradições sem rodeio, preservando sobriedade em assuntos graves (luto/crise/medo) e zero invenção factual.
- **Compatibilidade:** nomes reais mantidos na interface e nos exemplos (sem apelidos), `VoiceComposer` enxuto sem classificador regex de intenção, 0 chamadas extras, aumento médio de tokens de entrada ≤ 25% e preservação integral da F20/D-101/D-102 e de perfis editados pelo dono.
- **Portão do piloto (CP1):** prova cega curta de 60 falas (6 casos × 5 vozes × 2 versões; meta ≥ 24/30 e ≥ 4/6 por voz, utilidade ≥ base e 0 erros graves) + validação no S25. Expansão às outras 10 personas e paridade EN (D-012) ficam condicionais à aprovação de CP1 e do S25.
- **Ordem:** commitar localmente a entrega D-102 na `feat/conversa-coletiva` e abrir `F21-01` em branch própria sem bloquear na conclusão das pendências menores da `F20-07`.

## D-104 — Horizonte vivo: direção visual e movimento (2026-12-30)

**ACCEPTED.** O dono viu o protótipo interativo e aprovou a direção ("Altere o design.md eu aprovo"). O contrato está no [DESIGN.md](../DESIGN.md).
- **Muda em relação à D-017:** a barra inferior em pílula com quatro abas e o botão Capturar passam a ser oficiais, como o app já faz; Gelasio entra nos títulos ao lado da Inter; a paisagem que acompanha a hora é o único fundo com gradiente, além do eclipse do Foco e da D-075.
- **Continua da D-017:** fundo preto, marfim, cobre, listas abertas, menu com nomes literais e acesso explícito a "Conversar".
- **Movimento:** cada animação mostra origem, destino ou trabalho da IA. Durações e curvas ficam no DESIGN.md e em `HorizonteTokens`. Movimento reduzido vai direto ao estado final.
- **Outras telas:** a [revisão](fases/F5V-revisao-telas.md) da conversa geral, insights e demais telas é proposta. O dono pediu a revisão, mas ainda não viu essas telas; elas podem mudar.
- **Limite:** aprova a direção, não a implementação. A F5V segue `PAUSED` (D-050) e retomá-la exige pedido do dono. Flutter e S25: `NOT_RUN`. Retomada pela [D-105](#d-105--implementação-do-horizonte-vivo-2026-12-31).

## D-105 — Implementação do Horizonte vivo (2026-12-31)

**ACCEPTED.** O dono pediu: "Pode começar pelo chat geral e Conversas e depois ir avançando ate ter feito toda as telas". Isso retoma a F5V, pausada pela D-050, e aceita as propostas da [revisão das telas](fases/F5V-revisao-telas.md).
- **Botão central:** abre a folha Capturar; antes abria a conversa. A conversa fica na folha, em Hoje e no menu. Em Tarefas, o mesmo lugar adiciona tarefa.
- **Modo da IA:** o seletor, que existia desligado no código, volta a aparecer no campo da conversa.
- **Apagar conversa:** some da lista na hora e oferece Desfazer; só depois disso os dados são apagados.
- **Memória:** o perfil reescrito passa a valer e a tela pede revisão, com volta ao anterior. Foi preferido a segurar a mudança porque os agentes já leem o perfil atualizado. Linhas corrigidas pela pessoa sobrevivem aos resumos.
- **Conclusão de tarefa:** 670 ms no lugar dos 1080 ms da D-075. Cartões, cores e gradientes da D-075 continuam.
- **Sem dado ainda:** o filtro PC da Caixa não tem origem no app; dispensar uma tarefa na Caixa vale só até fechar o app; o texto do áudio não acende palavra por palavra, porque a transcrição não guarda os tempos.
- **Limite:** S25, TalkBack, 120 Hz e capturas antes e depois no aparelho: `NOT_RUN`.

## D-106 — CP1 das vozes aprovado pelo dono, sem rodada 3 (2026-12-31)

**ACCEPTED.** Com 22/30 na rodada 2 (meta 24/30), o dono decidiu: "Só faça as alterações e pode aprovar, não precisa testar de novo, está bom".
- **Vale:** a F21-05 fecha por decisão do dono, não por ter atingido a meta. A F21-06 (S25) fica liberada.
- **Alterações incluídas:** `advogado_diabo` contraria a conclusão na primeira frase e não dá dica; `provocador_criativo` dá um desafio esquisito e inofensivo, em vez de narrar uma cena.
- **Limite:** esses dois perfis novos não passaram por prova cega (`NOT_RUN`). A chave do piloto continua desligada por padrão; ligar para todos e a F21-07 seguem dependendo do S25 e de decisão do dono.

## D-107 — Vozes distintas ligadas por padrão (2026-12-31)

**ACCEPTED.** O dono pediu: "Já coloque o tom novo ligado". Substitui o "desligada por padrão" da D-103 e da D-106.
- **Vale:** quem nunca mexeu na chave passa a usar o tom novo nas 5 personas do piloto, em português. Uma escolha já salva continua valendo, e a chave segue nas Configurações para voltar ao tom anterior.
- **Limite:** foi ligado antes da conferência no S25 (F21-06, `NOT_RUN`). A expansão às outras 10 personas e ao inglês (F21-07) continua `BLOCKED`.

## D-108 — Vozes fortes na conversa coletiva (2026-12-31)

**ACCEPTED.** O dono pediu: "Pode fortalecer as vozes na conversa coletiva". No S25, o Advogado fazia piada e a Escuta usava clichê em grupo, embora passassem no chat privado.
- **Vale:** com o tom novo ligado, as regras numeradas de cada persona do piloto mandam em tamanho, forma, humor, conselho, pergunta e final, acima das orientações do grupo. Fatos, privacidade e segurança continuam acima de tudo. As duas vozes da D-102 e as demais personas não mudam.
- **Perigo físico é assunto grave:** diante de algo como dirigir depois de beber, as personas do piloto não devem brincar nem desafiar. A regra comum e o perfil do Provocador dizem isso; só a conversa coletiva foi medida.
- **Limite:** medido só com texto sintético e `claude-haiku-5-5`, lido pelo agente, e numa conversa curta no S25.

## D-109 — Alarme do sistema acorda a mensagem diária (2026-12-31)

**ACCEPTED.** Decisão técnica do agente dentro da fila F14-04 a F14-09, já autorizada. No S25, a mensagem das 9h de 31/12 só foi publicada às 16:27:07, quatro segundos depois de o app ser aberto. O Android tinha posto o app no grupo de pouco uso (30 e 40) e segurado a tarefa do WorkManager.
- **Vale:** um alarme que dispara em repouso acorda a mesma rotina da mensagem diária. A tarefa do WorkManager continua como reserva, e a rotina segue limitada a uma mensagem por dia.
- **Permissão:** nenhuma nova. O alarme é exato só se o dono já liberou alarmes exatos para os lembretes de tarefa (D-052); sem isso, é aproximado.
- **Reinício e atualização:** o alarme é refeito.
- **Resumos do Assistente Ativo:** o mesmo alarme acorda os resumos da manhã e da tarde, que antes dependiam de uma checagem por hora. Mudar o horário, desligar ou silenciar refaz o alarme.
- **Fora:** iniciativas espontâneas, cobrança de tarefas paradas e sync continuam só no WorkManager e podem atrasar com o app parado. Forçar parada ou "suspensão profunda" da Samsung ainda impedem o disparo.
