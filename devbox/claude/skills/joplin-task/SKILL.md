---
name: joplin-task
description: Work on a task defined in Anderson's Joplin. Use when asked to start, pick up or continue a task or project from Joplin ("pega a tarefa X", "começa a próxima tarefa"), when finishing such a task (report what was done with screenshots in the same note and ask for merge approval), and when Anderson approves a merge ("aprovado", "pode mergear").
---

# joplin-task

Anderson defines tasks with Claude (phone or desktop) and the details end up in a
Joplin note. You pick the task up from that note, plan it, build it, and report back
**in the same note** with what was done and screenshots. He reviews it in Joplin and
approves the merge into `main`. The note is the single place where the task starts
and ends.

**You never create notes.** In Joplin you only read, and you edit exactly one note:
the one you read at the start of the task. You only write to it at the end (the
report, and later the merge record). Nothing is written to Joplin while you work.

Three moments: **Start**, **Finish**, **Merge**.

## Joplin basics

- Use the Joplin MCP. If a `joplin` MCP is configured (direct connection inside the
  homelab), **use it and ignore the claude.ai connector Fairy-panga MCP**: the direct
  one always has the server's current tools. Otherwise use Fairy-panga MCP. Notes are
  in Portuguese and belong to Anderson: everything you
  write in them is in Brazilian Portuguese.
- Notebooks where tasks live (names are exact, typos included):
  - `**Pŕoximas Tarefas` (id `6cbca51d3f9f4ec5bb0825c9a67c5695`): one note per next action.
  - `*Projetos` (id `faefad53c4474dd2878e5792dfd9e5a4`): one note per project, with
    its action list.
  If an id fails, find the notebook with `list_notebooks`.
- **Never create notes or notebooks** (no `create_note`, no `create_folder`). If the
  task's note cannot be found, ask Anderson; don't make one.
- **Edit only the task's note, and append only.** `edit_note` replaces the whole body,
  so always `read_note` right before writing and send the old body plus your
  addition. Never delete, reorder or rewrite what is already there, and never move,
  delete or retag notes.
- Never open notes tagged `credenciais`, `dados bancarios`, `documentos` or
  `documentos de outros`.

## Start

1. **Find the note.** Search by the words Anderson used (`search_notes`), or list
   `**Pŕoximas Tarefas` when he says "the next task". If more than one note matches,
   ask which one. In a project note, the task is the first action not yet struck
   through (`~~...~~`), unless he named another one.
2. **Read it fully**, including linked notes and attachments that describe the task.
   If something essential is missing (which repo, what "done" means), ask now: a
   question now costs less than a wrong implementation.
3. **Write the feature file** `/workspace/plan_features/<slug>.md`:

   ```
   # <note title>

   Source: Joplin note <note id> "<note title>"
   Repositories: <repo> and <repo>   (or "new repo: <name>")

   <the task text from the note, verbatim>
   ```

   The `Source:` line is how you find the note again at the end: it is the only note
   you will edit.
4. **Plan it** with the `plan-feature` skill on that file. In this flow, when the plan
   is written you do **not** stop: unless the note says to only plan, or the plan has
   a risk that needs Anderson's decision, go straight to implementing it.
5. **Implement** following the plan, the TDD cycle and one commit per step, on a
   feature branch in each repo (`feat/<slug>`). Push the branch after every step.
   Do **not** merge into `main`.

## Finish

When every step is ticked, the full suite and lint are green and the real
verification is done:

1. **Screenshots.** Take the ones that prove the feature works (the main screens,
   before/after for bugs, the emulator for Android), with descriptive file names like
   `login-erro-senha.png`.
2. **Append the report** to the note from the `Source:` line of the feature file
   (read it again first; Anderson may have edited it meanwhile):

   ```
   ---
   ### ✅ agentenv: concluído (<dd/mm/aaaa hh:mm>)

   **O que foi feito**
   - <user-visible change, one line each>

   **Como testar**
   - <URL at agentenv:<port>, or "instalar o APK e abrir a tela X">

   **Plano**: `plan_features/<slug>.md` (<N> passos)

   **Repositórios**
   - `<repo>`: branch `feat/<slug>`, <N> commits
     - `<short hash>` <commit message>
   - Testes: <N> passando · Lint: ok

   **Pendências e riscos**
   - <or "nenhum">

   - [ ] Aprovado para merge na main
   ```

3. **Attach the screenshots**, one by one. Each attachment adds its link at the end
   of the note, right after the report.
   - **Preferred: `prepare_upload`** with the note id. It returns a one-time `curl`
     command; run it with the screenshot's path. The file goes to the server as is,
     no base64 and no size worries. If the command's URL is not reachable from here
     (e.g. a `*.ts.net` address), swap its host for the one in the `joplin` MCP URL
     (`http://joplin-mcp:8080`) and tell Anderson.
   - **Fallback, only if `prepare_upload` is not available:** `attach_file` with
     `data_base64`. Long base64 gets corrupted, so shrink the image first with
     `evidence-shrink <file>` and keep it small; check the result with
     `download_attachment`.
4. Tell Anderson, in Portuguese, that the task is done and waiting for his approval
   in Joplin, with one line on what changed.

## Merge

Anderson approves either by ticking `- [x] Aprovado para merge na main` in the note
or by telling you ("aprovado", "pode mergear"). When he asks you to merge, or to check
approvals, read the note and confirm the approval is there.

For each repo of the task:

1. `git checkout main && git pull`, then `git merge --no-ff feat/<slug>`.
2. Run the full suite and lint on `main`. If anything fails, stop, fix it on the
   feature branch with the TDD cycle, and report back in the note instead of merging.
3. `git push`, then delete the branch locally and on the remote.

Then append to the note:

```
### 🔀 agentenv: mergeado (<dd/mm/aaaa hh:mm>)
- `<repo>`: `main` em `<short hash>`
```

What happens to the note afterwards (striking the action, moving it, marking the todo
done) is Anderson's call in his GTD review. Don't do it unless he asks.

## Changes requested

If Anderson leaves comments in the note instead of approving, read everything appended
after your report, treat it as new requirements, update the plan file (new steps at
the end of the checklist), implement them on the same branch and append a new
`concluído` report with a fresh approval checkbox.
