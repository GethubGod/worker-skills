# Porting log

Source: `github.com/cursor/plugins`, `plugins/pstack` v0.14.5 (poteto's agent stack), read from a
clone at `/tmp/pstack-audit/plugins/pstack`. Targets: Claude Code (desktop and CLI), the Codex
desktop app, and T3 Code, which wraps both.

Twenty ranked picks became 21 skill directories. `worktree-cleanup` and `session-pickup` were
playbooks inside `poteto-mode`, which is not ported; both were extracted into standalone skills with
new frontmatter. `poteto-mode` itself is excluded, so nothing in this pack is a sticky mode and no
`mode:` frontmatter survives. No source skill in the picks carried `mode:`, so nothing had to be
stripped.

Confidence column: **verified** means the replacement was checked against this machine (a real path
listed, a script executed, a plugin validated, a tool schema read from the running session).
**assumed** means the replacement is correct by documentation or convention but was not executed here.

## Per-file change log

| File | Original Cursor construct | Replacement | Confidence |
|---|---|---|---|
| `skills/*/references/models.md` (8 copies: arena, architect, figure-it-out, interrogate, recall, reflect, show-me-your-work, swarm) | `~/.cursor/rules/pstack-models.mdc`, an `alwaysApply: true` rule written by `setup-pstack` mapping 17 roles to Cursor model slugs | New per-skill `references/models.md` holding a role-to-engine table. Claude via `Agent` `model: "opus" / "sonnet" / "haiku"`; OpenAI Codex via `Agent` `subagent_type: "codex:codex-rescue"` or `/codex:review` and `/codex:adversarial-review`. Each consuming skill now says to read it. `setup-pstack` is not ported. | verified (Agent model enum and `codex:codex-rescue` subagent type both present in this session) |
| `skills/*/agents/openai.yaml` (21 new) | none (pstack has no Codex interface files) | `interface.display_name` and `interface.short_description` per skill, for dropping the directory into `~/.codex/skills/<name>/` | assumed |
| `skills/worktree-cleanup/SKILL.md` | `poteto-mode/playbooks/worktree-cleanup.md`, an H3 fragment with no frontmatter, reachable only through poteto-mode | Standalone `SKILL.md` with `name`, `description`, `disable-model-invocation: true`. Script reference is now the relative `scripts/worktree-audit.sh` inside the skill. | verified (validated, script executed) |
| `skills/worktree-cleanup/SKILL.md` | `.cursor/worktrees/myrepo/x` cited as the path a hand-typed guess misses | `.claude/worktrees/agent-<id>` | verified (`ls /Users/david/one-month-turnaround/.claude/worktrees` lists `agent-<hash>` directories) |
| `skills/worktree-cleanup/SKILL.md` | "fan subagents out to read the transcripts", Cursor `Task` semantics | `Agent` with `subagent_type: "Explore"` and `run_in_background: true`, plus the `~/.claude/projects/<slug>/` layout stated inline | verified |
| `skills/worktree-cleanup/SKILL.md` | "the pinned and active chats", `~/Library/Application Support/Cursor` cache reclaim (`state.vscdb.backup`, `snapshots/roots/<root>`) | "the sessions the user still has open" (Claude Code has no pin concept); cache list retargeted to Xcode `DerivedData` / `iOS DeviceSupport`, dead `~/.claude/projects/` directories, and package caches | verified for the path swap, assumed for the cache list |
| `skills/worktree-cleanup/scripts/worktree-audit.sh` | `slug=$(... sed 's#^/##; s#/#-#g')` and `transcripts="$HOME/.cursor/projects/$slug/agent-transcripts"` | `sed 's#/#-#g'` (keeps the leading slash as a leading dash) and `transcripts="$HOME/.claude/projects/$slug"`, plus a warning line when the directory is absent | verified (run against `/Users/david/one-month-turnaround`, resolved real `LAST_CHAT` dates) |
| `skills/worktree-cleanup/scripts/worktree-audit.sh` | `rg -l ... "$transcripts" \| xargs stat -f '%m %N'`, scanning a flat `agent-transcripts/` tree, hard-depending on `rg` and BSD `stat` | Recursive scan restricted to `--glob '*.jsonl'` so it covers both `<uuid>.jsonl` at depth 1 and `<uuid>/subagents/agent-<id>.jsonl` deeper, with a `grep -rl` fallback when `rg` is absent and a GNU `stat -c` fallback | verified (executed; both worktree families resolved chat dates) |
| `skills/worktree-cleanup/scripts/worktree-audit.sh` | header comment did not state read-only intent | Explicit "read-only by design" comment | verified (repo worktree count and `git status` unchanged before and after the run) |
| `skills/session-pickup/SKILL.md` | `poteto-mode/playbooks/session-pickup.md`, H3 fragment, no frontmatter | Standalone `SKILL.md` with frontmatter and `disable-model-invocation: true` | verified (validated) |
| `skills/session-pickup/SKILL.md` | "the system prompt names the `agent-transcripts/` directory", "do not glob across `~/.cursor/projects/*/`" | `~/.claude/projects/<slug>/<uuid>.jsonl` with the slug derivation spelled out and a `ls -t` snippet; subagents at `<uuid>/subagents/agent-<id>.jsonl` | verified (89 `<uuid>.jsonl` at depth 1 and nested `subagents/` files present for this repo's slug) |
| `skills/session-pickup/SKILL.md` | "a cloud-agent URL handoff" | "a finished background agent whose work you are inheriting", plus a note to run `git worktree list` when the prior agent used `isolation: "worktree"` | verified |
| `skills/session-pickup/SKILL.md` | "Route the remaining work to the matching playbook" (the 22 poteto-mode playbooks) | Self-contained: pick one of four verdicts, open a `TodoWrite` list, and do ordinary work | verified |
| `skills/arena/SKILL.md` | `arena runners` from the `.mdc` rule; defaults `claude-fable-5-thinking-max`, `gpt-5.6-sol-max`, `grok-4.6-fast-xhigh`, `claude-opus-5-thinking-xhigh` | Read `references/models.md`; default panel is opus, sonnet, and one Codex arm | verified |
| `skills/arena/SKILL.md` | "a git worktree where possible"; `run_in_background: true` on an unnamed spawn tool | `Agent` with `isolation: "worktree"` and `run_in_background: true` | verified |
| `skills/arena/SKILL.md` | `arena cross-judge pool` from the `.mdc` rule; "spawn one readonly judge subagent" | Codex cross-judge via `subagent_type: "codex:codex-rescue"` or `/codex:review --background`; read-only enforced in the prompt because Claude Code has no `readonly` parameter | verified |
| `skills/arena/SKILL.md` | `**redesign-from-first-principles**` and "the Laziness Protocol", principle skills not in this pack | Rewritten inline as plain rules | verified |
| `skills/swarm/SKILL.md` | `subagent_type: generalPurpose`, `environment: "cloud"` (Cursor cloud agents), `environment: "local"` exception | `Agent` with `subagent_type: "general-purpose"`, `run_in_background: true`, `isolation: "worktree"` for writers, `subagent_type: "Explore"` for read-only slices | verified (agent type names read from this session's agent list) |
| `skills/swarm/SKILL.md` | `cloud_base_branch` parameter | No equivalent. The worker is told in its brief to `git checkout <branch>` inside its own worktree as its first step. Degraded, see below. | verified |
| `skills/swarm/SKILL.md` | `swarm workers` model line; default `grok-4.6-fast-xhigh` | `references/models.md`; sonnet for coverage, haiku for bulk, at least one Codex arm in an engine race | verified |
| `skills/interrogate/SKILL.md` | "using the Task tool" | "using the `Agent` tool" | verified |
| `skills/interrogate/SKILL.md` | Four-row default model table of Cursor slugs, `interrogate reviewers` list from the `.mdc` rule | Three-row engine table (opus, sonnet, Codex) pointing at `references/models.md`, with the cross-family arm marked non-optional and `/codex:adversarial-review` named for auth, RLS, money, migrations, and schema contracts | verified |
| `skills/interrogate/SKILL.md` | `subagent_type: generalPurpose`, `readonly: true` | `subagent_type: "general-purpose"` with read-only enforced in the prompt, or `subagent_type: "Explore"`; `run_in_background: true` added | verified |
| `skills/interrogate/SKILL.md` | Unresolvable-model-slug fallback that opens a PR to fix the config | Rewritten for the `Agent` tool's short alias enum, with `/codex:setup` as the Codex-arm recovery step and an explicit "say the panel lost its cross-family arm" rule | verified |
| `skills/reflect/SKILL.md` | `agent-transcripts/`, "three transcript layouts" (flat, nested `<id>/<id>.jsonl`, subagent) | `~/.claude/projects/<slug>/` with two layouts (main `<uuid>.jsonl`, subagent `<uuid>/subagents/agent-<id>.jsonl`) and a runnable `ls -t` snippet | verified (checked against this repo's slug directory) |
| `skills/reflect/SKILL.md` | Three `Task` calls, `subagent_type: generalPurpose`, `readonly: false` justified by "readonly strips MCPs" | Three `Agent` calls, `subagent_type: "general-purpose"`, with the MCP argument restated as "use general-purpose rather than the narrower read-only Explore type" | verified |
| `skills/reflect/SKILL.md` | Judgment / Tooling / Divergent lenses on three Cursor slugs | opus / Codex / opus, with Tooling named as the cross-family arm | verified |
| `skills/reflect/SKILL.md` | Cursor's built-in `create-skill` for substantive edits, description tuning, and new skills | Parent edits directly or delegates the draft to a background `Agent` with `model: "opus"`; description tuning and new-skill creation described inline. Claude Code has no bundled `create-skill`. | verified (no `create-skill` in this session's skill list) |
| `skills/reflect/SKILL.md` | "If your environment ships a SKILL.md validator, run it" | `claude plugin validate <plugin-dir>` for plugin skills; eyeball the frontmatter for loose `.claude/skills/` skills | verified (validator run) |
| `skills/reflect/references/{judgment,tooling,divergent}-reviewer.md` | `.cursor/skills/`, `~/.cursor/skills/`, `~/.cursor/plugins/` | `.claude/skills/`, `~/.claude/skills/`, `~/.claude/plugins/` | verified |
| `skills/reflect/references/{judgment,tooling,divergent}-reviewer.md` | "`Task` prompts that name a skill path"; "Tool calls (Shell, Grep, MCP, etc.)" | "`Agent` prompts"; "(Bash, Grep, MCP, etc.)" | verified |
| `skills/reflect/references/synthesizer.md` | Routing value `new skill via create-skill: <kebab-name>` | `new skill: <kebab-name>` | verified |
| `skills/show-me-your-work/SKILL.md` | Transcript self-audit against `agent-transcripts/`, "don't glob across `~/.cursor/projects/*/`" | `~/.claude/projects/<slug>/<uuid>.jsonl` with the subagent path and the same workspace-scoping rule | verified |
| `skills/show-me-your-work/SKILL.md` | "spawn a subagent on a different model family"; "`reviewed by <model>`" | Codex reviewer via `subagent_type: "codex:codex-rescue"` or `/codex:review --background` collected with `/codex:status` and `/codex:result`; footer line is now `reviewed by codex` or `reviewed by opus` | verified |
| `skills/recall/SKILL.md` | `~/.cursor/projects/<slug>/agent-transcripts/<uuid>/<uuid>.jsonl`, slug = path with the leading slash dropped | `~/.claude/projects/<slug>/<uuid>.jsonl`, slug = absolute path with `/` replaced by `-`, leading dash kept | verified (`-Users-david-one-month-turnaround` exists with 89 depth-1 `.jsonl` files) |
| `skills/recall/SKILL.md` | "hand it to the **why** skill's source investigators" and "reuse its per-source playbooks" (`why` is not in this pack) | Self-contained: enumerate the reachable evidence sources, always-available git and `gh` commands named literally, MCP-backed sources named as conditional, one background `Agent` per source, null results are findings | verified |
| `skills/recall/SKILL.md` | "the `session-pickup` playbook" | "the **session-pickup** skill" (now in this pack) | verified |
| `skills/recall/SKILL.md` | "parallel subagents on a fast, cheap model" | `Agent` with `model: "haiku"`, `subagent_type: "Explore"`, `run_in_background: true` | verified |
| `skills/automate-me/SKILL.md` | `AskQuestion` (twice), `allow_multiple: true` | `AskUserQuestion`, `multiSelect: true`, plus a note that the tool caps options per question so wide categories split across two rounds | verified for the tool name, assumed for the option cap |
| `skills/automate-me/SKILL.md` | `.cursor/skills/**/*-mode/SKILL.md`, `~/.cursor/skills/*-mode/SKILL.md` | `.claude/skills/**`, `~/.claude/skills/**`, plus installed-plugin `skills/` directories | verified |
| `skills/automate-me/SKILL.md` | `agent-transcripts/` scoping paragraph | `~/.claude/projects/<slug>/` with the slug derivation and both layouts | verified |
| `skills/automate-me/SKILL.md` | Cursor's built-in `create-skill` for authoring, its YAML rules, and its test/iterate benchmark loop (3 places) | Write the `SKILL.md` directly or delegate the draft to a background `Agent`; frontmatter rules stated inline; `claude plugin validate` named for plugin skills | verified |
| `skills/automate-me/SKILL.md` | "The **poteto-mode** skill shows the shape" and the same in Reference files | "Read an existing `-mode` skill on disk if there is one"; poteto-mode reference removed | verified |
| `skills/automate-me/SKILL.md` | "Work in a worktree off main" | `git worktree add`, or a delegate with `Agent` `isolation: "worktree"` | verified |
| `skills/architect/SKILL.md` | "Run the **how** skill over the relevant subsystems", "Critique mode", "the traced model `how` prescribes", "run the **why** skill on the existing shape" (neither is in this pack) | Self-contained Phase A: two to four `Agent` `subagent_type: "Explore"` calls on distinct slices, synthesized by the parent into a written model, plus literal `git log --follow -p`, `git blame`, `gh pr view` for rationale recovery | verified |
| `skills/architect/SKILL.md` | `architect runners` defaults (four Cursor slugs) | `references/models.md` panel: opus, sonnet, one Codex arm | verified |
| `skills/architect/SKILL.md` | Principle-skill citations not in this pack (`exhaust-the-design-space`, `foundational-thinking`, `outcome-oriented-execution`, `redesign-from-first-principles`, `fix-root-causes`, `subtract-before-you-add`) | Each rewritten inline as a plain rule; the citations to `interrogate`, `arena`, and in-pack principles are kept | verified |
| `skills/architect/references/runner-prompt.md` | "Read the **architect** skill in full first" | "Read the **architect** skill's `SKILL.md` in full first" | verified |
| `skills/figure-it-out/SKILL.md` | "a todolist whose first item is to read the Principles section of the **poteto-mode** skill" | `TodoWrite` list plus a named read of the four in-pack principle skills that actually bear on the run, keeping poteto-mode's "name the decision each principle changed" rule | verified |
| `skills/figure-it-out/SKILL.md` | Routing to the Bug fix / Perf / Feature / Visual parity / Eval / Multi-phase plan playbooks (none ported) | Rewritten as a size test with no playbook names | verified |
| `skills/figure-it-out/SKILL.md` | `never-block-on-the-human`, `foundational-thinking`, `laziness-protocol` citations (not in this pack) | Rewritten inline | verified |
| `skills/figure-it-out/SKILL.md` | "give each worker its own worktree or branch"; "add its steps to the todolist" | `Agent` `isolation: "worktree"`; `TodoWrite` | verified |
| `skills/blast-radius/SKILL.md` | "Companion to `how` and `why`"; "Use `why` step 2 to pull the PR and commits"; "Same rules as `why`" | Rewritten self-contained, with the history commands (`git log --follow -p`, `git blame`, `gh pr view --json`) named literally | verified |
| `skills/blast-radius/SKILL.md` | "run it as an `arena`. Ask several models the same question" | The **arena** skill (in this pack), or `/codex:review --background` as the cheap second-family read | verified |
| `skills/blast-radius/SKILL.md` | "Write it through `unslop`" | "Write it through the **unslop** skill" | verified |
| `skills/create-verification-skill/SKILL.md` | `.cursor/skills/verify-<app>/` in three places (prose, generation target, feature-map target) | `.claude/skills/verify-<app>/` | verified |
| `skills/create-verification-skill/SKILL.md` | "Point the user at `/maintain-verification-skill`" | The **maintain-verification-skill** skill, plus a note that a skill at `.claude/skills/verify-<app>/` is what Claude Code's built-in `run` skill looks for first | verified (`run` is in this session's skill list and its description says it looks for a project skill first) |
| `skills/maintain-verification-skill/SKILL.md` | `.cursor/skills/verify-*/`; `/create-verification-skill` slash references | `.claude/skills/verify-*/`; the **create-verification-skill** skill by name | verified |
| `skills/maintain-verification-skill/SKILL.md` | "One read-only subagent per feature file, launched concurrently" | `Agent` with `subagent_type: "Explore"` per feature file, one message, `run_in_background: true` | verified |
| `skills/principle-sequence-verifiable-units/SKILL.md` | Citation to the **build-the-lever** principle skill (not in this pack) | Rewritten inline as "build the tool that does the edits or proves them" | verified |
| `skills/principle-prove-it-works/SKILL.md` | Citation to **show-me-your-work** | Kept, qualified as "in this pack" | verified |
| `skills/unslop/SKILL.md` | none | Byte-identical to source, including the auto-invocable description with no `disable-model-invocation` | verified (`diff` clean) |
| `skills/principle-{encode-lessons-in-structure,guard-the-context-window,make-operations-idempotent,separate-before-serializing-shared-state}/SKILL.md` | none | Byte-identical to source | verified (`diff` clean) |
| `.claude-plugin/plugin.json` | plugin name and description | Rewritten to name the three targets | verified (validator passes) |
| `README.md`, `PORTING.md` | new | Index and this log | verified |

Total retargeting edits: 56 prose and structural replacements applied by script with a
single-occurrence assertion on each, plus 6 mechanical path and tool-name substitutions applied
across the whole tree, 3 script edits, 2 new `SKILL.md` files written from playbooks, 8 copies of a
new `references/models.md`, and 21 new `agents/openai.yaml` files.

## Not portable or degraded

| Thing | Why | Effect |
|---|---|---|
| `swarm`'s `cloud_base_branch` | Claude Code's `Agent` tool has no parameter for the base branch of a worktree or remote run. `isolation: "remote"` exists but exposes no base-branch control. | Degraded. The worker is instructed to `git checkout <branch>` as its first step inside its own worktree. That works for a pushed branch and fails silently if the branch was never pushed, so the brief has to say which. |
| `swarm` and the poteto playbooks' Cursor cloud agents (`environment: "cloud"`) | Cursor-hosted execution has no direct equivalent. `isolation: "remote"` is the nearest thing and is gated on availability in this environment. | Degraded to local background agents with `run_in_background: true`. N workers now consume local resources instead of cloud ones, so a swarm of ten is a real machine cost here in a way it was not in Cursor. |
| `readonly: true` on a subagent | Claude Code's `Agent` tool has no `readonly` parameter. `subagent_type: "Explore"` is read-only by tool allowlist but also has no `Agent`, `Edit`, or `Write` tool at all, which is narrower than Cursor's readonly mode. | Degraded. Read-only intent is enforced in the prompt for reviewers that still need `Bash` or MCP, and by `Explore` where a pure search agent suffices. A prompt is weaker than a tool gate. |
| Cursor's built-in `create-skill` | Not bundled with Claude Code. Its draft/test/iterate loop and description-optimization loop are Cursor features, not files. | `reflect` and `automate-me` now write `SKILL.md` files directly or delegate the draft to an `Agent`. The benchmark-driven iterate loop is gone; the human review step replaces it. |
| The `why` skill's seven MCP-backed evidence categories | `why` was not in the picks, and its full value needs MCP servers for the issue tracker, long-form docs, chat, observability, error tracking, and an analytics warehouse. On this machine several of those connectors are unauthorized. | `recall` and `blast-radius` were rewritten to enumerate whatever sources the session can actually reach. With only git and `gh` available they degrade to source-control archaeology plus documented null results, which is what the original does in the same situation. |
| The `how` skill's explorer/explainer/critic panel | `how` was not in the picks. | `architect` Phase A and `blast-radius` now describe the fan-out inline using `Explore` subagents. The fixed Overview / Key Concepts / How It Works / Where Things Live / Gotchas output shape is preserved in `architect`'s Phase A instruction but is no longer a separately invocable skill. |
| The 21-principle index and poteto-mode's "name the decision each principle changed" enforcement | `poteto-mode` is not ported and only 6 of the 21 principles are. | `figure-it-out` keeps the attribution rule but names only the in-pack principles. Citations to the 15 unported principles were rewritten inline as plain rules rather than left dangling. |
| Cursor "pinned chats" | Claude Code has no pin concept, and `worktree-cleanup`'s safety gate depended on the pinned set overriding the script's bucket. | Replaced with "ask the user which sessions are live". This is a real weakening: the original had a user-visible artifact to cross-check against, and this version depends on the user answering accurately. Treat `verify-recent-chat` rows as blocking until the user clears them. |
| Cursor model slugs (`claude-fable-5-thinking-max`, `gpt-5.6-sol-max`, `grok-4.6-fast-xhigh`, `claude-opus-5-thinking-xhigh`) | The `Agent` tool takes short aliases, not slugs, and there is no Grok arm at all. | Four-model panels became three-engine panels. Panel width dropped from 4 to 3 and one of the two non-Claude families is gone, so cross-family diversity now rests entirely on the Codex arm. Every skill that fans out now says the Codex arm is the one that carries the premise. |
| `setup-pstack` | Not in the picks, and its output (`~/.cursor/rules/pstack-models.mdc` with `alwaysApply: true`) has no Claude Code equivalent that is both always-applied and a config file rather than instructions. | Replaced by a hand-edited `references/models.md` per skill. You may instead paste the role table into `~/.claude/CLAUDE.md`, which makes it always-applied at the cost of context on every turn. That tradeoff is stated in each `models.md`. |
| `show-me-your-work`'s `scripts/log.sh` | Nothing Cursor-specific; it is plain `sh`. | Copied unchanged and marked executable. Its spreadsheet-formula-injection guard (`=`, `+`, `-`, `@` prefixed with a quote) is intact. |

## Codex compatibility

Codex reads the same `SKILL.md` format, so every directory under `skills/` can be copied to
`~/.codex/skills/<name>/` as a unit. Each carries an `agents/openai.yaml` with
`interface.display_name` and `interface.short_description`.

The distinction below is whether the skill *works* after the copy, not whether it loads.

| Skill | Drop into `~/.codex/skills/` as-is | Note |
|---|---|---|
| `principle-encode-lessons-in-structure` | yes | Pure prose, no tools, no paths. |
| `principle-guard-the-context-window` | yes | Same. |
| `principle-make-operations-idempotent` | yes | Same. |
| `principle-prove-it-works` | yes | Names `show-me-your-work`; copy that too or the reference dangles. |
| `principle-separate-before-serializing-shared-state` | yes | Same. |
| `principle-sequence-verifiable-units` | yes | Same. |
| `unslop` | yes | Pure prose. Note Codex has no `disable-model-invocation` equivalent, and this one is auto-invocable by design anyway. |
| `blast-radius` | yes | Only needs `git`, `gh`, and a shell. Its `/codex:review` suggestion becomes a no-op inside Codex; use a Claude pass for the second family instead. |
| `create-verification-skill` | yes | Writes to `.claude/skills/verify-<app>/`. Change that to `.codex/skills/` if you want Codex to find the generated skill. |
| `maintain-verification-skill` | yes | Same path caveat. Its per-feature fan-out uses Claude `Agent` syntax; Codex will read it as intent and use its own delegation. |
| `show-me-your-work` | partly | The TSV format, `log.sh`, and the self-audit all work. The transcript path is `~/.claude/projects/`, wrong for Codex, whose rollouts live under `~/.codex/`. The cross-family reviewer instruction inverts: from Codex, the fresh-eyes engine is Claude. |
| `session-pickup` | partly | Same transcript-path problem. The `git worktree list` and diff-done-against-pending steps work unchanged. |
| `worktree-cleanup` | partly | The playbook works. `scripts/worktree-audit.sh` hardcodes `~/.claude/projects/`, so `LAST_CHAT` reads Claude sessions only. Point `transcripts=` at the Codex rollout directory to fix it. |
| `recall` | partly | Same transcript-path problem, and the shared-record sweep depends on which MCP servers Codex has. |
| `automate-me` | partly | Same transcript-path problem. `AskUserQuestion` is a Claude Code tool; Codex has no structured multi-choice equivalent, so step 2 degrades to plain chat questions. |
| `reflect` | partly | Same transcript-path problem, and the three-reviewer fan-out plus synthesizer assumes the `Agent` tool. |
| `arena` | partly | The six phases, rubric discipline, and grafting all transfer. `isolation: "worktree"` and `model:` are Claude Code parameters; in Codex, give each candidate its own `/tmp` directory instead. |
| `swarm` | partly | Same. Codex has no equivalent of `run_in_background: true` on a named subagent type, so N-way fan-out is manual. |
| `architect` | partly | Phase A's `Explore` fan-out and Phase B's arena call are Claude-specific; the design discipline and the three reference files transfer intact. |
| `interrogate` | partly | The rubric, reviewer prompt, lead-judgment framework, and output format transfer intact and are the bulk of the skill's value. The panel itself must be rebuilt: from Codex, the cross-family arm is Claude, not `codex:codex-rescue`. |
| `figure-it-out` | partly | Prose-heavy and mostly portable. It names `architect`, `arena`, and `show-me-your-work`; copy those too. |

Rule of thumb for the ten `partly` rows: the judgment content ports cleanly and the two mechanisms
that do not are the transcript path (`~/.claude/projects/<slug>/`) and the `Agent` tool's parameters
(`model`, `subagent_type`, `isolation`, `run_in_background`). Fix those two and the rest follows.
