# Padrão: faixas (lanes)

Use quando a tarefa se divide em partes INDEPENDENTES: a saída de uma não é entrada da outra e cada parte tem seu conjunto de arquivos. Exemplo: frontend em `web/`, backend em `api/`, docs em `docs/`.

Use 2 ou 3 faixas. Se duas faixas precisam editar o mesmo arquivo, não paralelize: rode em sequência (`--deps`) ou com um worker só. Dois agentes mexendo em código sobreposto acertam bem menos do que um agente fazendo as duas partes.

## Onde cada faixa roda

**No código principal (`--worktree current`)**, só se as TRÊS condições valerem:
1. as pastas ou arquivos das faixas não se sobrepõem;
2. nenhuma faixa precisa mexer em arquivo compartilhado (lockfile, `pom.xml`/`package.json` raiz, migrations numeradas, rotas centrais, arquivos gerados);
3. o build e os testes não disputam o mesmo estado: cada faixa consegue rodar só os testes/lint da própria pasta, sem um build único de projeto inteiro (ex.: Maven de módulo único com um só `target/`).

Vantagem: não há merge nem setup de worktree. Na spec de cada faixa, diga que ela roda SÓ as verificações da própria pasta e NÃO roda o build/suite completo. A suite completa fica para o verificador, depois que todas as faixas terminarem.

**Em worktree própria (`--worktree new-child --name faixa-<x>`)**: em qualquer outro caso. Cada worker faz UM commit na própria branch ao terminar. Depois vem a integração ([integracao.md](integracao.md)).

Na dúvida, use worktree.

## Passos

1. Uma task por faixa (`task-create --spec-file`). Na spec de cada uma: os arquivos/pastas que ela PODE editar e os das outras faixas, que ela NÃO pode tocar.
2. Inicie as faixas juntas (forma paralela do [orca.md](orca.md)) e encerre o turno.
3. Quando todas terminarem:
   - no código principal: siga direto para a verificação;
   - em worktrees: faça a integração ([integracao.md](integracao.md)) e depois a verificação.
4. A verificação ([verificacao.md](verificacao.md)) SEMPRE inclui o foco "as partes funcionam juntas" e roda a suite completa.
