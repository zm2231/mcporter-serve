# mcporter-serve

Open Claude Code, Codex, and Cursor at the same time and look at your process list. Every one of them just started its own copy of every MCP server you've wired up. The same Notion server is running three times. The same GitHub server, three times. Three OAuth handshakes for the same account, three sets of long-lived processes, three things to re-authorize when a token expires.

That's the default shape of MCP. Each client launches servers as its own child processes, so the cost is multiplication: every agent you add re-spawns every server you have. Five agents and ten servers is fifty processes doing the work of ten, and most of them are sitting idle waiting for a tool call that another copy is already handling.

mcporter-serve runs each server once and shares it.

It keeps a single keep-alive daemon that hosts your servers, then exposes that whole fleet over HTTP on one local port. Your agents stop spawning anything. They point at the port. One copy of each server, shared across everything you run, with the connection and the OAuth and the in-memory state living in one place instead of scattered across every client that happens to be open.

You wire a server up once. Claude sees it. Codex sees it. Cursor sees it. When you add a new MCP, you add it in one config and every agent picks it up, instead of pasting the same block into five different files and praying they stay in sync.

## Per-server endpoints

There are two ways to plug an agent in. The aggregate endpoint puts every server behind one URL, with tool names namespaced by server. That works, but it hands your client one giant blob of a couple hundred tools that you can only take or leave as a unit.

The per-server endpoints are the better default. Each server gets its own path at `http://127.0.0.1:4748/mcp/<server>`, with unprefixed tool names. So in your client you get one entry per server that you can name, toggle, and read on its own. Turn Notion off for a session without touching anything else. See exactly which server a tool came from. Give a lightweight agent three servers instead of all of them.

## One daemon, not a graveyard of them

The other half of this is keeping it to a single daemon. When two agents start within a moment of each other, they race to be the one that owns the fleet. The stock behavior is to let the newcomer win and orphan whoever was already running, so under real use you slowly accumulate a pile of half-alive daemons fighting over the same socket.

This build refuses to do that. A start checks whether a live owner already holds the socket, and if one does, it steps aside instead of trampling it. You end up with one owner, the way you expected all along.

## Install

```bash
git clone https://github.com/zm2231/mcporter-serve
cd mcporter-serve
./install.sh
```

On macOS, `install.sh` builds the package, installs `mcporter` globally, installs the bundled Claude skills into `~/.claude/skills`, and registers a launchd agent that keeps `mcporter serve` alive on port 4748 across reboots. On other platforms it builds and installs, then prints the one command to run serve yourself. The skills are what make the next step painless, so cloning and running the script is the intended path rather than grabbing files piecemeal.

## Point your agents at it

Define your servers once in `~/.mcporter/mcporter.json`, then give each agent a per-server URL. For Claude, that's an entry in `~/.claude.json`:

```json
{ "type": "http", "url": "http://127.0.0.1:4748/mcp/context7" }
```

You don't have to hand-build that config. The bundled Claude skill reads the servers you already have in Claude, Codex, Cursor, and friends, asks which ones to bring over, and wires the endpoints for you. See [`skills/mcporter-serve-setup`](skills/mcporter-serve-setup) to set it up and [`skills/manage-mcp`](skills/manage-mcp) for adding, removing, and debugging servers afterward.

## Credits

Built on [mcporter](https://github.com/steipete/mcporter) by Peter Steinberger, MIT licensed. This is an unofficial fork that adds per-server serve endpoints and a hardened single-daemon guard on top. What changed and why is in [NOTICE.md](NOTICE.md).

## License

MIT, same as upstream. See [LICENSE](LICENSE) and [NOTICE.md](NOTICE.md).
