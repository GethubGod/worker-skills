# worker-skills

Agent tooling for Claude Code, T3 Code, and Codex, distributed as one marketplace so it installs and updates the same way on every machine.

| Plugin | What it is |
| --- | --- |
| `luna-terra` | Session mode that A/B tests `gpt-5.6-luna` against `gpt-5.6-terra` as Codex implementation delegates, with `gpt-5.6-sol` as the fixed reviewer and a persistent scoreboard. |
| `pstack-picks` | 21 skill directories covering the top 20 ranked picks from [cursor/plugins/pstack](https://github.com/cursor/plugins/tree/main/pstack), retargeted from Cursor to Claude Code. Includes `unslop`. |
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

Restart the session. Skills appear as `pstack-picks:<name>` and `pocock-picks:<name>`; the session mode is `/luna-terra`.

Install only what you want. The three plugins are independent, and `luna-terra` alone reproduces what this repository used to ship.

### Codex

Codex reads this repository's `.claude-plugin` manifests directly, but rejects `disable-model-invocation` in frontmatter and cannot read Claude transcripts. Build a Codex-clean copy first:

```bash
git clone https://github.com/GethubGod/worker-skills.git
cd worker-skills
scripts/export-codex.py
codex plugin marketplace add "$PWD/build/codex"
codex plugin add pstack-picks@worker-skills
codex plugin add pocock-picks@worker-skills
```

Start a new Codex thread afterwards. Seven skills are excluded from the export by default because they cannot work there; `scripts/export-codex.py --all` includes them anyway. The list and reasons are at the top of the script.

### Luna+Terra without the plugin system

The original installer still works and still writes to `~/.claude/commands/`:

```bash
./install.sh                      # or: CLAUDE_HOME=/path/to/.claude ./install.sh
```

It refreshes `~/.claude/commands/luna-terra.md` on every run and seeds `~/.claude/luna-terra/scoreboard.md` only when one does not already exist, so accumulated results are never overwritten. Both files are written atomically and never through a symlink.

Luna+Terra needs the `codex@openai-codex` plugin, a ChatGPT login, and Codex CLI on the alpha channel (`npm install -g @openai/codex@alpha`); the `gpt-5.6-*` models return HTTP 400 on older builds.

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
plugins/luna-terra/luna-terra/           scoreboard template
plugins/<pack>/skills/<name>/SKILL.md
plugins/<pack>/skills/<name>/agents/openai.yaml   Codex display metadata
plugins/<pack>/PORTING.md                every edit vs upstream
install.sh                               legacy path for luna-terra only
scripts/export-codex.py                  builds build/codex/ (gitignored)
docs/SKILLS.md                            what each skill does and when to use it
docs/COMPATIBILITY.md                    how each environment loads skills
```

Separate plugins rather than one, so that names like `tdd` and `teach` cannot collide across packs and any pack can be disabled on its own.

## Decisions baked in

- `unslop` stays auto-invocable as authored. It bans em dashes, mid-sentence colons, title case, and emoji in everything the agent writes, including code comments.
- `setup-pre-commit` is flipped to explicit-invoke only. Upstream lets the model fire it on its own, and it installs husky and commits.
- `pocock-picks:code-review` is a different tool from the built-in `/code-review`: it reviews on Standards and Spec axes, while the built-in hunts correctness bugs. Namespacing keeps them from shadowing each other.
- `git-guardrails-claude-code` blocks by unanchored substring match on the raw command, so it is easy to evade and over-broad. A `deny` list in `settings.json` is more robust; the hook's one advantage is returning a BLOCKED message to the agent.
- `swarm` shipped with Cursor cloud agents as its default worker; the port uses the `Agent` tool with `run_in_background`. It is the one skill marked partial for Claude Code.
- `poteto-mode` is not included. Two of its playbooks, `worktree-cleanup` and `session-pickup`, are extracted as standalone skills.

## Updating from upstream

pstack: re-clone `cursor/plugins`, copy the changed skill, re-apply the retargeting rules in `plugins/pstack-picks/PORTING.md`.

Pocock: the upstream commit is recorded in `plugins/pocock-picks/README.md`. Re-copy the skill directory from a fresh clone and re-apply the edits listed in `plugins/pocock-picks/PORTING.md`. Fifteen of the twenty are byte-identical to upstream, so most updates are a straight copy.
