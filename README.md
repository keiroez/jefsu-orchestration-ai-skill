# jefsu

Skill de **coordenador** para o [Orca](https://github.com/stablyai/orca): você descreve a tarefa, ela escolhe como orquestrar os agentes, distribui o trabalho entre os agentes que você tem instalados (Claude, Gemini, Codex etc.), verifica o resultado e devolve só o que ficou pendente para você.

> **English:** a coordinator skill for Orca that picks a multi-agent orchestration pattern, discovers the agents and models you have installed (Claude, Gemini, Codex, etc.), dispatches workers according to their quota, verifies the result and reports only what is left for you to do. Windows/PowerShell; instructions are written in Brazilian Portuguese.

## Como funciona

```text
/jefsu adicionar filtro por data na tela de pedidos (front + API)
```

1. O coordenador descobre os modelos e cotas disponíveis e localiza os arquivos envolvidos, sem implementar nada.
2. Escolhe um padrão e escreve a spec de cada worker.
3. Dispara os workers pelo Orca e encerra o turno; o Orca o acorda quando houver novidade.
4. Manda verificar com um worker novo, que não construiu o código.
5. Responde só com as pendências e o caminho do relatório.

| Forma da tarefa | Padrão |
|---|---|
| Simples | Worker único |
| Média | Construtor + verificador |
| Partes independentes | Faixas em paralelo |
| Difícil, com teste que decide | Best of N |
| Difícil e aberta | Conselho de modelos |
| Mudança grande ou de risco | Time de revisores |

## Modelos e parâmetros

A skill não fixa versões de modelo. A cada execução, [`scripts/frota.ps1`](scripts/frota.ps1) pergunta ao Orca quais agentes, modelos e cotas existem e aplica a política de [`modelos.json`](modelos.json). Uma versão nova é adotada sozinha e avisada no relatório. Um agente novo entra quando aparece em `orca agent models` com um modelo padrão: começa em revisão, Best of N, conselho e substituição por cota, e a construção segue com Claude.

Para escolher no pedido:

```text
/jefsu construtor=opus:high adicionar filtro por data
/jefsu construtor=codex revisor=claude corrigir cálculo de juros
/jefsu sem=gemini refatorar o módulo de pedidos
```

`construtor` e `revisor` aceitam família (`gemini`), agente (`codex`), linha (`opus`), ID do modelo ou `agente/modelo`, com `:esforço` opcional. `sem` proíbe famílias, `so` usa apenas as indicadas e `curta` as poupa. Se o escolhido não existir, a skill pergunta em vez de trocar.

Para deixar um padrão seu, crie `C:\dev\prompts\modelos.json` (todos os campos são opcionais; o pedido vence):

```json
{
  "construtor": "opus:high",
  "revisor": "sonnet",
  "sem": ["gemini"],
  "fixar": { "sonnet": "claude-sonnet-5-5" },
  "cota": { "sessao": 80, "semana": 90 }
}
```

`fixar` trava a versão de uma linha. `cota` é o percentual usado, na janela de 5 h e na semanal ou mensal, a partir do qual a skill poupa o agente.

## Requisitos

- Windows com PowerShell e Git
- [Orca](https://github.com/stablyai/orca), com a CLI `orca` (conferida na versão 1.4.325; precisa ter `orca agent models`)
- Claude Code (`claude`) e/ou Antigravity (`agy`) como coordenador, sempre num terminal do Orca
- Ao menos um agente com login feito que apareça em `orca agent models`

## Instalação

```powershell
git clone https://github.com/keiroez/jefsu-orchestration-ai-skill.git "$env:USERPROFILE\.gemini\antigravity-cli\skills\jefsu"
```

Para usar no Claude Code, crie uma junção para a mesma pasta:

```powershell
New-Item -ItemType Directory -Force "$env:USERPROFILE\.claude\skills" | Out-Null
New-Item -ItemType Junction -Path "$env:USERPROFILE\.claude\skills\jefsu" -Target "$env:USERPROFILE\.gemini\antigravity-cli\skills\jefsu"
```

## Antes de usar

- **Cota:** vários workers consomem bastante. Best of N e conselho multiplicam o custo por 3 a 6.
- **Seu código é alterado:** os workers editam o projeto e podem criar worktrees e branches. O coordenador não faz push. Trabalhe com o que importa já commitado e revise o diff.
- **Permissões:** os workers rodam direto na sua máquina, sem Docker nem sandbox. Confira as permissões dos agentes configuradas no Orca.

## Onde ficam os registros

Specs, relatórios, `runs.csv` (histórico), `licoes.md` (lições por projeto) e `frota.json` (última lista de modelos) são gravados em `C:\dev\prompts\`. Para usar outra pasta, substitua esse caminho em `SKILL.md`, `references/`, `templates/` e `scripts/`. Esses arquivos podem conter detalhes dos seus projetos: não os publique sem revisar.

## Estrutura

- [`SKILL.md`](SKILL.md): instruções do coordenador
- [`modelos.json`](modelos.json): política de modelos (papel → linha e esforço), sem versões
- [`scripts/frota.ps1`](scripts/frota.ps1): descobre agentes, modelos e cotas no Orca
- [`references/`](references/): padrões, integração e comandos do Orca
- [`templates/`](templates/): specs de worker, verificador e juiz
- [`docs/roteiro-coordenador.pdf`](docs/roteiro-coordenador.pdf): quando usar um coordenador forte ou médio (fonte em `.html`)

## Créditos

Os padrões de orquestração são baseados no artigo [5 agent orchestration patterns backed by research](https://x.com/googlecloud/status/2123428849262248255), de YK Sugi (Google Cloud). A adaptação para o Orca e as regras de cota são deste projeto, que não tem vínculo com Google, Anthropic ou Orca.

## Licença

[MIT](LICENSE)
