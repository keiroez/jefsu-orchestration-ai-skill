# Tarefa: <título>

## Contexto mínimo
<só o que o worker precisa saber do projeto: stack, onde fica o quê, convenções de AGENTS.md/CLAUDE.md que importam aqui>

## Objetivo
<uma frase>

## Requisitos
1. <requisito>
2. <requisito>

## Onde você trabalha
- Local: <código principal | worktree nova, branch criada pelo Orca>
- Pode alterar: <arquivos/pastas>
- NÃO pode tocar: <arquivos/pastas das outras faixas e qualquer coisa fora do escopo>

## Critérios de aceite
- <comando de teste/lint/build e o resultado esperado>
- <se viável: escreva antes um teste que FALHE sem a mudança e PASSE com ela>
<faixa no código principal: "Rode só os testes/lint da sua pasta: <comando>. NÃO rode o build/suite completo.">

## Lições do projeto
<lições de C:\dev\prompts\licoes.md que se aplicam; remova a seção se não houver>

## Restrições
- Sem refatoração fora do escopo. Siga as convenções do projeto.
- Proibido: git stash, checkout, reset, merge --abort, push.
- Commit: <código principal: PROIBIDO fazer commit> | <worktree: faça UM commit na sua própria branch ao terminar, nunca em outra>
- Dúvida técnica bloqueante: pergunte ao coordenador pelo Orca (`ask`) e aguarde. Não invente requisito de produto.

## Retorno (curto)
Execute só esta tarefa e informe:
1. o que fez;
2. arquivos alterados;
3. testes/comandos rodados e o resultado;
4. o que NÃO conseguiu verificar;
5. QUALQUER ação manual que o usuário ainda precise fazer para funcionar (reiniciar servidor, instalar dependência, migration, variável de ambiente etc.).
