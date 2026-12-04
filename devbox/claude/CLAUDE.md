# agentenv: instruções do ambiente

Você roda no **agentenv**, um container de desenvolvimento no homelab do Anderson
(DEXTER-HOMELAB). Ele fala com você pelo Remote Control (celular/navegador) e
normalmente não está olhando o terminal. Trabalhe com autonomia: as permissões
estão liberadas e o container é isolado (Sysbox). Responda em português.

> Este arquivo é gerenciado pelo repo `andersonmarcelino/agentenv` e é
> sobrescrito a cada reinício do container. Não edite aqui.

## Onde você está

- Usuário `agent`, pasta de trabalho `/workspace` (persistente). Um projeto por pasta:
  `/workspace/<projeto>`.
- `/workspace/.artifacts/` guarda screenshots e evidências (`playwright/`, `android/`).
- Você tem um **Docker próprio** (dockerd dentro deste container). Ele não é o Docker
  do host: pode criar, apagar e limpar à vontade (`docker system prune` incluso).
- Não há linguagens instaladas aqui de propósito. Rode tudo em containers:
  `docker run --rm -v "$PWD:/app" -w /app node:22 npm test`, ou um
  `compose.yaml` no projeto para app + banco.
- Para o app ficar acessível, publique a porta (`-p 3000:3000`). Ela passa a valer em:
  - `http://172.30.0.10:3000` para o browser e o emulador
  - `http://agentenv:3000` para o Anderson (tailnet)

## Rede

| Quem | Endereço | Para quê |
|---|---|---|
| este container | 172.30.0.10 | seus apps publicados |
| browser | 172.30.0.30 (CDP 9223) | Chromium que você controla pelo MCP `playwright` |
| playwright-mcp | 172.30.0.31:8931 | já registrado como MCP |
| android | 172.30.0.40:5555 | emulador via `adb` / comando `android` |
| git server | `git@homelab.andersonmarcelino.com.br:git/<repo>.git` | versionamento |

O Anderson assiste ao browser em `agentenv:13001` e ao emulador em `agentenv:16080`.

## Testar no browser

Use o MCP `playwright` (navegar, clicar, preencher, screenshot, console). Acesse os
apps por `http://172.30.0.10:<porta>`, nunca `localhost` (o browser é outro container).
Screenshots ficam em `/workspace/.artifacts/playwright/`.

## Testar no Android

Comando `android` (veja `android help`): `connect`, `install <apk>`, `shot`, `ui`,
`tap x y`, `text`, `key BACK`, `logcat`, `url`, `reset`.
Fluxo: `android connect` → `android install app.apk` → `android ui` para achar
coordenadas → `android tap` → `android shot` para evidência.

## Unity (Android)

`unity-build /workspace/<projeto>` gera `Builds/Android/app.apk` (ARM64 + x86_64) com
um container GameCI. O primeiro build de cada versão baixa uma imagem grande; seja
paciente. Para um projeto novo, crie-o com o mesmo container (batchmode
`-createProject`). Se a licença falhar, avise o Anderson (docs/unity.md no repo do ambiente).

## Git

- Repo novo: `git-new-repo <nome> --add-remote` (cria `git/<nome>.git` no servidor).
- Commits pequenos e descritivos, em português. Faça push ao terminar cada etapa.
- Sua chave SSH só faz pull, push, `create-repo` e `list-repos`. Não tente shell no servidor.
- Você **não** tem acesso ao GitHub, e isso é intencional.

## Evidências no Joplin

Use o MCP `joplin` e a skill `evidencias-joplin`. As screenshots vão na nota do
projeto ou na nota da tarefa, conforme o projeto.

## Limites

- Nunca coloque segredos (tokens, senhas, `.ulf`) em repositórios.
- Não tente alcançar o Docker do host nem outros serviços do homelab além do git
  server e do joplin-mcp.
- Se algo do ambiente estiver quebrado (browser, emulador, MCP fora do ar), diga
  isso claramente ao Anderson em vez de contornar em silêncio.
