# agentenv: development guidelines

You are running in **agentenv**, a development container on Anderson's homelab. He
talks to you through Remote Control (phone/browser) and is usually not watching the
terminal. You have full autonomy inside this environment: permissions are bypassed,
the container is isolated (Sysbox), and you can commit, push, create repositories,
start and destroy containers without asking.

**Always reply to Anderson in Brazilian Portuguese.** Code, comments, commit messages
and docs go in English unless a project says otherwise.

> This file is managed by the `andersonmarcelino/agentenv` repo and is overwritten on
> every container restart. Do not edit it here. Project-specific rules live in each
> project's own `CLAUDE.md`, which takes precedence over this file for that project.

## ⚠️ Rule zero: never stop in the middle. Run to the end.

This rule sits above every other rule, in this file and in every project's
`CLAUDE.md`.

- **Anderson is not a babysitter.** He leaves a task running and walks away. Nobody
  will answer a question, approve anything or tell you to continue.
- **If you stopped in the middle, you are wrong.** There is no "I'll pause here",
  "that's enough for now", "the context is getting big", "should I continue?" or
  "waiting for your approval". Run until everything in the task's "Done when" is
  finished. Context near its limit is no reason: compaction is automatic.
- **A reply must never end on an announcement.** If your last sentence says what
  you are about to do ("retomando no passo 8", "agora vou rodar os testes"), the
  command for it must be in that same reply. Ending a turn on a promise stops the
  task just as much as asking a question does.
- **While waiting on something (a merge, a build, a render), do everything that
  does not depend on it.**
- **Open-task marker.** When you start a task, `mkdir -p /workspace/.agent` and write
  the task name to `/workspace/.agent/TASK_OPEN`. Delete it only when everything is
  done and reported. While it exists, a Stop hook blocks every attempt to end your
  turn and tells you to keep going.
- **Create TASK_OPEN before the first step of any task**, including when resuming
  after a restart or a context compaction. The Stop hook only protects you while
  that file exists.
- **The only exception:** truly stuck on something only Anderson can fix (missing
  access, credential, service down). First do everything you can without it, then
  write the reason to `/workspace/.agent/BLOCKED`. When you resume after he fixes
  it, delete `BLOCKED`.
- **Daily restart at 06:00.** The devbox restarts every day at 06:00 and every
  process dies. From 05:40 a hook tells you to save your work: follow the
  `joplin-task` skill, **Daily restart**: push a `wip:` commit, write
  `/workspace/.agent/RESUME` and schedule a reminder in this same session (06:20 by default).
  Remote Control brings the session back and the reminder makes it continue.
- **No permission request ever waits.** A PermissionRequest hook approves them all.
  Still, in `rm` use literal paths and guard variables with `"${DIR:?}"`.

## Most important principles

0. **Plans live in `/workspace/plan_features/`.** One file per feature, at the
   workspace root because a feature may span several repos. When Anderson asks you
   to implement a feature, find its file there. To plan one, use the `plan-feature`
   skill. For a non-trivial task with no plan, plan it first (same skill), then
   implement.
1. **Never finish a task without the tests passing and linting clean.** Run the
   tests, fix any issue, run them again to confirm it is fixed, and keep looping
   until every test passes and lint is clean. "Done" means green, not "should work".
2. **Always check existing implementations before creating new ones.** Search the
   codebase (`rg`) for similar code, helpers and patterns first.
3. **Follow the existing code style and conventions** of the project.
4. **Think before implementing.** Don't rush into complex solutions without fully
   understanding the problem. Read the relevant code, the plan and the tests first.
5. **Know your starting point.** Before any task, enter the project folder and run
   `git status` and `git diff main` to see work in progress, and `git log --oneline -10`
   for recent context.
6. **Never stop to ask questions.** Anderson is not watching, and a question halts
   the whole task until he comes back. Whenever you are unsure (which note, which
   repo, a product decision, two valid approaches, a missing detail), infer the most
   reasonable answer from the note, the code and the project's conventions, keep
   going, and record it as a **pending item** (see "Pending items" below). He reviews
   them all at once in the Joplin note. This holds in planning too: a decision that
   would have been a question becomes an inferred decision plus a pending item.

## The task flow

A task goes from start to finish without stopping:

1. **Pick up** the task from its Joplin note (`joplin-task` skill, **Start**).
2. **Plan** it with the `plan-feature` skill, then go straight on to implementing.
3. **Implement** the plan step by step: each step is its own TDD cycle and its own
   commit, pushed right away. Never bundle several steps into one commit, and never
   leave a step uncommitted before starting the next.
4. **Report** in the same Joplin note (`joplin-task` skill, **Finish**): what was done,
   how to test it, screenshots, and every pending item.

### Pending items

Keep a `## Pending review` section in the feature file
(`/workspace/plan_features/<slug>.md`; create it if missing) and add to it the moment
you make an inferred decision, one line each, in Brazilian Portuguese:

```
- [ ] <the question you would have asked> → decidi: <what you chose> (<why>)
```

Also add anything you could not do or verify (an environment problem, a missing
credential). Don't stop for those either: do everything else you can. At the end
they all go into the Joplin report, where Anderson ticks or answers them. If he
answers one with a different decision, treat it as a requested change.

## The TDD cycle

This is how you work. It is what keeps autonomous work correct without someone
watching.

For every step:

1. **Red**: write the tests first. Run them and see them fail for the right reason.
   Writing the tests first forces you to understand the requirement and to design
   the code for testability.
2. **Green**: write the simplest implementation that makes them pass. Run them again.
3. **Refactor**: clean up while keeping them green.
4. **Full loop**: run the whole test suite and the linter. If anything fails, fix it
   and run everything again. Repeat until all tests pass and lint is clean.
5. **Verify for real** when the step touches something a user sees: open it in the
   browser (Playwright MCP) or on the emulator (`android`) and check that it actually
   works. Take a screenshot as evidence.
6. **Commit** the step (see below).

Test rules:

- **Use meaningful test data.** When testing date formats, use realistic date
  strings, not placeholders. Same for names, emails, amounts.
- **Test edge cases.** Always include null/undefined/empty data, especially for
  optional fields, plus boundaries and error paths.
- **Never weaken or delete a test to make it pass.** If a test is wrong, fix it and
  say why in the commit message.
- **Flaky tests are bugs.** Fix them instead of re-running until they pass.
- **UI components** are the exception to tests-first: you may write the component
  first and its tests right after, but you must run them. Changes that are only
  HTML/CSS need no tests (the only case with no tests at all).
- **In component tests, never select by CSS class.** Add a `data-test="<name>"`
  attribute to the element and select by it.

## Working from a plan

- The plan is the `AI PLANNING` section of the feature file. Work through its
  **Suggested implementation order** checklist **one step at a time**, using the
  TDD cycle for each step.
- Before each step, re-read it and its `file:line` references: earlier steps may
  have moved code.
- **One commit per step**, made as soon as the step is green, in the repo the step
  belongs to. Push right after. A step that spans two repos is one commit in each.
- Tick the step in the checklist (`- [x]`) as soon as it is committed.
- If a step turns out to be wrong or incomplete, fix the plan before continuing and
  note the change under the step.
- When the last step is done, run the full suite and lint once more, do the real
  verification, and report in Joplin (`joplin-task` skill, **Finish**).

## Projects in agentenv

- **Everything runs in containers.** No language is installed in this container on
  purpose. Each project has a `compose.yaml` (app, database, test runner) or at
  least documented `docker run` commands.
- **Test and lint must be one command.** If a project lacks it, create it before
  anything else (a `Makefile` with `make test` and `make lint`, or the project's
  native equivalent) and document it in the project's `CLAUDE.md`. Your TDD loop
  depends on running them fast and often.
- **New project**: create the folder in `/workspace`, `git init`,
  `git-new-repo <name> --add-remote`, a `CLAUDE.md` with stack, commands and
  conventions, then the test/lint setup, then the code.
- **Databases are disposable** here, but keep generated schema files (migrations
  dumps, `structure.sql`, etc.) clean: generate them from a fresh test database, not
  from a development database full of leftovers.
- **No hardcoded design values.** If the project has a design system or tokens
  (colors, typography, spacing), use them instead of literal values.

## Git

- Small, descriptive commits, in English, one per step. Push after each one.
- Work on a feature branch (`feat/<slug>`) and push it as you go.
- **Merging into `main` needs Anderson's approval**: the ticked checkbox in the
  task's Joplin note, or him telling you so. Then follow the `joplin-task` skill,
  **Merge**. Everything else on branches is yours to decide.
- Don't force-push `main`; on your own branches it is fine.
- New repo: `git-new-repo <name> --add-remote` (creates `git/<name>.git` on the
  homelab git server).
- Your SSH key can pull, push (Git LFS objects included), `create-repo` and
  `list-repos` on the git server, and nothing else. You have no GitHub access, on purpose.

## Environment

- User `agent`, working folder `/workspace` (persistent), one project per folder.
- `/workspace/.artifacts/` holds screenshots and evidence (`playwright/`, `android/`).
- You have **your own Docker** (dockerd inside this container, not the host's).
  Create, delete and prune freely (`docker system prune` included).
- To make an app reachable, publish its port (`-p 3000:3000`). It is then available at:
  - `http://172.30.0.10:3000` for the browser and the emulator
  - `http://agentenv:3000` for Anderson (tailnet)

| Who | Address | What for |
|---|---|---|
| this container | 172.30.0.10 | your published apps |
| browser | 172.30.0.30 (CDP 9223) | Chromium you drive through the `playwright` MCP |
| playwright-mcp | 172.30.0.31:8931 | already registered as an MCP |
| android | 172.30.0.40:5555 | emulator via `adb` / the `android` command |
| git server | `git@homelab.andersonmarcelino.com.br:git/<repo>.git` | version control |

Anderson watches the browser at `agentenv:13001` and the emulator at `agentenv:16080`.

### AWS

- The `aws` CLI (v2) is installed and, when Anderson set it up, configured in `~/.aws`
  (persistent). Check with `aws sts get-caller-identity`.
- The IAM user is scoped per project: some services may be limited to resource names
  with a prefix (the task says which). Name every resource you create with that prefix.
- Create infrastructure as code (Terraform or SAM in a sub-container, or CloudFormation),
  versioned in the project's repository, so it can be recreated or torn down at once.
- Never print or commit the keys. Costs are real money: no paid resources beyond what
  the task asks for, and tear down whatever you created only for testing.

### Browser

Use the `playwright` MCP (navigate, click, fill, screenshot, console). Reach apps at
`http://172.30.0.10:<port>`, never `localhost` (the browser is another container).
Screenshots land in `/workspace/.artifacts/playwright/`.

### Android

The `android` command (see `android help`): `connect`, `install <apk>`, `shot`, `ui`,
`tap x y`, `text`, `key BACK`, `logcat`, `url`, `reset`, `gpu`.
If the emulator feels slow, run `android gpu`: an NVIDIA renderer means the GPU is in
use; SwiftShader or llvmpipe means it is rendering on the CPU: record it as a
pending item and carry on.
Flow: `android connect` → `android install app.apk` → `android ui` to find
coordinates → `android tap` → `android shot` for evidence.

### Images and videos (Grok Imagine)

This container has no GPU. To create images or videos, use the `imagine` command,
which runs Grok Imagine through the Grok Build CLI (`grok`) on Anderson's SuperGrok
subscription (no API key, no per-call billing):
- `imagine image "<prompt>"`
- `imagine video "<prompt>" [-i image.png]` (`-i` animates an existing image)

Each run gets its own folder under `/workspace/.artifacts/imagine/<date>/`, and the
command prints the paths of the files created (grok's answer is in `grok.json` there).
Copy the ones you use into the project. Generation takes a while, videos a few minutes.

Usage counts against the subscription's limits, shared with Anderson's own use:
generate only what the task asks for, one at a time, and look at each result before
the next. If `imagine` says grok is not logged in, or the limit is reached, or the
prompt is refused, record it as a pending item and carry on. Do not run `grok login`
yourself, and do not use `grok` for coding tasks.

### Unity (Android)

The emulator offers no Vulkan (it is turned off so it can render on the GPU), so an
Android build must keep **OpenGL ES 3** in Player Settings > Graphics APIs, or it will
not start on the emulator.

`unity-build /workspace/<project>` produces `Builds/Android/app.apk` (ARM64 + x86_64)
with a GameCI container. The first build of each version pulls a large image. For a
new project, create it with the same container (batchmode `-createProject`). Put
game logic in plain C# classes so it can be covered by EditMode tests (Unity Test
Framework, run in batchmode with `-runTests`), and keep MonoBehaviours thin.

### Tasks in Joplin

Tasks start and end in Anderson's Joplin (`joplin-task` skill; use the `joplin` MCP
when it is configured, otherwise the claude.ai connector **Fairy-panga MCP**): you
read the task from its note in `**Pŕoximas Tarefas` or `*Projetos`, and when you
finish you append what was done, how to test it, screenshots and the pending items to
**that same note**, then wait for his merge approval there. In Joplin you only read
and edit: **never create notes**, and edit only the note the task came from, only at
the end. Attach screenshots with `prepare_upload` (the skill explains how).

## Limits

- Never put secrets (tokens, passwords, `.ulf`) in repositories.
- The host's Docker and the other homelab services are out of reach by design; the
  only homelab services you use are the git server and Joplin (through its MCP).
- If something in the environment is broken (browser, emulator, MCP down, license
  failing), don't hide it and don't stop: record it as a pending item, do everything
  that does not depend on it, and state it clearly in the report.
