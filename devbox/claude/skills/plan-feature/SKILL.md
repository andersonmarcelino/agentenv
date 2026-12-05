---
name: plan-feature
description: Plan how to build a feature across the repos in /workspace. Use when asked to plan a feature, write a development/implementation plan, break a feature down across repos, or turn a feature description in plan_features/ into a concrete per-repo plan. Reads the involved repos and corrects the feature text against the real code before planning.
---

# plan-feature

Turn a feature description into a concrete, code-grounded development plan that spans
one or more repos in the workspace (`/workspace`).

The unit of input is a **feature description file in `/workspace/plan_features/`**
(Anderson drops one there, or asks you to write one from his message). The output is
an **`AI PLANNING` section appended to that same file**. Earlier files in
`plan_features/` that already have an `AI PLANNING` section are worked examples of the
target quality: read one or two before writing.

## This skill PLANS ONLY; it does not implement

**Your deliverable is the written plan and nothing else.** Do NOT write feature code,
create or edit source files, write tests, run migrations, or run the test/lint
commands. Read the code, correct the feature text, append the `AI PLANNING` section to
the feature file, commit nothing but that file, and **stop**. Implementation is a
separate request ("implement plan_features/<file>"). If you find yourself opening a
file to *edit* it rather than to *read and cite* it, you have overstepped the skill.

## Split the work into developer steps (do this every time it's possible)

The plan is executed by a **developer agent that works in parts**: it picks up one
step, completes it with the TDD cycle, verifies it, commits and pushes, then moves to
the next. So the plan must hand it discrete, ordered, independently completable steps
rather than one wall of work.

**Whenever the work can be split, split it, and make the split explicit in the plan
file.** Each step should:

- Be a self-contained chunk the developer can finish and leave the repo green (tests
  and lint passing) before starting the next one.
- **Carry its own tests AND its implementation together.** Every step is "write the
  tests for this piece, then implement it until they pass". Tests are NEVER a step of
  their own, and implementation is NEVER a step without tests. Do not plan a "write
  all the tests" step followed by a separate "now build it" step: that splits a single
  unit of work in two.
  - **The only exception:** a *regression* test that already passes against current
    behavior (no implementation needed to make it green) may stand as its own step.
    Call it out explicitly as a regression guard.
- State its inputs (what must already exist), what it adds or changes with real
  `file:line` references, and how to verify it: the repo's test/lint command, plus a
  **real check** when the step is user-visible (which page to open in the browser via
  Playwright MCP, or which screen to reach on the emulator via `android`).
- Be ordered so every step builds only on earlier steps: no forward dependencies.

**Not everything needs splitting.** A small, single-file, one-commit change is one
step; say so explicitly ("this is small enough to do in a single step") rather than
inventing artificial subdivisions. But default to splitting: if a repo's part touches
a migration + a use case + a controller + a serializer, that is four steps, not one.
When in doubt, split.

## The one rule that makes these plans good

**Treat every claim in the feature text as a hypothesis to disprove against the real
code.** The feature author describes intent and is often wrong about schema, file
names or data flow. A good plan has a *"Corrected domain facts (reality vs. the
feature text)"* section that says what the code actually does. If your plan just
restructures the feature text, you skipped the only step that mattered: open the
files and verify.

## Step 1: bootstrap the context (run the driver)

The driver reads the feature file, detects which repos it touches, and dumps each
repo's AI-instructions file, branch, `git diff main` (work in progress) and the
test/lint commands it can detect:

```bash
# Newest file in plan_features/, or pass a specific name:
bash ~/.claude/skills/plan-feature/bootstrap.sh
bash ~/.claude/skills/plan-feature/bootstrap.sh create_task_rubric.md
```

Repo detection keys off a `Repositories: <a> and <b>` line in the feature file and any
repo folder name from `/workspace` mentioned in the text. If it detects none, add that
line or pick the repos yourself from intent. If the feature needs a **new repo**, its
creation (folder, `git-new-repo`, `CLAUDE.md`, test/lint setup) is the plan's first step.

## Step 2: read each repo before planning its part

For every detected repo, in this order:

1. **Read its AI-instructions file** (`AGENTS.md` if present, else `CLAUDE.md`). It
   carries per-repo TDD rules, coverage gates, design-system rules and conventions the
   plan MUST honor.
2. **Open the actual files the feature touches** and correct the feature text. Cite
   real `file:line` references throughout the plan.
3. **Record the test/lint commands in the plan** so the implementer has them. Do not
   run them yourself: running tests is an implementation step. If the driver found
   none, the repo's first step is adding `make test` / `make lint`.

## Step 3: settle open questions

**Do not ask Anderson and do not wait.** When something would block a sound plan (a
product decision, two equally valid approaches with different costs), make the call
yourself: pick the option that best fits the feature text and the code, preferring
the smallest and easiest to change later. Put it under **Locked decisions** marked
`(inferred)`, with the reason, and add it to the feature file's `## Pending review`
section (create it if missing; format in `CLAUDE.md`, "Pending items") so he reviews
it later. Everything else that is merely uncertain goes into **Risks**.

## Step 4: write the plan into the feature file

Append an `AI PLANNING` section with these headings:

1. **Locked decisions**: anything Anderson confirmed, plus the decisions you made on
   your own, marked `(inferred)`; the choices that constrain everything else.
2. **Corrected domain facts (reality vs. the feature text)**: the verification payoff.
   Real columns/enums, real file names, what the feature text got wrong.
3. **Per-repo plan** (one section per repo, backend before frontend for contract-first
   work): exact files to add or change, class/method shapes, and the test/lint command
   for that repo. **Break each repo's part into explicit, numbered developer steps**
   (`Step 1`, `Step 2`, …) whenever the work is big enough to split. If a repo's part
   is genuinely small, keep it as one step and note that it needn't be split.
4. **End-to-end contract** (if the feature crosses a wire): one canonical payload
   shape both sides agree on, so the sides can't drift.
5. **Risks / things to verify during implementation**: blockers, drop risks, defaults
   that need confirming.
6. **Suggested implementation order**: the developer steps from every repo interleaved
   into the single sequence that keeps each repo green after each step, written as a
   checklist (`- [ ] repo: Step N - title`). This is what the developer agent works
   through and ticks off, one part at a time.
7. **Out of scope**: what this feature explicitly does not touch.

## Step 5: stop

Commit the feature file alone to the repo it lives in, if any (`plan_features/` may
be a plain folder; then just save it). Tell Anderson, in Portuguese, that the plan is
written: number of steps, repos involved and any open risk worth his attention. Do not
start implementing, scaffold files or run tests.

## Gotchas

- **Stale branch in the driver output is real work in progress**, not noise:
  `git diff main` shows feature work already in the tree. Read it; the feature may be
  partially done.
- **The plan goes in the feature file, not in a new file.** If the file already has an
  `AI PLANNING` section, update it instead of appending a second one.
- **Test commands run in containers here.** Nothing is installed in the devbox; a
  command like `npm test` only works through the repo's `make test`, `compose.yaml` or
  a `docker run`. Write the command exactly as the implementer will run it.

## Troubleshooting

- `plan_features/ does not exist` or `is empty`: create `/workspace/plan_features/`
  and write the feature file there (from Anderson's message, if that's where the
  description came from).
- `REPOS: NONE auto-detected`: the feature names no known repo; add a
  `Repositories: <name> and <name>` line, or pick from the printed known-repos list.
