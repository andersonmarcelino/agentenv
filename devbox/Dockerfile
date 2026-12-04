# agentenv devbox
# Container "pai" do agente. Roda com runtime sysbox-runc, que permite
# ter um dockerd próprio aqui dentro sem --privileged.
# Linguagens e runtimes NÃO entram aqui: ficam em sub-containers.

FROM debian:bookworm-slim

ARG DEBIAN_FRONTEND=noninteractive
ARG AGENT_UID=1000
ARG AGENT_GID=1000

# Base: ferramentas que o agente usa o tempo todo
RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates curl gnupg git openssh-client tmux jq ripgrep \
      procps iproute2 iptables less unzip xz-utils socat sudo locales tzdata \
    && sed -i 's/^# *\(pt_BR.UTF-8\)/\1/; s/^# *\(en_US.UTF-8\)/\1/' /etc/locale.gen \
    && locale-gen \
    && rm -rf /var/lib/apt/lists/*

# Docker Engine (dockerd interno) + CLI + compose + buildx
RUN install -m 0755 -d /etc/apt/keyrings \
    && curl -fsSL https://download.docker.com/linux/debian/gpg -o /etc/apt/keyrings/docker.asc \
    && chmod a+r /etc/apt/keyrings/docker.asc \
    && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/debian bookworm stable" \
       > /etc/apt/sources.list.d/docker.list \
    && apt-get update && apt-get install -y --no-install-recommends \
       docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin \
    && rm -rf /var/lib/apt/lists/*

# Tailscale (modo userspace: não precisa de /dev/net/tun)
RUN curl -fsSL https://pkgs.tailscale.com/stable/debian/bookworm.noarmor.gpg \
       -o /usr/share/keyrings/tailscale-archive-keyring.gpg \
    && curl -fsSL https://pkgs.tailscale.com/stable/debian/bookworm.tailscale-keyring.list \
       -o /etc/apt/sources.list.d/tailscale.list \
    && apt-get update && apt-get install -y --no-install-recommends tailscale \
    && rm -rf /var/lib/apt/lists/*

# adb (platform-tools oficial do Google; o pacote do Debian é antigo)
RUN curl -fsSL https://dl.google.com/android/repository/platform-tools-latest-linux.zip -o /tmp/pt.zip \
    && unzip -q /tmp/pt.zip -d /opt \
    && ln -s /opt/platform-tools/adb /usr/local/bin/adb \
    && rm /tmp/pt.zip

# Usuário do agente (Claude Code recusa bypassPermissions como root)
RUN groupadd -g ${AGENT_GID} agent \
    && useradd -m -u ${AGENT_UID} -g agent -G docker -s /bin/bash agent \
    && mkdir -p /workspace \
    && chown agent:agent /workspace

# Claude Code (instalador nativo) como usuário agent
USER agent
RUN curl -fsSL https://claude.ai/install.sh | bash
USER root

ENV LANG=pt_BR.UTF-8 \
    LC_ALL=pt_BR.UTF-8 \
    PATH=/home/agent/.local/bin:$PATH \
    CLAUDE_CONFIG_DIR=/home/agent/.claude

COPY rootfs/ /
COPY claude/ /opt/agentenv/claude/
RUN chmod +x /usr/local/bin/*

WORKDIR /workspace
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
