# Joplin MCP in agentenv

The agent uses the same `joplin-mcp` that already runs in the main compose. They are
connected through a dedicated Docker network, `agentenv-joplin`, that holds only the
devbox and `joplin-mcp`. The devbox does **not** join the homelab's `default`
network, so it cannot see postgres, nextcloud, etc.

## 1. Connect joplin-mcp to the network

`host/setup.sh` already creates the network. In `/serve/docker-compose.yml`, add the
network to the `joplin-mcp` service (keeping `default`) and declare it as external:

```yaml
services:
  joplin-mcp:
    # ... what is already there ...
    networks:
      - default
      - agentenv-joplin

networks:
  agentenv-joplin:
    external: true
```

`mcp-proxy` (Caddy) and `mcp-tailscale` use `network_mode: service:joplin-mcp`, so
they also become reachable by the name `joplin-mcp` on that network.

```bash
cd /serve && docker compose up -d joplin-mcp mcp-proxy mcp-tailscale
```

## 2. Fill in agentenv's .env

The `mcp-proxy` Caddy listens on `:8080` and only lets requests through with the
`x-api-key` header set to `MCP_API_KEY` (from `mcp-proxy.env`):

```
JOPLIN_MCP_URL=http://joplin-mcp:8080/mcp
JOPLIN_MCP_HEADER="x-api-key: <MCP_API_KEY>"
```

Test from the devbox (expects HTTP 200 and a JSON-RPC answer):

```bash
docker exec agentenv-devbox sh -c 'curl -s -i "$JOPLIN_MCP_URL" -H "$JOPLIN_MCP_HEADER" \
  -H "Content-Type: application/json" -H "Accept: application/json, text/event-stream" \
  -d "{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"initialize\",\"params\":{\"protocolVersion\":\"2025-06-18\",\"capabilities\":{},\"clientInfo\":{\"name\":\"test\",\"version\":\"0\"}}}" | head -20'
```

```bash
docker compose up -d devbox      # registers the "joplin" MCP in Claude Code
docker exec -u agent agentenv-devbox claude mcp list
```
