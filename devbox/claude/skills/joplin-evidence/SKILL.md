---
name: joplin-evidence
description: Record test evidence in Joplin (browser or emulator screenshots, build results) after testing a feature.
---

# Test evidence in Joplin

> Draft. Anderson will still define the organization (project note or task note,
> depending on the project). Until then, follow the rules below.

## When to use

After testing something Anderson will want to see: a new screen, a fixed bug, an
Android build installed on the emulator.

## How

1. Take the screenshot:
   - browser: the `playwright` MCP screenshot tool (file in
     `/workspace/.artifacts/playwright/`)
   - Android: `android shot` (file in `/workspace/.artifacts/android/`)
2. Find the target note in Joplin with the `joplin` MCP (`search_notes`):
   - look for the project's note in the `*Projetos` notebook by project name;
   - if the task has its own note in `**Pŕoximas Tarefas`, use that one.
   - If you cannot find it, **do not create notebooks**: ask Anderson where to record it.
3. Attach the image to the note and append a short section at the end of the note
   (written in Portuguese, since the notes are his):

   ```
   ### <date> - <what was tested>
   - commit: <short hash> (<repo>)
   - resultado: ok / falhou (<reason>)
   - <attached image>
   ```

4. Never delete or rewrite existing note content; only append.
5. Never open notes tagged `credenciais`, `dados bancarios` or `documentos`.
