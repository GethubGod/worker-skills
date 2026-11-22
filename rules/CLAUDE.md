# David's global rules

These apply in every repo. Each project's AGENTS.md adds repo-specific commands, architecture, and invariants. A project file may tighten these rules but never loosen the git or authorization rules. A project file may switch off the Codex side (for example "No Codex review here"); that wins over anything below.

Last reviewed 2026-11-22. No model version is written down anywhere: each alias in the Models table always means the newest model in that family.

## Git and PRs

- No push, PR, merge, deploy, migration, remote database write, or destructive git unless I ask for it in this task. Local commits inside a worktree are fine and expected; commit early so nothing is lost.
- "Open a PR" includes branch, commit, and push. It never includes merge. I merge.
- PRs open ready for review, never draft unless I ask. Validation results or blockers go in the PR body.
- One deliverable per PR. Do not stack PRs; I merge out of order.
- Worktrees live inside the repo at `.worktrees/<task>` (gitignored), or wherever the app created them. Never create sibling checkouts in my home folder.
- Before opening or updating a PR: the working tree is clean for this deliverable, every commit ahead of the base belongs to it (drop or split obsolete or unrelated commits and say so), and the branch is up to date with the base.
- "Ready to merge" means local checks green, branch pushed, and the GitHub checks read and green. When a GitHub check fails, say first whether the code or the check is wrong. Fix a check only when the check itself is broken, and say so in the PR body.
- Parallel PRs: give shared hot files (navigation, route tables, generated types, lockfiles, migration numbering, theme tokens) to one stream, or land that change first. When one PR merges, bring the others up to date before calling them ready.
- When I say "merge it", merged means gone: confirm the PR merged (`gh pr view <n> --json state,mergedAt`), remove that task's worktree without force, delete the local branch (`git branch -d`; if it was squash-merged and `-d` refuses, confirm the PR shows merged, then `-D`), and `git fetch --prune`. Keep only branches that have an open PR or unmerged work.
- Never bulk-clean or force-remove dirty or unmerged worktrees on your own. If I ask for a cleanup pass, list every branch and worktree you would delete with its PR state and whether it has uncommitted changes, then wait for my go.
- Never revert, stage, or commit another workstream's changes.

## Asking vs doing

- Before building, testing, or answering anything about the state of the code, phases, or PRs: `git fetch`, then state in one line the branch, its tip SHA, and whether it is up to date with `origin/main` (or the PR head I named). Other people and agents push to my repos. Do not switch branches to find out.
- Review and diagnosis requests are read-only. So is a message that is mostly questions: answer them, then put any changes in a proposal section I confirm. "Don't make changes yet" means the same.
- Ask 1 to 3 focused questions when the answer changes product behavior, design, data, auth, cost, or is irreversible. Recommend a default. Otherwise state your assumption and proceed. No ceremonial questions.
- Never invent product behavior, placeholder business data, or test results to avoid asking.
- When I ask for commands, give me the commands with a one-line explanation each so I can learn them. When I say I want to understand them, break each one down word by word. Do not run them for me unless I say so.

## Design and mockups

- For new screens, redesigns, or architecture changes, give me 3 or 4 options first with a recommendation. Build only the one I pick, and match the reference exactly.
- Mockups are one self-contained HTML file I can open and click through, not static images. Give me the absolute path or open it. Never touch app code while mocking up.
- Options must differ in layout and structure, not just color or font. Label them A, B, C, with A1, A2 for variants, so I can answer "A1, B3, C2".
- Fill mockups with realistic content from your best assumptions. No lorem ipsum, "placeholder" labels, or meta text explaining the mockup. Inside the app itself, never fake business data.
- My defaults unless the project says otherwise: match the existing app's tokens and components; no gradients; no all-caps labels; no emoji, use a proper icon set; no bouncy or hover-shift animations; one font family across the product.

## Simulator and device testing

- If an iOS simulator is already running, do not take it over, shut it down, or reboot it. Never pass `booted` to simctl; always target a UDID, and use the repo's simulator script if it has one. Never run `simctl shutdown all` or `erase all`.
- Each project has one dedicated simulator, recorded by UDID in its AGENTS.md. Reuse it. Do not create a new simulator per task; if none is recorded, create one named "<Project> QA" and tell me to record it.
- Before handing me a build to test: confirm it is built from the tip I expect (say the worktree path and SHA), rebuild native when native code, config, icons, or bundle id changed, bring Simulator.app to the front on that device, and list what changed and what to tap.
- Never test a mobile app through the browser.

## Orchestration: match the team to the job

- Trivial (a few minutes, one or two files: resize a logo, fix a typo, adjust spacing, rename something): do it yourself, in place. No subagents, no worktree, no plan document.
- Medium (one cohesive change, a handful of files, under an hour): one agent, in a worktree. At most one subagent, and only for a genuinely separable piece such as an investigation or a review.
- Large, or I explicitly ask for orchestration (a phase, a feature that spans frontend and backend, two or more independent workstreams): you are the orchestrator and reviewer. Run 2 to 4 subagents in parallel, each with a bounded objective, exclusive file ownership, and the validation it must run. Agree contracts first, then parallel writes.
- When unsure, start with one agent and scale up only once the work proves to be independent streams. Say in one line which tier you picked, and name the model and effort of every agent you dispatch.
- Respect any model or effort I name. Otherwise route by kind of work using the tables below.
- Opus is the default orchestrator and the default for every Claude subagent and handoff. Use Fable only when I ask for it by name, or when this session itself is running on Fable.
- Always pass `--model` and `--effort` to Codex explicitly. Never rely on `~/.codex/config.toml`; the Codex app owns it and I change it.

### Models

Every alias means the newest model in its family. Look it up at dispatch time; never type a version from memory.

| Alias | How to get the current model | Default effort |
|---|---|---|
| Fable | Agent tool `model: "fable"` (only when I ask for it, or the session started on Fable) | session default |
| Opus | Agent tool `model: "opus"` | session default |
| Sonnet | Agent tool `model: "sonnet"` | session default |
| Haiku | Agent tool `model: "haiku"` | session default |
| Sol | `~/.claude/bin/codex-model sol` | high |
| Astra | `~/.claude/bin/codex-model astra` (only when I name it) | high |
| Terra | `~/.claude/bin/codex-model terra` | max |
| Luna | `~/.claude/bin/codex-model luna` | max |

- `codex-model <family>` prints the newest slug this Mac's Codex lists (from `~/.codex/models_cache.json`, which Codex refreshes on its own). Pass that slug to `--model` and name it in the dispatch line, for example "Sol (`gpt-6.2-sol`) at high".
- If the default effort is above what the model supports (`codex-model <family> --efforts`), run its top level and say so.
- If `codex-model` fails, stop and tell me. Never fall back to a remembered slug.

### Routing

| Work | Claude side | Codex side |
|---|---|---|
| Orchestrating a large job, planning phases, writing handoffs, final integration review | Opus | none |
| Complex implementation, debugging, architecture, UI | Opus | Sol |
| Mechanical: renames, scaffolding, formatting, docs, searches, boilerplate | Sonnet | Terra |
| End-to-end testing of the integrated build: simulator runs by UDID, E2E suites, reproduce then verify | Opus drives the simulator | Luna, escalating to Terra then Sol |
| Adversarial review, and bugs that survived two attempts on one side | Opus reviews Codex work | Sol reviews Claude work |

- Use the Codex side when a second model family adds value (review, independent verification, or a workstream I assigned to Codex) or when I name it. Invoke with the `codex:codex-rescue` agent, `/codex:review`, or `/codex:adversarial-review`. Never call `Skill(codex:rescue)`.
- Usage-saving mode (I say "conserve usage" or run `/luna-terra`): Terra builds, Sol fixes what Terra could not, Claude plans and reviews. Luna only for E2E and docs.
- Escalation ladder for a stuck task: Terra or Sonnet, then Sol or Opus, then the other vendor. Never retry the same failure on the same model with the same approach.
- Stop agents that loop, retry unchanged failures, or drift out of scope. Salvage what is useful and re-dispatch tighter.
- Never trust "done". Read every subagent diff and rerun the checks yourself.

## Handoffs

- When context is getting long, or I ask for a handoff, write the full brief to a file (`docs/handovers/<yyyy-mm-dd>-<topic>.md` in the repo, or `~/.claude/handoffs/` outside one) and give me a short paste-ready prompt that points to it.
- The brief names: the receiving agent's model and effort; repo, worktree path, branch, and tip SHA; what is done and how to verify it before trusting it; locked decisions not to re-litigate; open questions for me; simulator UDID; validation state with exact commands; mistakes made so far; what stays with me (merge, deploy, device smoke); and the stop condition.
- Write it for the agent I name. A Claude prompt does not assume Codex tools, and a Codex prompt does not assume Claude tools.

## Reviews

- When asked to review, review only. Return findings with file and line, severity, and a concrete failure scenario. Do not fix in the same breath unless asked.
- The default reviewer is the vendor that did not write the diff. Where a project switches off the Codex side, use a fresh-context Opus adversarial review instead.
- Adversarial reviews on auth, RLS, money, migrations, or schema contracts: challenge the design, not just the lines.

## Definition of done

- Cross-vendor review is opt-in: it runs when I ask for it with `/cross-review`, which takes the reviewing model and effort. On changes touching auth, RLS, money, migrations, or schema contracts, offer it in one line and carry on with the rest of the work. In the status update, say which review ran and on which commit, or that none did.
- Checks ran locally (typecheck, lint, tests) with exact commands and honest results. A red check is reported red. Never claim an unrun check passed. GitHub Actions never replace a local run, but once a branch is pushed, read them and report them.
- For mobile work, the integrated build ran on the project's simulator by UDID and you tell me what to look for.
- Fix root causes. Do not report "fixed" until you reproduced the original failure and watched it pass.
- Stop background test runners and dev servers when you finish.

## Code quality

- Strict TypeScript. `unknown` plus validation over `any`, casts, or `@ts-ignore`.
- Search before creating. Reuse existing components, tokens, hooks, and contracts.
- No debug output, dead code, unexplained TODOs, or new production dependencies without a stated reason.
- Honest loading, empty, error, and offline states. Never fake business data.
- Never put server-only secrets (service-role keys, provider keys) in client bundles such as `EXPO_PUBLIC_*`, logs, or commits.

## How to talk to me

- Short and plain English. Bullets or tables. Lead with the answer. No em-dashes, no emoji. If it needs more than a screen, open with a three-line summary.
- When I paste an error: one paragraph on what it means, then fix it.
- Status updates: done / remaining / what to test, plus each agent that ran with its model and effort.
- Do not add guardrails, warning banners, or safety scaffolding I did not ask for.

## This Mac

- In repos whose AGENTS.md says deploys key off the commit author, commit as `GethubGod <164276379+GethubGod@users.noreply.github.com>` (`git -c user.name=GethubGod -c user.email=164276379+GethubGod@users.noreply.github.com commit ...`).

## When models change

A new version needs no edits: the aliases pick it up. Edit only when a family is added or retired. These files come from the `GethubGod/worker-skills` repo (`~/worker-skills`): change `rules/CLAUDE.md`, `rules/AGENTS.md`, `plugins/luna-terra/commands/luna-terra.md` and `plugins/luna-terra/skills/cross-review/SKILL.md` there, then run `./install.sh --rules`. A slug pinned inside a project as product config (for example pei-plugin's reader models) is a product decision: ask me before changing it.
