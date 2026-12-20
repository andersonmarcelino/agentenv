# agentenv

An **agentic** development environment that runs 24/7 on the homelab. Claude Code
lives in an isolated container, starts its own services (databases, apps, Unity
builds) on an inner Docker, tests in a browser and an Android emulator, versions code
on the homelab git server and records evidence in Joplin. You interact with it
through **Remote Control** (the Claude app or claude.ai/code).

Sibling of [devenv](https://github.com/andersonmarcelino/devenv), which is the
interactive environment. This one is for the agent.

```
docker-compose.yml  (agentnet network 172.30.0.0/24, nothing published on the host)
├── devbox          .10  sysbox-runc runtime
│   ├── Claude Code in `claude remote-control` (tmux, auto restart)
│   ├── inner dockerd → everything the agent starts (databases, apps, GameCI)
│   ├── tailscale (userspace) → agentenv:<port> on your tailnet
│   └── adb, git, ssh (restricted key), ripgrep, jq, grok (Grok Build CLI)
├── browser         .30  Chromium + web UI + CDP (browser-cdp sidecar)
├── playwright-mcp  .31  MCP that drives the browser over CDP
└── android         .40  Android emulator (KVM) + noVNC + adb
```

## Why this design

- **Sysbox** instead of `docker:dind --privileged` or the host socket: the agent gets
  a real Docker without becoming root on the host. `dockerd` runs inside the devbox
  and only listens on the local socket, so no Docker API is exposed on the network.
- **Minimal parent container**: Debian slim, no languages. Node, Python, .NET, Unity
  and the like run in sub-containers.
- **Browser and emulator outside Sysbox**: they need KVM and (optionally) a GPU, which
  Sysbox does not pass through well. They are fixed infrastructure: the agent uses
  them but cannot reconfigure them.
- **Git with a restricted key**: the agent's key on the `git` user can only pull,
  push (Git LFS included), `create-repo` and `list-repos` (`host/git/agent-gate`).
- **No GitHub credentials for the agent**: it cannot change its own environment.

## Installation

Host prerequisites: Debian 12, Docker with Compose v2.20+, `/dev/kvm`.

### Phase 1: base

```bash
cd /serve
git clone https://github.com/andersonmarcelino/agentenv.git
cd agentenv

sudo ./host/install-sysbox.sh /serve/docker-compose.yml   # takes the main compose down and back up
sudo ./host/setup.sh                                       # .env, folders, agentenv-joplin network
nano .env

# First test, standalone (outside the main compose)
docker compose up -d --build devbox
docker exec agentenv-devbox agentenv-status
```

Claude login (once):

```bash
docker exec -it -u agent agentenv-devbox tmux attach -t claude
```

1. In the `claude` session that opens, run `/login` with your subscription account.
2. Accept trusting `/workspace` and leave with `/exit`.
3. The loop starts `claude remote-control`. The first time it asks
   `Enable Remote Control? (y/n)`: answer `y`.
4. Detach from tmux without killing anything: `Ctrl+b`, then `d`.

The **agentenv** session shows up at claude.ai/code and in the app.

### Phase 2: git, tailscale, Joplin

```bash
sudo ./host/git/install-agent-key.sh          # authorize the agent key (restricted)
sudo ./host/git/install-lfs-transfer.sh       # Git LFS over SSH on the git server
docker exec -u agent agentenv-devbox ssh homelab.andersonmarcelino.com.br list-repos
```

- **Tailscale**: generate an auth key at https://login.tailscale.com/admin/settings/keys,
  put it in `TS_AUTHKEY` in `.env` and run `docker compose up -d devbox`. The node
  shows up as `agentenv`.
- **Joplin**: nothing to do. Claude Code gets the claude.ai Joplin connector from the
  account it is logged in with; check with
  `docker exec -u agent agentenv-devbox claude mcp list`. A direct connection inside
  the homelab is optional, see [docs/joplin.md](docs/joplin.md).

### AWS (optional)

The devbox ships the AWS CLI v2. Create an IAM user just for the agent, scoped to what
its projects need (never an admin user), and configure it **as the agent user**:

```bash
docker exec -it -u agent agentenv-devbox aws configure
docker exec -u agent agentenv-devbox aws sts get-caller-identity
```

The credentials land in `AGENTENV_DATA/aws/` and survive a rebuild of the image.

### Phases 3 and 4: browser and Android

```bash
docker compose up -d browser browser-cdp playwright-mcp android
docker exec agentenv-devbox agentenv-status
```

- Live browser: `https://agentenv:13001` (accept the self-signed certificate; user
  and password are `BROWSER_USER` and `BROWSER_PASSWORD`).
- Live emulator: `http://agentenv:16080`.
- The emulator's first boot takes a few minutes.
- GPU for the emulator: on by default (`ANDROID_GPU=host` plus the `deploy` block of
  the `android` service, NVIDIA driver and Container Toolkit on the host). The
  `android` image (`android/Dockerfile`) is the budtmo one plus VirtualGL, which
  renders the emulator's OpenGL on the GPU; without it the virtual display only
  offers software OpenGL (llvmpipe). In this mode the emulated device has no Vulkan
  (`-feature -Vulkan`): a Vulkan app made the emulator exit, so apps use OpenGL ES.
  `agentenv-status` shows the renderer in use; SwiftShader or llvmpipe means it is
  rendering on the CPU. Without an NVIDIA GPU, comment out the `deploy` block and the
  `/dev/nvidia*` devices and set `ANDROID_GPU=software`. After changing either, rebuild and recreate the container:
  `docker compose up -d --build --force-recreate android`.

### Phase 4b: Grok Imagine (optional)

The devbox has no GPU, so images and videos come from Grok Imagine through xAI's
Grok Build CLI (`grok`, installed in the image), on a SuperGrok or X Premium+
subscription: no API key and no per-call billing; usage counts against the plan's
limits. The agent calls it through the `imagine` command.

Log in once (device code: open the URL it prints on any device and confirm the code):

```bash
docker exec -it -u agent agentenv-devbox grok login --device-auth
docker exec agentenv-devbox agentenv-status          # "grok CLI ... logged in"
docker exec -u agent agentenv-devbox imagine image "a lighthouse at dawn, watercolor"
```

The login lives in `AGENTENV_DATA/grok/` and survives a rebuild. Files land in
`AGENTENV_DATA/workspace/.artifacts/imagine/`. The CLI does not update itself; to
update it, rebuild the image (`docker compose build --no-cache devbox`, or pin a
version with the `GROK_VERSION` build arg).

### Phase 5: Unity

See [docs/unity.md](docs/unity.md).

### Phase 6: include in the main compose

Once validated, start agentenv together with the rest of the homelab:

```bash
docker compose -f /serve/agentenv/docker-compose.yml down   # stop the standalone instance
```

Add to `/serve/docker-compose.yml`:

```yaml
include:
  - /serve/agentenv/docker-compose.yml
```

Then run `docker compose up -d` in `/serve`. Everything has `restart: always` and
comes up on boot.

## Workflow

1. **Define** the task with Claude (phone or desktop); the details are saved in a
   Joplin note in `**Pŕoximas Tarefas` or `*Projetos`.
2. **Start**: ask the agent over Remote Control to pick it up ("pega a tarefa X").
   It reads the note, writes `/workspace/plan_features/<slug>.md` and plans it with
   the `plan-feature` skill. The agent never creates Joplin notes and only edits the
   task's own note, at the end.
3. **Build**: it works step by step with the TDD cycle, one commit per step, pushing a
   `feat/<slug>` branch to the homelab git server.
4. **Report**: it appends what was done, how to test and screenshots to the same note,
   with a `- [ ] Aprovado para merge na main` checkbox.
5. **Approve**: tick the checkbox (or tell it "pode mergear"). It merges into `main`,
   runs the suite again, pushes and records the merge in the note.

The agent's rules are in `devbox/claude/CLAUDE.md`; the skills
(`plan-feature`, `joplin-task`) are in `devbox/claude/skills/`.

Two hooks (`devbox/claude/hooks/`, registered in `settings.json`) keep a task from
stalling while nobody is watching:

- `allow-all.sh` (PermissionRequest) approves every permission request, including the
  critical-path removals that `bypassPermissions` still asks about.
- `keep-going.sh` (Stop) blocks the agent from ending its turn while
  `/workspace/.agent/TASK_OPEN` exists. The agent creates it when a task starts and
  deletes it when the report is written; `/workspace/.agent/BLOCKED` is the escape
  hatch when only you can unblock it.
- `reboot-warning.sh` (PostToolUse) warns the task session 20 minutes before the daily
  06:00 restart to commit and push a `wip:` commit and write `/workspace/.agent/RESUME`.
  After the restart, the entrypoint runs `claude-resume-task`, which reopens that
  session (tmux window `resume`, `agentenv-resume` in the app) and tells it to continue.

## Day to day

| I want to | Command (on the host) |
|---|---|
| Check status | `docker exec agentenv-devbox agentenv-status` |
| See Claude's terminal | `docker exec -it -u agent agentenv-devbox tmux attach -t claude` |
| Emergency shell | `docker exec -it agentenv-devbox bash` |
| Update the environment | `git pull && docker compose up -d --build` |
| Wipe the agent's Docker | `docker compose stop devbox && sudo rm -rf /serve/data/agentenv/docker/* && docker compose up -d devbox` |

## Data

Everything lives in `AGENTENV_DATA` (default `/serve/data/agentenv`):

| Folder | Contents |
|---|---|
| `workspace/` | the agent's projects and `.artifacts/` (screenshots) |
| `claude/` | Claude Code login, settings, sessions |
| `ssh/` | the agent's SSH key |
| `aws/` | the agent's AWS CLI credentials and config |
| `docker/` | inner Docker images and containers |
| `tailscale/` | tailnet node state |
| `browser/` | Chromium profile |

The emulator's data lives in the named Docker volume `agentenv-android-data`.

## Repo layout

```
devbox/              parent container image
  Dockerfile
  rootfs/            scripts (entrypoint, claude-loop, android, unity-build, ...)
  claude/            CLAUDE.md, settings.json, hooks and skills installed for the agent
android/             emulator image: budtmo/docker-android + VirtualGL (GPU)
host/                scripts to run on the host (sysbox, setup, git)
docs/                Joplin, Unity
```

## Known limitations

- Sysbox is not a VM: the kernel is shared. Debian 12 is not on Sysbox's official
  list, but it is expected to work with kernel 6.1.
- A Unity Personal license in a container depends on a `.ulf` generated by Unity Hub.
- No GPU inside the devbox (Sysbox): image and video generation goes through Grok
  Imagine (cloud), limited by the subscription's usage.
- Emulator without a GPU (`ANDROID_GPU=software`): regular apps and 2D games run
  fine, 3D may be slow.
