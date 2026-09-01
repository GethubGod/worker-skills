---
name: reflect
description: Spawn three parallel review subagents over the active transcript, surface learnings, and route each to a concrete edit on an existing skill. Use when the user says reflect.
disable-model-invocation: true
---

# Reflect

Mine the current conversation for durable learnings, then route them into skill edits.

## When to invoke

- The user said "reflect" or "/reflect".
- A complex task (5+ tool calls) just landed cleanly and the recipe is worth keeping.
- The agent hit dead ends, found the working path, and the path generalizes.
- The user corrected the agent's approach mid-task.
- A non-trivial workflow emerged that isn't captured anywhere.

Skip when the conversation is trivial, off-topic, or already covered by an existing skill the parent followed correctly. One-offs are not learnings.

## Process

### 1. Locate the active transcript

The parent finds its own transcript file before fanning out. Claude Code stores transcripts at
`~/.claude/projects/<slug>/`, where `<slug>` is the absolute repo path with every `/` replaced by `-`
(so `/Users/david/one-month-turnaround` becomes `-Users-david-one-month-turnaround`, leading dash and
all). Scope to the active workspace's slug only. Do not glob across `~/.claude/projects/*/`. That
crosses workspace boundaries and reads private chats from unrelated projects.

```bash
slug=$(pwd | sed 's#/#-#g')
ls -t ~/.claude/projects/"$slug"/*.jsonl ~/.claude/projects/"$slug"/*/subagents/*.jsonl 2>/dev/null | head -10
```

Two layouts: the main thread is `<uuid>.jsonl` directly under the slug directory, and each subagent
is `<parent-uuid>/subagents/agent-<id>.jsonl` one level deeper.

For each candidate, read the first JSONL line and check that `message.content[0].text` contains the conversation's opening user prompt. Take the matching path. If no path resolves, write a tight digest of the session and pass that instead.

### 2. Spawn three reviewers in parallel

One message, three `Agent` calls, `subagent_type: "general-purpose"`, explicit `model:` on each. Use
`general-purpose` rather than `Explore`: reviewers need MCP access for context lookups (tickets, chat
threads, observability traces referenced in the transcript), and the read-only `Explore` type is a
narrower toolset. The prompt forbids file writes; the parent applies edits.

Read [`references/models.md`](references/models.md) for the engines. Defaults:

| Lens | Engine | Prompt template |
|---|---|---|
| Judgment | `Agent`, `model: "opus"` | `references/judgment-reviewer.md` |
| Tooling | `Agent`, `subagent_type: "codex:codex-rescue"` | `references/tooling-reviewer.md` |
| Divergent | `Agent`, `model: "opus"` | `references/divergent-reviewer.md` |

The Tooling lens is the cross-family arm. Keep it on Codex so at least one reviewer has not read the
parent's reasoning.

Pass each template verbatim, substituting the transcript path or digest where marked. Reviewers return findings in the `Agent` response body.

### 3. Synthesize

One `Agent` call, `subagent_type: "general-purpose"`, `model: "opus"`. The synthesizer's quality check
includes spot-verifying citations, which can require MCP access, so do not use the read-only `Explore`
type here. Use `references/synthesizer.md` verbatim, with each reviewer's full output inlined where
marked. The synthesizer returns a structured Accepted / Rejected / Backlog list.

### 4. Structural enforcement check

Sanity-check the synthesizer's Accepted list. For any item that would be enforced more reliably by a lint rule, script, metadata flag, or runtime check, move it from Accepted to Backlog. The synthesizer already applies this criterion; this is a final pass before edits land. See the **encode-lessons-in-structure** principle skill.

### 5. Apply

Before applying any Accepted edit, present the synthesizer's full Accepted/Rejected/Backlog output to the user and wait for explicit approval. The user picks which subset to apply and may redirect routings. Skill changes affect every future agent in the org; do not auto-apply.

Backlog items file to whatever devex / backlog tracker your team uses automatically. Those are tracker submissions, not skill edits. Only the Accepted list waits for approval.

For each approved Accepted item, follow the Routing field exactly:

- Trivial existing-skill edit (a one-line bullet, a tightened sentence, a stale fact corrected): parent does directly.
- Substantive existing-skill edit (a new section, a new pattern table, more than ~10 lines): delegate to a background `Agent` with `model: "opus"`, pointing it at the target `SKILL.md`. Have it draft, then re-read the result yourself against the finding before it lands.
- `tune description: <skill path>`: the skill exists but didn't trigger when it should have. Rewrite only the `description` field in the frontmatter, keeping it one YAML scalar. Name the literal phrases the user typed that failed to match.
- `new skill: <kebab-name>`: create `<skills-dir>/<kebab-name>/SKILL.md` with `name`, `description`, and `disable-model-invocation: true` unless the skill genuinely needs to auto-load. Copy the shape of an existing skill in the same directory rather than inventing one.

Run `claude plugin validate <plugin-dir>` on every touched plugin skill before declaring done. For a
loose `.claude/skills/` skill there is no validator; re-read the frontmatter by eye instead.

### 6. Summarize for the user

Short list, no preamble:

- Edits applied: `<skill path>`. What changed, one line each.
- New skills created: `<skill path>`. One line each (rare).
- Backlog filed to the devex tracker: `<issue title>` (`<tags>`). One line each.
- Dropped: one line per rejected finding + reason from the synthesizer.
