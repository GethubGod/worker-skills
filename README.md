# worker-skills

Agent tooling for Claude Code, T3 Code, and Codex, distributed as one marketplace so it installs and updates the same way on every machine.

| Plugin | What it is |
| --- | --- |
| `luna-terra` | Session mode that A/B tests Luna against Terra as Codex implementation delegates, with Sol as the fixed reviewer and a persistent scoreboard. Each family always means its newest model, resolved by `scripts/codex-model`, so a new release needs no edits. Ships `/cross-review`, the opt-in cross-vendor review you point at a model and an effort. |
| `pstack-picks` | 20 skill directories covering the top 20 ranked picks from [cursor/plugins/pstack](https://github.com/cursor/plugins/tree/main/pstack), retargeted from Cursor to Claude Code. |
| `pocock-picks` | The top 20 from [mattpocock/skills](https://github.com/mattpocock/skills) v1.2.3, vendored as editable copies with minimal edits. |

**New here? Read [`docs/SKILLS.md`](docs/SKILLS.md).** Every skill with a plain description, split into the ones you type (grouped by job, with concrete situations for each) and the ones that fire on their own, plus a table of all 41 for scanning.

The two picks packs were selected by auditing real Claude Code and Codex usage against three active repositories. `docs/COMPATIBILITY.md` records how each environment loads skills and what was verified rather than assumed. Each pack's `PORTING.md` lists every edit against upstream.

## Install

### Claude Code and T3 Code

T3 Code spawns the real `claude` binary with `--setting-sources=user,project,local`, so one install covers both.

```bash
claude plugin marketplace add GethubGod/worker-skills
claude plugin install luna-terra@worker-skills --scope user
claude plugin install pstack-picks@worker-skills --scope user
claude plugin install pocock-picks@worker-skills --scope user
claude plugin list
```

Restart the session. Skills appear as `pstack-picks:<name>` and `pocock-picks:<name>`; the session mode is `/luna-terra` and the cross-vendor review is `/cross-review`.

Install only what you want. The three plugins are independent, and `luna-terra` alone reproduces what this repository used to ship.

### Codex

Codex reads this repository's `.claude-plugin` manifests directly, so it installs from the same GitHub URL (verified on Codex CLI 0.151.0):

```bash
codex plugin marketplace add https://github.com/GethubGod/worker-skills.git
codex plugin add pstack-picks@worker-skills
codex plugin add pocock-picks@worker-skills
codex plugin add luna-terra@worker-skills
codex plugin list --marketplace worker-skills
```

Start a **new Codex thread** afterwards; it only picks up skills on a fresh session.

Two differences from Claude Code, both verified by probing a live session:

- Model visibility is controlled by `agents/openai.yaml` (`policy.allow_implicit_invocation: false`), not by the `disable-model-invocation` frontmatter that Claude Code reads. Every skill in this repository carries both, so the typed-only skills stay typed-only in Codex too.
- Seven skills cannot work in Codex regardless: `recall`, `session-pickup`, `show-me-your-work`, `automate-me`, and `reflect` read Claude transcripts under `~/.claude/projects`, `interrogate` needs a second model family, and `git-guardrails-claude-code` writes a Claude Code hook. They install without error but will not do anything useful. `docs/COMPATIBILITY.md` has the per-skill table.

`scripts/export-codex.py` builds a stripped copy under `build/codex/` for the older standalone `~/.codex/skills/` route. The marketplace route above is simpler and is what you want.

### Global rules

`rules/CLAUDE.md` and `rules/AGENTS.md` are the working rules that apply in every repository: git and PR authorization, orchestration tiers, review requirements, definition of done, and code quality. They are plain files, not plugin components, so the installer puts them in place:

```bash
./install.sh --rules
```

That writes `~/.claude/CLAUDE.md` and `~/.codex/AGENTS.md`. Both are refreshed on every run so they always match the repository. If a destination file differs from the repository copy, the old version is saved to `<file>.bak-<timestamp>` first, so a re-run can never silently discard a local edit. Pass `--force` to skip the backup. Writing through a symlink is refused.

Set `CODEX_HOME` or pass `--codex-dest DIR` to target a different Codex directory.

### Updating everything at once

```bash
git pull && ./install.sh --all
```

`--all` refreshes the Luna+Terra command, the global rules, and the installed plugins for whichever of the `claude` and `codex` CLIs is on PATH. Restart your sessions afterwards.

### Luna+Terra without the plugin system

The original installer still works and still writes to `~/.claude/commands/`:

```bash
./install.sh                      # or: CLAUDE_HOME=/path/to/.claude ./install.sh
```

It refreshes `~/.claude/commands/luna-terra.md` and `~/.claude/skills/cross-review/SKILL.md` on every run, and seeds `~/.claude/luna-terra/scoreboard.md` only when one does not already exist, so accumulated results are never overwritten. All files are written atomically and never through a symlink. The skill installs unnamespaced on purpose, so it is typed as `/cross-review`.

Luna+Terra needs the `codex@openai-codex` plugin, a ChatGPT login, and Codex CLI on the alpha channel (`npm install -g @openai/codex@alpha`); the `gpt-5.6-*` models return HTTP 400 on older builds.

## Usage ping (macOS)

`scripts/usage-ping` keeps the 5-hour usage windows of Claude, Codex, and Gemini (through Antigravity's `agy`) rolling. A window opens with the first message after the last one expired, so the script sends one tiny message when a window has run out, then books a one-shot timer for the minute the next one ends. Nothing runs in between. If your own work already opened a Codex or Gemini window, it waits for that one to end.

The menu bar app shows each window and holds every setting. This builds it (needs Xcode and macOS 26 or later), starts the timer, and opens it:

```bash
apps/usage-ping/install.sh      # re-run after pulling a new version
```

The app only shows and changes settings. The script and `launchd` do the pinging, so quitting the app does not stop it; the main switch does. Without the app, the same settings are commands:

```bash
scripts/usage-ping install                  # copies itself to ~/.claude/bin, starts the timer
~/.claude/bin/usage-ping status             # each window and its usage, sends nothing
~/.claude/bin/usage-ping off                # or on
~/.claude/bin/usage-ping config --start 7 --end 22 --only claude,codex
~/.claude/bin/usage-ping wake on            # wakes a sleeping Mac for the first ping
~/.claude/bin/usage-ping uninstall
```

It opens windows between 6:00 and midnight by default. A sleeping Mac cannot ping; a missed run happens on wake. `wake off` clears every repeating wake set with `pmset`. Settings and the log are in `~/.local/state/usage-ping/`.

Weekly limits still apply. This moves 5-hour resets earlier, it does not add weekly usage.

## Working across two machines

The marketplace is the sync mechanism. On each machine:

```bash
claude plugin marketplace add GethubGod/worker-skills
claude plugin install <plugin>@worker-skills --scope user
```

To pull changes after pushing from the other machine:

```bash
claude plugin marketplace update worker-skills
claude plugin update pstack-picks
```

A restart applies the update. Only this repository syncs. Your `~/.claude/luna-terra/scoreboard.md` stays local and gitignored on each machine, which is deliberate, since two machines writing one scoreboard would conflict on every run.

To edit skills rather than consume them, clone the repository, work in it, push, then run the two update commands above on the other machine.

## Manage

Skill count is a poor proxy for context cost, since only each skill's name and description stay loaded. Measure it:

```bash
claude plugin details pstack-picks     # always-on vs on-invoke tokens, per component
```

Take a pack out or put it back without reinstalling:

```bash
claude plugin disable pocock-picks
claude plugin enable pocock-picks
```

Turn a pack off in one project only, in that project's `.claude/settings.local.json`, because a user-scope enable is overridden only by a more specific source:

```json
{ "enabledPlugins": { "pocock-picks@worker-skills": false } }
```

To drop a single skill, delete its directory, bump the version in that plugin's `.claude-plugin/plugin.json`, push, then `claude plugin marketplace update worker-skills` and `claude plugin update <plugin>`.

To find out whether a skill actually helps, `claude plugin eval --ablation with-without <plugin>` runs eval cases with and without it and reports the score delta.

## Layout

```
.claude-plugin/marketplace.json          registry of the three plugins
plugins/luna-terra/commands/             the /luna-terra session mode
plugins/luna-terra/skills/cross-review/  the /cross-review skill
plugins/luna-terra/luna-terra/           scoreboard template
plugins/<pack>/skills/<name>/SKILL.md
plugins/<pack>/skills/<name>/agents/openai.yaml   Codex display metadata
plugins/<pack>/PORTING.md                every edit vs upstream
rules/CLAUDE.md, rules/AGENTS.md         global rules, installed by ./install.sh --rules
install.sh                               installs the command, skill, rules, and plugin refresh
scripts/export-codex.py                  builds build/codex/ (gitignored)
scripts/usage-ping                       keeps 5-hour usage windows rolling (macOS timer)
apps/usage-ping/                         menu bar app for it
tests/                                   /usr/bin/python3 -m unittest discover tests
docs/SKILLS.md                            what each skill does and when to use it
docs/COMPATIBILITY.md                    how each environment loads skills
```

Separate plugins rather than one, so that names like `tdd` and `teach` cannot collide across packs and any pack can be disabled on its own.

## Decisions baked in

- `setup-pre-commit` is flipped to explicit-invoke only. Upstream lets the model fire it on its own, and it installs husky and commits.
- `pocock-picks:code-review` is a different tool from the built-in `/code-review`: it reviews on Standards and Spec axes, while the built-in hunts correctness bugs. Namespacing keeps them from shadowing each other.
- `git-guardrails-claude-code` blocks by unanchored substring match on the raw command, so it is easy to evade and over-broad. A `deny` list in `settings.json` is more robust; the hook's one advantage is returning a BLOCKED message to the agent.
- `swarm` shipped with Cursor cloud agents as its default worker; the port uses the `Agent` tool with `run_in_background`. It is the one skill marked partial for Claude Code.
- `poteto-mode` is not included. Two of its playbooks, `worktree-cleanup` and `session-pickup`, are extracted as standalone skills.

## Updating from upstream

pstack: re-clone `cursor/plugins`, copy the changed skill, re-apply the retargeting rules in `plugins/pstack-picks/PORTING.md`.

Pocock: the upstream commit is recorded in `plugins/pocock-picks/README.md`. Re-copy the skill directory from a fresh clone and re-apply the edits listed in `plugins/pocock-picks/PORTING.md`. Fifteen of the twenty are byte-identical to upstream, so most updates are a straight copy.
