# Revisão das telas e melhorias propostas (2026-12-30)

Base: leitura do código na `main` em 2026-12-30, sem execução no aparelho. A direção está no [DESIGN.md](../../DESIGN.md) e a decisão na D-104. O [protótipo](https://claude.ai/artifact/6uScpzyUX5VxsUUzJKXUWQ) mostra as propostas com dados fictícios. O dono aceitou as propostas e o código está pronto (D-105); os ajustes em relação à proposta estão no DESIGN.md. S25: `NOT_RUN`. A coluna "Hoje no código" descreve o app antes da mudança.

| Tela | Hoje no código | Proposta |
|---|---|---|
| Conversa geral | Vazia, mostra só o símbolo e a dica do campo. O processo da IA mostra a contagem de ações e o tipo de ferramenta ("Buscar", "Ler") e, ao abrir, a lista técnica e os tokens, mas não diz o que foi lido. O rodapé junta anexo, microfone, voz contínua e enviar. O seletor de modo existe no código, mas está desligado. | Três perguntas prontas; uma linha comum do que foi lido; modo por extenso; um botão que alterna microfone e enviar. |
| Conversas | Cada linha tem relatório e lixeira vermelha sempre visíveis. Sem busca nem retrato. O selo de somente leitura diz "CHAT". | Busca, retrato de quem participou, "somente leitura" por extenso, ações recolhidas e desfazer. |
| Insights | Ficam na segunda página da linha do tempo, fora do menu. Excluir e reordenar dependem de toque longo. Todos os cartões têm o mesmo peso. | Destino no menu; um destaque; conclusão como título; base com denominador; ações no detalhe. |
| Insight aberto | Mostra a trilha técnica Iniciado, Salvo, Aceito, Lido e um diagrama antes dos registros relacionados. | "De onde veio" logo após a conclusão; trilha em Avançado. |
| Memória | Duas abas de texto, "Perfil de longo prazo" e "Buffer recente", sem ação por fato. A tela de revisão existe, mas só um protótipo a abre. | Uma lembrança por linha, com origem, corrigir e esquecer; mudança mostrada com antes, depois e motivo. |
| Conhecimento | As pastas vêm antes das mudanças recentes. | Mudanças recentes primeiro, com o registro que as causou. |
| Personas | A roda e a lista mostram as mesmas personas; "Seleção local" não explica o efeito. Excluir aparece em toda linha. | Uma persona por vez, com papel e fala; excluir dentro de Editar. |
| Agenda | O dia lista registros, "neste dia" e Google Agenda, sem as tarefas do Todo. A quantidade de registros aparece em número e em tom de cobre. | Tamanho do sol por quantidade, ponto para tarefa e tipo escrito em cada linha. |
| Configurações | Lista longa única com descrições. A busca de ajustes existe na busca geral, não dentro desta tela. | Nove grupos com o estado atual e a mesma busca no topo. |

## O que precisa de dado novo

- **Origem por lembrança:** o perfil de longo prazo é um texto único. Ver origem, corrigir e esquecer por item exigem guardar cada fato com o registro de origem.
- **Perguntas prontas da conversa:** precisam de uma regra local que olhe tarefas e registros do dia, sem chamada extra ao modelo.
- **"Li 2 notas e 4 tarefas":** exige traduzir cada ferramenta em contagem do que foi lido.
- **Tarefas na Agenda:** a tela não lê o Todo hoje; é preciso ligar os dois sem duplicar o que já vem do Google Agenda.
- **"Não ajuda" no insight:** hoje existe excluir. Falta decidir se o descarte influencia as próximas análises.

## Ordem sugerida

1. Conversa geral e Conversas, por serem de uso diário e quase sem dado novo.
2. Insights, incluindo o destino no menu.
3. Personas, Agenda e Configurações.
4. Memória, depois de definir como guardar a origem.
