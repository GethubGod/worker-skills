# david-skills

A curated agent-skills marketplace: the top picks from two public packs, ported so they run from Claude Code, T3 Code, and Codex. Not Cursor.

- `plugins/pstack-picks/` — 21 skill directories covering the top 20 ranked picks from [cursor/plugins/pstack](https://github.com/cursor/plugins/tree/main/pstack), retargeted from Cursor to Claude Code. Includes `unslop`.
- `plugins/pocock-picks/` — the top 20 from [mattpocock/skills](https://github.com/mattpocock/skills) v1.2.3, vendored as editable copies with minimal edits.
- `review/skills-review.html` — open it to decide what to keep, move, or drop. Decisions persist in the browser and export to Markdown.
- `docs/COMPATIBILITY.md` — how each environment loads skills, what was verified vs inferred, and a 41-skill portability table.
- Each plugin's `PORTING.md` records every edit made against upstream.

Both packs were chosen by auditing eight months of Claude Code and Codex history plus the three active repos. The audit reports are not in this repo; the reasoning is summarized on each card in the review page.

## Install

### Claude Code and T3 Code

T3 Code spawns the real `claude` binary with `--setting-sources=user,project,local`, so one install covers both.

```bash
claude plugin marketplace add /Users/david/david-skills
claude plugin install pstack-picks@david-skills --scope user
claude plugin install pocock-picks@david-skills --scope user
claude plugin list
```

Restart the session. Skills appear as `pstack-picks:<name>` and `pocock-picks:<name>`. Once the repo is on GitHub, replace the local path with `GethubGod/david-skills` and the same commands work on any machine.

### Codex

Codex reads this repo's `.claude-plugin` manifests directly, but rejects `disable-model-invocation` in frontmatter and cannot read Claude transcripts. Build a Codex-clean copy first:

```bash
scripts/export-codex.py
codex plugin marketplace add /Users/david/david-skills/build/codex
codex plugin add pstack-picks@david-skills
codex plugin add pocock-picks@david-skills
```

Start a new Codex thread afterwards. Seven skills are excluded from the export by default because they cannot work there; `scripts/export-codex.py --all` includes them anyway. The list and reasons are at the top of the script.

## Manage

Skill count is a poor proxy for context cost. Measure it:

```bash
claude plugin details pstack-picks     # always-on vs on-invoke tokens, per component
claude plugin details pocock-picks
```

Take a pack out or put it back without reinstalling:

```bash
claude plugin disable pocock-picks
claude plugin enable pocock-picks
```

Turn a pack off in one project only, in that project's `.claude/settings.local.json`:

```json
{ "enabledPlugins": { "pocock-picks@david-skills": false } }
```

To drop a single skill, delete its directory, bump the version in that plugin's `.claude-plugin/plugin.json`, then `claude plugin marketplace update david-skills` and `claude plugin update <plugin>`.

To find out whether a skill actually helps, `claude plugin eval --ablation with-without <plugin>` runs eval cases with and without it and reports the score delta.

## Layout

```
.claude-plugin/marketplace.json     registry of the two plugins
plugins/<pack>/.claude-plugin/plugin.json
plugins/<pack>/skills/<name>/SKILL.md
plugins/<pack>/skills/<name>/agents/openai.yaml   Codex display metadata
plugins/<pack>/PORTING.md           every edit vs upstream
plugins/<pack>/README.md            ranked table for that pack
scripts/export-codex.py             builds build/codex/ (gitignored)
docs/COMPATIBILITY.md
review/skills-review.html
```

Two plugins rather than one so that `tdd`, `teach`, and similar names cannot collide across packs, and so either pack can be disabled on its own.

## Decisions baked in

- `unslop` stays auto-invocable as authored. It bans em dashes, mid-sentence colons, title case, and emoji in everything the agent writes, including code comments.
- `setup-pre-commit` is flipped to explicit-invoke only. Upstream lets the model fire it on its own, and it installs husky and commits.
- `pocock-picks:code-review` is a different tool from the built-in `/code-review`: it reviews on Standards and Spec axes; the built-in hunts correctness bugs. Namespacing keeps them from shadowing each other.
- `git-guardrails-claude-code` blocks by unanchored substring match on the raw command, so it is easy to evade and over-broad. A `deny` list in `settings.json` is more robust; the hook's one advantage is returning a BLOCKED message to the agent.
- `swarm` shipped with Cursor cloud agents as its default worker; the port uses the `Agent` tool with `run_in_background`. It is the one skill marked partial for Claude Code.
- `poteto-mode` is not included. Two of its playbooks, `worktree-cleanup` and `session-pickup`, are extracted as standalone skills.

## Updating from upstream

pstack: re-clone `cursor/plugins`, copy the changed skill, re-apply the retargeting rules in `plugins/pstack-picks/PORTING.md`.

Pocock: the upstream commit is recorded in `plugins/pocock-picks/README.md`. Re-copy the skill directory from a fresh clone and re-apply the edits listed in `plugins/pocock-picks/PORTING.md`. Fifteen of the twenty are byte-identical to upstream, so most updates are a straight copy.
