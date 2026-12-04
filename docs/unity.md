# Unity in agentenv

The agent never opens the Editor UI. It edits code and builds the APK in
**batchmode**, in a [GameCI](https://game.ci) container (`unityci/editor`) running on
the devbox's inner Docker (`unity-build`).

## License (Unity Personal, free)

Unity Personal no longer supports manual activation (`.alf` → `.ulf`). The path that
works with containers is generating the `.ulf` through Unity Hub on a machine with a
display:

1. Install Unity Hub on your computer and sign in with the account the agent will use.
2. **Preferences → Licenses → Add → Get a free personal license.** Click Add even if
   a license is already listed, otherwise the `.ulf` may not be created.
3. Copy the license file:
   - Linux: `~/.local/share/unity3d/Unity/Unity_lic.ulf`
   - Windows: `C:\ProgramData\Unity\Unity_lic.ulf`
   - macOS: `/Library/Application Support/Unity/Unity_lic.ulf`
4. Put it at `/serve/agentenv/secrets/Unity_lic.ulf` on the homelab (outside git).
5. Sign out of Unity Hub. For Personal, signing out is what returns the activation.
6. Optional: `UNITY_EMAIL` and `UNITY_PASSWORD` in `.env`, used as a fallback when the
   `.ulf` is missing.

Unity only accepts the license on the machine it was activated on. A `.ulf` activated
on Linux records that machine's `/etc/machine-id` in
`<MachineBindings><Binding Key="1" Value="..."/>`; `unity-build` reads it from the
license, writes it to `/workspace/.unity/machine-id` and mounts that file as the build
container's `/etc/machine-id`, so Unity sees the machine the license belongs to.
Activate the license on a **Linux** machine: a `.ulf` from Windows or macOS has no
Linux machine-id to reuse, and the build will likely fail with
`No valid Unity Editor license found`.

## Building

```bash
# inside the devbox (the agent does this on its own)
unity-build /workspace/my-game
android install /workspace/my-game/Builds/Android/app.apk
android shot
```

- The image is picked from the version in `ProjectSettings/ProjectVersion.txt`:
  `unityci/editor:ubuntu-<version>-android-4`. To force another one, set
  `UNITY_IMAGE=...`. Check that the tag exists at https://hub.docker.com/r/unityci/editor/tags.
- `Assets/Editor/AgentBuild.cs` is copied into the project if missing. It builds
  IL2CPP with ARM64 + x86_64 (x86_64 for the emulator).
- The first build of each version downloads several GB.

## If the license fails

The log shows something like `No valid Unity Editor license found`. Regenerate the
`.ulf` (steps 1 to 5) and recreate the devbox. If Unity rejects a `.ulf` generated on
another machine, the alternative is running Unity Hub once inside a container with
the same `machine-id` and a UI through the browser. Open an issue in the repo and we
will set that up.
