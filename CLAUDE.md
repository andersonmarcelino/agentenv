# agentenv (repo)

Repo for the homelab's agentic environment. Read README.md for the architecture.

- Instructions the **agent inside the container** receives: `devbox/claude/CLAUDE.md`
  (not to be confused with this file).
- Container scripts in `devbox/rootfs/usr/local/bin/`; host scripts in `host/`.
- Never version secrets: `.env`, `secrets/*`, `*.ulf` are in `.gitignore`.
- Changed the compose file? Validate with `docker compose config -q` (needs a `.env`; copy `.env.example`).
- Bash scripts: run `bash -n` on all of them before committing.
- Everything versioned (code, comments, script output, docs, commit messages) is in English.
