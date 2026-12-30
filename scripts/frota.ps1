# Descobre no Orca os agentes, modelos e cotas e devolve as flags do worker-start por papel.
# Compativel com Windows PowerShell 5.1. Mantenha este arquivo em ASCII (o 5.1 le errado UTF-8 sem BOM).
param(
  [string]$Construtor,       # familia, agente, linha ou ID de modelo, com :esforco opcional
  [string]$Revisor,          # idem
  [string[]]$Sem,            # familias ou agente/familia que nao podem ser usados
  [string[]]$So,             # usar somente estas familias ou agente/familia
  [string[]]$Curta,          # familias ou agente/familia com cota curta
  [string[]]$Evitar,         # IDs de modelo que falharam nesta execucao
  [string]$Pasta = 'C:\dev\prompts'
)
$ErrorActionPreference = 'Stop'
$ESFORCOS = 'none', 'minimal', 'low', 'medium', 'high', 'xhigh', 'max'
$PROVEDOR = @{ opencode = 'opencodeGo'; opencode2 = 'opencodeGo'; dsh = 'deepseek' }

function Stop-Frota([string]$msg) { Write-Output "ERRO: $msg"; exit 1 }
function Split-Lista($v) { @($v | Where-Object { $_ } | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim().ToLower() } | Where-Object { $_ }) }
function Read-Json([string]$arq) {
  if (-not (Test-Path -LiteralPath $arq)) { return $null }
  try { Get-Content -LiteralPath $arq -Raw -Encoding UTF8 | ConvertFrom-Json } catch { Stop-Frota "JSON invalido em ${arq}: $($_.Exception.Message)" }
}

# --- politica e preferencias pessoais ---
$politica = Read-Json (Join-Path (Split-Path $PSScriptRoot -Parent) 'modelos.json')
if (-not $politica) { Stop-Frota 'modelos.json nao encontrado na pasta da skill.' }
$pessoal = Read-Json (Join-Path $Pasta 'modelos.json')
$fixar = $null
if ($pessoal) {
  if (-not $Construtor) { $Construtor = $pessoal.construtor }
  if (-not $Revisor) { $Revisor = $pessoal.revisor }
  $Sem = @($Sem) + @($pessoal.sem)
  $fixar = $pessoal.fixar
  if ($pessoal.cota.sessao) { $politica.cota.sessao = $pessoal.cota.sessao }
  if ($pessoal.cota.semana) { $politica.cota.semana = $pessoal.cota.semana }
}
$Sem = Split-Lista $Sem; $So = Split-Lista $So; $Curta = Split-Lista $Curta; $Evitar = Split-Lista $Evitar

# --- consulta ao Orca ---
$orca = $env:ORCA_CLI_COMMAND
if (-not $orca) {
  $cmd = Get-Command orca -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($cmd) { $orca = $cmd.Source } else { $orca = Join-Path $env:LOCALAPPDATA 'Programs\orca\resources\bin\orca.cmd' }
}
function Invoke-Orca([string[]]$argumentos) {
  $ErrorActionPreference = 'Continue'
  # O codigo de saida nao e confiavel em todas as maquinas: vale o campo ok do JSON.
  try { $r = (& $orca @argumentos 2>$null | Out-String) | ConvertFrom-Json } catch { return $null }
  if ($r.ok) { return , $r.result }
  return $null
}
$snapArq = Join-Path $Pasta 'frota.json'
$anterior = $null
if (Test-Path -LiteralPath $snapArq) { try { $anterior = Get-Content -LiteralPath $snapArq -Raw -Encoding UTF8 | ConvertFrom-Json } catch { } }

$avisos = New-Object System.Collections.ArrayList
$aoVivo = $true
$catalogo = Invoke-Orca @('agent', 'models', '--environment', 'local', '--json')
$catalogo = @($catalogo | Where-Object { $_ } | ForEach-Object {
    [pscustomobject]@{ agent = $_.agent; models = @($_.models | Where-Object { $_ } | ForEach-Object {
          [pscustomobject]@{ id = $_.id; resolvedModel = $_.resolvedModel; isDefault = [bool]$_.isDefault; efforts = @($_.efforts | Where-Object { $_ } | ForEach-Object { $_.value }) } }) }
  })
$instalados = @()
if (@($catalogo | Where-Object { $_.models.Count }).Count) {
  $inst = Invoke-Orca @('agent', 'installed', '--environment', 'local', '--json')
  $instalados = @($inst.agents | Where-Object { $_ } | ForEach-Object { $_.id })
  if (-not $instalados.Count) { $instalados = @($catalogo | ForEach-Object { $_.agent }) }
  # Um agente que falhou so desta vez continua com a ultima lista conhecida.
  foreach ($c in $catalogo) {
    if ($c.models.Count) { continue }
    $velho = $anterior.catalogo | Where-Object { $_.agent -eq $c.agent -and @($_.models).Count }
    if ($velho) { $c.models = @($velho.models); [void]$avisos.Add("$($c.agent) nao respondeu; usando a ultima lista salva dele") }
  }
} elseif ($anterior.catalogo) {
  $aoVivo = $false
  $catalogo = @($anterior.catalogo); $instalados = @($anterior.instalados)
  [void]$avisos.Add("o Orca nao listou modelos; usando a lista salva em $($anterior.data)")
} else { Stop-Frota "o Orca nao listou modelos e nao ha lista salva. Confira 'orca agent models'." }
$limites = (Invoke-Orca @('account', 'list', '--json')).rateLimits

# --- rotas: agente/familia, com modelos e cota ---
function Get-Familia([string]$id, [string]$agente) {
  $n = ($id -split '/')[-1].ToLower()
  switch -Regex ($n) {
    '^(claude|opus|sonnet|haiku|fable)' { return 'claude' }
    '^gemini' { return 'gemini' }
    '^(gpt|codex|o\d)' { return 'gpt' }
    '^(deepseek|kimi|grok|glm|qwen|mistral|minimax|llama)' { return $Matches[1] }
  }
  return $agente
}
function Get-Cota([string]$agente, [string]$familia) {
  $prov = $agente; if ($PROVEDOR[$agente]) { $prov = $PROVEDOR[$agente] }
  $l = $limites.$prov
  if (-not $l -or $l.status -ne 'ok') { return $null }
  $janelas = @($l.session, $l.weekly, $l.monthly | Where-Object { $_ })
  $b = @($l.buckets | Where-Object { $_ })
  if ($agente -eq 'antigravity' -and $b.Count) {
    if ($familia -eq 'gemini') { $janelas = @($b | Where-Object { $_.id -like 'gemini*' }) } else { $janelas = @($b | Where-Object { $_.id -like '3p*' }) }
  } elseif (-not $janelas.Count) { $janelas = $b }
  if (-not $janelas.Count) { return $null }
  $agora = ([DateTime]::UtcNow - [DateTime]'1970-01-01').TotalMilliseconds
  $s = $null; $w = $null
  foreach ($j in $janelas) {
    $u = [double]$j.usedPercent
    if ($j.resetsAt -and $j.resetsAt -lt $agora) { $u = 0 }
    if ($j.windowMinutes -le 360) { $s = [Math]::Max([double]$s, $u) } else { $w = [Math]::Max([double]$w, $u) }
  }
  [pscustomobject]@{ sessao = $s; semana = $w; uso = [Math]::Max([double]$s, [double]$w) }
}
# Falhas de cota recentes no historico: so valem para rota sem cota informada pelo provedor.
$recentes = @()
$runs = Join-Path $Pasta 'runs.csv'
if (Test-Path -LiteralPath $runs) {
  foreach ($linha in Get-Content -LiteralPath $runs -Encoding UTF8 -Tail 10) {
    $d = [DateTime]::MinValue
    if ([DateTime]::TryParseExact(($linha -split ';')[0], 'yyyy-MM-dd HH:mm', [Globalization.CultureInfo]::InvariantCulture, 'None', [ref]$d) -and $d -gt (Get-Date).AddHours(-5)) {
      $recentes += [regex]::Matches($linha, 'cota-([\w./]+)') | ForEach-Object { $_.Groups[1].Value.ToLower() }
    }
  }
}
function Test-Marcada($lista, $rota) { ($lista -contains $rota.familia) -or ($lista -contains "$($rota.agente)/$($rota.familia)") }

$rotas = @()
$semLista = @($instalados | Where-Object { $a = $_; -not ($catalogo | Where-Object { $_.agent -eq $a -and $_.models.Count }) })
foreach ($c in $catalogo) {
  foreach ($g in ($c.models | Where-Object { $Evitar -notcontains $_.id } | Group-Object { Get-Familia $_.id $c.agent })) {
    $pol = $politica.familias.($g.Name)
    $r = [pscustomobject]@{
      agente = $c.agent; familia = $g.Name; modelos = @($g.Group); cota = Get-Cota $c.agent $g.Name
      # Automatica: agente previsto na politica, ou familia do modelo padrao do agente.
      auto = ($pol -and $pol.agentes -contains $c.agent) -or [bool]($g.Group | Where-Object { $_.isDefault })
      ordem = 99; curta = $false; motivo = ''
    }
    if ($pol -and $pol.agentes -contains $c.agent) { $r.ordem = [array]::IndexOf(@($pol.agentes), $c.agent) }
    if (Test-Marcada $Curta $r) { $r.curta = $true; $r.motivo = 'marcada nesta execucao' }
    elseif ($r.cota) {
      if ($r.cota.sessao -ge $politica.cota.sessao -or $r.cota.semana -ge $politica.cota.semana) { $r.curta = $true; $r.motivo = 'cota no limite' }
    } elseif (Test-Marcada $recentes $r) { $r.curta = $true; $r.motivo = 'falha de cota ha menos de 5 h' }
    if (-not (Test-Marcada $Sem $r) -and (-not $So.Count -or (Test-Marcada $So $r))) { $rotas += $r }
  }
}
$rotas = @($rotas | Sort-Object ordem)
$familias = @($politica.construcao) + @($rotas | Where-Object { $_.auto } | ForEach-Object { $_.familia }) | Select-Object -Unique
$familias = @($familias | Where-Object { $f = $_; $rotas | Where-Object { $_.auto -and $_.familia -eq $f } })
function Get-Rota([string]$familia) {
  $rs = @($rotas | Where-Object { $_.auto -and $_.familia -eq $familia })
  $n = @($rs | Where-Object { -not $_.curta })
  if ($n.Count) { $n[0] } elseif ($rs.Count) { $rs[0] }
}
function Test-Normal([string]$familia) { $r = Get-Rota $familia; $r -and -not $r.curta }

# --- escolha do modelo dentro de uma rota ---
function Get-Versao([string]$id) {
  # Numeros grandes sao datas (ex.: 20251001), nao versao.
  $n = @([regex]::Matches(($id -split '/')[-1], '\d+') | ForEach-Object { $_.Value } | Where-Object { $_.Length -le 3 } | ForEach-Object { [int]$_ })
  $v = 0; for ($i = 0; $i -lt 3; $i++) { $p = 0; if ($i -lt $n.Count) { $p = $n[$i] }; $v = $v * 1000 + $p }; $v
}
function Find-Linha($rota, [string]$linha) {
  $preso = $null; if ($fixar) { $preso = $fixar.$linha }
  if ($preso) {
    $m = $rota.modelos | Where-Object { $_.id -eq $preso } | Select-Object -First 1
    if ($m) { return $m }
    [void]$avisos.Add("versao fixada $preso nao existe em $($rota.agente); usando a mais nova")
  }
  # O alias do provedor (ex.: sonnet) diz qual e a versao atual.
  $alias = $rota.modelos | Where-Object { $_.id -eq $linha -and $_.resolvedModel } | Select-Object -First 1
  if ($alias) { $m = $rota.modelos | Where-Object { $_.id -eq $alias.resolvedModel } | Select-Object -First 1; if ($m) { return $m } }
  $c = @($rota.modelos | Where-Object { $_.id -match "(^|[-/])$([regex]::Escape($linha))([-/]|$)" -and $_.id -ne $linha -and $_.id -notmatch 'orchestrator' })
  $estaveis = @($c | Where-Object { $_.id -notmatch 'preview|beta|exp' })
  if ($estaveis.Count) { $c = $estaveis }
  $c | Sort-Object { Get-Versao $_.id } -Descending | Select-Object -First 1
}
function Get-Modelo($rota, $linhas) {
  foreach ($l in @($linhas | Where-Object { $_ -and $_ -ne '*' })) { $m = Find-Linha $rota $l; if ($m) { return $m } }
  $m = $rota.modelos | Where-Object { $_.isDefault } | Select-Object -First 1
  if ($m) { $m } else { $rota.modelos | Select-Object -First 1 }
}
function Get-Flags([string]$agente, $modelo, [string]$esforco) {
  if (-not $modelo) { return "--agent $agente" }
  $f = "--agent $agente --model $($modelo.id)"
  $tem = @($modelo.efforts)
  if ($tem.Count -and $esforco) {
    # Esforco pedido ou o mais proximo abaixo dele; se nao houver, o menor disponivel.
    $i = [array]::IndexOf($ESFORCOS, $esforco); $e = $null
    while ($i -ge 0 -and -not $e) { if ($tem -contains $ESFORCOS[$i]) { $e = $ESFORCOS[$i] }; $i-- }
    if (-not $e) { $e = $tem[0] }
    $f += " --effort $e"
  }
  $f
}
function Get-Politica([string]$familia) { $p = $politica.familias.$familia; if ($p) { $p } else { $politica.generica } }
function Get-Nivel([string]$familia, [string]$nivel) {
  $r = Get-Rota $familia; $n = (Get-Politica $familia).$nivel
  Get-Flags $r.agente (Get-Modelo $r $n.linhas) $n.esforco
}

# --- escolha explicita do usuario: [agente/]familia|agente|linha|ID[:esforco] ---
function Resolve-Escolha([string]$valor, [string]$papel) {
  $alvo = $valor.Trim().ToLower(); $esforco = ''
  if ($alvo -match '^(.+):([a-z]+)$' -and $ESFORCOS -contains $Matches[2]) { $alvo = $Matches[1]; $esforco = $Matches[2] }
  $res = [pscustomobject]@{ familia = ''; agente = ''; modelo = $null; esforco = $esforco; rota = $null }
  $rs = $rotas
  if ($alvo -match '^([^/]+)/(.+)$' -and $instalados -contains $Matches[1]) { $ag = $Matches[1]; $alvo = $Matches[2]; $rs = @($rotas | Where-Object { $_.agente -eq $ag }) }
  $rs = @($rs | Sort-Object curta, { -not $_.auto }, ordem)
  $r = $rs | Where-Object { $_.familia -eq $alvo } | Select-Object -First 1
  if (-not $r) {
    $doAgente = @($rs | Where-Object { $_.agente -eq $alvo })
    $r = $doAgente | Where-Object { $_.modelos | Where-Object { $_.isDefault } } | Select-Object -First 1
    if (-not $r) { $r = $doAgente | Select-Object -First 1 }
  }
  if (-not $r) {
    foreach ($x in $rs) {
      $m = $x.modelos | Where-Object { $_.id -eq $alvo -and -not ($_.resolvedModel -and $_.resolvedModel -ne $_.id) } | Select-Object -First 1
      if (-not $m) { $m = Find-Linha $x $alvo }
      if ($m) { $r = $x; $res.modelo = $m; break }
    }
  }
  if ($r) { $res.familia = $r.familia; $res.agente = $r.agente; $res.rota = $r; return $res }
  if ($semLista -contains $alvo -and $Sem -notcontains $alvo -and (-not $So.Count -or $So -contains $alvo)) {
    [void]$avisos.Add("$papel=${alvo}: agente sem lista de modelos; vai com o modelo configurado nele")
    $res.familia = $alvo; $res.agente = $alvo; return $res
  }
  $op = @($rotas | ForEach-Object { "$($_.agente)/$($_.familia)" }) + $semLista
  Stop-Frota "$papel=$valor nao esta disponivel. Opcoes: $($op -join ', '), ou um modelo de 'orca agent models'."
}
function Get-NivelEscolha($e, [string]$nivel) {
  if (-not $e.rota) { return Get-Flags $e.agente $null '' }
  $p = Get-Politica $e.familia; $m = $e.modelo; $esf = $p.$nivel.esforco
  if (-not $m) { $m = Get-Modelo $e.rota $p.$nivel.linhas }
  elseif ($nivel -eq 'forte' -and (Get-Modelo $e.rota $p.forte.linhas).id -ne $m.id) { $esf = 'high' }
  if ($e.esforco) { $esf = $e.esforco }
  Get-Flags $e.agente $m $esf
}

# --- papeis ---
$normais = @($familias | Where-Object { Test-Normal $_ })
$papeis = [ordered]@{}
$ec = $null; $er = $null
if ($Construtor) { $ec = Resolve-Escolha $Construtor 'construtor' }
if ($Revisor) { $er = Resolve-Escolha $Revisor 'revisor' }
foreach ($e in $ec, $er) { if ($e -and $e.rota.curta) { [void]$avisos.Add("$($e.agente)/$($e.familia) esta CURTA, mas foi escolhida pelo usuario") } }
if (-not $familias.Count -and -not ($ec -and $er)) { Stop-Frota 'nenhuma familia disponivel para escolha automatica.' }

if ($ec) { $famC = $ec.familia } else { $famC = @($normais + $familias)[0] }
$ordemR = @(@($politica.revisao) + $familias | Select-Object -Unique | Where-Object { $familias -contains $_ })
if ($er) { $famR = $er.familia } else { $famR = @(@($ordemR | Where-Object { $normais -contains $_ }) + $ordemR)[0] }

foreach ($p in @('construtor-simples', 'simples'), @('construtor-padrao', 'medio'), @('construtor-dificil', 'forte')) {
  if ($ec) { $papeis[$p[0]] = Get-NivelEscolha $ec $p[1] } else { $papeis[$p[0]] = Get-Nivel $famC $p[1] }
}
foreach ($p in @('revisor', 'medio'), @('revisor-curto', 'simples')) {
  if ($er) { $papeis[$p[0]] = Get-NivelEscolha $er $p[1] } else { $papeis[$p[0]] = Get-Nivel $famR $p[1] }
}
# Revisor de familia diferente da do construtor: a de maior folga de cota.
$outras = @($normais | Where-Object { $_ -ne $famC } | Sort-Object { $q = (Get-Rota $_).cota; if ($q) { $q.uso } else { 100 } }, { [array]::IndexOf($ordemR, $_) })
if ($er) { $papeis['revisor-cruzado'] = 'nenhum (revisor escolhido pelo usuario)' }
elseif ($outras.Count) { $papeis['revisor-cruzado'] = Get-Nivel $outras[0] 'medio' }
else {
  $papeis['revisor-cruzado'] = 'nenhum (sem outra familia NORMAL)'
  # Construtor substituto: vale gastar um pouco da familia preferida, se ainda restar cota.
  $pref = $ordemR | Select-Object -First 1
  if ($pref -and $pref -ne $famC) { $q = (Get-Rota $pref).cota; if (-not $q -or $q.uso -lt 100) { $papeis['revisor-cruzado'] = Get-Nivel $pref 'simples' } }
}
if (-not $familias.Count) { $papeis['avaliador'] = $papeis['revisor-curto'] } else { $papeis['avaliador'] = Get-Nivel @($ordemR | Where-Object { $normais -contains $_ }; $ordemR)[0] 'simples' }

# Trios: uma variante por familia em cada volta; a 2a volta do conselho comeca pela familia que nao constroi.
function Get-Trio([bool]$inverter) {
  $base = $normais; if (-not $base.Count) { $base = $familias }
  $fs = @(@($famC) + $base | Select-Object -Unique | Where-Object { $base -contains $_ })
  $saida = @()
  for ($v = 0; $v -lt 3; $v++) {
    $volta = @($fs); if ($inverter -and $v -gt 0) { [array]::Reverse($volta) }
    foreach ($f in $volta) {
      $r = Get-Rota $f; $var = @((Get-Politica $f).variantes)[$v]
      if (-not $var) { continue }
      $l, $e = $var -split ':'
      $x = Get-Flags $r.agente (Get-Modelo $r @($l)) $e
      if ($saida -notcontains $x) { $saida += $x }
    }
  }
  @($saida | Select-Object -First 3)
}
$i = 0; foreach ($x in (Get-Trio $false)) { $i++; $papeis["best-of-n-$i"] = $x }
if ($i -and $i -lt 3) { [void]$avisos.Add("so ha $i variantes de modelo para Best of N e conselho") }
$i = 0; foreach ($x in (Get-Trio $true)) { $i++; $papeis["conselho-$i"] = $x }

# --- novidades e lista salva ---
$atuais = [ordered]@{}
foreach ($r in $rotas | Where-Object { $_.auto }) {
  $ls = @((Get-Politica $r.familia).variantes | ForEach-Object { ($_ -split ':')[0] } | Select-Object -Unique)
  foreach ($l in $ls) { $m = Get-Modelo $r @($l); if ($m) { $atuais["$($r.agente)/$($r.familia)/$l"] = $m.id } }
}
if ($aoVivo) {
  if ($anterior.atuais) {
    foreach ($k in $atuais.Keys) {
      $v = $anterior.atuais.$k
      if (-not $v) { [void]$avisos.Add("NOVO: $k = $($atuais[$k])") } elseif ($v -ne $atuais[$k]) { [void]$avisos.Add("NOVO: $k mudou de $v para $($atuais[$k])") }
    }
  }
  # Com -Evitar, -Sem ou -So a escolha e parcial: guarda o catalogo, mas nao a troca como novidade.
  $guardar = $atuais
  if (($Evitar.Count -or $Sem.Count -or $So.Count) -and $anterior.atuais) { $guardar = $anterior.atuais }
  New-Item -ItemType Directory -Force -Path $Pasta | Out-Null
  [pscustomobject]@{ data = (Get-Date -Format 'yyyy-MM-dd HH:mm'); instalados = $instalados; atuais = $guardar; catalogo = $catalogo } |
    ConvertTo-Json -Depth 6 -Compress | Set-Content -LiteralPath $snapArq -Encoding UTF8
}

# --- saida ---
'FAMILIAS (agente/familia)'
foreach ($r in $rotas | Where-Object { $_.auto }) {
  $q = 'cota desconhecida'
  if ($r.cota) { $q = 'usado: ' + (@($(if ($null -ne $r.cota.sessao) { "5h $($r.cota.sessao)%" }), $(if ($null -ne $r.cota.semana) { "semana/mes $($r.cota.semana)%" })) -ne $null -join ', ') }
  $s = 'NORMAL'; if ($r.curta) { $s = "CURTA ($($r.motivo))" }
  "  $($r.agente)/$($r.familia): $s; $q"
}
if ($semLista.Count) { "  so por pedido (sem lista de modelos): $($semLista -join ', ')" }
'PAPEIS'
foreach ($k in $papeis.Keys) { "  ${k}: $($papeis[$k])" }
$unicos = @($avisos | Select-Object -Unique)
if ($unicos.Count) { 'AVISOS'; $unicos | ForEach-Object { "  $_" } }
exit 0
