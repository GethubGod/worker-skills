# Porting notes — `pocock-picks`

Vendored from `github.com/mattpocock/skills`, plugin **v1.2.3**, commit `6654f6b60cd9d5be8b54c6fafe44346dabeb3b76`.

Every file is a byte-for-byte copy of upstream **except** the edits listed in section 1. The point of that restraint is that `diff -ru` against a fresh upstream clone stays short enough to read, so re-syncing (section 4) is mechanical.

---

## 1. Edits table

| File | Edit | Reason |
| --- | --- | --- |
| `skills/grill-me/SKILL.md` | `Call the Skill tool with "grilling"` → `"pocock-picks:grilling"` | Inside a plugin, Claude Code addresses sibling skills by their namespaced id. This skill's entire body is that one line; if the name doesn't resolve, the skill does nothing. |
| `skills/grill-with-docs/SKILL.md` | `for "grilling" and "domain-modeling"` → `for "pocock-picks:grilling" and "pocock-picks:domain-modeling"` | Same — the whole body is one invocation line. |
| `skills/improve-codebase-architecture/SKILL.md` | 4× Skill-tool targets namespaced (`codebase-design` ×2, `grilling`, `domain-modeling`); 1× `` `/codebase-design` `` → `` `/pocock-picks:codebase-design` `` | Invocation targets + a vocabulary pointer the agent is told to load. |
| `skills/improve-codebase-architecture/HTML-REPORT.md` | 3× `` `/codebase-design` `` → `` `/pocock-picks:codebase-design` `` | Same pointer, repeated in the report-authoring rules. |
| `skills/tdd/SKILL.md` | Skill-tool target `codebase-design` namespaced; `` see the `code-review` skill `` → `` `pocock-picks:code-review` `` | The first is an invocation. The second is prose, but `code-review` is exactly the ambiguous name (see below), so it is disambiguated deliberately. |
| `skills/code-review/SKILL.md` | `run /setup-matt-pocock-skills` → `run /pocock-picks:setup-matt-pocock-skills` | An instruction for the *human* to type a slash command; the bare form does not exist once installed as a plugin. |
| `skills/code-review/SKILL.md` | **Added** a 2-line blockquote at the top of the body distinguishing this skill from Claude Code's built-in `/code-review` and routing bug-hunting to the built-in | Name collision. See section 1a. |
| `skills/setup-matt-pocock-skills/SKILL.md` | **Added** a 2-line blockquote at the top of the body recommending the **Local markdown** tracker option | The target repos have no issue tracker (0 GitHub issues ever in two of three). Section A otherwise defaults to GitHub, which would produce a config whose every labelled write fails. |
| `skills/setup-matt-pocock-skills/domain.md` | 4× `` `/domain-modeling` ``, `` `/grill-with-docs` ``, `` `/improve-codebase-architecture` `` namespaced | This template is copied verbatim into the user's repo as `docs/agents/domain.md`, where downstream agents read it as an address to invoke. Bare names would be dead pointers. |
| `skills/setup-pre-commit/SKILL.md` | **Added** `disable-model-invocation: true` to frontmatter | Deliberate deviation from upstream. See section 1b. |
| `skills/setup-pre-commit/agents/openai.yaml` | **Added** `policy: allow_implicit_invocation: false` | The Codex analog of the same flag; upstream pairs the two on every user-invoked skill, so this keeps the two harnesses consistent. |

Nothing else was touched. No directory was renamed, no file added inside a skill directory, no file removed.

### 1a. The `code-review` collision

Claude Code ships a built-in `/code-review`. Upstream's `code-review` does a **different job**: two axes, Standards (repo conventions, plus a 12-item Fowler smell baseline) and Spec (does the diff match the originating issue), each in its own subagent, reported side by side and deliberately never re-ranked against each other. The built-in hunts correctness bugs — null paths, races, off-by-one.

Because this is a **plugin**, the vendored copy is addressed as `pocock-picks:code-review` and does **not** shadow the built-in; both remain reachable. (Via the alternative `npx skills add` install route the local file *does* shadow the built-in — that is the route this vendoring avoids.) The directory is deliberately **not** renamed, so the upstream diff stays readable.

One accuracy note: the upstream *docs page* says the skill routes bug-hunting to the built-in, but the shipped `SKILL.md` never actually says so. The added note makes that routing explicit in the skill itself rather than only in prose the agent never loads.

### 1b. `setup-pre-commit` — deliberate deviation from upstream

Upstream ships this **model-invocable**, and it is the most invasive skill in the repo per line of code: it installs `husky`, `lint-staged` and `prettier` as devDependencies, runs `npx husky init`, writes `.husky/pre-commit`, `.lintstagedrc` and (if absent) `.prettierrc`, modifies `package.json`, then **stages everything and commits**. A description match on "add pre-commit hooks" is enough to fire all of that.

Adding `disable-model-invocation: true` makes it user-invoked only. Cost of the deviation: it will no longer auto-fire, and — per the known harness bug — a user-invoked skill is omitted from the model-visible skill list, so the agent may report it as "not installed". Type `/pocock-picks:setup-pre-commit` to run it.

---

## 2. Cross-reference rule applied

**Rewrite** a bare skill name to `pocock-picks:<name>` when it is an **address** — something the agent or user is being told to invoke or load:

- Skill-tool invocation targets: `Call the Skill tool with "X"`.
- Slash commands aimed at the human: ``tell the user to run `/X` ``.
- `/X`-prefixed pointers naming a skill as the source of vocabulary the agent must reach for.

**Leave bare** when the name is not an address:

| Left bare | Why |
| --- | --- |
| YAML `name:` in every `SKILL.md` frontmatter | The harness applies the namespace; writing it into `name:` would double-prefix the id. |
| Ordinary English that collides with a skill name — "prototype", "implementation", "teach", "a handoff document", "wizard" as the generated artifact, "triage" as a verb | Prose, not an address. |
| Paths and URLs — `/prototype/<name>` in `prototype/UI.md` | A route, not a skill. |
| Intra-skill relative links — `[SKILL](SKILL.md)`, `[template.sh](template.sh)`, `[triage-labels.md](./triage-labels.md)` | Relative file links inside one skill directory; they resolve fine. |
| Names of skills **not** in these 20 — `triage`, `to-spec`, `to-tickets`, `implement`, `wayfinder`, `research`, `ask-matt`, `to-questionnaire` | Namespacing them would promise a skill this plugin does not install. They stay bare so the reference reads as "if you also have X". |
| `wizard/template.sh:4` — `# Generated by the /wizard skill.` | Deliberate exception. Provenance prose baked into a generated artifact, not an instruction to any agent; keeping `template.sh` byte-identical to upstream is worth more. |

**Rewritten references, complete list (16 across 7 files):**

| File:line | Before | After |
| --- | --- | --- |
| `grill-me/SKILL.md:7` | `"grilling"` | `"pocock-picks:grilling"` |
| `grill-with-docs/SKILL.md:7` | `"grilling"`, `"domain-modeling"` | `"pocock-picks:grilling"`, `"pocock-picks:domain-modeling"` |
| `improve-codebase-architecture/SKILL.md:13` | `"codebase-design"` | `"pocock-picks:codebase-design"` |
| `improve-codebase-architecture/SKILL.md:54` | `` `/codebase-design` `` | `` `/pocock-picks:codebase-design` `` |
| `improve-codebase-architecture/SKILL.md:64` | `"grilling"` | `"pocock-picks:grilling"` |
| `improve-codebase-architecture/SKILL.md:66` | `"domain-modeling"` | `"pocock-picks:domain-modeling"` |
| `improve-codebase-architecture/SKILL.md:71` | `"codebase-design"` | `"pocock-picks:codebase-design"` |
| `improve-codebase-architecture/HTML-REPORT.md:42,108,123` | `` `/codebase-design` `` ×3 | `` `/pocock-picks:codebase-design` `` ×3 |
| `tdd/SKILL.md:26` | `"codebase-design"` | `"pocock-picks:codebase-design"` |
| `tdd/SKILL.md:38` | `` `code-review` `` | `` `pocock-picks:code-review` `` |
| `code-review/SKILL.md:13` | `` `/setup-matt-pocock-skills` `` | `` `/pocock-picks:setup-matt-pocock-skills` `` |
| `setup-matt-pocock-skills/domain.md:11` | `` `/domain-modeling` ``, `` `/grill-with-docs` ``, `` `/improve-codebase-architecture` `` | namespaced |
| `setup-matt-pocock-skills/domain.md:45` | `` `/domain-modeling` `` | `` `/pocock-picks:domain-modeling` `` |

(Line numbers are post-edit; `code-review/SKILL.md` and `setup-matt-pocock-skills/SKILL.md` shifted by the added notes.)

---

## 3. Environment notes per skill

All 20 carry an `agents/openai.yaml`, so all 20 are Codex-installable by copying the skill directory to `~/.codex/skills/<name>/`. **But Codex has no plugin namespace**, so on Codex the sibling references must be read back to their bare names — the four composition skills below will not resolve `pocock-picks:` prefixes there.

| Skill | Claude Code | Codex | Notes |
| --- | --- | --- | --- |
| `wizard` | works as-is | works as-is | Generated wizard needs `gh` for any stage writing a GitHub secret; degrades to a warning without it. Never run the generated script end-to-end from an agent — it blocks on input. |
| `git-guardrails-claude-code` | works as-is | **Claude-Code-only** | Writes a `PreToolUse` hook into `.claude/settings.json` (or `~/.claude/settings.json`) and a script into `.claude/hooks/`. Codex has no equivalent hook surface. Needs `jq`. See section 3a. |
| `migrate-to-shoehorn` | works as-is | works as-is | Adds `@total-typescript/shoehorn`. TypeScript + `*.test.ts`/`*.spec.ts` only. See section 3b for target counts. |
| `diagnosing-bugs` | works as-is | works, but over-fires | Known to over-trigger on GPT-5.6-class models — it builds a mock reproduction before answering a plain question. Say "just answer, don't diagnose". Ships `scripts/hitl-loop.template.sh`. |
| `domain-modeling` | works as-is | works as-is | Writes `CONTEXT.md` + `docs/adr/NNNN-slug.md` lazily. No prerequisite. |
| `prototype` | works as-is | works as-is | UI branch assumes the project already has a routing convention. |
| `grilling` | works as-is | works as-is | Dispatches fact-finding subagents; needs a harness with subagents for that half. Unbounded by policy. |
| `writing-for-agents` | works as-is | works as-is | Pure reference. |
| `resolving-merge-conflicts` | works as-is | works as-is | Discovers the project's own checks. Nothing to configure. |
| `setup-pre-commit` | needs the frontmatter edit (applied) | needs the `openai.yaml` policy edit (applied) | Node/npm-family repo with `package.json` + a lockfile. Installs 3 devDeps and makes a commit. |
| `teach` | works as-is | works as-is | Needs a directory you will give over to one topic. Known bug: files sometimes land in `~/.claude/skills` rather than cwd — check before letting it write. |
| `codebase-design` | works as-is | works as-is | Reference, not a driver. `DESIGN-IT-TWICE.md` fans out 3+ parallel subagents — always run it under a driver skill. |
| `wait-what` | works as-is | works as-is | Degrades (does not fail) without a `CONTEXT.md`. |
| `handoff` | works as-is | works, with a caveat | Writes to the OS temp dir. Codex is the reported case of temp being cleared between sessions — copy the file somewhere durable if the next session isn't within the hour. |
| `improve-codebase-architecture` | works as-is | works as-is (v1.2.3 stripped Claude-specific agent-type names) | Report loads Tailwind + Mermaid from CDNs and breaks **silently** offline; the agent can't see this because it never renders the page. Ask for inline CSS if that matters. |
| `code-review` | works as-is, namespaced alongside the built-in | works as-is | Spec axis needs a findable spec (skipped, not invented, if absent). **Watch the agent count** — the subagent briefs don't forbid delegation and a 50+ agent fan-out has been reported. |
| `grill-with-docs` | needs `grilling` + `domain-modeling` (both vendored here) | resolve the `pocock-picks:` prefix back to bare | Body is one invocation line; without both siblings it does nothing. |
| `grill-me` | needs `grilling` (vendored here) | resolve the prefix back to bare | Same. In a working directory `grill-with-docs` is strictly better — same interview, plus a paper trail. |
| `tdd` | needs `codebase-design` (vendored here) | resolve the prefix back to bare | Framework- and language-agnostic despite TS/Jest-shaped examples. |
| `setup-matt-pocock-skills` | works as-is | works, with a known gap | Picks `CLAUDE.md` over `AGENTS.md` by *existence*, not by running harness — a Codex user in a repo with a stale `CLAUDE.md` gets the block where Codex never reads it. |

**Claude-Code-only: `git-guardrails-claude-code`, and only that one.** Everything else is portable; the four composition skills (`grill-me`, `grill-with-docs`, `tdd`, `improve-codebase-architecture`) plus `code-review` and `setup-matt-pocock-skills/domain.md` need the `pocock-picks:` prefix stripped when installed into `~/.codex/skills/`.

### 3a. `jq` and the guardrails blocked-command list

`which jq` → `/usr/bin/jq`, version `jq-1.7.1-apple`. **Installed; the hook will work.**

`scripts/block-dangerous-git.sh` reads the tool-input JSON via `jq -r '.tool_input.command'` and greps the command against these nine patterns, exiting **2** with a `BLOCKED:` message on stderr for the first match:

1. `git push`
2. `git reset --hard`
3. `git clean -fd`
4. `git clean -f`
5. `git branch -D`
6. `git checkout \.`
7. `git restore \.`
8. `push --force`
9. `reset --hard`

Two things to know before installing it. It is `grep -qE` against a raw string, so it is trivially evaded (`git  push` with two spaces, an alias, `git -C dir push` still matches "git push" but `git push` inside a heredoc or a script file does not). And patterns 1 and 6–9 are unanchored substrings, so any command line *containing* `git push` — including `echo "don't git push"` — is blocked. A `deny` list in `settings.json` is the more native and more robust route for the same job; this hook is worth installing only if you want the blocking message fed back to the agent.

### 3b. `migrate-to-shoehorn` — target counts in these repos

From the audit:

| Repo | Pattern | Count | Shoehorn replacement |
| --- | --- | --- | --- |
| Nail It | `as X` in tests | **2,281** | `fromPartial()` |
| Nail It | `as unknown as` in tests | **180** | `fromAny()` |
| Smelter | `as any` in tests | **75** | `fromAny()` / `fromPartial()` |

That is a large mechanical migration and a new dependency (`@total-typescript/shoehorn`). Scope it to one test directory at a time; the skill has no batching or resume story. Test code only — the skill itself says never use shoehorn in production code.

---

## 4. Upstream sync recipe

These are editable copies, so `npx skills update` does not reach them and cannot undo the edits. Re-pulling is manual and deliberately cheap.

```bash
# 1. Fresh upstream clone at a known commit
git clone https://github.com/mattpocock/skills /tmp/mp-upstream
git -C /tmp/mp-upstream log --oneline -1          # note the new sha for PORTING.md

# 2. See exactly what changed upstream since the vendored commit,
#    limited to the 20 paths we carry
git -C /tmp/mp-upstream diff 6654f6b60cd9d5be8b54c6fafe44346dabeb3b76..HEAD -- \
  skills/engineering/wizard \
  skills/misc/git-guardrails-claude-code \
  skills/misc/migrate-to-shoehorn \
  skills/engineering/diagnosing-bugs \
  skills/engineering/domain-modeling \
  skills/engineering/prototype \
  skills/productivity/grilling \
  skills/productivity/writing-for-agents \
  skills/engineering/resolving-merge-conflicts \
  skills/misc/setup-pre-commit \
  skills/productivity/teach \
  skills/engineering/codebase-design \
  skills/productivity/wait-what \
  skills/productivity/handoff \
  skills/engineering/improve-codebase-architecture \
  skills/engineering/code-review \
  skills/engineering/grill-with-docs \
  skills/productivity/grill-me \
  skills/engineering/tdd \
  skills/engineering/setup-matt-pocock-skills

# 3. Snapshot our current deltas BEFORE overwriting, so nothing is lost
cd /Users/david/david-skills/plugins/pocock-picks
git diff --no-index /tmp/mp-upstream/skills/engineering /dev/null >/dev/null 2>&1 || true
# per-skill, e.g.:
diff -ru /tmp/mp-upstream/skills/engineering/tdd skills/tdd > /tmp/tdd.patch

# 4. Re-copy the changed skills flat into skills/<name>/ (bucket prefix dropped)
cp -R /tmp/mp-upstream/skills/<bucket>/<name> skills/<name>

# 5. Re-apply the edits from section 1. Sanity-check with:
grep -rn 'Skill tool with "' skills/          # every target must carry pocock-picks:
grep -rn 'disable-model-invocation' skills/setup-pre-commit/SKILL.md
grep -rn 'allow_implicit_invocation' skills/setup-pre-commit/agents/openai.yaml
grep -n  'built-in' skills/code-review/SKILL.md
grep -n  'Local markdown is the recommended' skills/setup-matt-pocock-skills/SKILL.md

# 6. Validate and update the commit sha recorded in README.md and at the top of this file
claude plugin validate /Users/david/david-skills/plugins/pocock-picks
```

Note the structural difference from upstream: upstream nests skills under `skills/{engineering,productivity,misc}/`, this plugin flattens them to `skills/<name>/`. That flattening is why step 4 drops the bucket segment, and it is the reason a naive `git diff` between the two trees is useless — diff per skill directory instead.

Watch for these three upstream changes in particular, because each would silently break an edit: a rename of any of the 20 directories; a new `Call the Skill tool with "X"` line added to a vendored skill (it would land un-namespaced); and upstream adding its own `disable-model-invocation` handling to `setup-pre-commit` (then drop the local deviation rather than carrying it twice).
