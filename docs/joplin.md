# Joplin MCP no agentenv

O agente usa o mesmo `joplin-mcp` que já roda no compose principal. A ligação é feita
por uma rede Docker dedicada, `agentenv-joplin`, onde só ficam o devbox e o
`joplin-mcp`. O devbox **não** entra na rede `default` do homelab, então não enxerga
postgres, nextcloud etc.

## 1. Ligar o joplin-mcp à rede

`host/setup.sh` já cria a rede. No `/serve/docker-compose.yml`, acrescente a rede ao
serviço `joplin-mcp` (mantendo a `default`) e declare-a como externa:

```yaml
services:
  joplin-mcp:
    # ... o que já existe ...
    networks:
      - default
      - agentenv-joplin

networks:
  agentenv-joplin:
    external: true
```

O `mcp-proxy` (Caddy) e o `mcp-tailscale` usam `network_mode: service:joplin-mcp`,
então passam a ser alcançáveis pelo nome `joplin-mcp` nessa rede também.

```bash
cd /serve && docker compose up -d joplin-mcp mcp-proxy mcp-tailscale
```

## 2. Preencher o .env do agentenv

Veja no `Caddyfile` do `mcp-proxy` em qual porta ele escuta e se exige token:

```
JOPLIN_MCP_URL=http://joplin-mcp:<porta>/mcp
JOPLIN_MCP_AUTH="Bearer <token>"     # se o Caddy exigir
```

```bash
docker compose up -d devbox      # registra o MCP "joplin" no Claude Code
docker exec -u agent agentenv-devbox claude mcp list
```
