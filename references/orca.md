# Comandos do Orca para o jefsu

Conferidos na CLI do Orca 1.4.272; a descoberta de agentes, modelos e cota (`scripts/frota.ps1`), na 1.4.325. Use só estes. Os textos longos vão sempre em arquivo, passados com `--spec-file`. Nunca use heredoc nem here-string.

## Run e tasks

```powershell
orca orchestration run-create --environment local --objective "<objetivo curto>" --json
orca orchestration task-create --environment local --spec-file "C:\dev\prompts\<arquivo>.md" --task-title "<título>" --display-name "<nome-curto>" --json
# task que depende de outras (o Orca só a libera quando as anteriores terminarem):
orca orchestration task-create --environment local --spec-file "<arquivo>" --task-title "<título>" --deps '["<taskId1>","<taskId2>"]' --json
orca orchestration task-list --environment local --ready --brief
```

A cada vez que for acordado, inicie as tasks que `task-list --ready` mostrar.

## Iniciar worker

```powershell
# no código principal (sua pasta):
orca orchestration worker-start --environment local --task <taskId> --worktree current <FLAGS_DO_MODELO> --json
# em worktree nova, filha da sua (o Orca cria a worktree e a branch; não crie você):
orca orchestration worker-start --environment local --task <taskId> --worktree new-child --name <nome-curto> <FLAGS_DO_MODELO> --json
# worktree nova a partir de uma branch específica (ex.: base do Best of N):
orca orchestration worker-start --environment local --task <taskId> --worktree new-child --name <nome> --base-branch <branch> <FLAGS_DO_MODELO> --json
# numa worktree que já existe (ex.: verificador na worktree de integração):
orca orchestration worker-start --environment local --task <taskId> --worktree branch:<branch> <FLAGS_DO_MODELO> --json
```

- `<FLAGS_DO_MODELO>` é a linha do papel na saída do `scripts/frota.ps1` (seção Modelos do SKILL.md).
- Guarde de cada receipt: `dispatchId`, o caminho e a branch da worktree, `keepOpenByDefault` e `next`. Se o receipt tiver `next`, siga-o.
- Se a branch não vier no receipt, descubra com `git worktree list --porcelain`.
- Não existe flag de "somente leitura": isso é garantido pela spec (templates/verificador.md).

## Vários workers ao mesmo tempo (PowerShell)

Cada `worker-start` espera o agente ficar pronto (~10 s). Inicie o grupo num ÚNICO comando:

```powershell
$d = New-Item -ItemType Directory -Path (Join-Path $env:TEMP ([guid]::NewGuid()))
$jobs = @(
  @{ n='faixa-a'; a='orchestration worker-start --environment local --task <taskA> --worktree new-child --name faixa-a <FLAGS_DO_MODELO> --json' },
  @{ n='faixa-b'; a='orchestration worker-start --environment local --task <taskB> --worktree new-child --name faixa-b <FLAGS_DO_MODELO> --json' }
)
$starts = foreach ($j in $jobs) {
  $p = Start-Process -FilePath 'orca' -NoNewWindow -PassThru -WorkingDirectory (Get-Location) -ArgumentList $j.a `
    -RedirectStandardOutput "$d\$($j.n).out" -RedirectStandardError "$d\$($j.n).err"
  $null = $p.Handle
  [pscustomobject]@{ Name = $j.n; Process = $p }
}
foreach ($s in $starts) { $s.Process.WaitForExit(); "$($s.Name) exit $($s.Process.ExitCode)" }
Get-ChildItem $d | ForEach-Object { "== $($_.Name)"; Get-Content $_.FullName }
```

Leia TODOS os receipts, inclusive quando algum falhar. Receipt ausente ou cortado é resultado desconhecido: rode `orca orchestration worker-list --environment local` antes de qualquer coisa e nunca reinicie aquela spec às cegas.

Depois de iniciar: ENCERRE O TURNO. O Orca te acorda.

## Ao ser acordado

- A mensagem pode chegar inteira ou como um comando `check` para você rodar. Rode exatamente o comando indicado.
- Se perdeu o fio: `orca orchestration inbox --terminal run:<runId> --limit 50`.
- `question` técnica: `orca orchestration reply --id <messageId> --body "<resposta>"`. Pergunta de produto: pergunte ao usuário.
- Para corrigir o rumo de um worker: `orca orchestration send --to dispatch:<dispatchId> --subject "<assunto>" --body "<mensagem>"`.
- Para ler a saída recente de um worker: `orca orchestration worker-read --dispatch <dispatchId>`. Nunca leia nem digite direto no terminal dele.
- `worker_done` encerra a task. Uma falha reportada pelo worker nunca vira "concluída".

## Decisões de produto (gate)

```powershell
orca orchestration gate-create --task <taskId> --question "<pergunta>" --options '["opção A","opção B"]' --json
# depois que o usuário responder:
orca orchestration gate-resolve --id <gateId> --resolution "<decisão do usuário>" --json
```

## Falhas

- `worker-start` falhou: NÃO rode igual de novo. Leia `failedStage`. Só tente outra vez depois que a causa mudar (ex.: outro modelo por limite de uso, com as flags novas do `frota.ps1`), com:
  `orca orchestration worker-start --environment local --task <taskId> --retry-of <dispatchId> --worktree <local> <FLAGS_DO_MODELO> --json`
- 3 falhas na mesma cadeia de `--retry-of` derrubam a task (`circuit_broken`): vira pendência para o usuário. Nunca contorne com uma task ou run nova.
- `escalation` com `stopReason`:
  - `exited`: o processo morreu (confirmado). Tente de novo com `--retry-of` se a causa mudou; senão, pendência.
  - `lost`: rode primeiro `orca orchestration worker-show --dispatch <id>`. Se a vivacidade for `unverifiable`, não mande mensagem nem tente de novo: registre como pendência.
  - outros: corrija o rumo com `send`, ou pare e tente de novo, ou pergunte ao usuário.
- Silêncio ou timeout NUNCA provam que o worker morreu.

## Limpeza

- Workers fecham sozinhos ao terminar, exceto os iniciados em worktree nova quando o receipt diz `keepOpenByDefault`. Nesses casos: `orca orchestration worker-release --dispatch <dispatchId>`.
- Remover worktree já integrada e aprovada:
  `orca worktree rm --worktree branch:<branch> --delete-branch --json`
  Depois de um `merge --squash`, o Orca não consegue provar que a branch foi integrada e a MANTÉM. Isso é esperado: liste-a como pendência ("apagar branch <b> com `git branch -D <b>` depois de commitar").
