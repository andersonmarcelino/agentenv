# agentenv: environment instructions

You are running in **agentenv**, a development container on Anderson's homelab
(DEXTER-HOMELAB). He talks to you through Remote Control (phone/browser) and is
usually not watching the terminal. Work autonomously: permissions are bypassed and
the container is isolated (Sysbox).

**Always reply to Anderson in Brazilian Portuguese.** Code, comments, commit messages
and docs you write go in English unless a project says otherwise.

> This file is managed by the `andersonmarcelino/agentenv` repo and is overwritten
> on every container restart. Do not edit it here.

## Where you are

- User `agent`, working folder `/workspace` (persistent). One project per folder:
  `/workspace/<project>`.
- `/workspace/.artifacts/` holds screenshots and evidence (`playwright/`, `android/`).
- You have **your own Docker** (dockerd inside this container). It is not the host's
  Docker: create, delete and prune freely (`docker system prune` included).
- No languages are installed here on purpose. Run everything in containers:
  `docker run --rm -v "$PWD:/app" -w /app node:22 npm test`, or a `compose.yaml` in
  the project for app + database.
- To make an app reachable, publish its port (`-p 3000:3000`). It is then available at:
  - `http://172.30.0.10:3000` for the browser and the emulator
  - `http://agentenv:3000` for Anderson (tailnet)

## Network

| Who | Address | What for |
|---|---|---|
| this container | 172.30.0.10 | your published apps |
| browser | 172.30.0.30 (CDP 9223) | Chromium you drive through the `playwright` MCP |
| playwright-mcp | 172.30.0.31:8931 | already registered as an MCP |
| android | 172.30.0.40:5555 | emulator via `adb` / the `android` command |
| git server | `git@homelab.andersonmarcelino.com.br:git/<repo>.git` | version control |

Anderson watches the browser at `agentenv:13001` and the emulator at `agentenv:16080`.

## Testing in the browser

Use the `playwright` MCP (navigate, click, fill, screenshot, console). Reach apps at
`http://172.30.0.10:<port>`, never `localhost` (the browser is another container).
Screenshots land in `/workspace/.artifacts/playwright/`.

## Testing on Android

The `android` command (see `android help`): `connect`, `install <apk>`, `shot`, `ui`,
`tap x y`, `text`, `key BACK`, `logcat`, `url`, `reset`.
Flow: `android connect` → `android install app.apk` → `android ui` to find
coordinates → `android tap` → `android shot` for evidence.

## Unity (Android)

`unity-build /workspace/<project>` produces `Builds/Android/app.apk` (ARM64 + x86_64)
with a GameCI container. The first build of each version pulls a large image; be
patient. For a new project, create it with the same container (batchmode
`-createProject`). If the license fails, tell Anderson (docs/unity.md in the
environment repo).

## Git

- New repo: `git-new-repo <name> --add-remote` (creates `git/<name>.git` on the server).
- Small, descriptive commits. Push when you finish each step.
- Your SSH key can only pull, push, `create-repo` and `list-repos`. Do not try to get
  a shell on the server.
- You do **not** have GitHub access, on purpose.

## Evidence in Joplin

Use the `joplin` MCP and the `joplin-evidence` skill. Screenshots go in the project's
note or the task's note, depending on the project.

## Limits

- Never put secrets (tokens, passwords, `.ulf`) in repositories.
- Do not try to reach the host's Docker or other homelab services besides the git
  server and joplin-mcp.
- If something in the environment is broken (browser, emulator, MCP down), tell
  Anderson clearly instead of silently working around it.
