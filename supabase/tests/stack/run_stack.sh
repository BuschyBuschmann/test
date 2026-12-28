#!/usr/bin/env bash
# DB-Tests aus supabase/tests/db gegen das ECHTE Supabase-Postgres des Mini-Stacks (up_docker.sh), L9/X2-8.
#
#   supabase/tests/stack/up_docker.sh
#   supabase/tests/stack/run_stack.sh              # Auswahl aus Plan 12.2: T01 T11 T12 T33 T37 T45 T80 T81
#   supabase/tests/stack/run_stack.sh all          # alle db/T<Zahl>*.sql (Auslassungen: README)
#   supabase/tests/stack/run_stack.sh T13 T68b     # einzelne Tests (Namensanfang)
#
# Je Test eine frische Datenbank aus der Vorlage `curaone_tpl` (echte Rollen, echte Schemas auth/storage mit den
# Dienst-Migrationen, Projektmigrationen als Rolle postgres). Test-Pepper und Helfer (Schema t) kommen nur in eine
# eigene Kopie; die Datenbank `postgres` der laufenden Dienste bleibt unberuehrt. Race-Tests und
# db/TSR_*.sql (Rollenwechsel per \c ohne Passwort) laufen hier nicht.
# DB-T40 (Seed) und DB-T68 (Storage-API) laufen gegen die Dienste, nicht hier (siehe README).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TESTS="$(cd "$HERE/.." && pwd)"
export SUPABASE_DIR="$(cd "$TESTS/.." && pwd)"
STATE="${STACK_STATE:-/tmp/curaone-stack}"
[ -f "$STATE/env" ] || { echo "Mini-Stack laeuft nicht (erst up_docker.sh)"; exit 2; }
. "$STATE/env"
LOG="$STATE/curaone-stack"   # Praefix der Protokolle; down_docker.sh loescht nur diese

# Die Vorlage stammt vom letzten up_docker.sh: nur mit genau denselben Migrationen testen
if ! diff "$STATE/migrations.sha256" <(cd "$SUPABASE_DIR/migrations" && LC_ALL=C sha256sum -- *.sql); then
  echo "FEHLER: supabase/migrations weicht vom Stand des Mini-Stacks ab (oder die Pruefsummen fehlen): up_docker.sh neu ausfuehren"
  exit 2
fi
BASE="${ADMIN_DB_URL%/postgres}"
SQL=(psql -X -q -w -v ON_ERROR_STOP=1)
sel=("$@"); [ $# -gt 0 ] || sel=(T01 T11 T12 T33 T37 T45 T80 T81)

# Jede Auswahl muss mindestens eine Datei treffen, sonst bliebe ein Tippfehler unbemerkt
chosen() { [ "$2" = all ] || [[ "$1" == "$2"_* ]]; }   # Testname, Auswahl
for s in "${sel[@]}"; do
  hit=0
  for f in "$TESTS"/db/T[0-9]*.sql; do ! chosen "$(basename "$f" .sql)" "$s" || { hit=1; break; }; done
  [ $hit = 1 ] || { echo "FEHLER: Auswahl '$s' trifft keinen Test (db/T<Zahl>*.sql)"; exit 2; }
done

adm() {  # Verwaltungsbefehl; nur die erwartete NOTICE entfaellt, ein Fehler bricht das Skript ab
  local out rc=0
  out="$("${SQL[@]}" "$BASE/template1" -c "$1" 2>&1)" || rc=$?
  { grep -v -e 'NOTICE:  database .* does not exist, skipping' -e '^$' <<<"$out" || true; } >&2
  [ $rc -eq 0 ] || echo "FEHLER (Exit $rc): $1" >&2
  return $rc
}
adm "DROP DATABASE IF EXISTS curaone_t WITH (FORCE)"; adm "DROP DATABASE IF EXISTS curaone_tests WITH (FORCE)"
adm "CREATE DATABASE curaone_tests TEMPLATE curaone_tpl OWNER postgres"
"${SQL[@]}" "$BASE/curaone_tests" -f "$TESTS/shim/test_pepper.sql" -f "$TESTS/db/_helpers.sql" >"$LOG-helpers.log" 2>&1 || { cat "$LOG-helpers.log"; exit 1; }

pass=0; fail=0; checks=0; bad=()
for f in "$TESTS"/db/T[0-9]*.sql; do
  name="$(basename "$f" .sql)"; hit=0
  for s in "${sel[@]}"; do ! chosen "$name" "$s" || hit=1; done
  [ $hit = 1 ] || continue
  adm "CREATE DATABASE curaone_t TEMPLATE curaone_tests OWNER postgres"
  rc=0; out="$("${SQL[@]}" -v stack=1 "$BASE/curaone_t" -f "$f" 2>&1 </dev/null)" || rc=$?
  adm "DROP DATABASE curaone_t WITH (FORCE)"
  printf '%s\n' "$out" >"$LOG-$name.log"
  n="$(grep -c 'NOTICE:  ok - ' <<<"$out" || true)"
  if [ $rc -eq 0 ] && [ "$n" -gt 0 ] && ! grep -q 'not ok - ' <<<"$out"; then
    printf 'PASS %-48s %3d Pruefungen\n' "$name" "$n"; pass=$((pass + 1)); checks=$((checks + n))
  else
    printf 'FAIL %-48s (Exit %d, %d ok)\n' "$name" "$rc" "$n"; grep -E 'ERROR|not ok' <<<"$out" | head -5 | sed 's/^/     /' || true
    fail=$((fail + 1)); bad+=("$name")
  fi
done
adm "DROP DATABASE curaone_tests WITH (FORCE)"
echo "== Stack-Ergebnis: $pass bestanden, $fail fehlgeschlagen, $checks Einzelpruefungen (Logs: $LOG-*.log)"
[ $fail -eq 0 ] || { echo "   fehlgeschlagen: ${bad[*]}"; exit 1; }
