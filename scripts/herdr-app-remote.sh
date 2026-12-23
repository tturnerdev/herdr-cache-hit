#!/usr/bin/env bash
# Experimental: agents on other machines in the Herdr App (GUI) panel.
#   install <machine>  copy the scanner there (a name from `hc machine ls`);
#                      run it again after updating this checkout
#   scan               what the mod runs over there: one scan, then the stored
#                      metadata of that machine's terminals as one JSON array
set -euo pipefail
self=${BASH_SOURCE[0]//\\//} # no dirname here: Git Bash can start without its own tools on PATH
[[ "$self" == */* ]] || self=./$self
ROOT="$(cd -- "${self%/*}/.." && pwd)"
# Windows: the Git Bash and tool folders install-herdr-app-mod.sh recorded for the app.
RECORDED="${ROOT%/.local/share/*}/.config/herdr-app/mods/cache-hit"
if [[ -n "${WSL_DISTRO_NAME:-}" && "$ROOT" == /mnt/?/* && -f "$RECORDED/bash-path" ]]; then
  # Herdr on Windows finds WSL's `bash` first, and that one would answer for
  # WSL's terminals. Start again in Git Bash.
  exec "$(wslpath -u "$(<"$RECORDED/bash-path")")" "$(wslpath -m "$ROOT")/scripts/herdr-app-remote.sh" "$@"
fi
[[ -f "$RECORDED/runtime-path" ]] && PATH="$(<"$RECORDED/runtime-path"):$PATH"
export PATH="$HOME/.local/bin:$PATH" # where Herdr links hc
DIR=.local/share/herdr-cache-hit     # under that machine's home; main.js runs it there

case "${1:-}" in
  install)
    machine=${2:?usage: herdr-app-remote.sh install <machine>}
    # No macOS metadata: GNU tar on the other side does not know it.
    COPYFILE_DISABLE=1 tar --no-xattrs --exclude __pycache__ -C "$ROOT" -czf - \
      watch.sh lib scripts/herdr-app-shim.sh scripts/herdr-app-remote.sh |
      hc exec -i --on "$machine" -- sh -c 'mkdir -p "$1" && tar -xzf - -C "$1"' sh "$DIR"
    echo "scanner copied to $machine:~/$DIR"
    ;;
  scan)
    # The same settings main.js uses for this computer.
    export HERDR_BIN_PATH="$ROOT/scripts/herdr-app-shim.sh" HERDR_NO_TIMER=1 HERDR_CACHE_DISPLAY_ONLY=1
    export HERDR_PLUGIN_STATE_DIR="$HOME/.local/state/herdr/plugins/cache-hit-app"
    export HERDR_PLUGIN_CONFIG_DIR="$HOME/.config/herdr/plugins/config/cache-hit-app"
    bash "$ROOT/watch.sh"
    { cat "$HERDR_PLUGIN_STATE_DIR"/app-metadata/*.json 2>/dev/null || true; } | jq -cs .
    ;;
  *) echo "usage: herdr-app-remote.sh install <machine> | scan" >&2; exit 2 ;;
esac
