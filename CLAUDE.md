# agentenv (repo)

Repo do ambiente agêntico do homelab. Leia o README.md para a arquitetura.

- Instruções que o **agente dentro do container** recebe: `devbox/claude/CLAUDE.md`
  (não confundir com este arquivo).
- Scripts do container em `devbox/rootfs/usr/local/bin/`; scripts do host em `host/`.
- Nunca versione segredos: `.env`, `secrets/*`, `*.ulf` estão no `.gitignore`.
- Mudou o compose? Valide com `docker compose config -q` (precisa de um `.env`; copie o `.env.example`).
- Scripts em bash: rode `bash -n` em todos antes de commitar.
- Texto e commits em português.
