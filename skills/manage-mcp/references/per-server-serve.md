# Per-server serve endpoints

One `mcporter serve` process exposes each daemon-managed server two ways:

- `/mcp` — the aggregate. All servers behind one endpoint, tools namespaced `server__tool`.
  In a client: `mcp__mcporter__<server>__<tool>`.
- `/mcp/<server>` — one server on its own path, tools **unprefixed**. In a client:
  `mcp__<server>__<tool>`.

Per-server gives you one routing entry per server that you can name, toggle, and read
individually, instead of one giant aggregate blob of every tool.

```
Client
  ├── server-a   → :4748/mcp/server-a   ─┐
  ├── server-b   → :4748/mcp/server-b    │  (per-server routing entries)
  └── ...                                ─┘
        └── mcporter serve :4748   (launchd: com.mcporter.serve)
              └── daemon
                    └── server-a, server-b, ...
```

Server definitions still live **only** in `~/.mcporter/mcporter.json`. The per-server routing
entries are just pointers; they don't define anything.

## Confirm per-server routing is live

```bash
curl -s -w " [%{http_code}]\n" -X POST http://127.0.0.1:4748/mcp/__none__ \
  -H 'Content-Type: application/json' -H 'Accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}'
# → Unknown server '__none__' [404]   (a build without per-server routing returns plain "Not found")
```

## Adding a server (per-server mode)

1. Register in `~/.mcporter/mcporter.json` as in the main skill.
2. Add a routing entry to your client config. For Claude (`~/.claude.json`):
   ```python
   import json, os
   p = os.path.expanduser('~/.claude.json')
   d = json.load(open(p))
   d.setdefault('mcpServers', {})['my-server'] = {'type': 'http', 'url': 'http://127.0.0.1:4748/mcp/my-server'}
   json.dump(d, open(p, 'w'), indent=2)
   ```
3. Run the daemon restart + serve kickstart sequence, then verify the endpoint:
   ```bash
   curl -s -o /dev/null -w "%{http_code}\n" -X POST http://127.0.0.1:4748/mcp/my-server \
     -H 'Content-Type: application/json' -H 'Accept: application/json, text/event-stream' \
     -d '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"c","version":"1"}}}'
   # → 200
   ```
4. Reload the client (Claude: `/reload-plugins`) so it picks up the new entry.

Removing: drop the server from `mcporter.json` **and** the routing entry from your client
config, then restart.

## Probe all per-server endpoints

```bash
for s in $(python3 -c 'import json,os; print("\n".join(json.load(open(os.path.expanduser("~/.mcporter/mcporter.json"))).get("mcpServers",{})))'); do
  code=$(curl -s -o /dev/null -w "%{http_code}" -X POST "http://127.0.0.1:4748/mcp/$s" \
    -H 'Content-Type: application/json' -H 'Accept: application/json, text/event-stream' \
    -d '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"c","version":"1"}}}')
  printf "%-20s %s\n" "$s" "$code"
done
```
