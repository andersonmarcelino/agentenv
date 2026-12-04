# Unity no agentenv

O agente não abre o Editor com interface. Ele edita o código e gera o APK em
**batchmode**, num container [GameCI](https://game.ci) (`unityci/editor`) que roda no
Docker interno do devbox (`unity-build`).

## Licença (Unity Personal, gratuita)

A Unity Personal não aceita mais ativação manual (`.alf` → `.ulf`). O caminho que
funciona com containers é gerar o `.ulf` pelo Unity Hub numa máquina com interface:

1. Instale o Unity Hub no seu computador e entre com a conta que o agente vai usar.
2. **Preferences → Licenses → Add → Get a free personal license.** Clique em Add
   mesmo que já apareça uma licença, senão o `.ulf` pode não ser criado.
3. Copie o arquivo de licença:
   - Linux: `~/.local/share/unity3d/Unity/Unity_lic.ulf`
   - Windows: `C:\ProgramData\Unity\Unity_lic.ulf`
   - macOS: `/Library/Application Support/Unity/Unity_lic.ulf`
4. Coloque em `/serve/agentenv/secrets/Unity_lic.ulf` no homelab (fora do git).
5. Saia do Unity Hub. Na Personal, o logout é o que devolve a ativação.
6. Opcional: `UNITY_EMAIL` e `UNITY_PASSWORD` no `.env`, usados como alternativa se o
   `.ulf` não estiver presente.

`unity-build` monta o `.ulf` no container e usa um `machine-id` fixo, guardado em
`/workspace/.unity/machine-id`, para a Unity ver sempre a "mesma máquina".

## Build

```bash
# dentro do devbox (o agente faz isso sozinho)
unity-build /workspace/meu-jogo
android install /workspace/meu-jogo/Builds/Android/app.apk
android shot
```

- A imagem é escolhida pela versão em `ProjectSettings/ProjectVersion.txt`:
  `unityci/editor:ubuntu-<versão>-android-3`. Para forçar outra, use
  `UNITY_IMAGE=...`. Confira se a tag existe em https://hub.docker.com/r/unityci/editor/tags.
- `Assets/Editor/AgentBuild.cs` é copiado para o projeto se não existir. Ele gera
  IL2CPP com ARM64 + x86_64 (x86_64 para o emulador).
- A primeira build de cada versão baixa vários GB.

## Se a licença falhar

O log mostra algo como `No valid Unity Editor license found`. Gere o `.ulf` de novo
(passos 1 a 5) e recrie o devbox. Se a Unity recusar `.ulf` vindo de outra máquina,
a alternativa é rodar o Unity Hub uma vez dentro de um container com o mesmo
`machine-id` e interface pelo browser. Abra uma issue no repo e a gente monta isso.
