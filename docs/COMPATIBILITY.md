# Cross-Runtime Compatibility

How the 41 skills in this repo load in the three environments David actually runs: **Claude Code**, **Codex** (CLI + desktop), and **T3 Code**. Cursor is explicitly out of scope.

Every claim below is marked **(verified)** — observed in a command output, a config file, or a string extracted from the shipping binary on this machine — or **(inferred)** — a reasonable read that was not executed, usually because executing it would have written to a config file this investigation was told not to touch.

Investigated 2026-08-31 against: `claude` 2.1.252, `codex-cli` 0.151.0, `T3 Code (Alpha)` 0.0.37.

---

## 1. Verdict per environment

### Claude Code

Claude Code loads skills through the **plugin** system. A plugin is a directory with `.claude-plugin/plugin.json` plus a `skills/` folder of `<skill>/SKILL.md` files; a marketplace is a directory with `.claude-plugin/marketplace.json` listing plugin entries whose `source` may be a plain relative string like `./plugins/pstack-picks` (verified — that is exactly the shape of `~/.claude/plugins/marketplaces/claude-plugins-official/.claude-plugin/marketplace.json`, and `claude plugin validate /Users/david/david-skills` returns `✔ Validation passed` against this repo's manifest today). **A local-path marketplace works** — `claude plugin marketplace add --help` reads "Add a marketplace from a URL, path, or GitHub repo", and the CLI's own error text is `Invalid marketplace source format. Try: owner/repo, https://..., or ./path` (verified). Installed marketplaces are recorded in `~/.claude/plugins/known_marketplaces.json`, installed plugins in `~/.claude/plugins/installed_plugins.json`, and enablement in `~/.claude/settings.json` under `enabledPlugins` keyed `"<plugin>@<marketplace>": true` (verified — that file currently holds `supabase@claude-plugins-official` and `codex@openai-codex`).

Skills from an installed plugin are **namespaced `<plugin>:<skill>`** (verified — the `codex@openai-codex` plugin ships `skills/rescue`, `skills/codex-cli-runtime`, `skills/gpt-5-4-prompting`, and they surface in this very session as `codex:rescue`, `codex:codex-cli-runtime`, `codex:gpt-5-4-prompting`). There is a second, simpler path: any directory under `~/.claude/skills/<name>/` auto-loads next session as the synthetic plugin `<name>@skills-dir`, and the same applies to project-level `.claude/skills/` (verified — the CLI string is `Scaffold a new plugin at ~/.claude/skills/<name>/ (auto-loads next session as <name>@skills-dir)`, plus `post-trust: re-discover project @skills-dir plugins`; empirically, `/Users/david/one-month-turnaround/.claude/skills/openspec-*` load in this session as bare `openspec-apply-change` etc.). `@skills-dir` skills are **not** namespaced, so they can collide with built-ins — installing via the marketplace avoids that.

Frontmatter: `description` drives model auto-trigger; `disable-model-invocation: true` makes a skill slash-only (verified — the binary carries `(on/name-only locked by frontmatter disable-model-invocation)` and `tool due to disable-model-invocation.`). Per-project disable is `"enabledPlugins": {"<plugin>@<marketplace>": false}`, and the CLI's own guidance is explicit that because settings precedence is **user < project < local**, a user-scope enable must be overridden in `.claude/settings.local.json`, not `~/.claude/settings.json` (verified, quoted from the binary).

### Codex

Codex has a **full parallel plugin/marketplace system** — and, critically, **it reads Claude Code's manifest files**. `codex plugin marketplace add <SOURCE>` accepts "a local path, owner/repo[@ref], HTTPS Git URL, or SSH Git URL" (verified from `--help`, whose own examples include `codex plugin marketplace add ./path/to/marketplace`). The marketplace-manifest resolver tries, in order, `.agents/plugins/marketplace.json`, `.agents/plugins/api_marketplace.json`, **`.claude-plugin/marketplace.json`**, `.cursor-plugin/marketplace.json`; the plugin-manifest resolver tries `.codex-plugin/plugin.json`, **`.claude-plugin/plugin.json`**, `.cursor-plugin/plugin.json` (verified — both filename lists appear as contiguous static-string blobs in the shipping `codex` binary). That means **this repo is already shaped correctly for Codex** with no second manifest and no symlinks. Installed plugins are recorded in `~/.codex/config.toml` as `[marketplaces.<name>] source_type = "local"` / `source = "<path>"` and `[plugins."<name>@<marketplace>"] enabled = true` (verified — that is exactly how `openai-bundled` and `openai-primary-runtime` are wired today).

The standalone path is `$CODEX_HOME/skills/<name>/SKILL.md`, default `~/.codex/skills` (verified — `figma/` and `figma-implement-design/` live there, and the bundled `.system/skill-installer` skill documents "Installs into `$CODEX_HOME/skills/<skill-name>`"). `agents/openai.yaml` inside a skill dir is **UI metadata plus dependency declarations**, not behavior: `interface.display_name`, `short_description`, `icon_small`/`icon_large`, `default_prompt`, and `dependencies.tools` (e.g. the Figma MCP server URL and transport) (verified from `~/.codex/skills/figma/agents/openai.yaml`). Codex **does** honor `disable-model-invocation` (verified — `disable_model_invocation = frontmatter.get("disable-model-invocation")` and the guidance line `disable-model-invocation: true for workflows with side effects`), but with a trap: **plugin-packaged skills are validated to reject it** — `skill \`{name}\` frontmatter field \`disable-model-invocation\` must be false` (verified). Plugin skill frontmatter is also restricted to `{name, description, license, allowed-tools, metadata}` (verified). Project-local config lives under `.codex/` and `.agents/` (`.codex/config.toml`, `.codex/agents`, `.codex/hooks`, `.agents/skills`) (verified from binary strings; not exercised — this repo and `one-month-turnaround` have neither directory). There is no `~/.codex/rules` skill mechanism — `~/.codex/rules/default.rules` is a **command-approval allowlist** (`prefix_rule(pattern=["npm","install"], decision="allow")`), unrelated to skills (verified). Symlinking a skill dir into `~/.codex/skills/` would work, one symlink per skill (inferred — the loader reads `<root>/<entry>/SKILL.md` per directory entry), but the marketplace path is strictly better and is the recommended recipe below.

### T3 Code

**T3 Code is a shell around the real `claude` and `codex` CLIs. It does not have its own agent runtime and it does not have its own skill format.** This is verified three ways. (1) `~/.t3/userdata/settings.json` declares two `providerInstances`: `claudeAgent` with `"binaryPath": "claude"` and `codex` with `"binaryPath": "codex"`, each with a `homePath` (and Codex a `shadowHomePath`) override, both currently empty. (2) `ps aux` shows the process backing *this very session* is `claude --output-format stream-json --verbose --input-format stream-json --effort high --model claude-fable-5[1m] --resume 8d3bd8e6-… --setting-sources=user,project,local --permission-mode bypassPermissions --add-dir /Users/david/one-month-turnaround`, spawned under `/Applications/T3 Code (Alpha).app/…/apps/server/dist/bin.mjs`. (3) The app bundle imports `@anthropic-ai/claude-agent-sdk` (`query`, `Options`, `SlashCommand`, `SettingSource`) and ships a `ClaudeDriver` that "Mirrors `CodexDriver`", with `resolveClaudeSdkExecutablePath` and `makeClaudeEnvironment`.

T3's own skill code exists only to populate its `$` picker, and its source comment states the mechanism precisely: *"Claude Code loads skills from `<config dir>/skills` (user scope), then `<cwd>/.agents/skills` and `<cwd>/.claude/skills` (project scope), one directory per skill with a `SKILL.md` carrying YAML frontmatter. Later roots win on name collisions… The Agent SDK init handshake surfaces skills only as slash commands without their filesystem paths, so the provider snapshot scans the same locations directly, mirroring how the Codex app-server reports its skills."* (verified, quoted from `app.asar`). `<config dir>` is `homePath` → `CLAUDE_CONFIG_DIR` → `~/.claude`. For the Codex provider T3 does not scan at all — it calls the app-server and parses `CodexSkillsListResponse` (verified).

**Practical consequence: nothing T3-specific is needed.** Because T3 passes `--setting-sources=user,project,local`, the spawned CLI reads `~/.claude/settings.json` itself. Empirical proof: this T3-hosted session was launched with **no** `--plugin-dir` arguments (unlike the Claude.app-hosted sessions on this machine, which pass three), yet `codex:rescue`, `codex:gpt-5-4-prompting`, `supabase:supabase`, `supabase:supabase-postgres-best-practices` and the project's `openspec-*` skills are all present (verified). T3 *can* pass `--plugin-dir`, but only for SDK plugins of `type === "local"` (verified: `if (Le.type === "local") V.push("--plugin-dir", Le.path); else throw Error(\`Unsupported plugin type: ${Le.type}\`)`) — that path is not what marketplace installs use. Also note `~/.t3/caches/cursor.json` is just a provider-availability probe for a **disabled** Cursor driver (`"enabled": false, "installed": false, "message": "Cursor is disabled in T3 Code settings."`), alongside identical probes for `grok` and `opencode` — it is not a Cursor rules mechanism (verified). `~/.t3/worktrees/` is empty; T3 sessions write transcripts into the normal `~/.claude/projects/<slug>/<session-id>.jsonl` (verified — this session's file exists there).

---

## 2. Install recipe per environment

### Claude Code

```bash
# 1. Register the repo as a local-path marketplace (user scope).
claude plugin marketplace add /Users/david/david-skills

# 2. Install both plugins. Namespaces become pstack-picks:* and pocock-picks:*.
claude plugin install pstack-picks@david-skills --scope user
claude plugin install pocock-picks@david-skills --scope user

# 3. Confirm.
claude plugin list
claude plugin details pstack-picks     # component inventory + projected token cost
```

Installation writes `enabledPlugins` into `~/.claude/settings.json` and records the marketplace in `~/.claude/plugins/known_marketplaces.json`. Restart the session for skills to appear.

Turn a single plugin off **in one project only** — put the `false` in the project's *local* settings, because user-scope enables are overridden only by the more specific source:

```jsonc
// <project>/.claude/settings.local.json
{ "enabledPlugins": { "pocock-picks@david-skills": false } }
```

Equivalently `claude plugin disable pocock-picks --scope local` from inside the project (inferred — flag documented in `--help`, not executed here).

After editing skills in the repo, re-sync with `claude plugin marketplace update david-skills` then `claude plugin update <plugin>` (a restart is required to apply). For fast iteration on a single skill, `~/.claude/skills/<name>/` auto-loads as `<name>@skills-dir` with no marketplace step — but those skills are **unnamespaced** and will shadow/collide with built-ins such as `code-review`.

### Codex

Do **not** symlink. Codex reads this repo's existing `.claude-plugin/` manifests directly:

```bash
codex plugin marketplace add /Users/david/david-skills
codex plugin list --marketplace david-skills --available
codex plugin add pstack-picks@david-skills
codex plugin add pocock-picks@david-skills
```

That writes `[marketplaces.david-skills] source_type = "local"` and `[plugins."pstack-picks@david-skills"] enabled = true` into `~/.codex/config.toml`. Start a **new thread** afterwards — Codex only picks up new skills on a fresh session (verified from its own plugin-creator guidance: *"Prompt the user to use a new thread to try the updated plugin, so that Codex picks up new skills"*). During local iteration Codex requires a version cachebuster before reinstall (`0.1.0` → `0.1.0+codex.local-<timestamp>`); the bundled `plugin-creator` skill's `scripts/` automate that.

Two gotchas that decide whether this works on the first try:

- **`disable-model-invocation: true` is rejected by Codex's plugin validation.** Any slash-only skill must either drop the key for the Codex install or be shipped standalone instead.
- **Plugin skill frontmatter is restricted to `name`, `description`, `license`, `allowed-tools`, `metadata`.** Extra top-level keys fail validation.

Fallback if the marketplace route is refused — one symlink **per skill directory**, not one for the pack (the loader enumerates `<root>/<entry>/SKILL.md`):

```bash
for d in /Users/david/david-skills/plugins/*/skills/*/; do
  ln -s "${d%/}" ~/.codex/skills/"$(basename "$d")"
done
```

This loses namespacing (names go bare and can collide with `~/.codex/skills/.system/*`) but preserves `disable-model-invocation`.

### T3 Code

**Nothing extra is required.** T3 spawns the same `claude` binary with `--setting-sources=user,project,local`, so the Claude Code install above is picked up automatically on the next T3 thread. Likewise, the Codex install above is what T3's Codex provider will see. Restart the T3 thread (not the app) after installing.

Two knobs worth knowing: `~/.t3/userdata/settings.json` → `providerInstances.claudeAgent.config.homePath` overrides `CLAUDE_CONFIG_DIR` (leave empty to keep `~/.claude`), and `~/.t3/userdata/client-settings.json` → `"showSkillsInSlashMenu": true` controls whether skills appear in the `$` picker (already true).

---

## 3. Feature-support matrix

| Mechanism | Claude Code | Codex | T3 Code |
|---|---|---|---|
| `SKILL.md` frontmatter `description` auto-trigger | **yes** — native selection surface (verified) | **yes** — `SkillFrontmatter` requires name+description (verified) | **yes** — same `claude` process (verified) |
| `disable-model-invocation` | **yes** — binary carries the locked/name-only paths (verified) | **partial** — honored standalone; **plugin validation rejects `true`** (verified) | **yes** — same `claude` process (verified) |
| Slash-command invocation of a skill | **yes** — `/<plugin>:<skill>` (verified in this session) | **yes** — skill mentions / `skill://` identifiers (verified) | **yes** — plus `$` picker, `showSkillsInSlashMenu` (verified) |
| `Agent` subagent spawn with `model` selection | **yes** — `Agent(subagent_type, model)` (verified, in use here) | **partial** — `spawn_agent` with a `model` field, needs `features.multi_agent = true`; **OpenAI models only**, so no cross-family judging (verified) | **yes** — same `claude` process (verified) |
| `isolation: "worktree"` | **yes** — first-class Agent param + `EnterWorktree` (verified) | **no** — no isolation param on `spawn_agent`; must shell out to `git worktree` (verified by absence in binary) | **yes** — same Agent contract; `~/.t3/worktrees/` exists (verified) |
| `run_in_background` | **yes** — Agent + Bash both take it (verified) | **partial** — `spawn_agent` is async with `wait_agent`/`send_message`, but no `run_in_background` flag on shell calls (verified) | **yes** — same `claude` process (verified) |
| `AskUserQuestion` | **yes** — native tool (verified) | **partial** — equivalent is `request_user_input` / `RequestUserInput`, different name and shape (verified) | **yes** — T3 intercepts `AskUserQuestion` and emits a `user-input.requested` runtime event (verified in `app.asar`) |
| `PreToolUse` hooks in `.claude/settings.json` | **yes** — `PreToolUse` in the hook-event set (verified) | **no** — Codex has the same event names but configures them in `config.toml` / `.codex/hooks/hooks.json`, and never reads `.claude/settings.json` (verified) | **yes** — same `claude` process, `--setting-sources` includes project+local (verified) |
| Reading `~/.claude/projects/*/*.jsonl` transcripts | **yes** — 89 session files present for this project alone (verified) | **no** — Codex history is `~/.codex/sessions/**/rollout-*.jsonl` + `thread_history_1.sqlite`; it never writes to `~/.claude/projects` (verified) | **yes** — T3 sessions write to the standard path; this session's file is there (verified) |
| `$TMPDIR` HTML output | **yes** — `$TMPDIR` set, no restriction (verified) | **yes** — `Tmpdir` is a recognized sandbox root (verified) | **yes** — same `claude` process (verified) |
| Network CDN fetch | **yes** — no default egress block (verified) | **partial** — `sandbox_mode = "workspace-write"` plus a network policy/allowlist; unlisted hosts need escalation (verified from config + binary) | **yes** — same `claude` process (verified) |
| `gh` CLI | **yes** — `gh` 2.95.0 on PATH (verified) | **yes** — same PATH; `GH_PAGER` handled in-binary (verified) | **yes** — same shell (verified) |
| `jq` | **yes** — `jq-1.7.1-apple` at `/usr/bin/jq` (verified) | **yes** — same PATH (verified) | **yes** — same shell (verified) |
| Skill-to-skill composition ("call the Skill tool") | **yes** — `Skill` tool (verified, in use here) | **partial** — `skills.read` on `skill://` identifiers; literal "use the Skill tool" prose will not map (verified) | **yes** — same `claude` process (verified) |

---

## 4. Per-skill portability

Judged from the mechanisms each skill needs, per `/tmp/pstack-audit/out/C-pstack-catalog.md` and `/tmp/mp-audit/out/E-pocock-catalog.md`. The ported files themselves were not read.

**T3 is identical to Claude Code in every row** — it is the same binary — so the T3 column is a restatement, not an independent finding.

### pstack-picks

| Skill | Pack | Claude Code | Codex | T3 | Blocking reason if not full |
|---|---|---|---|---|---|
| worktree-cleanup | pstack | full | full | full | Plain `git worktree` shell work; portable. (Catalog lists it as a poteto-mode playbook, not a standalone skill — confirm what shipped.) |
| create-verification-skill | pstack | full | partial | full | Codex: slash-only rejected under plugin install; the generated skill is written to a Claude/Cursor skills path Codex will not load. |
| show-me-your-work | pstack | full | **blocked** | full | Codex: reads `~/.claude/projects` transcripts (absent) **and** mandates a judge on a different model family. |
| principle-prove-it-works | pstack | full | partial | full | Codex: `disable-model-invocation: true` rejected by plugin validation → becomes model-invocable. |
| recall | pstack | full | **blocked** | full | Codex: transcripts live in `~/.codex/sessions`, not `~/.claude/projects`; the skill has nothing to mine. |
| session-pickup | pstack | full | **blocked** | full | Same transcript-path problem as `recall`. |
| automate-me | pstack | full | **blocked** | full | Codex: transcripts + `AskUserQuestion` + worktree isolation + writes skills to a Claude path — four simultaneous gaps. |
| principle-encode-lessons-in-structure | pstack | full | partial | full | Codex: slash-only rejected under plugin install. |
| unslop | pstack | full | full | full | — (prose-only, model-invocable, no gated mechanisms) |
| principle-sequence-verifiable-units | pstack | full | partial | full | Codex: slash-only rejected under plugin install. |
| maintain-verification-skill | pstack | full | partial | full | Codex: slash-only; also edits a verify-skill directory under a Claude-shaped path. |
| blast-radius | pstack | full | partial | full | Codex: slash-only; step-6 escalation to `arena` degrades with it. |
| arena | pstack | full | partial | full | Codex: no `isolation: "worktree"` and no `run_in_background`; cross-family cross-judge unavailable. |
| figure-it-out | pstack | full | partial | full | Codex: nests `arena`/`architect` (worktree + background) and `show-me-your-work` (transcripts). |
| principle-separate-before-serializing-shared-state | pstack | full | partial | full | Codex: slash-only rejected under plugin install. |
| principle-guard-the-context-window | pstack | full | partial | full | Codex: slash-only rejected under plugin install. |
| interrogate | pstack | full | **blocked** | full | Codex can only spawn OpenAI models; multi-model adversarial review collapses to one family. |
| principle-make-operations-idempotent | pstack | full | partial | full | Codex: slash-only rejected under plugin install. |
| architect | pstack | full | partial | full | Codex: slash-only, plus the nested `arena` worktree/background mechanisms. |
| swarm | pstack | **partial** | partial | **partial** | Ships Cursor cloud agents (`environment: "cloud"`, `cloud_base_branch`) as the default — must be retargeted to local subagents in all three. Codex additionally lacks worktree isolation. |
| reflect | pstack | full | **blocked** | full | Codex: transcript mining + cross-family subagents + writes skills to Claude paths. |

### pocock-picks

| Skill | Pack | Claude Code | Codex | T3 | Blocking reason if not full |
|---|---|---|---|---|---|
| wizard | pocock | full | full | full | — (bash + `gh`, both present everywhere) |
| git-guardrails-claude-code | pocock | full | **blocked** | full | Codex never reads `.claude/settings.json`; its hooks are `config.toml` / `.codex/hooks`. A Codex port is a rewrite, not a config change. |
| migrate-to-shoehorn | pocock | full | full | full | — |
| diagnosing-bugs | pocock | full | full | full | — |
| domain-modeling | pocock | full | full | full | — |
| prototype | pocock | full | full | full | — |
| grilling | pocock | full | partial | full | Codex: opportunistic subagents need `spawn_agent`; the skill's Task-tool prose does not map. |
| writing-for-agents | pocock | full | full | full | — |
| resolving-merge-conflicts | pocock | full | full | full | — |
| setup-pre-commit | pocock | full | full | full | — (husky git hooks, not harness hooks) |
| teach | pocock | full | partial | full | Codex: slash-only rejected under plugin install. |
| codebase-design | pocock | full | partial | full | Codex: the DESIGN-IT-TWICE 3+ parallel fan-out plus Skill-tool composition need retargeting. |
| wait-what | pocock | full | partial | full | Codex: slash-only rejected under plugin install. |
| handoff | pocock | full | partial | full | Codex: slash-only rejected under plugin install. |
| improve-codebase-architecture | pocock | full | partial | full | Codex: slash-only; the Tailwind + Mermaid CDN fetch may also need sandbox escalation. |
| code-review | pocock | full | partial | full | Namespaced `pocock-picks:code-review`, so no collision with the built-in `/code-review` — **unless** installed via `~/.claude/skills/`, where it would shadow it. Codex: subagent retarget. |
| grill-with-docs | pocock | full | partial | full | Codex: slash-only + Skill-tool composition of `grilling` + `domain-modeling`. |
| grill-me | pocock | full | partial | full | Codex: slash-only + Skill-tool composition. |
| tdd | pocock | full | partial | full | Codex: Skill-tool composition of `codebase-design`. |
| setup-matt-pocock-skills | pocock | full | partial | full | Codex: slash-only; also appends an "## Agent skills" block to `CLAUDE.md`, which Codex ignores (it reads `AGENTS.md`). |

### Counts

| | full | partial | blocked |
|---|---|---|---|
| **Claude Code** | 40 | 1 | 0 |
| **Codex** | 10 | 24 | 7 |
| **T3 Code** | 40 | 1 | 0 |

The single Claude Code / T3 partial is `swarm` (Cursor cloud agents). Codex's 7 blocked skills cluster on exactly two causes: **transcript location** (`show-me-your-work`, `recall`, `session-pickup`, `automate-me`, `reflect`) and **single model family** (`interrogate`, and again `show-me-your-work`), plus **`.claude/settings.json` hooks** (`git-guardrails-claude-code`). Codex's 24 partials are dominated by one mechanical cause: `disable-model-invocation: true` is rejected by Codex plugin validation. If that one key is stripped in a Codex-specific build of the packs, roughly two-thirds of the partials become full.

---

## 5. Open questions

1. **Does `codex plugin marketplace add` actually accept this repo's `.claude-plugin/marketplace.json`?** The filename appears in the binary's manifest-candidate list alongside `.codex-plugin/` and `.cursor-plugin/`, and `plugin.json` resolution shows the same three-way fallback — but the command was not run, because it writes `~/.codex/config.toml`, which this investigation was scoped out of. Check with:
   `codex plugin marketplace add /Users/david/david-skills && codex plugin list --marketplace david-skills --available --json`
2. **Does Codex's Rust loader enforce `disable-model-invocation: false` for plugin skills, or only the Python validator?** The rejection message was found in bundled Python validation (`plugin-creator`), while `SkillFrontmatter` in the Rust core also parses the key. Check by attempting `codex plugin add pstack-picks@david-skills` with a slash-only skill present and reading the error.
3. **Exact stored shape of a local-path marketplace in `~/.claude/plugins/known_marketplaces.json`.** Both `"local"` and `"directory"` appear as source-kind literals in the binary; only the `{"source":"github","repo":…}` form is observable on this machine today. Check by running the step-1 install and then `cat ~/.claude/plugins/known_marketplaces.json`.
4. **Whether Codex honors project-local `.agents/skills/` in this repo layout.** The path appears in the binary's project-config string blob, but neither `/Users/david/david-skills` nor `/Users/david/one-month-turnaround` has `.agents/` or `.codex/`, so it was never exercised. Check by creating `<repo>/.agents/skills/<name>/SKILL.md` and running `codex` in that directory.
5. **Whether T3's Codex provider surfaces plugin-namespaced skills the same way as Claude's.** T3 gets Codex skills from `CodexSkillsListResponse` over the app-server rather than by scanning, so its namespacing behavior was not observed. Check by inspecting `~/.t3/caches/codex.json` → `.skills[]` after the Codex install (that array is currently populated only for enabled providers).
6. **Whether `swarm`'s Cursor cloud-agent default survived the port.** Judged from the catalog, not from the ported file. Check `plugins/pstack-picks/skills/swarm/SKILL.md` for `environment: "cloud"` / `cloud_base_branch`.
7. **`worktree-cleanup` and `session-pickup` provenance.** The pstack catalog lists both as poteto-mode *playbooks*, not standalone skills, so their mechanism profiles here are inferred from neighbours. Check the ported `SKILL.md` files directly.
