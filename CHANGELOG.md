# Changelog

## 1.1.0 - 2026-12-30

- Agentes, modelos e cotas passam a ser descobertos no Orca a cada execução (`scripts/frota.ps1` e `modelos.json`), sem IDs fixos. Agentes novos, como o Codex, entram sem editar a skill.
- Parâmetros `construtor=`, `revisor=`, `sem=`, `so=` e `curta=` no pedido, e padrão pessoal em `C:\dev\prompts\modelos.json`.
- Roteiro do coordenador (`docs/`) sem IDs fixos e com as novas regras de cota.
- Requer uma versão do Orca com `orca agent models` (conferido na 1.4.325).

## 1.0.0 - 2026-12-18

Primeira versão pública: coordenador para Antigravity e Claude Code no Orca, com worker único, construtor + verificador, faixas, Best of N, conselho de modelos, time de revisores e controle de cota por família.
