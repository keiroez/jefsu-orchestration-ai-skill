# Padrão: Best of N

Rode a MESMA tarefa N vezes em paralelo, cada tentativa isolada, e deixe um TESTE AUTOMÁTICO escolher a vencedora. Só funciona quando existe um teste ou eval determinístico que diz objetivamente quem acertou. Sem isso, use [conselho.md](conselho.md) ou construtor + verificador.

Bons casos: bug difícil com reprodução automatizável, otimização com benchmark, algoritmo com casos de teste, migração com teste de regressão.

## Limites

- N = 3, com modelos DIFERENTES: papéis `best-of-n-1`, `best-of-n-2` e `best-of-n-3` da saída do `frota.ps1`. Se vierem só 2, rode com N = 2; com 1, use construtor + verificador.
- Cota: se restar só uma família NORMAL ou nenhuma por causa de cota, só rode se o usuário pedir. O script já faz as trocas.

## Passos

1. **Teste que decide.** Se o teste ainda não existe no repositório:
   - task "base": um worker (construtor padrão) em `--worktree new-child --name bon-base` escreve SÓ o teste/eval que reproduz o problema ou mede o objetivo. Confirma que ele FALHA (ou mede o valor atual) e faz UM commit.
   - Revise a spec do teste com cuidado: ele é o juiz. Se for fraco, a vencedora será fraca.
2. **Tentativas.** Grave UMA spec ([worker.md](../templates/worker.md)) com o objetivo, o comando do teste que decide, "não altere o teste" e "faça UM commit ao terminar". Crie 3 tasks com essa spec e inicie as 3 juntas:
   `--worktree new-child --name bon-t1 --base-branch <branch-da-base>` (t2, t3 iguais, cada uma com o próprio modelo; sem a task base, omita `--base-branch`). Encerre o turno.
3. **Avaliação.** Quando as 3 terminarem, inicie UM avaliador (papel `avaliador`, `--worktree current`, somente leitura) com a spec:
   "Para cada worktree (<caminhos>), rode `<comando do teste>` dentro dela e `git diff --stat <base>...HEAD`. Não edite nada. Responda numa tabela: tentativa | passou (sim/não/métrica) | linhas alteradas | arquivos alterados | o teste foi alterado? (sim/não)."
4. **Escolha (você, sem LLM julgando código):**
   - descarte quem alterou o teste ou não passou;
   - entre as que passaram: a melhor métrica e, no empate, o MENOR diff;
   - nenhuma passou → pendência, com o resumo das 3 tentativas. Não rode outra rodada sem o usuário pedir.
5. **Verificação** da vencedora na worktree dela ([verificacao.md](verificacao.md)), com a família escolhida pela regra de lá. Sendo grande, use o time de revisores.
6. **Integração**: "uma única branch" em [integracao.md](integracao.md). As perdedoras e a base são removidas na limpeza.

No relatório, registre qual modelo venceu. Isso alimenta o runs.csv e ajuda a ajustar o `modelos.json` ao longo do tempo.
