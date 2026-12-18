# jefsu

Skill de **coordenador** para o [Orca](https://github.com/stablyai/orca): você descreve a tarefa, ela escolhe como orquestrar os agentes, distribui o trabalho entre workers Claude e Gemini, verifica o resultado e devolve só o que ficou pendente para você.

> **English:** a coordinator skill for Orca that picks a multi-agent orchestration pattern, dispatches Claude and Gemini workers according to each family's quota, verifies the result and reports only what is left for you to do. Windows/PowerShell; instructions are written in Brazilian Portuguese.

## Como funciona

```text
/jefsu adicionar filtro por data na tela de pedidos (front + API)
```

1. O coordenador localiza os arquivos envolvidos, sem implementar nada.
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

## Requisitos

- Windows com PowerShell e Git
- [Orca](https://github.com/stablyai/orca), com a CLI `orca` (comandos conferidos na versão 1.4.272)
- Claude Code (`claude`) e/ou Antigravity (`agy`) como coordenador, sempre num terminal do Orca
- Acesso aos modelos da tabela do [SKILL.md](SKILL.md). Os IDs mudam com o tempo: ajuste a tabela e os arquivos de `references/` para os da sua conta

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

Specs, relatórios, `runs.csv` (histórico) e `licoes.md` (lições por projeto) são gravados em `C:\dev\prompts\`. Para usar outra pasta, substitua esse caminho em `SKILL.md`, `references/` e `templates/`. Esses arquivos podem conter detalhes dos seus projetos: não os publique sem revisar.

## Estrutura

- [`SKILL.md`](SKILL.md): instruções do coordenador
- [`references/`](references/): padrões, integração e comandos do Orca
- [`templates/`](templates/): specs de worker, verificador e juiz
- [`docs/roteiro-coordenador.pdf`](docs/roteiro-coordenador.pdf): quando usar um coordenador forte ou médio (fonte em `.html`)

## Créditos

Os padrões de orquestração são baseados no artigo [5 agent orchestration patterns backed by research](https://x.com/googlecloud/status/2123428849262248255), de YK Sugi (Google Cloud). A adaptação para o Orca e as regras de cota são deste projeto, que não tem vínculo com Google, Anthropic ou Orca.

## Licença

[MIT](LICENSE)
