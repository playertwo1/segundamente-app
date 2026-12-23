# F19-01 — amostra de voz

Compara as respostas do assistente e das personas antes e depois das mudanças da
[F19](../../docs/roadmap/F19-conversa-natural.md). Só usa situações sintéticas (`corpus.json`).

Na raiz do repositório:

```bash
flutter test --no-pub tools/f19_voz/exportar_prompts_test.dart   # prompts reais do app -> build/f19/prompts.json
python tools/f19_voz/rodar.py docs/medicoes/f19/NOME.jsonl --proibido 'seu nome|apelido'
python tools/f19_voz/contar_vicios.py docs/medicoes/f19/NOME.jsonl --detalhes
python -m unittest tests.tools.test_contar_vicios
```

- Compare sempre com o mesmo modelo e o mesmo número de rodadas.
- `--proibido` é obrigatório: a CLI coloca dados da conta no contexto, e uma resposta chegou a usar o apelido do dono.
- O contador aponta marcas, não dá nota. Leia as respostas: `fatos` no corpus diz o que não pode mudar.
- A sonda não executa ferramentas. O resultado delas vai escrito no prompt, e memória, histórico longo e a chamada extra da D-090 ficam de fora.

## F19-09 — prova às cegas

Gera uma página que mostra, para cada situação, as duas respostas em ordem sorteada:

```bash
python tools/f19_voz/prova_cega.py gerar docs/medicoes/f19/base-haiku-5-5.jsonl docs/medicoes/f19/f19-06-haiku-5-5.jsonl --saida build/f19/prova.html --gabarito build/f19/gabarito.json
python tools/f19_voz/prova_cega.py apurar CODIGO --gabarito build/f19/gabarito.json
python -m unittest tests.tools.test_prova_cega
```

- Quem avalia recebe só o `prova.html` e devolve o código do fim. Não abra o gabarito antes.
- Os dois arquivos precisam do mesmo modelo e dos mesmos ids. Entra uma rodada por prova (`--rodada`, padrão 1).
- `--semente` repete o sorteio; sem ela, a semente é aleatória e fica no gabarito.
- A meta da F19-09 é o "depois" com pelo menos 70% dos pares com preferência. "Tanto faz" fica fora da conta.
- A apuração não confere fatos, segurança, custo nem tempo de resposta.
