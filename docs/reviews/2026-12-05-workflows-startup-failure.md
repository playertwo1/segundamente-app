# Startup failure dos workflows de PR — diagnóstico

**Base revisada:** `686b52e011320c0d79dcfbd870e2109450eb473b` (release 1.0.24). O apontamento aconteceu perto dessa release, mas os heads dos runs afetados são os dos PRs, não esse commit de release.

## Evidência

| Workflow | Runs verificados | Conclusão |
| --- | --- | --- |
| Discord PR Merge Notification | [#12](https://github.com/playertwo1/segundamente-app/actions/runs/47474764662), [#13](https://github.com/playertwo1/segundamente-app/actions/runs/47474784490), [#14](https://github.com/playertwo1/segundamente-app/actions/runs/47474793872) | `startup_failure`, zero jobs nos três |
| PR Policy Preflight | [#27](https://github.com/playertwo1/segundamente-app/actions/runs/47474737279), [#28](https://github.com/playertwo1/segundamente-app/actions/runs/47474760916), [#29](https://github.com/playertwo1/segundamente-app/actions/runs/47474780376), [#30](https://github.com/playertwo1/segundamente-app/actions/runs/47474789633) | `startup_failure`, zero jobs nos quatro |

- O conector retornou ambos como `active`; todos os runs acima são `pull_request_target`. A falha também consta em runs anteriores, então não se deve atribuí-la ao Flutter ou a 1.0.24 sem evidência adicional.
- Em contraste, [PR Flutter Quality #21](https://github.com/playertwo1/segundamente-app/actions/runs/47474789580) passou para o mesmo head `4f71174b` de #14/#30. [PR Preflight Summary #39](https://github.com/playertwo1/segundamente-app/actions/runs/47476429289) também passou em evento `workflow_run`; isso não prova retorno do Policy Preflight.
- [Discord YAML](https://github.com/playertwo1/segundamente-app/blob/686b52e011320c0d79dcfbd870e2109450eb473b/.github/workflows/discord-pr-merged.yml): dispara em `closed`, job condicionado a merge, webhook avaliado pelo step. Auxílio diagnóstico: como não há jobs, não há evidência de falha HTTP, Python ou webhook faltante.
- [Policy YAML](https://github.com/playertwo1/segundamente-app/blob/686b52e011320c0d79dcfbd870e2109450eb473b/.github/workflows/pr-policy-preflight.yml): gatilhos de PR aberto/atualizado/reaberto/pronto, permissões de leitura, checkout explícito da base confiável e fetch do PR sem usá-lo como checkout. Depende do artefato `pr-policy-preflight` para o resumo combinado. Não há evidência de que o script tenha começado.
- A anotação de inicialização não ficou disponível pelo conector; a API de jobs não fornece logs quando a lista vem vazia. O [GitHub descreve o status](https://docs.github.com/en/pull-requests/reference/status-checks) como uma falha durante o início; não identifica por si só a causa raiz.

## Próxima verificação e aceite

1. Obter a mensagem em **Annotations** dos runs #14/#30 no GitHub ou via leitura autorizada da check suite; guardar só o texto redigido, o workflow, a linha e o contexto do evento. Comparar os YAMLs efetivamente usados na base dos PRs com a base atual. Rodar `actionlint` nos dois YAMLs.
2. Se houver erro confirmado de parsing/expressão/permissão, corrigir somente o ponto apontado. Se for configuração da plataforma, registrar qual decisão o proprietário deve tomar. Não trocar evento/gatilho às cegas, não aumentar privilégios e não executar checkout de código de PR no contexto que possui segredos. Não reexecutar runs do Discord da conta real para este diagnóstico.
3. Para validar a correção, conferir que um PR sintético da base apropriada gera um job de Policy que termina com o artefato, e que Quality/Summary mantêm seu contrato. Validar o Discord sem entregar notificação real: em ambiente descartável, sem webhook configurado, o fechamento sem merge deve pular o job e o fechamento com merge deve gerar payload sintético e pular o envio. Não publicar em um canal real como teste.

**Estado:** diagnóstico confirmado até a fase de startup, causa raiz específica pendente. Nesta PR, nenhum YAML/app alterado; Actionlint, execução real e APK: NOT_RUN (APK não aplicável a docs-only).
