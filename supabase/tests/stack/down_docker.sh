#!/usr/bin/env bash
# Baut den Mini-Stack aus up_docker.sh ab: nur Docker-Objekte mit dem Label curaone.stack=1 und die Dateien,
# die up_docker.sh und run_stack.sh im Zustandsordner angelegt haben (env, migrations.sha256, curaone-stack-*.log); der Ordner
# selbst nur, wenn up_docker.sh ihn angelegt hat und er leer ist. Images und der Docker-Daemon bleiben.
# Umgebungsvariable: STACK_STATE (Standard /tmp/curaone-stack).
set -euo pipefail
STATE="${STACK_STATE:-/tmp/curaone-stack}"
F=(--filter label=curaone.stack=1)
ids="$(docker ps -aq "${F[@]}")"; [ -z "$ids" ] || docker rm -f -v $ids >/dev/null
ids="$(docker network ls -q "${F[@]}")"; [ -z "$ids" ] || docker network rm $ids >/dev/null
ids="$(docker volume ls -q "${F[@]}")"; [ -z "$ids" ] || docker volume rm $ids >/dev/null
if [ -f "$STATE/env" ] && grep -qx '# curaone-stack' "$STATE/env"; then
  created="$(sed -n 's/^STACK_STATE_CREATED=//p' "$STATE/env")"
  rm -f "${STATE:?}/env" "${STATE:?}/migrations.sha256" "${STATE:?}/curaone-stack-"*.log
  [ "$created" != 1 ] || rmdir "$STATE" 2>/dev/null || true
fi
echo "Mini-Stack abgebaut"
