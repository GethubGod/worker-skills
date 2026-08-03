# Luna+Terra
Luna+Terra is a Claude Code session mode for A/B-testing OpenAI Codex models as implementation delegates: `gpt-5.6-luna` versus `gpt-5.6-terra`. `gpt-5.6-sol` is the fixed reviewer. Each task follows a one-step escalation ladder, and a persistent scoreboard records which model wins for each task type.

## Why?
Now GPT 5.6 Luna is 80% cheaper, and Terra is 20% cheaper, so these result in huge savings for agentic workflows, especially for simple or long repetitive work. On CursorBench 3.2, 5.6 Luna (max effort) compares better than 5.6 Terra (xhigh effort) and 5.6 Sol (medium effort) while being half to a third of the price, respectively.  

## Requirements

- Claude Code
- The `codex@openai-codex` plugin
- Codex CLI on the alpha channel: `npm install -g @openai/codex@alpha` (the `gpt-5.6-*` models return HTTP 400 on older builds)
- A ChatGPT login for Codex

## Install

Clone the repository and run the installer from its root:

```bash
git clone https://github.com/GethubGod/basically-free-workers.git
cd basically-free-workers
./install.sh
```

By default, the installer writes:

- `~/.claude/commands/luna-terra.md` — the shipped slash-command definition, refreshed on every install.
- `~/.claude/luna-terra/scoreboard.md` — a local scoreboard seeded from the blank template only on first install.

An existing scoreboard is never overwritten, so re-running the installer preserves accumulated results. For a different Claude directory, set `CLAUDE_HOME`:

```bash
CLAUDE_HOME=/path/to/.claude ./install.sh
```

You can also pass `--dest DIR`:

```bash
./install.sh --dest /path/to/.claude
```

When both are supplied, `--dest DIR` takes precedence over `CLAUDE_HOME`.

Both files are written atomically (copy to a temporary name, then rename), so an interrupted install cannot leave a truncated scoreboard, and the installer never writes through a symlink at the destination.

## Usage

```text
/luna-terra luna <phase label>
/luna-terra terra <phase label>
```

The first token selects the arm (`luna` or `terra`); all remaining text is the scoreboard phase label. If the arm is omitted, the command asks you to choose one. The session then runs a pre-flight drift grep against `~/.codex/config.toml`, dispatches the implementation task to the selected arm, sends the result to Sol for review with a structured `GRADE:` block, and records a scoreboard row for the attempt.

## Plugin effort whitelist patch

The plugin wrapper at `~/.claude/plugins/cache/openai-codex/codex/<version>/scripts/codex-companion.mjs` defines:

```js
const VALID_REASONING_EFFORTS = new Set(["none", "minimal", "low", "medium", "high", "xhigh"]);
```

It omits `"max"` and `"ultra"` even though the Codex CLI supports them, so `--effort max` throws `Unsupported reasoning effort "max"`.

There are two options:

1. Add `"max"` (and optionally `"ultra"`) to that `Set`. This file lives in a plugin cache directory, so any plugin update reverts the patch and it must be re-applied.
2. Leave the wrapper unpatched and set `model_reasoning_effort = "max"` in `~/.codex/config.toml`, so dispatches that omit `--effort` inherit `max`.

`~/.codex/config.toml` is shared with the ChatGPT desktop app, which silently rewrites `model` and `model_reasoning_effort` — exactly why the workflow greps it before every run.

## Repository layout

```text
.
├── .gitignore
├── README.md
├── commands/
│   └── luna-terra.md
├── install.sh
└── luna-terra/
    └── scoreboard.template.md
```

The published scoreboard is only a blank template. Real results stay in the install destination's local `scoreboard.md` and are not published.
