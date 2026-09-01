# pstack-picks

Twenty ranked skills from [pstack](https://github.com/cursor/plugins) (poteto's agent stack), ported
out of Cursor and into Claude Code. The pack ships 21 skill directories, because `worktree-cleanup`
and `session-pickup` were playbooks inside the unported `poteto-mode` skill and are extracted here as
standalone skills. Everything Cursor-specific has been rewritten: model roles now point at Claude
(`opus` / `sonnet` / `haiku` through the `Agent` tool) and OpenAI Codex (through the `codex` plugin),
transcript paths point at `~/.claude/projects/<slug>/`, worktrees at `.claude/worktrees/`, and cloud
agents at `Agent` with `run_in_background: true` and `isolation: "worktree"`. `poteto-mode` itself is
not included, so nothing here is a sticky mode. Every skill except `unslop` carries
`disable-model-invocation: true` and fires only when you ask for it by name. `unslop` is left
auto-invocable as authored, which is what its "must always apply" description asks for. See
`PORTING.md` for the per-file change log and the Codex compatibility table.

| Skill | Rank | Trigger | Purpose |
|---|---|---|---|
| `worktree-cleanup` | 1 | explicit | Audit git worktrees and simulators, prune only the ones proven unused. |
| `create-verification-skill` | 2 | explicit | Generate a project-local skill that launches, drives, and proves the real app. |
| `show-me-your-work` | 3 | explicit | A TSV decision trail for unattended runs, audited and cross-engine reviewed. |
| `principle-prove-it-works` | 4 | explicit | Verify against the real artifact, not a proxy or a self-report. |
| `recall` | 5 | explicit | Rebuild recent working context from transcripts, git, and the shared record. |
| `session-pickup` | 6 | explicit | Take over an unfinished session by reading the prior trail instead of redoing it. |
| `automate-me` | 7 | explicit | Mine transcripts and interview you into a personal `-mode` skill. |
| `principle-encode-lessons-in-structure` | 8 | explicit | Encode a recurring correction as a lint or check, not more prose. |
| `unslop` | 9 | **auto** | Cut AI tells from any writing. 31 rules, applied to every prose surface. |
| `principle-sequence-verifiable-units` | 10 | explicit | Small units that each end green, ordered so the sequence proves itself. |
| `maintain-verification-skill` | 11 | explicit | Keep a verification skill and its feature map honest. Clean, changed, or blocked. |
| `blast-radius` | 12 | explicit | What a change breaks beyond the diff, with the one safety fact proven by running code. |
| `arena` | 13 | explicit | N parallel candidates at one task, cross-judged, then grafted into one base. |
| `figure-it-out` | 14 | explicit | Design an auditable playbook when no narrower routine fits. |
| `principle-separate-before-serializing-shared-state` | 15 | explicit | Kill the sharing before you reach for a lock. |
| `principle-guard-the-context-window` | 16 | explicit | Bulk goes to subagents; the main thread keeps summaries. |
| `interrogate` | 17 | explicit | Adversarial multi-engine diff review with a lead-judgment pass. |
| `principle-make-operations-idempotent` | 18 | explicit | Converge to the same end state across crashes, restarts, and retries. |
| `architect` | 19 | explicit | Types and signatures before code, arena'd, then implemented against the sketch. |
| `swarm` | 20 | explicit | N background workers over slices or race arms, drained into one report. |
| `reflect` | 21 | explicit | Three reviewers over the active transcript, routed into approved skill edits. |
