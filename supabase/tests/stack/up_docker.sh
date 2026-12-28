#!/usr/bin/env bash
# Lokaler Mini-Stack per `docker run` (L9, X2-8) fuer Umgebungen, in denen `supabase start` nicht laeuft
# (die CLI startet beim Schema-Setup immer Realtime, das IPv6 im Kernel verlangt: eafnosupport).
#
#   supabase/tests/stack/up_docker.sh      # aufbauen (ersetzt einen vorhandenen Mini-Stack)
#   supabase/tests/stack/down_docker.sh    # abbauen (Container, Netz, Volumes, Zustandsdateien)
#
# Dienste (Versionen wie Supabase-CLI 2.54.11, Images von ghcr.io): Postgres 17, GoTrue, PostgREST, Storage-API
# (Dateien im Volume) und ein kleines Gateway statt Kong (gateway.js). NICHT enthalten: Realtime, Kong, Studio,
# Mailserver, imgproxy, Edge Functions. Nur 127.0.0.1, nur IPv4.
#
# Ablauf wie die CLI: Datenbank -> Dienst-Migrationen (Storage, Auth) -> supabase/migrations/*.sql als Rolle postgres
# -> Dienste. Zusaetzlich entsteht vor dem Start der Dienste die Vorlage `curaone_tpl` fuer run_stack.sh.
#
# Schluessel und Passwoerter sind Wegwerfwerte, bei jedem Lauf neu erzeugt; sie stehen nur in $STACK_STATE/env (0600):
#   API_URL, ANON_KEY, SERVICE_ROLE_KEY, JWT_SECRET, DB_URL (Rolle postgres), ADMIN_DB_URL (supabase_admin)
# Umgebungsvariablen: STACK_STATE (Standard /tmp/curaone-stack), API_PORT (54321), DB_PORT (54322),
#   JWT_EXP (Standard aus config.toml)
# Ein vorhandener Ordner STACK_STATE wird mitbenutzt, seine Rechte bleiben; eine fremde Datei `env` darin fuehrt zum Abbruch.
# Auth-Einstellungen einschliesslich des Hooks app.before_user_created (Migration 13) kommen aus config.toml.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SUPA="$(cd "$HERE/../.." && pwd)"
STATE="${STACK_STATE:-/tmp/curaone-stack}"
API_PORT="${API_PORT:-54321}"; DB_PORT="${DB_PORT:-54322}"
P=curaone_stack
REG=ghcr.io/supabase
IMG_DB=$REG/postgres:17.6.1.029; IMG_AUTH=$REG/gotrue:v2.180.0; IMG_REST=$REG/postgrest:v13.0.7; IMG_STORAGE=$REG/storage-api:v1.28.2
for c in docker psql openssl curl; do command -v "$c" >/dev/null || { echo "$c fehlt"; exit 2; }; done
docker info >/dev/null 2>&1 || { echo "Docker-Daemon nicht erreichbar"; exit 2; }

cfg() { sed -n "/^\[$1\]/,/^\[/{s/^$2 *= *\(.*\)$/\1/p}" "$SUPA/config.toml" | head -1; }   # Abschnitt, Schluessel
list() { tr -d '[]" ' <<<"$1"; }
not() { [ "$1" = true ] && echo false || echo true; }
SCHEMAS="$(list "$(cfg api schemas)")"; SEARCH="$(list "$(cfg api extra_search_path)")"; MAXROWS="$(cfg api max_rows)"
SIZE="$(cfg storage file_size_limit | tr -d '"')"; case "$SIZE" in *MiB) SIZE=$(( ${SIZE%MiB} * 1024 * 1024 ));; esac
JWT_EXP="${JWT_EXP:-$(cfg auth jwt_expiry)}"

"$HERE/down_docker.sh" >/dev/null
[ ! -e "$STATE/env" ] || { echo "$STATE/env stammt nicht von up_docker.sh: anderen Ordner in STACK_STATE angeben"; exit 2; }
CREATED=0; [ -d "$STATE" ] || { mkdir -p -m 700 "$STATE"; CREATED=1; }
LOG="$STATE/curaone-stack"   # Praefix der Protokolle; down_docker.sh loescht nur diese

b64() { openssl base64 -A | tr '+/' '-_' | tr -d '='; }
JWT_SECRET="$(openssl rand -hex 32)"; PGPW="$(openssl rand -hex 16)"
jwt() {  # Rolle -> JWT, 10 Tage gueltig
  local h p now; now="$(date +%s)"
  h="$(printf '{"alg":"HS256","typ":"JWT"}' | b64)"
  p="$(printf '{"iss":"curaone-local-stack","role":"%s","iat":%d,"exp":%d}' "$1" "$now" "$((now + 864000))" | b64)"
  printf '%s.%s.%s' "$h" "$p" "$(printf '%s.%s' "$h" "$p" | openssl dgst -sha256 -hmac "$JWT_SECRET" -binary | b64)"
}
ANON_KEY="$(jwt anon)"; SERVICE_ROLE_KEY="$(jwt service_role)"
( umask 077; cat >"$STATE/env" <<ENV
# curaone-stack
STACK_STATE_CREATED=$CREATED
API_URL=http://127.0.0.1:$API_PORT
ANON_KEY=$ANON_KEY
SERVICE_ROLE_KEY=$SERVICE_ROLE_KEY
JWT_SECRET=$JWT_SECRET
DB_URL=postgresql://postgres:$PGPW@127.0.0.1:$DB_PORT/postgres
ADMIN_DB_URL=postgresql://supabase_admin:$PGPW@127.0.0.1:$DB_PORT/postgres
ENV
)
(cd "$SUPA/migrations" && LC_ALL=C sha256sum -- *.sql) >"$STATE/migrations.sha256"   # run_stack.sh vergleicht damit
ADMIN="postgresql://supabase_admin:$PGPW@127.0.0.1:$DB_PORT"
SQL=(psql -X -q -v ON_ERROR_STOP=1)
L=(--label curaone.stack=1)
wait_for() {  # Dienst, Pruefbefehl
  local n="$1" i; shift
  for i in $(seq 1 90); do "$@" >/dev/null 2>&1 && return 0; sleep 1; done
  echo "FEHLER: $n nicht bereit"; docker logs --tail 30 "${P}_$n" 2>&1 || true; exit 1
}

docker network create "${L[@]}" "${P}_net" >/dev/null
docker volume create "${L[@]}" "${P}_db" >/dev/null; docker volume create "${L[@]}" "${P}_storage" >/dev/null

echo "== Postgres ($IMG_DB)"
docker run -d --name ${P}_db "${L[@]}" --network ${P}_net --network-alias db -p 127.0.0.1:"$DB_PORT":5432 \
  -e POSTGRES_PASSWORD="$PGPW" -e JWT_SECRET="$JWT_SECRET" -e JWT_EXP="$JWT_EXP" -v ${P}_db:/var/lib/postgresql/data "$IMG_DB" >/dev/null
wait_for db "${SQL[@]}" "$ADMIN/postgres" -c 'SELECT 1'      # TCP ist erst nach den Init-Skripten offen
"${SQL[@]}" "$ADMIN/postgres" -v pw="$PGPW" <<'SQL'
ALTER USER postgres WITH PASSWORD :'pw';
ALTER USER authenticator WITH PASSWORD :'pw';
ALTER USER supabase_auth_admin WITH PASSWORD :'pw';
ALTER USER supabase_storage_admin WITH PASSWORD :'pw';
SQL

AUTH_ENV=(-e API_EXTERNAL_URL="http://127.0.0.1:$API_PORT" -e GOTRUE_API_HOST=0.0.0.0 -e GOTRUE_API_PORT=9999
  -e GOTRUE_DB_DRIVER=postgres -e GOTRUE_DB_DATABASE_URL="postgresql://supabase_auth_admin:$PGPW@db:5432/postgres"
  -e GOTRUE_SITE_URL="$(cfg auth site_url | tr -d '"')" -e GOTRUE_JWT_ADMIN_ROLES=service_role -e GOTRUE_JWT_AUD=authenticated
  -e GOTRUE_JWT_DEFAULT_GROUP_NAME=authenticated -e GOTRUE_JWT_EXP="$JWT_EXP" -e GOTRUE_JWT_SECRET="$JWT_SECRET"
  -e GOTRUE_JWT_ISSUER="http://127.0.0.1:$API_PORT/auth/v1"
  -e GOTRUE_DISABLE_SIGNUP="$(not "$(cfg auth enable_signup)")"
  -e GOTRUE_EXTERNAL_ANONYMOUS_USERS_ENABLED="$(cfg auth enable_anonymous_sign_ins)"
  -e GOTRUE_EXTERNAL_EMAIL_ENABLED="$(cfg auth.email enable_signup)"
  -e GOTRUE_HOOK_BEFORE_USER_CREATED_ENABLED="$(cfg auth.hook.before_user_created enabled)"
  -e GOTRUE_HOOK_BEFORE_USER_CREATED_URI="$(cfg auth.hook.before_user_created uri | tr -d '"')"
  -e GOTRUE_EXTERNAL_PHONE_ENABLED="$(cfg auth.sms enable_signup)"
  -e GOTRUE_MAILER_AUTOCONFIRM="$(not "$(cfg auth.email enable_confirmations)")"
  -e GOTRUE_SECURITY_REFRESH_TOKEN_ROTATION_ENABLED="$(cfg auth enable_refresh_token_rotation)"
  -e GOTRUE_SECURITY_REFRESH_TOKEN_REUSE_INTERVAL=10 -e GOTRUE_RATE_LIMIT_ANONYMOUS_USERS=1000)
ST_ENV=(-e ANON_KEY="$ANON_KEY" -e SERVICE_KEY="$SERVICE_ROLE_KEY" -e AUTH_JWT_SECRET="$JWT_SECRET" -e PGRST_JWT_SECRET="$JWT_SECRET"
  -e DATABASE_URL="postgresql://supabase_storage_admin:$PGPW@db:5432/postgres" -e DB_INSTALL_ROLES=false
  -e FILE_SIZE_LIMIT="$SIZE" -e UPLOAD_FILE_SIZE_LIMIT="$SIZE" -e STORAGE_BACKEND=file -e FILE_STORAGE_BACKEND_PATH=/mnt
  -e TENANT_ID=stub -e REGION=stub -e GLOBAL_S3_BUCKET=stub -e ENABLE_IMAGE_TRANSFORMATION=false)

echo "== Dienst-Migrationen (Storage, Auth)"
once() {  # Name, docker-run-Argumente
  local n="$1"; shift
  docker run --rm "${L[@]}" --network ${P}_net "$@" >"$LOG-$n.log" 2>&1 || { echo "FEHLER: $n"; cat "$LOG-$n.log"; exit 1; }
}
once storage-migrate "${ST_ENV[@]}" "$IMG_STORAGE" node dist/scripts/migrate-call.js
once auth-migrate "${AUTH_ENV[@]}" "$IMG_AUTH" auth migrate

echo "== Migrationen des Projekts als Rolle postgres"
for m in "$SUPA"/migrations/*.sql; do
  log="$LOG-$(basename "$m" .sql).log"
  "${SQL[@]}" "postgresql://postgres:$PGPW@127.0.0.1:$DB_PORT/postgres" -f "$m" >"$log" 2>&1 \
    || { echo "FEHLER in $(basename "$m"):"; cat "$log"; exit 1; }
  echo "ok - $(basename "$m")"
done
"${SQL[@]}" "$ADMIN/template1" -o /dev/null -c "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE datname = 'postgres'"
"${SQL[@]}" "$ADMIN/template1" -c "CREATE DATABASE curaone_tpl TEMPLATE postgres OWNER postgres"

echo "== Dienste (Auth, PostgREST mit Schemas '$SCHEMAS', Storage, Gateway)"
run() { local n="$1"; shift; docker run -d --name "${P}_$n" "${L[@]}" --network ${P}_net --network-alias "$n" "$@" >/dev/null; }
run auth "${AUTH_ENV[@]}" "$IMG_AUTH"
run rest -e PGRST_DB_URI="postgresql://authenticator:$PGPW@db:5432/postgres" -e PGRST_DB_SCHEMAS="$SCHEMAS" \
  -e PGRST_DB_EXTRA_SEARCH_PATH="$SEARCH" -e PGRST_DB_MAX_ROWS="$MAXROWS" -e PGRST_DB_ANON_ROLE=anon \
  -e PGRST_JWT_SECRET="$JWT_SECRET" -e PGRST_SERVER_HOST=0.0.0.0 "$IMG_REST"
run storage -v ${P}_storage:/mnt "${ST_ENV[@]}" "$IMG_STORAGE"
run gateway -p 127.0.0.1:"$API_PORT":8000 -v "$HERE/gateway.js:/gateway.js:ro" "$IMG_STORAGE" node /gateway.js
A="http://127.0.0.1:$API_PORT"
wait_for auth curl -fsS "$A/auth/v1/health"
wait_for rest curl -fsS "$A/rest/v1/" -H "apikey: $SERVICE_ROLE_KEY"
wait_for storage curl -fsS "$A/storage/v1/status"
echo "== bereit: $A (Werte: $STATE/env)"
