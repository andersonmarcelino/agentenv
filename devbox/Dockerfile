# agentenv devbox
# The agent's "parent" container. Runs with the sysbox-runc runtime, which
# allows a private dockerd inside it without --privileged.
# Languages and runtimes do NOT go here: they live in sub-containers.

FROM debian:bookworm-slim

ARG DEBIAN_FRONTEND=noninteractive
ARG AGENT_UID=1000
ARG AGENT_GID=1000

# Base: tools the agent uses all the time
RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates curl gnupg git git-lfs openssh-client tmux jq ripgrep make \
      procps iproute2 iptables less unzip xz-utils socat sudo locales tzdata \
    && sed -i 's/^# *\(en_US.UTF-8\)/\1/; s/^# *\(pt_BR.UTF-8\)/\1/' /etc/locale.gen \
    && locale-gen \
    && git lfs install --system \
    && rm -rf /var/lib/apt/lists/*

# Docker Engine (inner dockerd) + CLI + compose + buildx
RUN install -m 0755 -d /etc/apt/keyrings \
    && curl -fsSL https://download.docker.com/linux/debian/gpg -o /etc/apt/keyrings/docker.asc \
    && chmod a+r /etc/apt/keyrings/docker.asc \
    && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/debian bookworm stable" \
       > /etc/apt/sources.list.d/docker.list \
    && apt-get update && apt-get install -y --no-install-recommends \
       docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin \
    && rm -rf /var/lib/apt/lists/*

# Tailscale (userspace mode: no /dev/net/tun needed)
RUN curl -fsSL https://pkgs.tailscale.com/stable/debian/bookworm.noarmor.gpg \
       -o /usr/share/keyrings/tailscale-archive-keyring.gpg \
    && curl -fsSL https://pkgs.tailscale.com/stable/debian/bookworm.tailscale-keyring.list \
       -o /etc/apt/sources.list.d/tailscale.list \
    && apt-get update && apt-get install -y --no-install-recommends tailscale \
    && rm -rf /var/lib/apt/lists/*

# adb (Google's official platform-tools; the Debian package is outdated)
RUN curl -fsSL https://dl.google.com/android/repository/platform-tools-latest-linux.zip -o /tmp/pt.zip \
    && unzip -q /tmp/pt.zip -d /opt \
    && ln -s /opt/platform-tools/adb /usr/local/bin/adb \
    && rm /tmp/pt.zip

# AWS CLI v2 (official installer; matches the image architecture)
RUN case "$(dpkg --print-architecture)" in \
      amd64) AWS_ARCH=x86_64 ;; arm64) AWS_ARCH=aarch64 ;; \
      *) echo "unsupported architecture for the AWS CLI" >&2; exit 1 ;; \
    esac \
    && curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-${AWS_ARCH}.zip" -o /tmp/awscli.zip \
    && unzip -q /tmp/awscli.zip -d /tmp \
    && /tmp/aws/install \
    && rm -rf /tmp/awscli.zip /tmp/aws \
    && aws --version

# Agent user (Claude Code refuses bypassPermissions as root)
RUN groupadd -g ${AGENT_GID} agent \
    && useradd -m -u ${AGENT_UID} -g agent -G docker -s /bin/bash agent \
    && mkdir -p /workspace \
    && chown agent:agent /workspace

# Grok Build CLI (xAI's official installer). Used for Grok Imagine (images and
# videos) on Anderson's SuperGrok subscription, no API key. Installed outside the
# agent's home so the persistent ~/.grok volume (login, config) does not hide it;
# updates come with an image rebuild (auto-update is off, see ENV below).
# GROK_VERSION empty = latest stable.
ARG GROK_VERSION=
# The installer links grok, agent and gork into a writable folder on PATH; a PATH
# without /usr/local/bin stops that, so only "grok" gets linked, below.
RUN HOME=/opt/grok PATH=/usr/bin:/bin \
      bash -c 'curl -fsSL https://x.ai/cli/install.sh | bash -s -- ${GROK_VERSION}' \
    && ln -sf /opt/grok/.grok/bin/grok /usr/local/bin/grok \
    && chmod -R a+rX /opt/grok \
    && grok --version

# Claude Code (native installer) as the agent user
USER agent
RUN curl -fsSL https://claude.ai/install.sh | bash
USER root

ENV LANG=en_US.UTF-8 \
    LC_ALL=en_US.UTF-8 \
    PATH=/home/agent/.local/bin:$PATH \
    CLAUDE_CONFIG_DIR=/home/agent/.claude \
    GROK_DISABLE_AUTOUPDATER=1

COPY rootfs/ /
COPY claude/ /opt/agentenv/claude/
RUN chmod +x /usr/local/bin/*

WORKDIR /workspace
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
