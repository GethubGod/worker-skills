---
name: cross-review
description: "Hand one diff to the vendor that didn't write it, at the model and effort you name, and get back findings with file, line, severity, and a verdict, with nothing edited. Use for /cross-review, 'cross-review this', 'have Sol review this', 'second model on this diff', or before calling auth, RLS, money, migration, or schema work done."
disable-model-invocation: true
---

# Cross-Review

`/cross-review [model] [effort] [target]`

One reviewer, from the vendor that did not write the code, read-only against a pinned commit. The reviewer reports and David decides what gets fixed. This skill changes no files, not even the obvious one-liners the review turns up.

## Step 1: read the arguments

Tokens typed after `/cross-review`, in any order. Anything that is not a model or an effort is the target.

| You type | Reviewer | Side |
| --- | --- | --- |
| `sol`, `astra`, `terra`, `luna` | the newest model in that family: run `~/.claude/bin/codex-model <alias>` | Codex |
| `opus`, `fable`, `sonnet`, `haiku` | Claude subagent at that alias, which is always its newest model | Claude |

`codex-model` reads the model list this Mac's Codex keeps, so a new release needs no edit here. A full slug (for example `gpt-6-sol`, to pin an older one on purpose) passes straight through to `--model`. If the resolver fails, stop and say so rather than guessing a slug.

Effort, lowest to highest: `low`, `medium`, `high`, `xhigh`, `max`, `ultra`. `codex-model <alias> --efforts` lists what that model accepts. Asked for a tier above its top one, run its top tier and say so in the plan line.

Claude models take no effort flag. Map the tier to a thinking directive inside the review prompt: `high` becomes "think hard", `xhigh` becomes "think harder", `max` and `ultra` become "ultrathink". Below `high`, no directive.

## Step 2: fill the gaps with defaults

The default reviewer is the vendor that did not write the diff:

| Diff written by | Model | Effort |
| --- | --- | --- |
| Claude, or unclear | Sol (newest) | `high` |
| Codex | Opus 5.5 (`opus`) | `xhigh`, so "think harder" |

Default target: this branch's own work, `git merge-base HEAD origin/main` through `HEAD`, plus uncommitted changes.

Bare `/cross-review` with no arguments: ask once with AskUserQuestion, model first with the default listed first and marked Recommended, effort second. Free text under "Other" goes through the alias table. Once any argument is present, skip the question and default the rest silently.

## Step 3: pin the target

Run `git status --short`, `git log --oneline -5`, and `git diff --stat <base>...HEAD`. State the plan in one line before dispatching, labelling whatever came from a default:

`Cross-review: Sol (gpt-6.2-sol) at high (both default) on 7 files, feat/x @ 4a1c9de vs origin/main.`

Always print the resolved slug in that line, so the review record names the model that actually ran.

When the target has uncommitted changes, name them in that line: the reviewer reads the working tree, not a commit.

## Step 4: dispatch one reviewer

Codex side: the `codex:codex-rescue` agent, with `--model <slug> --effort <tier>` in the request and a read-only framing so the wrapper leaves `--write` off. Explicit flags keep the shared `~/.codex/config.toml` default out of it; that file belongs to the ChatGPT desktop app, so read it and leave it alone.

Claude side: the Agent tool, `subagent_type: "general-purpose"`, `model:` set to `opus`, `fable`, `sonnet`, or `haiku`, carrying the thinking directive from Step 1.

Background the reviewer past roughly 10 files or 500 changed lines, foreground below that. One reviewer per invocation.

The review prompt carries the pinned range, the repo's `AGENTS.md` or `CLAUDE.md`, and this contract:

- Findings only, files unchanged.
- Every finding: `path:line`, severity P1, P2, or P3, and the concrete input or state that makes it fail.
- On auth, RLS, money, migrations, or schema contracts, challenge the design, not only the lines.
- Close with this block:

```
VERDICT: SHIP | FIX FIRST | RETHINK
P1 <n>  P2 <n>  P3 <n>
STRONGEST: <what the diff gets right, specific enough to be checkable>
WEAKEST: <the finding you would fix first, and where>
```

## Step 5: report back

Relay every P1 and P2 with its file and line, then the verdict block. Add one line of your own triage to each P1: agree, or disagree with the reason. Name the commit reviewed and the model and effort that ran, so the definition-of-done line can quote it.

Stop there. Fixing is a separate ask.
