# F21 — Vozes distintas das personas
Status: concluído · Início: 2026-12-29 · Sessões: 2026-12-29
Objetivo: Fazer cada persona do Segunda Mente ter postura e voz próprias, sem tom animado padronizado nem bajulação, começando pelas 5 personas piloto nos 4 canais.
Por quê: "Todos falam felizes e padrao como uma maquina querendo me agradar."
Sucesso: Na prova cega curta (60 falas: 6 casos inéditos × 5 vozes × 2 versões), acertos ≥ 24/30 (≥ 4/6 por voz), utilidade ≥ base, 0 erros graves, 0 chamadas extras e aumento médio de tokens de entrada ≤ 25%, seguido de validação no Galaxy S25 Ultra.
Fora de escopo: Troca de nomes para apelidos na interface, alterações no Lúmen ou protocolo de sync, memória interpretativa por persona, classificador regex de intenção no piloto e expansão às outras 10 personas antes da aprovação do piloto.
Anti-metas: Personas continuarem soando animadas, complacentes ou iguais entre si mudando apenas gírias; ou passarem a inventar fatos/ser hostis em assuntos graves (luto/crise).
Combinado: 7 perguntas feitas (estimativa inicial 6–8) · ritmo normal

## Contexto
- A primeira regra de `lib/agent/conversation_voice.dart:7` exige desenvolver toda resposta substantiva ("One dry line is not enough..."), o que contraria personas naturalmente diretas ou lacônicas — fonte: `lib/agent/conversation_voice.dart:7-22`.
- Os perfis atuais em `lib/l10n/app_localizations_ext_pt.dart` trazem 3 exemplos de situações diferentes por persona, dificultando contraste claro de perspectiva — fonte: `lib/l10n/app_localizations_ext_pt.dart:85-250`.
- O pacote `Segundamente-Personas-v1.zip` propõe 5 personas piloto com 10 exemplos comparáveis cada (`amigo_bar`, `advogado_diabo`, `escuta_atenta`, `calmo_crise`, `provocador_criativo`), 10 demais com 3 exemplos, composição reversível desligada por padrão e prova cega via `avaliar.py` — fonte: `Segundamente-Personas-v1.zip` (`README.md`, `IMPLEMENTACAO.md`, `TESTES.md`, `perfis.json`).
- O pacote foi escrito sobre a `main` de 28/12 (D-100) e usa apelidos (`Bento`, `Augusto`…) nos `SOUL.md`, enquanto a branch atual (`feat/conversa-coletiva`) já implementa conversa coletiva (F20 / D-101 / D-102) com parser de segmentos baseado no nome real da persona — fonte: `docs/roadmap/F20-conversa-coletiva.md`, `lib/domain/use_cases/persona_reply_segments.dart`.
- Alterações locais da D-102 (duas vozes automáticas + cartões compactos) ainda estão sem commit na branch `feat/conversa-coletiva` — fonte: `STATE.md:3-25`.

## Decisões
### D1 - Problema central (anti-bajulação e voz própria)
- Pergunta: Na última vez que você leu as falas das personas no app, o que mais te incomodou ou pareceu artificial — e o que faria você sentir que cada uma realmente tem voz própria?
- Decisão: Atacar o padrão de "máquina feliz querendo agradar"; cada persona precisa reagir com postura real e distinta, sem animação artificial nem concordância automática.
- Por quê: "Todos falam felizes e padrao como uma maquina querendo me agradar."
- Descartado: Tratar o problema apenas como ajuste de gíria ou comprimento isolado de mensagens.

### D2 - Abordagem central da F21
- Pergunta: Sabendo que o incômodo central é todas soarem felizes e querendo agradar, qual abordagem você quer seguir na F21?
- Decisão: Piloto controlado nas 5 personas do kit (`amigo_bar`, `advogado_diabo`, `escuta_atenta`, `calmo_crise`, `provocador_criativo`) + regra anti-bajulação nos prompts, atrás de chave local reversível desligada por padrão.
- Por quê: Menor risco, comparação direta antes/depois, zero chamada extra à IA e validação real antes de expandir às outras 10 personas.
- Descartado: Reforma direta das 15 personas de uma vez (10 delas só têm 3 exemplos no kit e dificulta isolar regressões); só regra global sem trocar perfis (exemplos antigos puxariam o modelo de volta ao padrão atual).

### D3 - Grau de franqueza das personas
- Pergunta: Se você escrever "Quero começar outro app novo com vários inacabados" ou "Vou lançar sem testar", até onde as personas mais diretas (Advogado do diabo e Amigo de bar) devem ir na franqueza?
- Decisão: Secas e sem filtro (estilo "amigo sincericida"): cortam na hora, apontam a contradição sem rodeio e podem dar uma chacoalhada dura mesmo em assunto comum.
- Por quê: Quebra radical do padrão de máquina querendo agradar e contraste forte entre as vozes.
- Descartado: Diretas/firmes suavizadas e tom sóbrio/neutro (mantêm proximidade com o tom educado padrão de assistente).

### D4 - Nomes na interface
- Pergunta: Como as personas devem aparecer pelo nome no aplicativo durante a F21?
- Decisão: Manter os nomes atuais na interface (Amigo de bar, Advogado do diabo, Escuta atenta, Calmo em incidentes, Provocador criativo), sem trocar pelos apelidos do kit.
- Por quê: Evita quebra no histórico antigo, no parser de falas da F20 e no sync com o Lúmen, mantendo a função clara na hora.
- Descartado: Nomes próprios puros (`Bento`, `Augusto`…) e formato composto (`Bento · Amigo de bar`), que exigiriam migração de parser, UI e sync.
- Mão única: Alterar nomes exibidos afetaria histórico salvo, parser de autoria e sync com o Lúmen.
- Revisar se: Após o piloto passar no S25, os rótulos descritivos ainda fizerem as personas soarem robóticas.

### D5 - Canais incluídos no piloto
- Pergunta: Em quais canais as 5 personas piloto devem receber a nova voz já nesta fase? O que ficar desmarcado fica parqueado para depois do piloto.
- Decisão: Todos os 4 canais entram no piloto: chat principal (conversa coletiva F20/D-102), chat privado (1 a 1), comentários automáticos nos registros e mensagem diária/iniciativa em segundo plano.
- Por quê: Evita que a mesma persona soe "sincericida" num canal e volte a falar como máquina bajuladora em outro.
- Descartado: Parquear mensagem diária e iniciativa para uma etapa posterior.

### D6 - Validação do piloto antes da expansão
- Pergunta: Como você quer comprovar que o piloto das 5 personas deu certo antes de expandir para as outras 10?
- Decisão: Prova cega curta (60 falas: 6 casos inéditos × 5 vozes × 2 versões) com avaliação humana do dono + validação prática no Galaxy S25 Ultra.
- Por quê: Mantém o rigor cego sem cansar a avaliação com 120 linhas no CSV e valida no uso real do celular antes de mexer nas outras 10 personas.
- Descartado: Prova cega completa de 120 falas (cansaço e lentidão na avaliação manual); teste só no S25 sem prova cega (perde comprovação objetiva sem ver os nomes).

### D7 - Ordem no roadmap e gatilho de início
- Pergunta: Em que ordem você quer colocar a F21 no roadmap em relação à F20-07 e às alterações locais da D-102?
- Decisão: Commitar as alterações locais da D-102 na `feat/conversa-coletiva` e abrir `F21-01` em branch própria logo em seguida, sem bloquear na conclusão das pendências menores da `F20-07`.
- Por quê: Duas vozes já funcionam no S25 e a prioridade prática agora é eliminar o tom bajulador.
- Descartado: Esperar 100% da F20-07 e merge na `main` antes de abrir F21; apenas registrar sem começar.

### D8 - Simplicidade do VoiceComposer no piloto
- Pergunta: não feita
- Decisão: `VoiceComposer` começa puro e enxuto recebendo `(characterId, channel, enabled)` com curadoria fixa de até 2 exemplos por persona piloto (sem classificador regex de `intent`/`sensitive` na 1ª rodada).
- Por quê: Evita falsos positivos de heurística textual (como os enfrentados na F20-03) e mantém a 1ª rodada mensurável e reversível.
- Descartado: Classificação dinâmica de intenção por regex antes de provar se 2 exemplos fixos já bastam.
- Decidido por: Antigravity, padrão (vete se errado)

### D9 - Compatibilidade com F20, D-101, D-102 e perfis editados
- Pergunta: não feita
- Decisão: A F21 preserva integralmente a política de participação coletiva (D-101/D-102), o limite de 0 chamadas extras, a proteção a perfis customizados/removidos pelo dono e o caminho atual em EN durante o piloto PT-BR.
- Por quê: Regras já aprovadas em `AGENTS.md`, `docs/DECISIONS.md` (D-012, D-101, D-102) e no próprio `PROMPT_AGENTE.md`.
- Descartado: Regredir ao teto antigo de 2 vozes da D-100 ou sobrescrever edições manuais do usuário.
- Decidido por: Antigravity, padrão (vete se errado)

## Suposições (confirmar)
- Sobriedade mantida em assuntos graves (luto, crise, medo) mesmo com D3 (estilo sincericida em assuntos comuns) — se estiver errado: abrandar ou remover o freio de assunto grave nos prompts piloto.
- As 5 personas piloto mantêm a lista do kit (`amigo_bar`, `advogado_diabo`, `escuta_atenta`, `calmo_crise`, `provocador_criativo`) — se estiver errado: trocar alguma persona antes de F21-01.

## Decidir vendo
- Se o tom "amigo sincericida" (D3) soa natural ou passa do ponto para irritação no uso real — aprovado quando: a prova cega curta (60 falas) e o teste no S25 mostrarem utilidade ≥ base e zero incômodo gratuito.
- Se `escuta_atenta` continua acolhedora e concisa enquanto `advogado_diabo` e `amigo_bar` ficam mais secos e diretos — aprovado quando: a matriz de confusão separar claramente essas vozes (≥ 4/6 por voz).

## Riscos
- Tom "sem filtro" (D3) virar hostilidade caricata ou resposta grossa em dias difíceis — sinal de alerta: queda na nota de `util` na prova cega ou rejeição no S25.
- Modelo ignorar o perfil quando o prompt acumula regras de F19 + F20 + F21 — sinal de alerta: `F21-01` detectar blocos duplicados/truncados ou acertos < 24/30 na prova cega.
- Disparo agendado da mensagem diária/iniciativa (D5) atrasar o fechamento no S25 — sinal de alerta: marcar explicitamente `NOT_RUN` no disparo agendado e validar geração/fallback em teste controlado + botão "Testar aviso".

## Em aberto
- Paridade em inglês (`app_localizations_ext_en.dart`) e ativação padrão para todas as 15 personas · bloqueia: não · decidir quando: após aprovação de F21-05 e F21-06 · depende de: dono

## Próximos passos
- Criar `docs/roadmap/F21-vozes-das-personas.md`, indexar em `ROADMAP.md` e registrar decisão em `docs/DECISIONS.md`.
- Commitar as alterações locais da D-102 na `feat/conversa-coletiva`.
- Abrir branch própria e iniciar `F21-01` (rastreamento real dos 5 IDs piloto nos 4 canais + linha de base sintética).
