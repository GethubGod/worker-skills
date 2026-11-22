#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: ./install.sh [--dest DIR] [--codex-dest DIR] [--rules] [--plugins] [--all] [--force]

By default, installs the Luna+Terra command and the /cross-review skill, and
seeds the scoreboard without overwriting an existing one. The destination defaults to CLAUDE_HOME when
set, otherwise ${HOME}/.claude.

  --rules       Also refresh the global rules files, so they match this repo:
                  <dest>/CLAUDE.md        from rules/CLAUDE.md
                  <codex-dest>/AGENTS.md  from rules/AGENTS.md
                A differing existing file is backed up to <file>.bak-<stamp>.
  --plugins     Also refresh installed plugins from this marketplace, for
                whichever of the claude and codex CLIs is on PATH.
  --all         Everything above.
  --force       With --rules, overwrite without making a backup.
  --codex-dest  Codex directory. Defaults to CODEX_HOME, else ${HOME}/.codex.

To update everything after pulling:

  git pull && ./install.sh --all
EOF
}

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEST=""
CODEX_DEST=""
DO_RULES=0
DO_PLUGINS=0
FORCE=0
COMMAND_TMP=""
SKILL_TMP=""
RULE_TMP=""
SCOREBOARD_TMP=""
RESOLVER_TMP=""

cleanup() {
  [[ -n "$COMMAND_TMP" ]] && rm -f -- "$COMMAND_TMP"
  [[ -n "$SKILL_TMP" ]] && rm -f -- "$SKILL_TMP"
  [[ -n "$SCOREBOARD_TMP" ]] && rm -f -- "$SCOREBOARD_TMP"
  [[ -n "$RULE_TMP" ]] && rm -f -- "$RULE_TMP"
  [[ -n "$RESOLVER_TMP" ]] && rm -f -- "$RESOLVER_TMP"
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
    --codex-dest)
      require_dir_value --codex-dest "${2:-}"
      CODEX_DEST="$2"
      shift 2
      ;;
    --codex-dest=*)
      require_dir_value --codex-dest "${1#--codex-dest=}"
      CODEX_DEST="${1#--codex-dest=}"
      shift
      ;;
    --rules)
      DO_RULES=1
      shift
      ;;
    --plugins)
      DO_PLUGINS=1
      shift
      ;;
    --all)
      DO_RULES=1
      DO_PLUGINS=1
      shift
      ;;
    --force)
      FORCE=1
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

if [[ -z "$CODEX_DEST" ]]; then
  CODEX_DEST="${CODEX_HOME:-}"
fi
if [[ -z "$CODEX_DEST" ]]; then
  CODEX_DEST="${HOME:-}/.codex"
fi

COMMAND_SRC="$SCRIPT_DIR/plugins/luna-terra/commands/luna-terra.md"
SKILL_SRC="$SCRIPT_DIR/plugins/luna-terra/skills/cross-review/SKILL.md"
SCOREBOARD_TEMPLATE_SRC="$SCRIPT_DIR/plugins/luna-terra/luna-terra/scoreboard.template.md"

if [[ ! -f "$COMMAND_SRC" ]]; then
  echo "Error: missing command source: $COMMAND_SRC" >&2
  exit 1
fi

if [[ ! -f "$SKILL_SRC" ]]; then
  echo "Error: missing skill source: $SKILL_SRC" >&2
  exit 1
fi

if [[ ! -f "$SCOREBOARD_TEMPLATE_SRC" ]]; then
  echo "Error: missing scoreboard template source: $SCOREBOARD_TEMPLATE_SRC" >&2
  exit 1
fi

mkdir -p -- "$DEST/commands" "$DEST/luna-terra" "$DEST/skills/cross-review"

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

# /cross-review lives in the plugin but installs unnamespaced, so it is typed as
# `/cross-review` rather than `/luna-terra:cross-review`.
SKILL_DEST="$DEST/skills/cross-review/SKILL.md"
if [[ -d "$SKILL_DEST" ]]; then
  echo "Error: $SKILL_DEST is a directory; remove it and re-run." >&2
  exit 1
fi

SKILL_TMP="$SKILL_DEST.tmp.$$"
cp -- "$SKILL_SRC" "$SKILL_TMP"
mv -- "$SKILL_TMP" "$SKILL_DEST"
SKILL_TMP=""

# codex-model turns a family (sol, astra, terra, luna) into the newest slug the
# local Codex lists, so the rules never pin a model version.
RESOLVER_SRC="$SCRIPT_DIR/scripts/codex-model"
RESOLVER_DEST="$DEST/bin/codex-model"
if [[ ! -f "$RESOLVER_SRC" ]]; then
  echo "Error: missing resolver source: $RESOLVER_SRC" >&2
  exit 1
fi
if [[ -d "$RESOLVER_DEST" ]]; then
  echo "Error: $RESOLVER_DEST is a directory; remove it and re-run." >&2
  exit 1
fi
mkdir -p -- "$DEST/bin"
RESOLVER_TMP="$RESOLVER_DEST.tmp.$$"
cp -- "$RESOLVER_SRC" "$RESOLVER_TMP"
chmod +x "$RESOLVER_TMP"
mv -- "$RESOLVER_TMP" "$RESOLVER_DEST"
RESOLVER_TMP=""
echo "Model resolver refreshed: $RESOLVER_DEST"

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
echo "Skill refreshed: $SKILL_DEST"

install_rule_file() {
  # $1 = source path, $2 = destination path, $3 = label
  local src="$1" dst="$2" label="$3" dir backup
  dir="$(dirname -- "$dst")"

  if [[ ! -f "$src" ]]; then
    echo "Error: missing rules source: $src" >&2
    exit 1
  fi
  if [[ -d "$dst" ]]; then
    echo "Error: $dst is a directory; remove it and re-run." >&2
    exit 1
  fi
  # Refuse to write through a symlink; that would truncate whatever it points at.
  if [[ -L "$dst" ]]; then
    echo "Error: $dst is a symlink. Remove it, then re-run." >&2
    exit 1
  fi

  mkdir -p -- "$dir"

  # Back up a differing existing file so a re-run can never silently discard
  # local edits. Identical files are left alone and produce no backup churn.
  if [[ -s "$dst" ]] && ! cmp -s -- "$src" "$dst"; then
    if ((FORCE)); then
      echo "$label: overwriting (--force)"
    else
      backup="$dst.bak-$(date +%Y%m%d%H%M%S)"
      cp -- "$dst" "$backup"
      echo "$label: previous version backed up to $backup"
    fi
  fi

  RULE_TMP="$dst.tmp.$$"
  cp -- "$src" "$RULE_TMP"
  mv -- "$RULE_TMP" "$dst"
  RULE_TMP=""
  echo "$label refreshed: $dst"
}

if ((DO_RULES)); then
  echo
  install_rule_file "$SCRIPT_DIR/rules/CLAUDE.md" "$DEST/CLAUDE.md" "Claude global rules"
  install_rule_file "$SCRIPT_DIR/rules/AGENTS.md" "$CODEX_DEST/AGENTS.md" "Codex global rules"
  echo "Rules apply in new sessions."
fi

if ((DO_PLUGINS)); then
  echo
  if command -v claude >/dev/null 2>&1; then
    echo "Refreshing Claude plugins"
    claude plugin marketplace update worker-skills 2>/dev/null || echo "  marketplace not registered: claude plugin marketplace add GethubGod/worker-skills"
    for p in luna-terra pstack-picks pocock-picks; do
      if claude plugin update "$p" >/dev/null 2>&1; then echo "  updated $p"; else echo "  skipped $p (not installed)"; fi
    done
  else
    echo "claude CLI not on PATH; skipping Claude plugin refresh."
  fi
  if command -v codex >/dev/null 2>&1; then
    echo "Refreshing Codex plugins"
    codex plugin marketplace upgrade worker-skills 2>/dev/null || echo "  marketplace not registered: codex plugin marketplace add https://github.com/GethubGod/worker-skills.git"
    for p in pstack-picks pocock-picks luna-terra; do
      codex plugin remove "$p@worker-skills" >/dev/null 2>&1 && codex plugin add "$p@worker-skills" >/dev/null 2>&1 && echo "  refreshed $p" || echo "  skipped $p (not installed)"
    done
  else
    echo "codex CLI not on PATH; skipping Codex plugin refresh."
  fi
  echo "Restart your sessions to apply plugin updates."
fi
