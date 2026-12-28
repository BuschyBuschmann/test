#!/usr/bin/env bash
# DB-T100 (STACK, L9): Auth-Hook app.before_user_created (Migration 13) gegen das echte GoTrue des Mini-Stacks.
#
#   STACK_ENV=/tmp/curaone-stack/env supabase/tests/stack/T100_auth_signup_hook.sh
#
# Prueft: Registrierung per E-Mail (auch mit gefaelschten Metadaten), per OTP und per Telefon legt kein Konto an; anonyme Anmeldung,
# Konto ueber die Admin-API und Passwort-Anmeldung dieses Kontos gelingen; Einladung/generate_link der Admin-API laufen durch
# den Hook und werden abgelehnt (kein Merkmal im Ereignis, siehe Migration 13). Umwandlung einer anonymen Sitzung per PUT /user:
# ungebunden sieht das Konto nichts, ein gebundener Patient genau dieselben Zeilen wie vorher; beide loesen keine Einladung ein.
# Nur gegen 127.0.0.1; angelegte Konten verschwinden mit down_docker.sh.
set -euo pipefail
for c in curl jq psql; do command -v $c >/dev/null || { echo "$c fehlt"; exit 2; }; done
. "${STACK_ENV:-/tmp/curaone-stack/env}"
case "$API_URL" in http://127.0.0.1:*|http://localhost:*) ;; *) echo "nur gegen den lokalen Stack"; exit 2;; esac
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
FAIL=0; RUN="$(date +%s)$RANDOM"; PW="$(cat /proc/sys/kernel/random/uuid)"
ok()  { echo "ok - $1"; }
nok() { echo "not ok - $1 (HTTP $CODE: $(head -c 200 "$TMP/out"))"; FAIL=1; }
call() {  # Methode, Pfad, Bearer, JSON -> CODE, $TMP/out
  CODE="$(curl -sS -o "$TMP/out" -w '%{http_code}' -X "$1" "$API_URL$2" -H "apikey: $ANON_KEY" -H "Authorization: Bearer $3" \
          -H 'Content-Type: application/json' ${4:+-d "$4"})"
}
accounts() { psql -X -At -v ON_ERROR_STOP=1 "$ADMIN_DB_URL" -c "SELECT count(*) FROM auth.users"; }
denied() {  # Text: 403 mit der Meldung des Hooks und kein neues Konto
  if [ "$CODE" = 403 ] && grep -q 'Registrierung nicht erlaubt' "$TMP/out" && [ "$(accounts)" = "$N" ]; then ok "$1"; else nok "$1"; fi
}

N="$(accounts)"
call POST /auth/v1/signup "$ANON_KEY" "{\"email\":\"t100-a-$RUN@example.test\",\"password\":\"$PW\"}"
denied "E-Mail-Registrierung abgelehnt (403), kein Konto"
call POST /auth/v1/signup "$ANON_KEY" "{\"email\":\"t100-b-$RUN@example.test\",\"password\":\"$PW\",\"is_anonymous\":true,\"data\":{\"is_anonymous\":true}}"
denied "E-Mail-Registrierung mit gefaelschtem is_anonymous abgelehnt, kein Konto"
call POST /auth/v1/otp "$ANON_KEY" "{\"email\":\"t100-c-$RUN@example.test\",\"create_user\":true}"
denied "Anmeldecode per E-Mail (OTP) legt kein Konto an"
call POST /auth/v1/signup "$ANON_KEY" "{\"phone\":\"491500000000\",\"password\":\"$PW\"}"
case "$CODE" in 4??) [ "$(accounts)" = "$N" ] && ok "Telefon-Registrierung abgelehnt, kein Konto" || nok "Telefon-Registrierung";; *) nok "Telefon-Registrierung";; esac
call POST /auth/v1/invite "$SERVICE_ROLE_KEY" "{\"email\":\"t100-d-$RUN@example.test\"}"
denied "Einladung per E-Mail (Admin-API) laeuft durch den Hook: abgelehnt"
call POST /auth/v1/admin/generate_link "$SERVICE_ROLE_KEY" "{\"type\":\"signup\",\"email\":\"t100-e-$RUN@example.test\",\"password\":\"$PW\"}"
denied "generate_link signup (Admin-API) laeuft durch den Hook: abgelehnt"

call POST /auth/v1/signup "$ANON_KEY" '{}'
[ "$CODE" = 200 ] && [ "$(jq -r .user.is_anonymous "$TMP/out")" = true ] && ok "anonyme Anmeldung gelingt" || nok "anonyme Anmeldung"
ANON_TOK="$(jq -r '.access_token // empty' "$TMP/out")"

MAIL="t100-physio-$RUN@example.test"
call POST /auth/v1/admin/users "$SERVICE_ROLE_KEY" "{\"email\":\"$MAIL\",\"password\":\"$PW\",\"email_confirm\":true}"
[ "$CODE" = 200 ] && ok "Admin-API legt ein Konto an (ohne Hook)" || nok "Admin-API legt ein Konto an"
call POST '/auth/v1/token?grant_type=password' "$ANON_KEY" "{\"email\":\"$MAIL\",\"password\":\"$PW\"}"
[ "$CODE" = 200 ] && [ "$(jq -r .user.email "$TMP/out")" = "$MAIL" ] && ok "Passwort-Anmeldung des Kontos gelingt" || nok "Passwort-Anmeldung"
call POST '/auth/v1/token?grant_type=password' "$ANON_KEY" "{\"email\":\"$MAIL\",\"password\":\"falsch-$PW\"}"
[ "$CODE" = 400 ] && ok "falsches Passwort wird abgelehnt" || nok "falsches Passwort"

# Grenze des Hooks: Eine bestehende anonyme Sitzung kann sich selbst E-Mail und Passwort geben (PUT /user, kein neues Konto).
# Der Hook sieht das nicht (dokumentierte Grenze, README X2-HOOK); das Konto bekommt dadurch aber keine Rechte. Das gilt mit
# enable_confirmations = false (config.toml, lokal). Scheitert die Umwandlung oder die Anmeldung danach, ist das ein Fehler:
# Die folgenden Pruefungen laufen dann mit leerem Token und schlagen ebenfalls fehl.
convert() {  # Token, E-Mail, Text -> TOK = Token der Passwort-Anmeldung (leer bei Fehler)
  TOK=
  call PUT /auth/v1/user "$1" "{\"email\":\"$2\",\"password\":\"$PW\"}"
  [ "$CODE" = 200 ] && [ "$(jq -r .email "$TMP/out")" = "$2" ] && [ "$(jq -r .is_anonymous "$TMP/out")" = false ] \
    && ok "$3: PUT /user setzt E-Mail und Passwort" || nok "$3: PUT /user"
  call POST '/auth/v1/token?grant_type=password' "$ANON_KEY" "{\"email\":\"$2\",\"password\":\"$PW\"}"
  if [ "$CODE" = 200 ]; then TOK="$(jq -r '.access_token // empty' "$TMP/out")"; fi
  [ -n "$TOK" ] && ok "$3: Passwort-Anmeldung danach" || nok "$3: Passwort-Anmeldung danach"
}
rpc() { call POST "/rest/v1/rpc/$2" "$1" "$3"; }   # Token, Funktion, JSON
redeem() {  # Token, Code, erwartetes Ergebnis, Text
  rpc "$1" redeem_invitation "{\"p_code\":\"$2\"}"
  [ "$CODE" = 200 ] && [ "$(jq -r . "$TMP/out")" = "$3" ] && ok "$4 -> $3" || nok "$4 (erwartet $3)"
}
uuid() { cat /proc/sys/kernel/random/uuid; }

# Praxis mit zwei eingeladenen Patienten: Physio ist das oben ueber die Admin-API angelegte Konto. Nur Pepper (falls keiner
# gesetzt ist), Praxis und Physio-Zeile entstehen als Verwaltungsrolle, alles andere ueber die API.
PRA="$(uuid)"; PAT="$(uuid)"; PAT2="$(uuid)"
psql -X -q -v ON_ERROR_STOP=1 "$ADMIN_DB_URL" -v pra="$PRA" -v mail="$MAIL" <<'SQL'
INSERT INTO app.secrets (name, value) VALUES ('invite_pepper', 'T100-LOKALER-TEST-PEPPER-KEIN-ECHTER-WERT') ON CONFLICT (name) DO NOTHING;
INSERT INTO public.practices (id, name) VALUES (:'pra', 'T100 Praxis');
INSERT INTO public.physios (id, practice_id, display_name) SELECT id, :'pra', 'T100 Physio' FROM auth.users WHERE email = :'mail';
SQL
call POST '/auth/v1/token?grant_type=password' "$ANON_KEY" "{\"email\":\"$MAIL\",\"password\":\"$PW\"}"
PHYSIO_TOK="$(jq -r '.access_token // empty' "$TMP/out")"
invite() {  # Patient, Vorname -> INVITE
  rpc "$PHYSIO_TOK" create_patient "{\"p_id\":\"$1\",\"p_first_name\":\"$2\",\"p_injury_label\":\"Knie\",\"p_template_id\":null,\"p_local_day\":\"$(date -u +%F)\"}"
  INVITE="$(jq -r 'if type == "array" then .[0].code // empty else empty end' "$TMP/out")"
  [ "$CODE" = 200 ] && [ -n "$INVITE" ] && ok "Physio laedt $2 ein" || nok "Physio laedt $2 ein"
}
invite "$PAT" T100-Patient; CODE_PAT="$INVITE"
invite "$PAT2" T100-Patient-2; CODE_PAT2="$INVITE"

# Alles, was die API-Rolle lesen darf: je Tabelle/Sicht in public die lesbaren Spalten
psql -X -At -F' ' -v ON_ERROR_STOP=1 "$ADMIN_DB_URL" >"$TMP/tables" <<'SQL'
SELECT c.relname, string_agg(a.attname, ',' ORDER BY a.attnum)
  FROM pg_class c JOIN pg_attribute a ON a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped
 WHERE c.relnamespace = 'public'::regnamespace AND c.relkind IN ('r', 'v')
   AND has_column_privilege('authenticated', c.oid, a.attnum, 'SELECT')
 GROUP BY c.relname ORDER BY c.relname;
SQL
TABLES="$(wc -l <"$TMP/tables")"
snapshot() {  # Token, Datei: je Tabelle/Sicht "Name <sortierte Zeilen als JSON>"; ein Lesefehler ist ein Fehler
  local tab cols; : >"$2"
  [ -n "$1" ] || { CODE=-; : >"$TMP/out"; nok "Lesen ohne Token nicht moeglich"; return 0; }
  while read -r tab cols; do
    call GET "/rest/v1/$tab?select=$cols" "$1"
    if [ "$CODE" = 200 ]; then printf '%s %s\n' "$tab" "$(jq -cS 'sort_by(tostring)' "$TMP/out")" >>"$2"; else nok "Lesen von $tab"; fi
  done <"$TMP/tables"
}
rows() { sed -n "s/^$2 //p" "$1" | jq length; }   # Datei, Tabelle -> Zeilenzahl

# Fall 1: ungebundene Sitzung
convert "$ANON_TOK" "t100-f-$RUN@example.test" "ungebundene Sitzung"; T="$TOK"
snapshot "$T" "$TMP/unbound"
# Katalog-Uebungen und Vorlagen ohne Praxis gehoeren niemandem; alles andere muss leer sein
others="$(while read -r tab json; do [ "$(jq '[.[] | select((has("practice_id") and .practice_id == null) | not)] | length' <<<"$json")" = 0 ] || echo "$tab"; done <"$TMP/unbound")"
[ "$(wc -l <"$TMP/unbound")" = "$TABLES" ] && [ -z "$others" ] \
  && ok "umgewandeltes ungebundenes Konto: 0 Zeilen einer Praxis oder Person in $TABLES Tabellen/Sichten" || nok "umgewandeltes ungebundenes Konto sieht Zeilen in: $others"
redeem "$T" "$CODE_PAT2" not_allowed "umgewandeltes ungebundenes Konto loest eine gueltige Einladung ein"

# Fall 2: gebundener Patient
call POST /auth/v1/signup "$ANON_KEY" '{}'; PAT_TOK="$(jq -r '.access_token // empty' "$TMP/out")"
redeem "$PAT_TOK" "$CODE_PAT" ok "anonyme Sitzung loest die Einladung ein"
snapshot "$PAT_TOK" "$TMP/before"
convert "$PAT_TOK" "t100-g-$RUN@example.test" "gebundener Patient"; T="$TOK"
snapshot "$T" "$TMP/after"
[ "$(rows "$TMP/before" patients)" = 1 ] && [ "$(rows "$TMP/before" injuries)" = 1 ] && [ "$(rows "$TMP/before" plans)" = 1 ] && grep -q "$PAT" "$TMP/before" \
  && ok "gebundener Patient sieht vorher genau sich, seine Verletzung und seinen Plan" || nok "Ausgangslage des gebundenen Patienten"
[ "$(wc -l <"$TMP/after")" = "$TABLES" ] && diff "$TMP/before" "$TMP/after" >"$TMP/diff" \
  && ok "nach der Umwandlung dieselben Zeilen in allen $TABLES Tabellen/Sichten" || { nok "Zeilen nach der Umwandlung verschieden"; head -c 600 "$TMP/diff" 2>/dev/null || true; }
! grep -q "$PAT2" "$TMP/after" && ok "nichts vom zweiten Patienten derselben Praxis" || nok "zweiter Patient sichtbar"
redeem "$T" "$CODE_PAT2" not_allowed "umgewandelter Patient loest eine zweite, gueltige Einladung ein"
# Gegenprobe: Der zweite Patient ist fuer die Physio sichtbar und seine Einladung noch einloesbar
call GET "/rest/v1/patients?select=id,status&id=eq.$PAT2" "$PHYSIO_TOK"
[ "$CODE" = 200 ] && [ "$(jq -r '.[0].status' "$TMP/out")" = invited ] && ok "Gegenprobe: zweiter Patient weiter eingeladen" || nok "Gegenprobe: zweiter Patient"
call POST /auth/v1/signup "$ANON_KEY" '{}'; T="$(jq -r '.access_token // empty' "$TMP/out")"
redeem "$T" "$CODE_PAT2" ok "Gegenprobe: neue anonyme Sitzung loest die zweite Einladung ein"
[ $FAIL = 0 ] && echo "== T100 Stack: bestanden" || { echo "== T100 Stack: FEHLGESCHLAGEN"; exit 1; }
