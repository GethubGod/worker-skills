---
name: session-pickup
description: "Take over an unfinished session from its transcript, a background agent's output, or a pushed branch. Read the prior trail instead of redoing it, name the resume point, and continue. Use for /session-pickup, 'take over this', 'resume this conversation', 'continue from <transcript path>', or 'pick up where X left off'."
disable-model-invocation: true
---

# Session pickup

**You own the resume point. Read the prior trail, don't redo it.** For "take over this", "resume this
conversation", "continue from `<transcript path>`", "you're taking over", "pick up where X left off",
a finished background agent whose work you are inheriting, or a pushed branch you are meant to
continue.

A pickup is inheritance. The prior agent already paid the cost of reading the code, running the
repros, and making the design choices. Redoing that loses the bias check and burns context. Resist the
urge to re-derive; read.

1. Locate the prior trail. It is one of three things: a local transcript, a finished `Agent` run's
   output, or a pushed branch.

   Transcripts live at `~/.claude/projects/<slug>/`, where `<slug>` is the workspace's absolute path
   with every `/` replaced by `-`, leading dash included (`/Users/david/proj` becomes
   `-Users-david-proj`). Main-thread sessions are `<uuid>.jsonl` directly under that directory;
   subagent transcripts are one level deeper at `<uuid>/subagents/agent-<id>.jsonl`. Scope to the
   active workspace's slug. Do not glob across `~/.claude/projects/*/`; that crosses workspace
   boundaries and reads private chats from unrelated projects.

   ```bash
   slug=$(pwd | sed 's#/#-#g')
   ls -t ~/.claude/projects/"$slug"/*.jsonl | head -5
   ```

   Read the last messages first, then scan back for the decision points. Parse a long transcript in an
   `Agent` with `subagent_type: "Explore"` and keep only the reduced timeline in the main thread (the
   **principle-guard-the-context-window** skill).

2. Reconstruct operational state. The branch and worktree, what already landed (`git log`, `git diff`
   against the base), the open todos, the decisions made. The prior trail is authoritative input.
   Resist the bias to re-derive it.

   If the prior agent ran with `isolation: "worktree"`, its checkout is under `.claude/worktrees/` or
   the repo's own worktree directory. Find it with `git worktree list` before assuming the work is on
   the current branch.

3. Diff done against pending. Compare what shipped against what was planned, name the resume point,
   and do not re-run the prior repro or redo completed work. A "let me verify from scratch" pass is the
   tell that you're treating the trail as untrustworthy when it's actually authoritative.

4. Pick the verdict and continue. Exactly one of: continue the execution, ship a finished
   recommendation, ratify or override a prior conclusion, or postmortem a failed run. Say which one.
   Open a `TodoWrite` list for the remaining work before starting it. This skill ends here; the work
   itself is ordinary work.

5. Verify the inherited claims against the original goal on the real artifact (the
   **principle-prove-it-works** skill). A passing prior self-report is not the proof. This is the one
   thing you do re-check, and it is cheap: run the check, don't rebuild the reasoning.

**Reply:** where the prior agent stopped, what you inherited against what you redid (ideally nothing
redone), the resume point, and the outcome.
