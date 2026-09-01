# Engines and roles

This pack replaces pstack's Cursor model table (`~/.cursor/rules/pstack-models.mdc`, an
always-applied rule) with this file. Read it whenever a skill in this pack says "pick the engine".

Two engine families are addressable from one Claude Code session.

| Family | How to reach it | Notes |
|---|---|---|
| Claude | `Agent` tool with `model: "opus"`, `"sonnet"`, or `"haiku"` | Omit `model` to inherit the parent. |
| OpenAI Codex | `Agent` tool with `subagent_type: "codex:codex-rescue"`, or the `/codex:review` and `/codex:adversarial-review` skills | Requires the `codex` plugin and a logged-in local `codex` CLI. Model and effort come from `~/.codex/config.toml`, not from the `model` parameter. |

Cross-family diversity is the whole point wherever a skill asks for "a different model family".
Claude reviewing Claude is the weakest check in the set. Reach for Codex there.

## Role table

| Role | Default engine | Call |
|---|---|---|
| Panel member A (breadth, judgment) | Claude Opus | `Agent`, `model: "opus"` |
| Panel member B (second Claude read) | Claude Sonnet | `Agent`, `model: "sonnet"` |
| Panel member C (cross-family) | Codex | `Agent`, `subagent_type: "codex:codex-rescue"` |
| Cross-judge / cross-family reviewer | Codex | `/codex:review`, or `/codex:adversarial-review` for auth, money, migrations, or schema contracts |
| Bulk grunt work (transcript mining, log scans, wide greps) | Claude Haiku | `Agent`, `model: "haiku"`, `subagent_type: "Explore"` |
| Read-only exploration | Claude (inherit) | `Agent`, `subagent_type: "Explore"` |
| Implementation worker | Claude Opus | `Agent`, `model: "opus"`, `isolation: "worktree"` when it writes |

A panel of three (opus, sonnet, codex) is the default fan-out width. Widen it by adding
`haiku` or a second Codex pass; narrow it to two (one Claude, one Codex) when the artifact is small.

## Overrides

Change a default by editing this file. There is no separate config command and no always-applied
rule file.

You can instead put the role table in `~/.claude/CLAUDE.md` so it applies to every session in
every project without a skill read. Do that if you find yourself reading this file constantly.
The tradeoff is that it then costs context on every turn, which is what pstack's always-applied
rule did in Cursor.

## Codex caveats

- Codex has no `model` parameter through the `Agent` tool. Configure it in `~/.codex/config.toml`.
- `codex:codex-rescue` has write authority. Give it `isolation: "worktree"` for anything past a
  small single-file edit.
- Codex cannot commit, push, open PRs, deploy, or run migrations. Those stay with the parent.
- Every `/codex:*` call above a couple of files should pass `--background`, then be collected with
  `/codex:status` and `/codex:result`.
