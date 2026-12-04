# Joplin MCP in agentenv

## Default: the claude.ai connector (nothing to set up)

Claude Code in the devbox is logged in with Anderson's claude.ai account, so it gets
his claude.ai connectors automatically, including the Joplin one (**Fairy-panga MCP**,
`https://joplin-mcp.fairy-panga.ts.net/mcp`). Check it with:

```bash
docker exec -u agent agentenv-devbox claude mcp list
```

Leave `JOPLIN_MCP_URL` empty in `.env` in this case.

## Alternative: direct connection inside the homelab

Use this when the claude.ai connector lags behind the server: sessions can receive a
cached, older tool list (seen when `prepare_upload` was added; the connector settings
page listed it, sessions did not). The direct connection always gets the server's
current tools. When it is configured, the devbox adds the claude.ai connector
(`claude.ai Fairy-panga MCP`) to `deniedMcpServers` in the agent's settings, so the
agent sees a single Joplin; emptying `JOPLIN_MCP_URL` unblocks it again. It also makes the URLs that
`prepare_upload` returns reachable as `http://joplin-mcp:8080/...`. The devbox and `joplin-mcp` share a dedicated Docker network,
`agentenv-joplin`; the devbox does **not** join the homelab's `default` network, so it
cannot see postgres, nextcloud etc.

### 1. Connect joplin-mcp to the network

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

### 2. Fill in agentenv's .env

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
