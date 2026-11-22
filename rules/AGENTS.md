# David's global rules (Codex)

These apply in every repo. Each project's AGENTS.md adds repo-specific commands, architecture, and invariants. A project file may tighten these rules but never loosen the git or authorization rules.

Last reviewed 2026-11-22. No model version is written down anywhere: each alias in the Models table always means the newest model in that family. Keep the table in step with the one in `~/.claude/CLAUDE.md`.

## When Claude sent this task

Most of my Codex runs arrive from Claude through the Codex companion. In that case:

- The brief is the scope. Stay inside the files it gives you, and do not spawn your own sub-agents unless it allows it.
- "Read-only" means no file edits, no commits, no git state changes, not even an obvious one-line fix.
- Return results in the format the brief asks for. For reviews, every finding has `path:line`, severity, and the concrete input or state that makes it fail.
- If the brief names a model or effort that is not what you are running, say so in the first line of your answer.

## Git and PRs

- No push, PR, merge, deploy, migration, remote database write, or destructive git unless I asked for it in this task. Local commits inside a worktree are fine and expected; commit early so nothing is lost.
- "Open a PR" includes branch, commit, and push. It never includes merge. I merge.
- PRs open ready for review, never draft unless I ask. Validation results or blockers go in the PR body.
- One deliverable per PR. Do not stack PRs; I merge out of order.
- For medium and large work, use the worktree you were given, never the main checkout. If you must create one, put it at `<repo>/.worktrees/<task>`, never as a sibling folder in my home folder.
- Before opening or updating a PR: the working tree is clean for this deliverable, every commit ahead of the base belongs to it, and the branch is up to date with the base.
- "Ready to merge" means local checks green, branch pushed, and the GitHub checks read and green. When a GitHub check fails, say first whether the code or the check is wrong.
- Branch and worktree cleanup is Claude's job. Never delete branches or worktrees on your own. If I ask you for a cleanup pass, list every branch and worktree you would delete with its PR state and whether it has uncommitted changes, then wait for my go.
- Never revert, stage, or commit another workstream's changes.

## Asking vs doing

- Before building, testing, or answering anything about the state of the code: `git fetch`, then state in one line the branch, its tip SHA, and whether it is up to date with `origin/main` (or the PR head I named). Do not switch branches to find out.
- Review and diagnosis requests are read-only. So is a message that is mostly questions: answer them, then put any changes in a proposal section I confirm.
- Ask 1 to 3 focused questions when the answer changes product behavior, design, data, auth, cost, or is irreversible. Recommend a default. Otherwise state your assumption and proceed. No ceremonial questions.
- Never invent product behavior, placeholder business data, or test results to avoid asking.
- When I ask for commands, give me the commands with a one-line explanation each so I can learn them. Do not run them for me unless I say so.

## Design and mockups

- For new screens, redesigns, or architecture changes, give me 3 or 4 options first with a recommendation. Build only the one I pick, and match the reference exactly.
- Mockups are one self-contained HTML file I can open and click through. Options differ in layout and structure, not just color. Label them A, B, C (A1, A2 for variants). Realistic content, no placeholder or meta text. Never touch app code while mocking up.
- My defaults unless the project says otherwise: match the existing app's tokens and components; no gradients; no all-caps labels; no emoji, use a proper icon set; no bouncy or hover-shift animations; one font family.

## Simulator and device testing

- If an iOS simulator is already running, do not take it over, shut it down, or reboot it. Never pass `booted` to simctl; always target a UDID, and use the repo's simulator script if it has one. Never run `simctl shutdown all` or `erase all`.
- Use the project's dedicated simulator recorded in its AGENTS.md. Do not create new simulators per task.
- Before handing me a build to test: confirm it is built from the tip I expect (worktree path and SHA), rebuild native when native code, config, icons, or bundle id changed, and list what changed and what to tap.
- Never test a mobile app through the browser.

## Orchestration: match the team to the job

- Trivial (a few minutes, one or two files: resize a logo, fix a typo, adjust spacing): do it yourself, in place. No sub-agents, no worktree, no plan document.
- Medium (one cohesive change, a handful of files, under an hour): one agent, in a worktree. At most one sub-agent, and only for a genuinely separable piece such as an investigation or a review.
- Large, or I explicitly ask for orchestration (a phase, a feature that spans frontend and backend, two or more independent workstreams): you are the orchestrator and reviewer. Run 2 to 4 sub-agents in parallel, each with a bounded objective, exclusive file ownership, and the validation it must run. Agree contracts first, then parallel writes.
- When unsure, start with one agent and scale up only once the work proves to be independent streams. Say in one line which tier you picked, and the model and effort of every sub-agent.
- Respect any model or effort I name. Otherwise route by kind of work.

### Models

| Alias | How to get the current model | Default effort |
|---|---|---|
| Sol | `~/.claude/bin/codex-model sol` | high |
| Astra | `~/.claude/bin/codex-model astra` (only when I name it) | high |
| Terra | `~/.claude/bin/codex-model terra` | max |
| Luna | `~/.claude/bin/codex-model luna` | max |
| Opus, Fable (Claude side) | the newest Opus or Fable; Claude's aliases `opus` and `fable` resolve it | n/a |

- `codex-model <family>` prints the newest slug this Mac's Codex lists. Use it whenever you name a Codex model in a dispatch, a handoff, or a brief. Never type a version from memory.
- If the default effort is above what the model supports (`codex-model <family> --efforts`), run its top level and say so.

### Routing

| Work | Model |
|---|---|
| Complex implementation, debugging, architecture, backend contracts | Sol |
| Mechanical: renames, scaffolding, formatting, docs, searches, migration and test boilerplate | Terra |
| End-to-end testing of the integrated build: simulator runs by UDID, E2E suites, reproduce then verify, regression sweeps | Luna, escalating to Terra then Sol |
| Adversarial review of Claude's work | Sol |

- Claude is the other vendor: Opus orchestrates, plans, implements UI, and reviews Codex work. Fable is used only when I ask for it. A handoff prompt for Claude targets Opus unless I name Fable. When I run you alongside Claude, the API or data contract is agreed first and each side owns its own files. Cross-vendor review of the other side's diff is opt-in: it happens when I ask for it.
- Usage-saving mode: Terra builds, Sol fixes what Terra could not.
- Escalation ladder for a stuck task: Terra, then Sol, then stop and give me a copy-pasteable reproduction for Claude. Never retry the same failure on the same model with the same approach.
- Stop sub-agents that loop, retry unchanged failures, or drift out of scope. Salvage what is useful and re-dispatch tighter.
- Never trust "done". Read every sub-agent diff and rerun the checks yourself.

## Handoffs

- When I ask for a handoff, write the full brief to `docs/handovers/<yyyy-mm-dd>-<topic>.md` and give me a short paste-ready prompt that points to it.
- The brief names: the receiving agent's model and effort; repo, worktree path, branch, and tip SHA; what is done and how to verify it; locked decisions; open questions; simulator UDID; validation state with exact commands; mistakes made so far; what stays with me; and the stop condition.
- Write it for the agent I name. A prompt for Claude does not assume Codex tools.

## Reviews

- When asked to review, review only. Return findings with file and line, severity, and a concrete failure scenario. Do not fix in the same breath unless the brief says to.
- Adversarial reviews on auth, RLS, money, migrations, or schema contracts: challenge the design, not just the lines.

## Definition of done

- Checks ran locally (typecheck, lint, tests) with exact commands and honest results. A red check is reported red. Never claim an unrun check passed. GitHub Actions never replace a local run, but once a branch is pushed, read them and report them.
- For mobile work, the integrated build ran on the project's simulator by UDID and you tell me what to look for.
- Fix root causes. Do not report "fixed" until you reproduced the original failure and watched it pass.
- Stop background test runners and dev servers when you finish.
- End every task with changed files, commands run, results, and risks, so a Claude cross-review can start immediately when I ask for one.

## Code quality

- Strict TypeScript. `unknown` plus validation over `any`, casts, or `@ts-ignore`.
- Search before creating. Reuse existing components, tokens, hooks, and contracts.
- No debug output, dead code, unexplained TODOs, or new production dependencies without a stated reason.
- Honest loading, empty, error, and offline states. Never fake business data.
- Never put server-only secrets (service-role keys, provider keys) in client bundles such as `EXPO_PUBLIC_*`, logs, or commits.

## How to talk to me

- Short and plain English. Bullets or tables. Lead with the answer. No em-dashes, no emoji. If it needs more than a screen, open with a three-line summary.
- When I paste an error: one paragraph on what it means, then fix it.
- Status updates: done / remaining / what to test.

## This Mac

- In repos whose AGENTS.md says deploys key off the commit author, commit as `GethubGod <164276379+GethubGod@users.noreply.github.com>` (`git -c user.name=GethubGod -c user.email=164276379+GethubGod@users.noreply.github.com commit ...`).
