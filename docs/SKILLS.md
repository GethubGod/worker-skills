# Skills reference

Every skill in this marketplace: what it does, how it starts, and when it is worth reaching for.
Three plugins ship here. `pstack-picks` has 21 skills, `pocock-picks` has 20, and `luna-terra` has one
skill and one slash command. That is 42 skills plus one command.

## How skills run

A skill is a folder with a `SKILL.md` file: a name, a description, and a page of instructions.

Skills start in one of two ways. Some fire on their own when the description matches what you asked for
or what the agent is about to touch. Others run only when you type them, because their frontmatter
carries `disable-model-invocation: true`. Typed skills tend to have side effects, spend money on
parallel agents, or carry judgment you should opt into.

Only each skill's name and description stay loaded in context, roughly 40 to 60 tokens each. The full
instructions load when the skill runs, so a large installed set is cheap until you use it. Run
`claude plugin details <plugin>` for the real per-plugin number.

One quirk: typed skills are left out of the model-visible list, so the agent may say one is not
installed. Type it anyway.

## Skills you type

Twenty-eight skills and one command only run when you ask for them by name.

### Starting work

**`/pstack-picks:architect`**
Sketches types, function signatures, and module boundaries with empty bodies before any code is
written, then implements against that sketch.
Use it when: you are adding a subsystem and the shape is not obvious; two features need to share a
boundary and you want it named first; you have started the same refactor twice and both attempts drifted.
Caveat: it runs `arena` inside itself, so a single call fans out several parallel agents. Not for a
one-file change.

**`/pstack-picks:figure-it-out`**
Designs a playbook first, then runs it: phases, a definition of done you can check, a hypothesis loop,
and a decision log.
Use it when: a migration touches a hundred call sites; a multi-part change has no obvious first step;
you are going to walk away and want to audit the run afterwards.
Caveat: the heaviest skill in the pack, and it deliberately biases toward more rigor. On a single bug
or a small feature it is overkill, and it says so itself.

**`/pocock-picks:grill-me`**
Interviews you round after round about a plan, mapping decisions as a tree and asking every question
whose prerequisites are already settled.
Use it when: you have a rough plan and want the holes found before you build; you are choosing between
two designs; a spec keeps changing because nobody pinned the assumptions.
Caveat: unbounded by design. It stops when there are no open questions left, not when you get tired.

**`/pocock-picks:grill-with-docs`**
The same interview, plus it writes the glossary and the decision records as the answers land.
Use it when: you are in a real repo rather than thinking out loud; the terms you are arguing about
deserve a written definition; a future reader will ask why you picked this.
Caveat: in a working directory this is strictly better than `grill-me`, same interview and a paper
trail. It writes `CONTEXT.md` and files under `docs/adr/`.

**`/pocock-picks:setup-matt-pocock-skills`**
One-time repo configuration for the `pocock-picks` skills: where issues live, the triage label names,
and where the domain docs go.
Use it when: before the first run of `code-review`, which needs the issue tracker file; when a repo
has no `CONTEXT.md` convention yet.
Caveat: writes `docs/agents/*.md` and adds an "Agent skills" block to whichever of `CLAUDE.md` or
`AGENTS.md` already exists. It picks by which file exists, not by which agent you run.

**`/pocock-picks:setup-pre-commit`**
Installs Husky, lint-staged, and Prettier, writes a pre-commit hook that formats, typechecks, and
tests, then commits the setup.
Use it when: a Node repo has no commit-time checks; formatting arguments keep showing up in diffs.
Caveat: installs three dev dependencies, edits `package.json`, and makes a commit. This pack made it
typed on purpose. Upstream ships it firing on its own, where a stray match on "add pre-commit hooks"
runs all of that.

### Understanding a codebase

**`/pocock-picks:improve-codebase-architecture`**
Scans for shallow modules worth deepening, renders the candidates as an HTML report with before and
after diagrams, then interviews you through whichever one you pick.
Use it when: a subsystem is painful to change and you cannot say why; you want a visual case for a
refactor to show someone; recent commits keep landing in the same few files.
Caveat: the report pulls Tailwind and Mermaid from public CDNs and breaks silently offline. The agent
never renders the page, so it cannot tell you. Ask for inline CSS if you work without network.

**`/pstack-picks:blast-radius`**
Finds what a change breaks somewhere else, then proves the single fact the change is safe because of
by running code rather than writing a paragraph.
Use it when: a small diff makes you nervous; you are changing something a lot of callers depend on;
you touched a shared type, a wire format, or a database column.
Caveat: it will not hand you a tidy writeup. If it cannot prove the safety fact cheaply, it marks it
unproven and says so, which is the point.

### Verifying and reviewing

**`/pstack-picks:interrogate`**
Sends the same diff and rubric to several reviewer models at once, then gives you one verdict sorted
into act on, consider, noted, and dismissed.
Use it when: a change touches authentication, permissions, money, or a schema contract; you wrote it
yourself and cannot review it neutrally; two people disagree about whether it is safe.
Caveat: the value comes from having a reviewer outside the model family that wrote the code, which
needs the Codex plugin installed. Without it the panel falls back to same-family reviewers and says so.

**`/pstack-picks:create-verification-skill`**
Reads your repo and generates a project-local skill that can launch the app, drive one feature the way
a user would, and capture evidence.
Use it when: a project has no scripted way to prove the UI or CLI actually works; you keep verifying by
hand; you want an agent to be able to check its own work.
Caveat: it needs the app to build and start first, and it proves its own output by running it once
before handing it over. The generated skill lands in `.claude/skills/verify-<app>/`.

**`/pstack-picks:maintain-verification-skill`**
Audits a verification skill against the current code: one reader per feature, one live pass driving
every feature, at most one pull request of proven corrections.
Use it when: the feature map has gone stale; a verification recipe stopped working; you want a periodic
honesty check on your own test harness.
Caveat: it edits only the verification skill's own folder. Product code that no longer does what the
map says gets reported, not patched.

**`/pstack-picks:show-me-your-work`**
Keeps a decision log as a tab-separated file, one row per decision: what, why, the evidence link, and
the result.
Use it when: a run will take hours and someone reviews it afterwards; you want a reviewer to trust a
migration without rerunning it; several agents are working and you need one timeline.
Caveat: the log stays local unless you commit it, and before handing back it requires a reviewer from a
different model family to scan the trail. That needs a second engine available.

### Recovering context between sessions

**`/pstack-picks:recall`**
Rebuilds what you were working on from your own chat history, live git and pull request state, and
whatever issue tracker or error tracking is connected, then hands back a short brief.
Use it when: you are back after a few days; you cannot remember which branch held the fix; a feature
has a long bug tail and you want the shipped-and-reverted history before trying again.
Caveat: it reads transcripts under `~/.claude/projects/`, scoped to the current workspace. On other
runtimes those files are not there and the skill has nothing to mine.

**`/pstack-picks:session-pickup`**
Takes over an unfinished session from its transcript, a finished background agent, or a pushed branch,
names the resume point, and continues.
Use it when: an agent ran out of context mid-task; you are inheriting a branch someone else started; a
background run finished and you want to continue rather than redo.
Caveat: it deliberately does not re-derive the prior work. It re-checks the claims against the real
artifact and trusts the rest, which is the whole saving.

**`/pocock-picks:handoff`**
Compacts the current conversation into a handoff document for a fresh agent, including which skills the
next session should use.
Use it when: your context is nearly full and the task is not done; you are stopping for the day; you
want to move work to a different machine or runtime.
Caveat: it writes to your operating system temp directory, not the repo. Temp can be cleared between
sessions, so copy the file somewhere durable if the next session is not soon.

### Managing worktrees and parallel work

**`/pstack-picks:swarm`**
Fans out several background workers over separate slices of a job, or races them on the same brief,
then returns one report.
Use it when: forty files need the same mechanical edit; you want broad search coverage fast; you want
three independent attempts at a flaky reproduction.
Caveat: workers run on your machine, so ten of them is a real local cost. This is the one skill in the
pack that was built for hosted cloud workers and is now downgraded to local background agents.

**`/pstack-picks:arena`**
Runs several candidates at the same task in parallel, reads all of them, picks a base, and grafts the
best parts of the losers into it.
Use it when: one attempt at a design would lock in the wrong shape; you want a second and third opinion
on a tricky interface; a prompt or a schema is worth getting right the first time.
Caveat: each candidate gets its own git worktree, a separate checkout of the repo, so the disk and
token cost is real. Use it for artifacts worth designing twice, not for routine edits.

**`/pstack-picks:worktree-cleanup`**
Audits git worktrees and stale simulators, then prunes only the ones proven unused, holding back
anything with uncommitted work or an open session.
Use it when: parallel agent runs have left a pile of checkouts; you are out of disk space; you want to
know which worktrees are safe to delete before deleting any.
Caveat: this deletes your files and no code review catches a slip. Its safety gate depends on you
answering accurately which sessions are still open, so read the held-back list before confirming.

**`/cross-review`**
Hands one diff to the vendor that did not write it, at a model and effort you name, for a read-only
review that reports findings and a verdict and changes nothing.
Use it when: a change touches auth, RLS, money, migrations, or schema contracts; a bug survived two
attempts on one side; you want a second model family on a diff before you merge it.
Caveat: it is opt-in by design, so nothing runs it for you. The Codex side needs the Codex plugin and
CLI, and the Claude side has no effort flag, so effort becomes a thinking directive instead.

**`/luna-terra:luna-terra`**
Switches the session into an A/B delegation mode: implementation goes to one of two Codex model arms,
a fixed reviewer model grades each diff, failures escalate one tier, and every attempt is logged to a
scoreboard file.
Use it when: you want evidence about which delegate model handles which kind of task; you are running a
long batch of similar implementation jobs and want them graded consistently.
Caveat: it requires the Codex command-line tool and its plugin, it names specific model identifiers
that you will need to change as models turn over, and it applies for one session only.

### Writing, rules, and working style

**`/pstack-picks:automate-me`**
Mines your recent transcripts and asks you structured questions, then writes a personal mode skill that
records how you like work done.
Use it when: you keep giving the same corrections; a new agent in your repo starts from zero every
time; you want your conventions written once instead of retyped.
Caveat: it reads only the current workspace's transcripts, never other projects, and it lands the
result on a branch as a pull request rather than editing main.

**`/pstack-picks:reflect`**
Reviews the conversation you just had with three parallel reviewers, then routes each durable lesson to
a concrete edit on an existing skill.
Use it when: a hard task just landed and the recipe is worth keeping; you corrected the agent's approach
mid-task; a skill failed to fire when it should have.
Caveat: it shows you the accepted, rejected, and backlog lists and waits for approval before editing
anything, because skill edits affect every future run.

**`/pocock-picks:wait-what`**
Stops the agent and makes it re-pitch the message you did not follow, in simplified English and using
your project's own vocabulary.
Use it when: an explanation lost you halfway; the answer used terms your codebase does not; you suspect
the agent is hiding a gap behind jargon.
Caveat: it works better with a `CONTEXT.md` glossary in the repo, and degrades quietly without one.

**`/pocock-picks:teach`**
Turns the current directory into a teaching workspace: a mission file, cited resources, learning
records, and short HTML lessons built for retention.
Use it when: you want to learn a topic over several sessions rather than get one answer; you want
printable reference sheets out of it.
Caveat: it takes over the current directory, so give it its own. There is a known bug where files
sometimes land in `~/.claude/skills` instead of the working directory. Check before letting it write.

### Principles you invoke by name

Six short prose skills, no side effects, nothing spawned. Each is one page of rules you pull in
deliberately, usually because a bigger skill cites it or because you are about to make the mistake it
covers.

**`/pstack-picks:principle-prove-it-works`**
Verify against the real artifact, not a self-report or "it compiles". Script the check so a reviewer
can rerun it. Use it before declaring anything done, especially delegated work.

**`/pstack-picks:principle-sequence-verifiable-units`**
Break work into small units that each end in a state you can check, and order commits so the sequence
proves itself. Use it for sweeps, migrations, and stacking pull requests.

**`/pstack-picks:principle-separate-before-serializing-shared-state`**
When two workers might write the same file or branch, remove the sharing before reaching for a lock.
Use it before fanning out parallel agents.

**`/pstack-picks:principle-encode-lessons-in-structure`**
When you write the same instruction twice, turn it into a lint rule, a type, or a script instead of
more prose. Use it when a correction keeps recurring.

**`/pstack-picks:principle-guard-the-context-window`**
Route bulk output to subagents and keep summaries in the main thread. Use it when context is filling up
and you are about to read a large file for the third time.

**`/pstack-picks:principle-make-operations-idempotent`**
Design any state-changing step so running it twice, or resuming after a crash, converges to the same
end state. Use it for commands, lifecycle steps, and retry loops.

## Skills that fire on their own

Thirteen skills have no `disable-model-invocation` flag, so the agent can start them when your request
or the files in play match the description. You can still type them.

**`unslop`** (pstack-picks)
Cuts the patterns that make writing read as machine-made: puffery, em dashes, the rule of three, filler
phrases, passive voice.
Fires when: any prose is being written or edited. Its own description says it must always apply, which
is deliberate.
Watch for: it applies to commit messages, docs, and reports alike, so expect a voice change. It is the
one skill here designed to be always on.

**`code-review`** (pocock-picks)
Reviews a diff on two separate axes, repo standards and whether the change matches the originating
issue, in parallel and reported side by side without merging the two.
Fires when: you ask to review a branch, a pull request, or work in progress, or say "review since X".
Watch for: it is not the built-in `/code-review`, which hunts correctness bugs. This one checks
conformance. Both are installed and neither shadows the other. It also needs the issue tracker file
from `setup-matt-pocock-skills`, and the reviewer briefs do not forbid further delegation, so watch the
agent count on a large diff.

**`codebase-design`** (pocock-picks)
A shared vocabulary for designing modules with a lot of behavior behind a small interface, plus the
tests that tell you whether a module earns its keep.
Fires when: you are designing or improving a module's interface, deciding where a boundary goes, or
another skill needs the vocabulary.
Watch for: it is a reference, not a driver. One of its companion files fans out three or more parallel
agents to design an interface several ways, so run that under a driver skill rather than alone.

**`diagnosing-bugs`** (pocock-picks)
A six-phase debugging discipline whose real content is phase one: build a fast, deterministic check that
goes red on this exact bug before theorizing about anything.
Fires when: you say diagnose or debug, or report something broken, throwing, failing, or slow.
Watch for: known to over-fire. On a plain question it can go and build a mock reproduction instead of
answering. Say "just answer, do not diagnose" to stop it.

**`domain-modeling`** (pocock-picks)
Challenges vague terms as you use them, proposes precise ones, and writes the glossary and decision
records the moment a term settles.
Fires when: you are discussing codebase terminology, editing `CONTEXT.md`, or recording a decision.
Watch for: it writes files, `CONTEXT.md` at the root and numbered records under `docs/adr/`, and it
creates them lazily the first time it has something to say.

**`git-guardrails-claude-code`** (pocock-picks)
Installs a pre-tool hook that blocks dangerous git commands, including push, `reset --hard`,
`clean -f`, `branch -D`, and `checkout .`, before they run.
Fires when: you ask to prevent destructive git operations or block git push.
Watch for: it writes a script and edits your settings file, at project or user scope, so it changes how
every future session behaves. It needs `jq`. It matches raw substrings, so a command that merely
mentions git push is blocked and a command with two spaces is not. A deny list in settings is the more
robust route for the same job; install this only if you want the block message fed back to the agent.

**`grilling`** (pocock-picks)
The interview engine behind `grill-me`: rounds of numbered questions with a recommended answer for each,
walking a design tree until nothing is left assumed.
Fires when: you ask to stress-test your thinking or use any grill phrasing.
Watch for: unbounded by policy, and it dispatches subagents to look up facts rather than asking you
things it could find itself.

**`migrate-to-shoehorn`** (pocock-picks)
Replaces `as` type assertions in TypeScript tests with helpers that accept partial data and still
typecheck.
Fires when: you mention shoehorn, ask to replace `as` in tests, or need partial test data.
Watch for: it adds a production-adjacent dependency and it has no batching or resume story. A large
codebase can hold thousands of matches, so scope it to one test directory at a time. Test code only.

**`prototype`** (pocock-picks)
Builds throwaway code to answer one design question, either a single HTML file that drives a state
machine or several UI variants switchable by a URL parameter.
Fires when: you ask whether a state model feels right, or what something should look like.
Watch for: it writes files into your repo next to the code they prototype, and at the end it wants to
commit the prototype to a throwaway branch and keep only the decision on main.

**`resolving-merge-conflicts`** (pocock-picks)
Reads the intent behind both sides of each conflict from commits and pull requests, resolves every
hunk, runs the project's checks, and finishes the merge.
Fires when: a merge or rebase is in progress with conflicts.
Watch for: it stages and commits, and it will never abort the merge. That is the correct behavior most
of the time and the wrong behavior when you wanted out.

**`tdd`** (pocock-picks)
The rules that make a red-to-green loop produce tests worth keeping: test at agreed boundaries, one
slice at a time, and the three anti-patterns to avoid.
Fires when: you ask to build test-first, mention red-green-refactor, or want integration tests.
Watch for: it will stop and ask you which boundaries to test before writing anything, on purpose. No
test gets written at a boundary you have not confirmed.

**`wizard`** (pocock-picks)
Generates an interactive shell script that walks a human through steps only a human can do: opening
each dashboard URL, saying what to click, capturing the values, and writing them to your environment
file or CI secrets.
Fires when: you are provisioning infrastructure, setting up credentials or CI secrets, or running a
one-off cutover.
Watch for: the generated script blocks on human input and opens browsers, so an agent must never run it
end to end. Stages that write GitHub secrets need the `gh` tool.

**`writing-for-agents`** (pocock-picks)
A reference on writing documents an agent reads: how a description decides whether material gets
reached, what to inline versus push behind a pointer, and how to prune.
Fires when: you create or edit a skill, or modify `AGENTS.md` or `CLAUDE.md`.
Watch for: nothing. Pure reference, no side effects.

## All 42 at a glance

| Skill | Plugin | How it runs | What it does |
| --- | --- | --- | --- |
| architect | pstack-picks | typed | Sketch types and boundaries before writing any code |
| arena | pstack-picks | typed | Parallel candidates, pick a base, graft the rest |
| automate-me | pstack-picks | typed | Turn your working conventions into a personal skill |
| blast-radius | pstack-picks | typed | Prove what a change breaks outside the diff |
| code-review | pocock-picks | automatic | Review a diff against repo standards and the spec |
| cross-review | luna-terra | typed | Send the diff to the other vendor for a read-only review |
| codebase-design | pocock-picks | automatic | Vocabulary for small interfaces over deep implementations |
| create-verification-skill | pstack-picks | typed | Generate a skill that drives your app like a user |
| diagnosing-bugs | pocock-picks | automatic | Build a red-capable check before theorizing about a bug |
| domain-modeling | pocock-picks | automatic | Sharpen terms and write the glossary and decisions |
| figure-it-out | pstack-picks | typed | Design an auditable playbook for large ambiguous work |
| git-guardrails-claude-code | pocock-picks | automatic | Hook that blocks destructive git commands before they run |
| grill-me | pocock-picks | typed | Relentless interview to sharpen a plan |
| grill-with-docs | pocock-picks | typed | Same interview, writing the glossary and decisions as you go |
| grilling | pocock-picks | automatic | The rounds-and-frontier interview engine itself |
| handoff | pocock-picks | typed | Compact this conversation into a handoff document |
| improve-codebase-architecture | pocock-picks | typed | Visual report of refactors that would simplify interfaces |
| interrogate | pstack-picks | typed | Multiple models review a change, one synthesized verdict |
| maintain-verification-skill | pstack-picks | typed | Keep a verification skill and feature map honest |
| migrate-to-shoehorn | pocock-picks | automatic | Replace type assertions in tests with partial-data helpers |
| principle-encode-lessons-in-structure | pstack-picks | typed | Turn repeated corrections into lint rules or scripts |
| principle-guard-the-context-window | pstack-picks | typed | Route bulk output to subagents, keep summaries inline |
| principle-make-operations-idempotent | pstack-picks | typed | Make steps converge after crashes, restarts, and retries |
| principle-prove-it-works | pstack-picks | typed | Verify the real artifact, never a self-report |
| principle-separate-before-serializing-shared-state | pstack-picks | typed | Remove shared writes before reaching for a lock |
| principle-sequence-verifiable-units | pstack-picks | typed | Small units, each ending in a state you can check |
| prototype | pocock-picks | automatic | Throwaway code that answers one design question |
| recall | pstack-picks | typed | Rebuild what you were working on and where it stands |
| reflect | pstack-picks | typed | Mine this session for lessons, route them into skill edits |
| resolving-merge-conflicts | pocock-picks | automatic | Resolve every hunk by intent, run checks, finish the merge |
| session-pickup | pstack-picks | typed | Inherit an unfinished session and name the resume point |
| setup-matt-pocock-skills | pocock-picks | typed | One-time repo config the pocock skills read from |
| setup-pre-commit | pocock-picks | typed | Install commit-time formatting, typecheck, and tests |
| show-me-your-work | pstack-picks | typed | Append a reviewable decision log, one row per decision |
| swarm | pstack-picks | typed | Fan out parallel workers, drain them, one report |
| tdd | pocock-picks | automatic | Rules that make a red-green loop produce keepable tests |
| teach | pocock-picks | typed | Turn this directory into a multi-session teaching workspace |
| unslop | pstack-picks | automatic | Cut the patterns that make writing read as machine-made |
| wait-what | pocock-picks | typed | Stop and re-pitch that in plain project vocabulary |
| wizard | pocock-picks | automatic | Generate a guided script for steps only a human can do |
| worktree-cleanup | pstack-picks | typed | Prune only the worktrees proven unused, hold back the rest |
| writing-for-agents | pocock-picks | automatic | How to write documents an agent will actually follow |

Twenty-nine typed, thirteen automatic. Plus `/luna-terra:luna-terra`, a slash command rather than a
skill, which switches a session into A/B delegation with a graded scoreboard.

## If you only install a few

These earn their place by what they do, not by how often anyone happens to run them.

**`wizard`.** Turns the manual half of a setup into a script that opens each page, tells the human what
to click, and writes the captured values where they belong. It converts a procedure you re-explain
every few months into one you run.

**`git-guardrails-claude-code`.** Blocks push, hard reset, and force-clean before they execute, and
feeds the refusal back to the agent so it stops trying. The cheapest way to make autonomous runs
survivable. Read its caveat first: the matching is crude and a settings deny list does the same job more
precisely.

**`migrate-to-shoehorn`.** Replaces type assertions in tests with helpers that let you pass only the
fields a test cares about. It removes the single most common reason test data drifts away from the
types it is supposed to represent.

**`diagnosing-bugs`.** Forces one fast, deterministic check that goes red on the exact bug before any
theorizing. That ordering is the difference between debugging and guessing, and it is the discipline
most easily skipped without it.

**`domain-modeling`.** Writes down what your words mean, in the repo, the moment a definition settles.
Ambiguous vocabulary is where most requirements go wrong, and this is the cheapest fix for it.

**`principle-prove-it-works`.** One page that says check the real artifact rather than a summary of it.
It is short, it costs nothing, and it catches the failure mode every other skill here is trying to
avoid.

**`unslop`.** Always on, and it changes every document the agent produces. Install it if you want prose
that reads like it was written on purpose.
