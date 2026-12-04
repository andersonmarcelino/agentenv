# agentenv

Ambiente de desenvolvimento **agêntico** que roda 24/7 no homelab. O Claude Code fica
num container isolado, sobe os próprios serviços (bancos, apps, builds Unity) num
Docker interno, testa no browser e no emulador Android, versiona no git server do
homelab e registra evidências no Joplin. A interação é pelo **Remote Control**
(app do Claude ou claude.ai/code).

Irmão do [devenv](https://github.com/andersonmarcelino/devenv), que é o ambiente
interativo. Este aqui é para o agente.

```
docker-compose.yml  (rede agentnet 172.30.0.0/24, nada publicado no host)
├── devbox          .10  runtime sysbox-runc
│   ├── Claude Code em `claude remote-control` (tmux, reinício automático)
│   ├── dockerd interno → tudo que o agente sobe (bancos, apps, GameCI)
│   ├── tailscale (userspace) → agentenv:<porta> na sua tailnet
│   └── adb, git, ssh (chave restrita), ripgrep, jq
├── browser         .30  Chromium + interface web + CDP (sidecar browser-cdp)
├── playwright-mcp  .31  MCP que controla o browser via CDP
└── android         .40  emulador Android (KVM) + noVNC + adb
```

## Por que assim

- **Sysbox** em vez de `docker:dind --privileged` ou socket do host: o agente tem um
  Docker de verdade sem virar root no host. O `dockerd` roda dentro do devbox e só
  escuta no socket local, sem API Docker exposta na rede.
- **Container pai mínimo**: Debian slim, sem linguagens. Node, Python, .NET, Unity
  e afins rodam em sub-containers.
- **Browser e emulador fora do Sysbox**: precisam de KVM e (opcionalmente) GPU, que o
  Sysbox não repassa bem. São infraestrutura fixa: o agente usa, mas não reconfigura.
- **Git com chave restrita**: a chave do agente no usuário `git` só faz pull, push,
  `create-repo` e `list-repos` (`host/git/agent-gate`).
- **Sem credenciais do GitHub no agente**: ele não altera o próprio ambiente.

## Instalação

Pré-requisitos no host: Debian 12, Docker com Compose v2.20+, `/dev/kvm`.

### Fase 1: base

```bash
cd /serve
git clone https://github.com/andersonmarcelino/agentenv.git
cd agentenv

sudo ./host/install-sysbox.sh /serve/docker-compose.yml   # derruba e sobe o compose principal
sudo ./host/setup.sh                                       # .env, pastas, rede agentenv-joplin
nano .env

# Primeiro teste, isolado (fora do compose principal)
docker compose up -d --build devbox
docker exec agentenv-devbox agentenv-status
```

Login do Claude (uma vez):

```bash
docker exec -it -u agent agentenv-devbox tmux attach -t claude
```

1. No `claude` que abre, rode `/login` e use a conta da assinatura.
2. Aceite confiar em `/workspace` e saia com `/exit`.
3. O loop sobe `claude remote-control`. Na primeira vez ele pergunta
   `Enable Remote Control? (y/n)`: responda `y`.
4. Saia do tmux sem matar nada: `Ctrl+b` e depois `d`.

A sessão **agentenv** aparece em claude.ai/code e no app.

### Fase 2: git, tailscale, Joplin

```bash
sudo ./host/git/install-agent-key.sh          # autoriza a chave do agente (restrita)
docker exec -u agent agentenv-devbox ssh homelab.andersonmarcelino.com.br list-repos
```

- **Tailscale**: gere uma auth key em https://login.tailscale.com/admin/settings/keys,
  coloque em `TS_AUTHKEY` no `.env` e rode `docker compose up -d devbox`. O nó aparece
  como `agentenv`.
- **Joplin**: veja [docs/joplin.md](docs/joplin.md). Ele liga o `joplin-mcp` à rede
  `agentenv-joplin` e preenche `JOPLIN_MCP_URL`.

### Fases 3 e 4: browser e Android

```bash
docker compose up -d browser browser-cdp playwright-mcp android
docker exec agentenv-devbox agentenv-status
```

- Browser ao vivo: `https://agentenv:13001` (aceite o certificado autoassinado;
  usuário e senha em `BROWSER_USER` e `BROWSER_PASSWORD`).
- Emulador ao vivo: `http://agentenv:16080`.
- O primeiro boot do emulador demora alguns minutos.
- GPU no emulador: descomente o bloco `deploy` do serviço `android`, ponha
  `ANDROID_GPU=host` e recrie o container.

### Fase 5: Unity

Veja [docs/unity.md](docs/unity.md).

### Fase 6: incluir no compose principal

Depois de validar, passe a subir o agentenv junto com o resto do homelab:

```bash
docker compose -f /serve/agentenv/docker-compose.yml down   # para a instância isolada
```

No `/serve/docker-compose.yml`, acrescente:

```yaml
include:
  - /serve/agentenv/docker-compose.yml
```

Depois rode `docker compose up -d` em `/serve`. Tudo tem `restart: always` e sobe
no boot.

## Dia a dia

| Quero | Comando (no host) |
|---|---|
| Ver o status | `docker exec agentenv-devbox agentenv-status` |
| Ver o terminal do Claude | `docker exec -it -u agent agentenv-devbox tmux attach -t claude` |
| Shell de emergência | `docker exec -it agentenv-devbox bash` |
| Atualizar o ambiente | `git pull && docker compose up -d --build` |
| Zerar o Docker do agente | `docker compose stop devbox && sudo rm -rf /serve/data/agentenv/docker/* && docker compose up -d devbox` |

## Dados

Tudo em `AGENTENV_DATA` (padrão `/serve/data/agentenv`):

| Pasta | Conteúdo |
|---|---|
| `workspace/` | projetos do agente e `.artifacts/` (screenshots) |
| `claude/` | login, configurações, sessões do Claude Code |
| `ssh/` | chave SSH do agente |
| `docker/` | imagens e containers do Docker interno |
| `tailscale/` | estado do nó na tailnet |
| `browser/`, `android/` | perfis do Chromium e do emulador |

## Estrutura do repo

```
devbox/              imagem do container pai
  Dockerfile
  rootfs/            scripts (entrypoint, claude-loop, android, unity-build, ...)
  claude/            CLAUDE.md, settings.json e skills instalados no agente
host/                scripts para rodar no host (sysbox, setup, git)
docs/                Joplin, Unity, decisões
```

## Limitações conhecidas

- Sysbox não é VM: o kernel é compartilhado. O Debian 12 não está na lista oficial
  do Sysbox, mas é esperado funcionar com kernel 6.1.
- Licença Unity Personal em container depende de um `.ulf` gerado no Unity Hub.
- Emulador sem GPU: apps comuns e jogos 2D vão bem, 3D pode ficar lento.
