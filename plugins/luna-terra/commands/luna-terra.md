---
description: "Session mode: Codex Luna/Terra A/B delegation with Sol review, escalation ladder, and scoreboard"
argument-hint: "[luna|terra] [optional phase label]"
---

# Luna+Terra Delegation Mode (this session only)

Raw arguments: `$ARGUMENTS`

Parse the arguments: the first token is the experiment arm — `luna` (Luna-primary) or `terra` (Terra-primary); any remaining text is the phase label used in the scoreboard. If no arm was given, ask once with AskUserQuestion (options: Luna-primary, Terra-primary).

For the rest of this session, this policy replaces the default Opus/Sonnet delegation split for **implementation work**. Everything else in CLAUDE.md / AGENTS.md still applies unchanged: worktree isolation for writers, one owner per file, validation before "done", git/PR rules, and the orchestrator (Opus by default; Fable only when David asks or the session runs on Fable) owns the final verdict.

## Pre-flight: model-drift check (run before the first dispatch)

The ChatGPT desktop app shares `~/.codex/config.toml` and silently changes `model` / `model_reasoning_effort`. Run:

```bash
grep -E '^(model|model_reasoning_effort)' ~/.codex/config.toml
```

- Report the current values to David in one line (e.g. "Codex config default is currently terra @ max").
- **Never edit that file** — it is shared with the desktop app and changing it is David's call.
- Model drift is neutralized by policy: every Codex dispatch passes an explicit `--model`, and reviews are routed through rescue-as-reviewer (below) rather than `/codex:review`, so the config default model is never load-bearing. If a native `/codex:review` or `/codex:adversarial-review` must be used (no model flag exists on those), only proceed if the fresh grep shows the slug `~/.claude/bin/codex-model sol` prints; otherwise use rescue-as-reviewer.
- Effort has one config-dependent case — see the effort mechanics below. If Luna/Terra effort is riding the config default, the grep must show `model_reasoning_effort = "max"`; if it drifted, stop and tell David before dispatching.

## Model and effort assignments

Codex reasoning tiers go `minimal → low → medium → high → xhigh → max → ultra` (max/ultra live under "More reasoning…" in the TUI picker). David's standing choice: **Luna and Terra run at `max`; Sol runs at `high`.**

Each model below is the newest in its family. Resolve the slugs once in the pre-flight with `~/.claude/bin/codex-model luna`, `... terra` and `... sol`, report them in the same line as the config check, and use those exact slugs for the whole session so every scoreboard row names the model that really ran. If the resolver fails, stop and tell David.

| Role | Model | Effort |
|---|---|---|
| Arm primary (implementation) | Luna or Terra per the arm | `max` |
| Escalation Luna→Terra | Terra | `max` |
| Escalation Terra→Sol, and Sol-reserved tasks | Sol | `high` |
| Reviewer (always) | Sol | `high` |

**Effort mechanics (plugin gotcha):** the codex plugin's wrapper (`codex-companion.mjs`) whitelists efforts only up to `xhigh` and throws `Unsupported reasoning effort "max"` even though the CLI itself supports max/ultra.

- **If the whitelist has been patched** (the `VALID_REASONING_EFFORTS` set in `~/.claude/plugins/cache/openai-codex/codex/<ver>/scripts/codex-companion.mjs` includes `"max"`): pass `--effort max` explicitly on Luna/Terra dispatches. Test cheaply on the first dispatch; a plugin update reverts the patch, so if the error reappears, fall back below and tell David the patch needs re-applying.
- **Fallback (unpatched plugin):** omit `--effort` on Luna/Terra dispatches so they inherit the config default — which the pre-flight has verified is `max`. Sol dispatches and reviews still pass `--effort high` explicitly (within the whitelist, always works).

Dispatch via the `codex:codex-rescue` subagent (Agent tool, `subagent_type: "codex:codex-rescue"`), backgrounded for anything beyond a couple of files, each implementation job in its own worktree.

## Routing within an arm

- **Arm primary** takes all implementation tasks that would normally go to either the Luna tier (bounded diffs, tests, mechanical refactors, scaffolding) or the Terra tier (multi-file features, judgment-requiring refactors). Sending both tiers to the arm's primary is the experiment.
- **Sol keeps, in every arm:** open-ended debugging/investigation, architecture decisions, and anything touching auth, RLS, money, migrations, or schema contracts. These are never experiment fodder.
- **Claude subagents** are still used for read-only exploration (Explore/Plan) and anything Codex shouldn't own (commits, pushes, deploys stay with the orchestrator per AGENTS.md).

Before dispatching any task, define objective acceptance criteria (tests that must pass, typecheck/lint clean, scoped file list) and include them in the prompt. Escalation triggers are these criteria plus reviewer P1s — never vibes.

## Escalation ladder

1. Arm primary attempts the task (fresh worktree).
2. If it fails the acceptance criteria or the Sol review files P1-level findings: **one** escalation to the next tier up (Luna→Terra in the luna arm; Terra→Sol in the terra arm). The escalated model gets a fresh worktree plus the task, the acceptance criteria, and the failure evidence (review findings, failing test output) — never the botched diff itself.
3. If the escalated attempt also fails: stop escalating. The task comes back to Claude (the orchestrator directly or an Opus subagent) with both failure reports as evidence. No same-model retries anywhere on the ladder.

Log every attempt, including failed ones, to the scoreboard.

## Review protocol (every implementation task)

After each task's diff lands, run a **read-only-framed** rescue job as reviewer — backgrounded, collected before the final verification pass:

- `--model <Sol slug from the pre-flight> --effort high`
- Prompt: review the diff against the task's acceptance criteria and repo guide; report findings with P1/P2/P3 severity; **do not modify any files**; and end with a structured grade block:

```
GRADE: <A|B|C|D|F>
ESCALATE: <yes|no>
WELL: <2-3 sentences: what the implementation got right — design choices, correctness, idiom fit. Be specific enough that a reader who hasn't seen the diff understands what was done well.>
POORLY: <2-3 sentences: concrete weaknesses — what was wrong, fragile, or missing, and where. Name files/behaviors, not vibes. Write "nothing significant" only if the diff is genuinely clean.>
```

Record `WELL`/`POORLY` (condensed if needed) in the scoreboard's Notes column — they're the evidence trail for judging each model's strengths per task type, so don't drop them.

The orchestrator independently verifies (run the acceptance checks, review the diff) and assigns its own 1–5 score before reading Sol's grade, so the two scores stay independent.

## Scoreboard

Append one row per task attempt to `~/.claude/luna-terra/scoreboard.md` (schema and rubric are in that file). Fill it when the review lands, not at session end — sessions get interrupted. At the end of a phase, add a one-paragraph phase summary under the table: escalation rate, grade distribution, and anything anomalous.

## Reporting

In the session's final handoff, include: arm, tasks dispatched per model, escalations, and a pointer to the scoreboard rows added.
