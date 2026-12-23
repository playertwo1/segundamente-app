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
