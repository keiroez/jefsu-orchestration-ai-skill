# Padrão: conselho de modelos

Para tarefas difíceis e ABERTAS, sem teste que decida: arquitetura, desenho de API, modelagem de dados, estratégia de migração, UX, plano de refatoração. Vários modelos propõem de forma independente, juízes votam SEM saber qual modelo escreveu cada proposta, e as melhores ideias são unidas.

No jefsu, o conselho produz um PLANO, não código. O plano vira a spec de um construtor, que segue no fluxo construtor + verificador.

## Membros

| Papel | Modelos |
|---|---|
| Propostas (3, em paralelo) | `--agent claude --model claude-opus-5-5 --effort medium`; `--agent antigravity --model gemini-4-carbon-high`; `--agent antigravity --model gemini-4-neon-high` |
| Juízes (3 NOVOS, em paralelo) | os mesmos 3 modelos, em workers novos |
| Síntese | você (coordenador) |

Cota: Gemini CURTA → troque cada Gemini por `--agent claude --model claude-sonnet-5-5 --effort high` (propostas e juízes). Claude CURTA → troque o Opus por `--agent antigravity --model gemini-4-argon-high`. Com alguma família CURTA, só rode o conselho se o usuário pedir.

Todos rodam `--worktree current` e são SOMENTE LEITURA: leem o código, não editam nada.

## Passos

1. **Propostas.** UMA spec para os três: o problema, as restrições, os arquivos relevantes e o formato de saída obrigatório:
   "Proposta em até 60 linhas: 1) abordagem; 2) arquivos/módulos afetados; 3) passos de implementação; 4) riscos e como mitigar; 5) como testar. Somente leitura: não edite, não crie, não apague arquivos. NÃO mencione qual modelo você é."
   Crie 3 tasks e inicie as 3 juntas. Encerre o turno.
2. **Anonimizar.** Grave as 3 propostas num arquivo como "Proposta A/B/C", em ordem EMBARALHADA. Anote, só para você, qual letra é de qual modelo. Remova qualquer menção a modelo ou empresa que tenha escapado.
3. **Votação cega.** Inicie 3 juízes novos com [templates/juiz.md](../templates/juiz.md), apontando para o arquivo anônimo. Encerre o turno.
4. **Síntese (você).** Some as notas. A proposta mais votada é a base. Incorpore dela só os pontos que os juízes destacaram nas outras e que NÃO conflitam com a base. Grave o plano final em "C:\dev\prompts\<carimbo>-<projeto>-plano.md".
5. **Decisão de produto?** Se as propostas divergem numa questão de produto (não técnica), pergunte ao usuário antes de seguir.
6. **Execução.** O plano vira a spec do construtor (construtor difícil) → verificação conforme [verificacao.md](verificacao.md). Sendo grande, use o time de revisores.

Opcional, só se o usuário pedir mais qualidade: uma 2ª rodada em que cada proponente vê as 3 propostas anônimas e as notas e refaz a sua. Depois, novos juízes.

Custo: 6 workers antes da implementação. Use só quando um erro de desenho custaria caro.
