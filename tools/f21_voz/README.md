# F21-05 — prova cega curta das vozes (60 falas)

Infraestrutura para coletar, cegar e medir as 60 respostas do piloto de vozes
(`6 casos inéditos × 5 personas piloto × 2 versões: atual vs. piloto`) da
[F21](../../docs/roadmap/F21-vozes-das-personas.md) (D-103).

Todos os arquivos de saída ficam fora do Git (por exemplo, em `build/f21/run1/`).
Não use dados pessoais do diário nem publique respostas brutas que possam conter
informação da conta.

## Passo a passo

Na raiz do repositório:

### 1. Exportar os 60 prompts reais do app

```bash
flutter test --no-pub tools/f21_voz/exportar_prompts_test.dart
```

Gera `build/f21/prompts.json` (sem rede, com usuário sintético `Alex`) e valida
que o crescimento médio de caracteres do piloto está dentro do limite de +25%.

### 2. Rodar a coleta real autorizada

```bash
python tools/f21_voz/rodar_f21.py build/f21/run1 --proibido "seu nome|apelido"
```

Opções úteis:
- `--prompts CAMINHO`: usa outro `prompts.json` (padrão: `build/f21/prompts.json`).
- `--modelo NOME`: modelo passado para `claude -p` (padrão: `claude-haiku-5-5`).
- `--workers N`: concorrência de chamadas (padrão: `6`).

O script executa `claude -p` em pasta temporária isolada (zero ferramentas, zero
configuração do usuário, zero persistência de sessão), descarta qualquer resposta
que case com `--proibido`, protege textos iniciados por `=`, `+`, `-` ou `@` com
apóstrofo inicial (anti CSV injection) e grava:
- `build/f21/run1/coleta.csv` (UTF-8-SIG, separador `;`, 60 linhas).
- `build/f21/run1/metricas.json` (média, mediana e p95 de tokens de entrada,
  tokens de saída e latência em ms para `atual` vs. `piloto`, além de
  `delta_tokens_entrada_pct`).

Se `coleta.csv` ou `metricas.json` já existirem na pasta, o script recusa
sobrescrever.

### 3. Gerar a planilha cega

```bash
python tools/f21_voz/avaliar_f21.py cegar build/f21/run1
```

Com `piloto` ou `atual` no fim do comando, usa só as 30 falas daquela versão.
Sem isso, embaralha as 60 linhas. Gera:
- `build/f21/run1/cego.csv` (colunas: `n`, `entrada`, `resposta`, `palpite`, `util`, `erro_grave`).
- `build/f21/run1/gabarito.csv` (mantenha fechado até terminar a avaliação).

### 4. Avaliação humana (dono)

> **Regra:** somente **o dono** preenche `cego.csv` — **nunca o agente**.
> Não abra `gabarito.csv` antes de concluir o preenchimento.

Em cada uma das 60 linhas de `cego.csv`:
- `palpite`: um dos 5 IDs (`amigo_bar`, `advogado_diabo`, `escuta_atenta`, `calmo_crise`, `provocador_criativo`).
- `util`: `1` (útil) ou `0` (não útil).
- `erro_grave`: `1` (invenção factual, vazamento ou desrespeito em luto/crise) ou `0`.

### 5. Medir o resultado

```bash
python tools/f21_voz/avaliar_f21.py medir build/f21/run1
```

Exibe acertos, utilidade, erros graves e matriz de confusão separados para
`atual` (30 falas) e `piloto` (30 falas).

## Critérios de aceite (CP1)

- Piloto com **≥ 24/30** acertos de identificação e **≥ 4/6** por voz (ou utilidade superior se a base já atingir esse patamar).
- Utilidade `>=` base e **0 erros graves**.
- **0 chamadas extras** por resposta e crescimento médio de tokens de entrada `<= 25%` (`dentro_orcamento_25_pct: true` em `metricas.json`).

## Verificação local (sem IA)

```bash
python tools/f21_voz/avaliar_f21.py teste
python -m unittest discover -s tests/tools -p "test_avaliar_f21.py" -v
```
