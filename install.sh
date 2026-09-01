#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: ./install.sh [--dest DIR]

Install the Luna+Terra command and seed its scoreboard without overwriting an existing scoreboard.
The destination defaults to CLAUDE_HOME when set, otherwise ${HOME}/.claude.
EOF
}

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEST=""
COMMAND_TMP=""
SCOREBOARD_TMP=""

cleanup() {
  [[ -n "$COMMAND_TMP" ]] && rm -f -- "$COMMAND_TMP"
  [[ -n "$SCOREBOARD_TMP" ]] && rm -f -- "$SCOREBOARD_TMP"
  return 0
}
trap cleanup EXIT

require_dir_value() {
  # $1 = flag name, $2 = supplied value. Reject empty and option-like values so
  # `--dest --help` cannot silently consume the next flag as a directory.
  if [[ -z "${2:-}" || "${2:-}" == -* ]]; then
    echo "Error: $1 requires a directory." >&2
    usage >&2
    exit 2
  fi
}

while (($# > 0)); do
  case "$1" in
    --dest)
      require_dir_value --dest "${2:-}"
      DEST="$2"
      shift 2
      ;;
    --dest=*)
      require_dir_value --dest "${1#--dest=}"
      DEST="${1#--dest=}"
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Error: unknown argument: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

# Resolved after parsing so --dest and --help never depend on HOME.
if [[ -z "$DEST" ]]; then
  DEST="${CLAUDE_HOME:-}"
fi
if [[ -z "$DEST" ]]; then
  if [[ -z "${HOME:-}" ]]; then
    echo "Error: HOME and CLAUDE_HOME are both unset; pass --dest DIR." >&2
    exit 2
  fi
  DEST="${HOME}/.claude"
fi

COMMAND_SRC="$SCRIPT_DIR/plugins/luna-terra/commands/luna-terra.md"
SCOREBOARD_TEMPLATE_SRC="$SCRIPT_DIR/plugins/luna-terra/luna-terra/scoreboard.template.md"

if [[ ! -f "$COMMAND_SRC" ]]; then
  echo "Error: missing command source: $COMMAND_SRC" >&2
  exit 1
fi

if [[ ! -f "$SCOREBOARD_TEMPLATE_SRC" ]]; then
  echo "Error: missing scoreboard template source: $SCOREBOARD_TEMPLATE_SRC" >&2
  exit 1
fi

mkdir -p -- "$DEST/commands" "$DEST/luna-terra"

COMMAND_DEST="$DEST/commands/luna-terra.md"
if [[ -d "$COMMAND_DEST" ]]; then
  echo "Error: $COMMAND_DEST is a directory; remove it and re-run." >&2
  exit 1
fi

# Replace the command file atomically. Copying onto the destination would write
# *through* a symlink or hard link and could truncate whatever it points at.
COMMAND_TMP="$COMMAND_DEST.tmp.$$"
cp -- "$COMMAND_SRC" "$COMMAND_TMP"
mv -- "$COMMAND_TMP" "$COMMAND_DEST"
COMMAND_TMP=""

SCOREBOARD_DEST="$DEST/luna-terra/scoreboard.md"
if [[ -d "$SCOREBOARD_DEST" ]]; then
  echo "Error: $SCOREBOARD_DEST is a directory; remove it and re-run." >&2
  exit 1
fi
if [[ -L "$SCOREBOARD_DEST" && ! -e "$SCOREBOARD_DEST" ]]; then
  echo "Error: $SCOREBOARD_DEST is a broken symlink; fix or remove it, then re-run." >&2
  exit 1
fi

if [[ -e "$SCOREBOARD_DEST" || -L "$SCOREBOARD_DEST" ]]; then
  # Never seed over an existing scoreboard — it holds accumulated results.
  echo "Existing scoreboard preserved: $SCOREBOARD_DEST"
else
  SCOREBOARD_TMP="$SCOREBOARD_DEST.tmp.$$"
  cp -- "$SCOREBOARD_TEMPLATE_SRC" "$SCOREBOARD_TMP"
  mv -- "$SCOREBOARD_TMP" "$SCOREBOARD_DEST"
  SCOREBOARD_TMP=""
  echo "Scoreboard seeded: $SCOREBOARD_DEST"
fi

echo "Luna+Terra installed to: $DEST"
echo "Command refreshed: $COMMAND_DEST"
