# Protótipo: revisão transparente da memória

Primeiro passo do MVP recomendado em [docs/reviews/2026-12-05-secondbrain-memoria-transparente.md](../reviews/2026-12-05-secondbrain-memoria-transparente.md) (PR #15): um protótipo navegável com preferências e sugestões **fictícias**, visualização por escopo e revisão individual.

**Estado:** protótipo. Não está ligado à navegação do app, não lê nem grava a memória real, não muda sync, backup, schema nem migração.

## O que existe

| Arquivo | Papel |
|---|---|
| `lib/domain/models/memory_review_item.dart` | Item de memória revisável (origem, escopo, data, motivo, referência local da fonte, tombstone). |
| `lib/domain/use_cases/memory_precedence.dart` | Regra pura: o que uma persona pode usar e quais sugestões contradizem o que a pessoa declarou. |
| `lib/ui/memory_review/view_models/memory_review_viewmodel.dart` | Ações explícitas (aceitar, editar, descartar/revogar, usar a sugestão no lugar da declarada, remover fonte) com desfazer. Dados fictícios e armazenamento em memória. |
| `lib/ui/memory_review/widgets/memory_review_screen.dart` | Tela com abas por escopo (Geral e personas), origem, data e motivo em cada linha. |
| `lib/ui/memory_review/memory_review_prototype_main.dart` | Ponto de entrada próprio para abrir o protótipo. |

Abrir: `flutter run --flavor globalDev -t lib/ui/memory_review/memory_review_prototype_main.dart`.

## Regras implementadas (do estudo)

- Preferência declarada vence sugestão contraditória, inclusive depois de reiniciar.
- Sugestão sem motivo, sem referência de fonte, de fonte não autorizada/removida, de outra persona ou descartada **não entra** no contexto ativo.
- Sugestão igual a uma declarada é duplicata e não aparece como divergência.
- Nada vira preferência declarada sem uma ação explícita (**Aceitar** ou **Usar esta**).
- Descartar/revogar deixa um marcador (tombstone): uma nova leitura não recria o item. Tudo tem **Desfazer**.
- Fonte removida: a sugestão deixa de ser usada e a linha não a cita como válida.
- A referência à fonte é um identificador local; o conteúdo bruto não é duplicado.

## O que o protótipo NÃO decide (precisa do dono)

- Ligar a uma projeção do armazenamento real (`CharacterMemoryService`) e como (o estudo manda projeção primeiro, schema só depois).
- Alinhar a semântica com o Lúmen (preferência explícita > inferência; escopo, proveniência e revogação). Esta PR não toca o Lúmen.
- Textos: as strings estão no próprio arquivo (EN/PT). Uma versão real vai para os arquivos ARB.
- Exportação legível (`USER.md`/`MEMORY.md`): fica fora, por escolha explícita futura.
- Teste no S25 com o fluxo real: `NOT_RUN`.
