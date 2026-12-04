#!/usr/bin/env bash
# Instala o runtime Sysbox CE no host (Debian 12).
#
# O que acontece:
#   1. derruba o compose principal (o instalador pode reiniciar o Docker e a
#      documentação recomenda não ter containers rodando)
#   2. baixa e instala o .deb oficial do Sysbox
#   3. confere o serviço e o runtime registrado no Docker
#   4. sobe o compose principal de novo
#
# Os dados dos seus serviços estão em bind mounts (/serve/data/...), então
# `docker compose down` não apaga nada: os containers são recriados no `up`.
#
# Uso:  sudo ./host/install-sysbox.sh [/caminho/docker-compose.yml]
set -euo pipefail

SYSBOX_VERSION="${SYSBOX_VERSION:-0.7.1}"
MAIN_COMPOSE="${1:-/serve/docker-compose.yml}"
DEB="sysbox-ce_${SYSBOX_VERSION}.linux_amd64.deb"
URL="https://github.com/nestybox/sysbox/releases/download/v${SYSBOX_VERSION}/${DEB}"

[ "$(id -u)" -eq 0 ] || { echo "rode com sudo"; exit 1; }

if systemctl is-active --quiet sysbox 2>/dev/null; then
  echo "Sysbox já está ativo:"; sysbox-runc --version; exit 0
fi

echo "== Kernel: $(uname -r) (recomendado >= 5.12; Debian 12 não está na lista oficial, mas é esperado funcionar)"

echo "== Baixando $URL"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
curl -fL "$URL" -o "$tmp/$DEB"
echo "sha256: $(sha256sum "$tmp/$DEB" | cut -d' ' -f1)"
if [ -n "${SYSBOX_SHA256:-}" ]; then
  echo "${SYSBOX_SHA256}  $tmp/$DEB" | sha256sum -c -
else
  echo "(confira o sha256 acima com o publicado na página de release, ou rode com SYSBOX_SHA256=... para verificar automaticamente)"
fi

echo "== Backup de /etc/docker/daemon.json"
[ -f /etc/docker/daemon.json ] && cp -a /etc/docker/daemon.json "/etc/docker/daemon.json.bak.$(date +%s)"

echo "== Parando o compose principal: $MAIN_COMPOSE"
if [ -f "$MAIN_COMPOSE" ]; then
  docker compose -f "$MAIN_COMPOSE" down
fi
left=$(docker ps -q | wc -l)
if [ "$left" -gt 0 ]; then
  echo "Ainda há $left containers rodando fora do compose:"; docker ps --format '  {{.Names}}'
  read -rp "Parar todos agora? [s/N] " ans
  [ "${ans,,}" = "s" ] && docker stop $(docker ps -q)
fi

echo "== Instalando"
apt-get update
apt-get install -y jq
apt-get install -y "$tmp/$DEB"

echo "== Verificando"
systemctl --no-pager status sysbox -n5 || true
docker info --format '{{json .Runtimes}}' | jq -r 'keys[]' | grep -q sysbox-runc \
  && echo "OK: runtime sysbox-runc registrado no Docker" \
  || { echo "ERRO: sysbox-runc não aparece em docker info"; exit 1; }

echo "== Teste rápido: Docker dentro de um container Sysbox"
docker run --rm --runtime=sysbox-runc nestybox/alpine-docker sh -c 'dockerd >/dev/null 2>&1 & sleep 5; docker run --rm hello-world' \
  && echo "OK: Docker-in-Docker sem --privileged funcionando" \
  || echo "AVISO: teste falhou; veja 'journalctl -u sysbox'"

echo "== Subindo o compose principal de novo"
[ -f "$MAIN_COMPOSE" ] && docker compose -f "$MAIN_COMPOSE" up -d

echo "Pronto."
