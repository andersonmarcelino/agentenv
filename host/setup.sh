#!/usr/bin/env bash
# Prepara o host para o agentenv (idempotente; pode rodar de novo à vontade).
#   - cria o .env a partir do .env.example
#   - cria as pastas de dados com o dono certo (uid 1000)
#   - cria a rede agentenv-joplin (devbox <-> joplin-mcp)
#
# Uso:  sudo ./host/setup.sh
set -euo pipefail
cd "$(dirname "$0")/.."

[ "$(id -u)" -eq 0 ] || { echo "rode com sudo"; exit 1; }

if [ ! -f .env ]; then
  cp .env.example .env
  chmod 600 .env
  echo "criado .env (edite antes de subir)"
fi
set -a; . ./.env; set +a
DATA="${AGENTENV_DATA:-/serve/data/agentenv}"

for d in workspace workspace/.artifacts/playwright claude ssh docker tailscale browser android; do
  mkdir -p "$DATA/$d"
done
chown -R 1000:1000 "$DATA/workspace" "$DATA/claude" "$DATA/ssh" "$DATA/browser" "$DATA/android"
chmod 700 "$DATA/ssh"
mkdir -p secrets && chmod 700 secrets
echo "dados em $DATA"

if ! docker network inspect agentenv-joplin >/dev/null 2>&1; then
  docker network create agentenv-joplin >/dev/null
  echo "rede agentenv-joplin criada"
fi

if ! docker info --format '{{json .Runtimes}}' | grep -q sysbox-runc; then
  echo "AVISO: Sysbox não instalado. Rode: sudo ./host/install-sysbox.sh"
fi
if [ ! -e /dev/kvm ]; then
  echo "AVISO: /dev/kvm não existe; o emulador Android não vai subir"
fi

cat <<'EOF'

Próximos passos (veja README.md):
  1. edite .env
  2. docker compose up -d --build
  3. docker exec -it -u agent agentenv-devbox tmux attach -t claude   (login no Claude)
EOF
