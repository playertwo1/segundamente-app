# HANDOFF — de onde continuar

**31/12/2026, 19h.** O estado completo fica em [STATE.md](STATE.md) e a ordem das fases em [ROADMAP.md](ROADMAP.md). Aqui está só o que falta para retomar.

## Onde parou

- A `main` tem a F20 fechada, a tarefa criada pela conversa, os avisos que somem sozinhos e o alarme da mensagem diária (PR #159). A PR que traz este arquivo soma os resumos da manhã e da tarde no horário (F14-01, D-109) e a correção de textos cortados (F5V-05).
- **S25:** 1.0.40+176 do commit `56238aee`, instalado por cima, dados preservados. SHA-256 `cc72083c56414ca0e955c0f2ca8f3a95878e7ac3dfb4640500adcbb69dc9ce15`. **Não inclui** a correção de textos cortados.
- **Alarmes no S25:** mensagem diária e resumo da manhã, ambos exatos, para 01/01/2027 às 9h. A entrega está `NOT_RUN`.

## Próximos passos, em ordem

1. **01/01, 9h:** ver se a mensagem diária e o resumo chegam **sem abrir o app antes**. Se chegarem, fechar a F19-05 e registrar na F14-01, F14-06 e F14-09. Depois, repetir com o celular reiniciado. Roteiro: [F14-personas-s25](docs/testes/F14-personas-s25.md).
2. **CI da `main`:** conferir se ficou verde depois do merge (o teste completo leva cerca de 40 minutos).
3. **Release 1.0.40:** com a CI verde, gerar o APK `global` da `main`, instalar no S25, preencher "Validação" e "APK" nas [notas](docs/releases/v1.0.40.md), criar a tag e publicar.
4. **F5V-05, o que falta:** conferir no S25 o texto ampliado, o TalkBack, os 120 Hz e as pranchas. Falta também um estouro de 46 px à direita na edição do modelo (lista de modelos com id digitado à mão), só com letra a 200%.
5. **F14-01 a F14-03 e itens `NOT_RUN` da F15** no S25.
6. **Decisão do dono:** aceite da F21-06. A F21-07 continua `BLOCKED` até lá.
7. **PRs abertas e não avaliadas:** #157, #156, #155, #154, #151, #149, #146 e #144.
8. **Pedido `/swarm` de 30/12** (executar o roadmap inteiro, revisar e limpar a base): não iniciado.

## Como repetir a verificação de texto a 200%

1. Criar um `test/ui/flutter_test_config.dart` temporário que chame o de `test/`, carregue Roboto, Inter e Gelasio com `FontLoader` e, no `setUp`, defina escala 2.0 e tela de 1080×2400 com densidade 3.
2. Rodar os testes de `test/ui` e procurar `overflowed by` na saída.
3. Apagar o arquivo antes do commit.

Sem carregar as fontes, a de teste é larga demais e acusa estouros falsos. Várias falhas nesse modo são de testes que tocam em itens que saíram da tela, e não defeitos. O nome do app também aparece como estouro porque a fonte dele não é carregada.

## Cuidados

- O S25 é o diário real: só APK release oficial, por cima, sem apagar nada. Conferir se está em uso antes de tomar a tela.
- Rodar várias suítes `flutter test` ao mesmo tempo travou duas vezes aqui; uma por vez funcionou.
- Se o build falhar com `AccessDeniedException`: `attrib -R build\* /S /D`.
- Push só para `origin`. Nada de `upstream`.
