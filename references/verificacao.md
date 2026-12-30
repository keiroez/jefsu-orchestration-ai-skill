# Verificação: verificador único e time de revisores

Base: o modelo julga mal o próprio trabalho e prefere a própria resposta. Por isso o verificador é NOVO, somente leitura e não vê o relatório do construtor nem o seu raciocínio. Outra família de modelo ajuda, mas custa cota: use-a só onde a tarefa ganha com isso (abaixo).

## Qual família em cada revisor

Padrão: papel `revisor` da saída do `frota.ps1` (diff de até ~50 linhas: `revisor-curto`). Troque UM revisor pelo papel `revisor-cruzado` (família diferente da do construtor) só se ele existir e a tarefa tiver um destes ganhos:

| Situação | Foco que vai para o `revisor-cruzado` |
|---|---|
| Mudança de risco: autenticação/autorização, SQL/migrations, dados pessoais, infra/CI | A (cumpre o pedido); B (segurança) fica no `revisor` |
| Interface com fluxo novo ou alterado | D (UX) |
| Conselho, ou tarefa que usou o `construtor-dificil` | A |
| Construtor e `revisor` são da mesma família por falta de cota na outra | A |

- `revisor` já é de família diferente da do construtor: não troque nenhum.
- `revisor-cruzado: nenhum`: todos no `revisor`. O script já considerou a cota e a escolha do usuário.
- A família que conta é a de quem construiu DE FATO (no Best of N, a da vencedora). Se não for a do `construtor-padrao`, rode o `frota.ps1` com as mesmas opções e `-Construtor <agente/modelo vencedor>` e use os revisores dessa saída.
- Na dúvida, ou em tarefa média comum: `revisor`.

## O que o verificador recebe (e só isso)

- o pedido original do usuário;
- onde está o diff: `git diff` no código principal, ou `git diff <base>...HEAD` na worktree de integração/vencedora;
- a lista de arquivos alterados (`git diff --stat`);
- os critérios de aceite e os comandos de teste;
- o seu FOCO (abaixo).

Use [templates/verificador.md](../templates/verificador.md). Inicie com `--worktree current` ou `--worktree branch:<branch>`, conforme onde o diff estiver.

## Verificador único (padrão Média e mudanças não grandes)

1 worker, foco "cumpre o pedido + casos de borda + critérios de aceite". Família: conforme a seção acima.

Se o trabalho veio de faixas, acrescente o foco "as partes funcionam juntas" e peça a suite completa.

## Time de revisores (MUDANÇA GRANDE, em qualquer padrão)

Grande = mais de ~300 linhas ou ~10 arquivos no diff, ou toca autenticação/autorização, SQL/migrations, dados pessoais, infra/CI.

Escolha de 2 a 4 revisores, cada um com UM foco, conforme o que o diff toca:

| Foco | Quando incluir |
|---|---|
| A. Cumpre o pedido + casos de borda + testes | sempre |
| B. Segurança (entrada, autenticação, injeção, segredos, permissões) | toca entrada externa, autenticação, SQL, arquivos, rede, segredos |
| C. Simplicidade (código fora do escopo, complexidade, duplicação) | diff grande |
| D. UX (fluxo, mensagens, acessibilidade, estados vazios/erro) | toca interface |

Família de cada um: seção "Qual família em cada revisor". Focos diferentes já diversificam o olhar mesmo com todos na mesma família. Inicie todos juntos (forma paralela do [orca.md](orca.md)), no máximo 4, e encerre o turno.

## Rodadas de correção

1. Junte os problemas de todos os revisores numa lista única, sem duplicatas, com arquivo, problema e por quê.
2. UM worker de correção (construtor padrão, ou o difícil se a tarefa era difícil), no MESMO local do diff, com essa lista e os mesmos limites de arquivos.
3. Rode revisores NOVOS, nunca os anteriores, só nos focos que reprovaram.
4. No máximo 2 rodadas. Se ainda reprovar, pare: vira pendência com a lista do que ficou aberto.

Divergência entre revisores (um aprova, outro aponta problema): o problema vale, a menos que seja claramente fora do pedido. Nesse caso, registre no relatório como "não corrigido por estar fora do escopo".
