# Integração de worktrees

Por que é assim: `git merge --no-commit` de uma 2ª branch falha enquanto a 1ª não for commitada ("MERGE_HEAD exists"). E qualquer merge aborta se o index tiver alterações. Por isso a junção acontece numa worktree de integração COM commits, e o código principal recebe um único `--squash`.

## Uma única branch (ex.: vencedor do Best of N)

Não precisa de integrador. A verificação roda na própria worktree do vencedor (`--worktree branch:<branch>`). Depois de aprovado, faça o passo "Levar para o código principal".

## Duas ou mais branches (faixas)

1. Confirme que cada branch tem o commit do worker: `git log --oneline -1 <branch>`. Sem commit, peça ao worker por `send`.
2. Grave a spec do INTEGRADOR (template [worker.md](../templates/worker.md)) com:
   - objetivo: juntar as branches `<b1>`, `<b2>`... nesta worktree, uma por vez, com `git merge --no-ff <branch>` e commit;
   - em caso de conflito, resolver respeitando AS DUAS intenções: anexe o objetivo de cada faixa, tirado das specs delas;
   - rodar build e suite completa ao final e informar o resultado;
   - não alterar nada além do necessário para resolver conflito ou integração.
3. Inicie o integrador numa worktree nova: `--worktree new-child --name integra-<tarefa>` com o construtor padrão. Encerre o turno.
4. A verificação ([verificacao.md](verificacao.md)) roda NA worktree de integração (`--worktree branch:<branch-integra>`). O diff a avaliar é `git diff <base>...HEAD`, onde `<base>` é o commit do código principal no início (anote no passo 1 do SKILL.md).
5. Correções, se houver, também acontecem na worktree de integração.

## Levar para o código principal (só depois de APROVADO)

1. No código principal, confirme que o index está limpo (`git diff --cached --quiet`). Se não estiver, PARE e registre como pendência.
2. `git merge --squash <branch-aprovada>`
3. Pronto: as alterações ficam staged e SEM commit, para o usuário revisar e commitar. Não faça commit.
4. Se o squash der conflito (o código principal mudou nesse meio-tempo), não resolva você: inicie UM worker de correção no código principal (`--worktree current`) com a lista dos arquivos em conflito e o objetivo da tarefa.

## Limpeza

Só depois do squash aplicado no código principal:
- `worker-release` dos workers dessas worktrees que ainda estiverem abertos;
- `orca worktree rm --worktree branch:<b> --delete-branch --json` para cada faixa, para a integração e para as tentativas perdedoras do Best of N.
- As branches que o Orca mantiver (squash não conta como merge provado) entram nas pendências com o comando `git branch -D <b>`, para o usuário rodar depois de commitar.

Se algo falhou, NÃO remova nada: liste worktrees e branches nas pendências.
