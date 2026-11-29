# Segunda Mente: avaliar melhorias recentes do Memex sem mesclar o fork

O fork formal [segundamente](https://github.com/playertwo1/segundamente) está arquivado (125 commits exclusivos e 18 atrás da main de [Memex](https://github.com/memex-lab/memex)). Não tocar no arquivo histórico. O app ativo tem a mesma base `6143923e` confirmada e sua própria release. Os números 125/18 pertencem ao fork histórico, não ao app ativo. A [release Early](https://github.com/memex-lab/memex/releases/tag/android-early-20261112-5ecbe4c) é prévia do upstream; não é atualização direta do APK do Segunda Mente.

## Priorizar estudos isolados

1. [Captura sem rede #492](https://github.com/memex-lab/memex/pull/492): manter anotações locais e tornar a espera pela rede explícita. Não aplicar todo o commit; mistura fila e servidor local.
2. [Primeira página da linha do tempo #460](https://github.com/memex-lab/memex/pull/460): vale se um conjunto fictício grande comprovar demora. O commit usa marcador de reconstrução, consulta filtrada e cancelamento na troca de conta; não portar apenas a ordenação.
3. [Biblioteca #501](https://github.com/memex-lab/memex/pull/501): estudar pastas frequentes e fixados sem trocar a navegação atual. Separar preferências por conta; nenhum dado real em teste.

## Não mesclar

Não importar release, identidade de pacote, CI, prompts, configuração de modelo ou migrações em bloco. O app tem D-085, Lumen/MQTT e notificações próprias. Não misturar esses pontos com esta revisão. Gate: verificar o que já existe, escolher um item, incluir teste e preservar GPL-3.0/atribuição.

## Conferido no app ativo em 2026-11-28

Os serviços de card em `lib/data/services` não consultam rede para gravar. A captura local já existe; portar o #492 traria a fila e o servidor local que a própria revisão manda deixar de fora. Sem uma medição de lentidão, o #460 não entra. O #501 mudaria a navegação da biblioteca, e a revisão pede para não trocá-la. Nenhum dos três commits foi portado.
