# Melhorias selecionadas do Memex

**Estado:** BACKLOG · **Verificações:** NOT_RUN · **Planejado em:** 2026-11-29

A [PR nº 4 do Segunda Mente](https://github.com/playertwo1/segundamente-app/pull/4) motivou a comparação com o código da `main` em `1fd82116`. A sequência abaixo orienta a priorização quando o trabalho entrar na ordem vigente do [roadmap](../../ROADMAP.md). A adaptação deve preservar a arquitetura, as localizações pt-BR e en e a licença e atribuição de qualquer código reaproveitado.

## 1. Proteger o acesso local a anexos

**P1 · BACKLOG.** O servidor local monta o caminho do arquivo a partir da URL. Vale adaptar a proteção do upstream como correção isolada para garantir que a leitura permaneça no diretório de anexos da conta autorizada. Preservar autenticação, anexos com nomes válidos e geração de prévias. [Memex #492](https://github.com/memex-lab/memex/pull/492)

**Aceite:** testes com arquivos sintéticos confirmam que caminhos inválidos e leituras fora do diretório são recusados, que o isolamento entre contas é preservado e que anexos válidos e prévias continuam acessíveis.

## 2. Salvar a captura offline e retomar o processamento

**P1 · BACKLOG.** Reusar a fila persistente e a identidade do registro. Separar na interface o salvamento local da etapa de IA. Exibir “Aguardando conexão” quando a rede impedir o processamento e manter a falha definitiva visível quando o erro for de outra natureza.

**Aceite:** com provedor falso, capturar texto e foto sem rede, reabrir o app e restabelecer a conexão. O mesmo registro deve ser processado uma vez, mantendo o anexo. Cobrir nova tentativa, exclusão de captura pendente e troca de conta em testes. Confirmar no S25 o fluxo de modo avião e o estado mostrado ao reabrir. [Memex #492](https://github.com/memex-lab/memex/pull/492)

## 3. Medir a primeira página da linha do tempo

**P2 · BACKLOG.** Medir no S25 o tempo até a primeira página com uma biblioteca sintética grande, registrando tamanho da base e tempos com cache vazio após restauração e com cache pronto. Usar a mesma base e o mesmo procedimento nas repetições.

**Decisão:** abrir a otimização apenas se a reconstrução completa causar um atraso perceptível e reproduzível. Nesse caso, avaliar indexar os registros mais novos primeiro e continuar o restante em segundo plano. O aceite deve comparar os tempos antes e depois e provar a recuperação após interrupção, a completude das consultas filtradas e o isolamento na troca de conta. [Memex #460](https://github.com/memex-lab/memex/pull/460)

## 4. Reavaliar fixados na biblioteca de conhecimento

**P3 · BACKLOG.** Reavaliar se houver dificuldade recorrente para reencontrar documentos. O primeiro recorte seria fixar e desafixar documentos na tela Conhecimento, com persistência por conta e tratamento de arquivos movidos ou removidos. A navegação atual e a biblioteca de mídia da D-081 continuam como base. Ranking de pastas e reorganização por IA ficam fora deste plano.

**Aceite, se priorizado:** verificar persistência ao reabrir, isolamento após troca de conta e comportamento em backup, restauração e exclusão de conta. [Memex #501](https://github.com/memex-lab/memex/pull/501)

Ao executar cada item, registrar comandos e resultados em [STATE.md](../../STATE.md). Atribuir `DONE` apenas com os critérios de aceite comprovados.
