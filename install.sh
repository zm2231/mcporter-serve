#!/usr/bin/env bash
set -euo pipefail

# Builds mcporter-serve, installs `mcporter` globally, and on macOS keeps `mcporter serve` alive on port 4748 via launchd.

PORT="${MCPORTER_SERVE_PORT:-4748}"
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$REPO_DIR"

say() { printf '\033[1;36m==>\033[0m %s\n' "$1"; }
die() { printf '\033[1;31mxx \033[0m %s\n' "$1" >&2; exit 1; }

command -v node >/dev/null 2>&1 || die "node not found. Install Node >= 24 first."

if ! command -v pnpm >/dev/null 2>&1; then
  say "pnpm not found, enabling via corepack"
  corepack enable >/dev/null 2>&1 || npm install -g pnpm >/dev/null 2>&1 || die "could not install pnpm"
fi

say "Installing dependencies"
pnpm install --frozen-lockfile

say "Building"
pnpm build

say "Packing and installing globally"
npm pack >/dev/null
TGZ="$(ls -t mcporter-*.tgz | head -1)"
[ -n "$TGZ" ] || die "npm pack produced no tarball"
npm install -g "./$TGZ"

BIN="$(command -v mcporter)" || die "mcporter not on PATH after install. Check your npm global bin dir."
say "Installed: $BIN ($(mcporter --version 2>/dev/null || echo '?'))"

SKILLS_SRC="$REPO_DIR/skills"
SKILLS_DST="$HOME/.claude/skills"
if [ -d "$SKILLS_SRC" ]; then
  mkdir -p "$SKILLS_DST"
  for s in "$SKILLS_SRC"/*/; do
    name="$(basename "$s")"
    if [ -e "$SKILLS_DST/$name" ]; then
      say "Skill '$name' already in ~/.claude/skills, leaving it untouched"
    else
      cp -R "$s" "$SKILLS_DST/$name"
      say "Installed skill: $name"
    fi
  done
fi

if [ "$(uname)" != "Darwin" ]; then
  cat <<EOF

Done. mcporter is installed globally.

This installer only sets up an autostart service on macOS. To run the shared
HTTP gateway on this platform, start serve yourself (and add it to your service
manager of choice):

  mcporter serve --http $PORT

Then point your agents at http://127.0.0.1:$PORT/mcp/<server>
EOF
  exit 0
fi

LABEL="com.mcporter.serve"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
LOG="$HOME/Library/Logs/mcporter-serve.log"
NODE_DIR="$(dirname "$(command -v node)")"
PATH_ENV="$NODE_DIR:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"

mkdir -p "$HOME/Library/LaunchAgents" "$HOME/Library/Logs"

say "Writing launchd agent: $PLIST"
cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key>
  <array>
    <string>$BIN</string>
    <string>serve</string>
    <string>--http</string>
    <string>$PORT</string>
  </array>
  <key>EnvironmentVariables</key>
  <dict><key>PATH</key><string>$PATH_ENV</string></dict>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>StandardOutPath</key><string>$LOG</string>
  <key>StandardErrorPath</key><string>$LOG</string>
</dict>
</plist>
EOF

say "Loading agent"
GUI="gui/$(id -u)"
launchctl bootout "$GUI/$LABEL" 2>/dev/null || true
launchctl bootstrap "$GUI" "$PLIST"
launchctl kickstart -k "$GUI/$LABEL"

say "Waiting for the bridge to come up"
sleep 2
CODE="$(curl -s -o /dev/null -w '%{http_code}' -X POST "http://127.0.0.1:$PORT/mcp/__none__" \
  -H 'Content-Type: application/json' \
  -H 'Accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}' || true)"

if [ "$CODE" = "404" ]; then
  say "Up. Per-server endpoints are live on http://127.0.0.1:$PORT (probe returned 404 Unknown server, as expected)."
else
  printf '\033[1;33m!! \033[0m serve responded with HTTP %s. Check the log: %s\n' "${CODE:-none}" "$LOG"
fi

cat <<EOF

Next: define servers in ~/.mcporter/mcporter.json, then point each agent at
http://127.0.0.1:$PORT/mcp/<server>. The bundled Claude skill (skills/mcporter-serve-setup)
can import your existing servers from Claude / Codex / Cursor and wire them for you.
EOF
