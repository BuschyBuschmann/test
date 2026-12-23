#!/usr/bin/env bash
# DB-T68 (STACK, X2-8, Plan F2-9 1.6): Storage-Bucket exercise-images gegen den ECHTEN lokalen Supabase-Stack.
#
# STAND: NIE GEGEN EINEN STACK AUSGEFUEHRT (kein Docker/Supabase-CLI in der Entwicklungsumgebung; erster Lauf = X2-8). Geprueft wurde nur:
#   * `bash -n` (Syntax),
#   * der Datenblock `T68_data.sql` (Praxen, Physios, Patienten, Plan, Zuweisung, Bindung) lokal gegen die Nachbildung
#     (tests/shim) mit den echten Migrationen und
#   * die Auswertung der HTTP-Status durch `T68_stub_selftest.sh` (curl-Stub: erwartetes Verhalten besteht, 5xx beim Signieren,
#     Auflisten und Lesen durch Fremde laesst das Skript scheitern; fuer Upload/Loeschen gibt es keinen 5xx-Beleg).
# Nicht geprueft: Aufrufe der Auth-/Storage-API, Statuscodes, JWT-Anspruch is_anonymous. Statuscodes sind deshalb absichtlich
# tolerant (jeder 4xx gilt als "abgelehnt"; Storage antwortet je nach Version mit 400 oder 403/404/409/413/415). Erster
# Lauf = Teil von X2-8; Abweichungen dort korrigieren und diesen Kopf anpassen.
#
# Voraussetzung: Linux (die IDs kommen aus /proc/sys/kernel/random/uuid), `supabase start` (lokal, Docker), alle Migrationen
# angewandt (`supabase db reset`), psql, curl, jq.
# Rolle des Datenblocks: T68_data.sql laeuft ueber DB_URL (am echten Stack die Rolle `postgres`) und wechselt per SET ROLE auf
# `authenticated`. Das gelingt nur, weil `postgres` dort Mitglied der API-Rollen ist. In der lokalen Nachbildung (tests/shim) ist
# `postgres` KEIN Mitglied (das haelt DB-T02 aussagekraeftig); dort laeuft der Datenblock als Superuser `supabase_admin`.
# Fehlt die Mitgliedschaft am Stack, bricht der Datenblock mit einem SET-ROLE-Fehler ab ("Testdaten konnten nicht angelegt werden").
# Das Skript verbindet sich nur mit dem lokalen Stack (127.0.0.1) und legt Testdaten an; nie gegen ein Remote-Projekt.
# Schluessel kommen aus `supabase status -o env` (lokale Entwicklungsschluessel), nichts davon gehoert ins Repository.
# Hinterlassen: Testdatenbankzeilen (Praxen "T68 ...", Patienten, Uebungen) bleiben im lokalen Stack; `supabase db reset`
# raeumt sie auf. Dateien im Bucket werden ueber die Storage-API geloescht (nicht per SQL auf storage.objects).
#
# Prueft ueber die Storage-API (nicht ueber SQL): privater Bucket (kein public-URL-Zugriff), Upload nur als JPEG bis 5 MiB
# (PNG, 5,1 MiB abgelehnt), Upload/Loeschen nur durch Physio der Praxis im Pfad, Lesen durch Physio und Patient mit sichtbarer
# Uebung, fremde Praxis, Patient ohne die Uebung, ungebundene angemeldete Sitzung und anon ohne Zugriff, signierte URL nur nach
# bestandener Leseregel (auch fuer Patient ohne Zugriff und ungebundene Sitzung verweigert), Listing ohne Fremddaten,
# Waise (Datei ohne Zeile) fuer Patient unsichtbar, Pfad-Tricks (Gross-/Kleinschreibung, "..", Fremdpraxis) abgelehnt,
# am Ende nur die erwarteten Dateien im Bucket (nichts "trotz Ablehnung" gespeichert).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
command -v supabase >/dev/null || { echo "supabase CLI fehlt"; exit 2; }
command -v curl >/dev/null && command -v jq >/dev/null && command -v psql >/dev/null || { echo "curl, jq und psql noetig"; exit 2; }
eval "$(supabase status -o env | sed 's/^/export /')"      # API_URL, ANON_KEY, SERVICE_ROLE_KEY, DB_URL
case "$API_URL" in http://127.0.0.1:*|http://localhost:*) ;; *) echo "nur gegen den lokalen Stack"; exit 2;; esac
ok()  { echo "ok - $1"; }
nok() { echo "not ok - $1"; FAIL=1; }
FAIL=0
uuid() { cat /proc/sys/kernel/random/uuid; }
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

# --- Konten ueber die Auth-API des lokalen Stacks (E-Mail-Selbstregistrierung ist abgeschaltet: Admin-API mit dem Servicekey) ---
PW="$(uuid)"
mkphysio() {  # Name -> schreibt $TMP/<Name>.id und $TMP/<Name>.tok
  local mail="t68-$1-$RANDOM@example.test" r
  r="$(curl -fsS -X POST "$API_URL/auth/v1/admin/users" -H "apikey: $SERVICE_ROLE_KEY" -H "Authorization: Bearer $SERVICE_ROLE_KEY" \
        -H 'Content-Type: application/json' -d "{\"email\":\"$mail\",\"password\":\"$PW\",\"email_confirm\":true}")"
  jq -r .id <<<"$r" >"$TMP/$1.id"
  r="$(curl -fsS -X POST "$API_URL/auth/v1/token?grant_type=password" -H "apikey: $ANON_KEY" -H 'Content-Type: application/json' \
        -d "{\"email\":\"$mail\",\"password\":\"$PW\"}")"
  jq -r .access_token <<<"$r" >"$TMP/$1.tok"
}
mkanon() {  # Name -> anonyme Sitzung (wie die Patienten-App)
  local r; r="$(curl -fsS -X POST "$API_URL/auth/v1/signup" -H "apikey: $ANON_KEY" -H 'Content-Type: application/json' -d '{}')"
  jq -r .user.id <<<"$r" >"$TMP/$1.id"; jq -r .access_token <<<"$r" >"$TMP/$1.tok"
}
mkphysio a; mkphysio b; mkanon p; mkanon p2; mkanon unbound
UID_A="$(<"$TMP/a.id")"; TOK_A="$(<"$TMP/a.tok")"; UID_B="$(<"$TMP/b.id")"; TOK_B="$(<"$TMP/b.tok")"
UID_P="$(<"$TMP/p.id")"; TOK_P="$(<"$TMP/p.tok")"; UID_P2="$(<"$TMP/p2.id")"; TOK_P2="$(<"$TMP/p2.tok")"; TOK_U="$(<"$TMP/unbound.tok")"
for v in "$UID_A" "$UID_B" "$UID_P" "$UID_P2" "$TOK_A" "$TOK_B" "$TOK_P" "$TOK_P2" "$TOK_U"; do
  { [ -n "$v" ] && [ "$v" != "null" ]; } || { echo "Konto/Token fehlt: Auth-API lieferte keine Werte"; exit 2; }
done

# --- Testdaten ueber die echten RPCs (siehe T68_data.sql): Praxen A und B, Physios, Uebungen, Bild, Patienten mit Plan, Bindung ---
PRA="$(uuid)"; PRB="$(uuid)"; EX="$(uuid)"; EXB="$(uuid)"; IMG="$(uuid)"; ORPH="$(uuid)"
PAT="$(uuid)"; PAT2="$(uuid)"; PH="$(uuid)"; PH2="$(uuid)"; ITEM="$(uuid)"
psql -X -q -o /dev/null -v ON_ERROR_STOP=1 "$DB_URL" \
  -v pra="$PRA" -v prb="$PRB" -v uid_a="$UID_A" -v uid_b="$UID_B" -v uid_p="$UID_P" -v uid_p2="$UID_P2" \
  -v ex="$EX" -v exb="$EXB" -v img="$IMG" -v pat="$PAT" -v pat2="$PAT2" -v ph="$PH" -v ph2="$PH2" -v item="$ITEM" \
  -f "$HERE/T68_data.sql" || { echo "Testdaten konnten nicht angelegt werden"; exit 2; }

PATH_OK="$PRA/$EX/$IMG.jpg"; PATH_ORPH="$PRA/$EX/$ORPH.jpg"; PATH_B="$PRB/$EXB/$(uuid).jpg"
mkjpeg() { head -c "$1" /dev/zero | tr '\0' 'A' >"$2"; printf '\xff\xd8\xff\xe0' | dd of="$2" conv=notrunc 2>/dev/null; }
mkjpeg 20000 "$TMP/ok.jpg"; mkjpeg 5347738 "$TMP/big.jpg"        # 5,1 MiB
# Alle Aufrufe mit --path-as-is: curl normalisiert "/../" sonst selbst weg, und der Server saehe den Trick nie.
cu() { curl -s --path-as-is "$@"; }
up() {  # token pfad datei mime -> HTTP-Status
  cu -o "$TMP/resp" -w '%{http_code}' -X POST "$API_URL/storage/v1/object/exercise-images/$2" -H "apikey: $ANON_KEY" -H "Authorization: Bearer $1" \
       -H "Content-Type: $4" -H 'x-upsert: false' -H 'cache-control: max-age=0' --data-binary "@$3"; }
get() { cu -o "$TMP/get" -w '%{http_code}' "$API_URL/storage/v1/object/authenticated/exercise-images/$2" -H "apikey: $ANON_KEY" -H "Authorization: Bearer $1"; }
del() { cu -o "$TMP/del" -w '%{http_code}' -X DELETE "$API_URL/storage/v1/object/exercise-images/$2" -H "apikey: $ANON_KEY" -H "Authorization: Bearer $1"; }
fatal() { echo "$1" >>"$TMP/fatal"; }   # Fehler aus Unterprozessen ($(...)): Marker-Datei, am Ende ausgewertet
sign() {  # token pfad -> signierte URL; leer NUR bei einer 4xx-Ablehnung; alles andere (5xx, 3xx, 000, 2xx ohne URL) = Fehler
  local code url
  code="$(cu -o "$TMP/sign" -w '%{http_code}' -X POST "$API_URL/storage/v1/object/sign/exercise-images/$2" -H "apikey: $ANON_KEY" \
          -H "Authorization: Bearer $1" -H 'Content-Type: application/json' -d '{"expiresIn":60}')" || code=000
  if [[ "$code" =~ ^4[0-9][0-9]$ ]]; then return 0; fi
  url="$(jq -r '.signedURL? // empty' "$TMP/sign" 2>/dev/null || true)"
  if [[ "$code" =~ ^2[0-9][0-9]$ ]] && [ -n "$url" ]; then printf '%s' "$url"; return 0; fi
  fatal "sign: unerwartete Antwort HTTP $code"; return 0; }
list() {  # token praefix -> Dateinamen (eine je Zeile, sortiert); leer nur bei HTTP 200 mit leerem Array; sonst Fehler
  local code
  code="$(cu -o "$TMP/list" -w '%{http_code}' -X POST "$API_URL/storage/v1/object/list/exercise-images" -H "apikey: $ANON_KEY" \
          -H "Authorization: Bearer $1" -H 'Content-Type: application/json' -d "{\"prefix\":\"$2\",\"limit\":100}")" || code=000
  if [ "$code" != "200" ] || ! jq -e 'type == "array"' "$TMP/list" >/dev/null 2>&1; then
    fatal "list: unerwartete Antwort HTTP $code"; return 0; fi
  jq -r '.[].name' "$TMP/list" | sort; }
expect()  { [ "$1" = "$2" ] && ok "$3" || nok "$3 (erhalten HTTP $1, erwartet $2)"; }
denied()  { [[ "$1" =~ ^4[0-9][0-9]$ ]] && ok "$2" || nok "$2 (erhalten HTTP $1, erwartet eine 4xx-Ablehnung)"; }   # jede 4xx; 2xx und 5xx sind Fehler

# Bucket-Konfiguration
B="$(curl -fsS "$API_URL/storage/v1/bucket/exercise-images" -H "apikey: $SERVICE_ROLE_KEY" -H "Authorization: Bearer $SERVICE_ROLE_KEY")"
[ "$(jq -r .public <<<"$B")" = "false" ] && ok "Bucket privat" || nok "Bucket ist oeffentlich"
[ "$(jq -r .file_size_limit <<<"$B")" = "5242880" ] && ok "Bucket: 5 MiB" || nok "Bucket: Groessenlimit"
[ "$(jq -c .allowed_mime_types <<<"$B")" = '["image/jpeg"]' ] && ok "Bucket: nur image/jpeg" || nok "Bucket: MIME-Liste"
# Upload
expect "$(up "$TOK_A" "$PATH_OK" "$TMP/ok.jpg" image/jpeg)" 200 "Physio A: Upload JPEG in eigenen Pfad"
denied "$(up "$TOK_A" "$PATH_OK" "$TMP/ok.jpg" image/jpeg)" "Physio A: zweiter Upload gleicher Pfad abgelehnt (kein Ueberschreiben)"
denied "$(up "$TOK_A" "$PRA/$EX/$(uuid).jpg" "$TMP/ok.jpg" image/png)" "Physio A: PNG abgelehnt (MIME)"
denied "$(up "$TOK_A" "$PRA/$EX/$(uuid).jpg" "$TMP/big.jpg" image/jpeg)" "Physio A: 5,1 MiB abgelehnt"
denied "$(up "$TOK_A" "$PATH_B" "$TMP/ok.jpg" image/jpeg)" "Physio A: Upload in den Pfad der Praxis B abgelehnt"
denied "$(up "$TOK_B" "$PRA/$EX/$(uuid).jpg" "$TMP/ok.jpg" image/jpeg)" "Physio B: Upload in den Pfad der Praxis A abgelehnt"
denied "$(up "$TOK_A" "$PRA/$EXB/$(uuid).jpg" "$TMP/ok.jpg" image/jpeg)" "Physio A: Pfad mit Uebung der Praxis B abgelehnt"
denied "$(up "$TOK_A" "$(echo "$PRA" | tr a-f A-F)/$EX/$(uuid).jpg" "$TMP/ok.jpg" image/jpeg)" "Grossbuchstaben im Pfad abgelehnt"
denied "$(up "$TOK_A" "$PRA/$EX/../$EXB/$(uuid).jpg" "$TMP/ok.jpg" image/jpeg)" "Pfad mit '..' (unveraendert uebertragen) abgelehnt"
denied "$(up "$TOK_P" "$PRA/$EX/$(uuid).jpg" "$TMP/ok.jpg" image/jpeg)" "Patient mit Zugriff: Upload abgelehnt"
denied "$(up "$TOK_P2" "$PRA/$EX/$(uuid).jpg" "$TMP/ok.jpg" image/jpeg)" "Patient ohne die Uebung: Upload abgelehnt"
denied "$(up "$TOK_U" "$PRA/$EX/$(uuid).jpg" "$TMP/ok.jpg" image/jpeg)" "ungebundene angemeldete Sitzung: Upload abgelehnt"
denied "$(up "$ANON_KEY" "$PRA/$EX/$(uuid).jpg" "$TMP/ok.jpg" image/jpeg)" "anon (nur Schluessel): Upload abgelehnt"
expect "$(up "$TOK_A" "$PATH_ORPH" "$TMP/ok.jpg" image/jpeg)" 200 "Physio A: Datei ohne Bildzeile (Waise) hochladbar"
# Lesen
expect "$(get "$TOK_A" "$PATH_OK")" 200 "Physio A liest eigenes Bild"
denied "$(get "$TOK_B" "$PATH_OK")" "Physio B liest Bild der Praxis A nicht"
expect "$(get "$TOK_P" "$PATH_OK")" 200 "Patient mit Plan-Uebung liest das Bild"
denied "$(get "$TOK_P2" "$PATH_OK")" "Patient ohne die Uebung im Plan liest das Bild nicht"
denied "$(get "$TOK_U" "$PATH_OK")" "ungebundene angemeldete Sitzung liest nichts"
denied "$(get "$TOK_P" "$PATH_ORPH")" "Patient: Waise unsichtbar"
expect "$(get "$TOK_A" "$PATH_ORPH")" 200 "Physio A liest die Waise (sonst nicht loeschbar)"
denied "$(cu -o /dev/null -w '%{http_code}' "$API_URL/storage/v1/object/public/exercise-images/$PATH_OK")" "oeffentliche URL liefert nichts (privater Bucket)"
denied "$(cu -o /dev/null -w '%{http_code}' "$API_URL/storage/v1/object/authenticated/exercise-images/$PATH_OK" -H "apikey: $ANON_KEY")" "ohne Sitzung kein Zugriff"
# Signierte URLs: nur nach bestandener Leseregel
S_A="$(sign "$TOK_A" "$PATH_OK")"
[ -n "$S_A" ] && ok "Physio A erhaelt eine signierte URL" || nok "Physio A: keine signierte URL"
[ -n "$S_A" ] && expect "$(cu -o /dev/null -w '%{http_code}' "$API_URL/storage/v1$S_A")" 200 "signierte URL von Physio A liefert die Datei"
[ -n "$(sign "$TOK_P" "$PATH_OK")" ] && ok "Patient mit Zugriff erhaelt eine signierte URL" || nok "Patient mit Zugriff: keine signierte URL"
[ -z "$(sign "$TOK_B" "$PATH_OK")" ] && ok "Physio B erhaelt keine signierte URL" || nok "Physio B: signierte URL fuer fremdes Bild"
[ -z "$(sign "$TOK_P2" "$PATH_OK")" ] && ok "Patient ohne Zugriff erhaelt keine signierte URL" || nok "Patient ohne Zugriff: signierte URL"
[ -z "$(sign "$TOK_U" "$PATH_OK")" ] && ok "ungebundene angemeldete Sitzung erhaelt keine signierte URL" || nok "ungebundene Sitzung: signierte URL"
[ -z "$(sign "$ANON_KEY" "$PATH_OK")" ] && ok "anon (nur Schluessel) erhaelt keine signierte URL" || nok "anon: signierte URL"
[ -z "$(sign "$TOK_P" "$PATH_ORPH")" ] && ok "Patient: keine signierte URL fuer die Waise" || nok "Patient: signierte URL fuer die Waise"
# Listing
[ "$(list "$TOK_A" "$PRA/$EX")" = "$(printf '%s\n%s' "$IMG.jpg" "$ORPH.jpg" | sort)" ] && ok "Physio A listet Bild und Waise der eigenen Uebung" || nok "Physio A: Listing weicht ab"
[ "$(list "$TOK_P" "$PRA/$EX")" = "$IMG.jpg" ] && ok "Patient mit Zugriff listet nur das Bild mit Zeile (nicht die Waise)" || nok "Patient mit Zugriff: Listing weicht ab"
for who in B P2 U; do
  tok="TOK_$who"; [ -z "$(list "${!tok}" "$PRA/$EX")" ] && ok "Listing der Uebung der Praxis A leer fuer $who" || nok "$who listet Dateien der Praxis A"
done
# Loeschen: Fremde und Patienten wirkungslos
for who in B P P2 U; do
  tok="TOK_$who"
  denied "$(del "${!tok}" "$PATH_OK")" "$who: Loeschen der Datei der Praxis A abgelehnt"
done
expect "$(get "$TOK_A" "$PATH_OK")" 200 "Datei nach den fremden Loeschversuchen noch da"
# Zugriffs-Cache: Header der Antwort (cacheControl wird beim Upload gesetzt; hier nur Anzeige zur manuellen Pruefung)
cu -D - -o /dev/null "$API_URL/storage/v1/object/authenticated/exercise-images/$PATH_OK" -H "apikey: $ANON_KEY" -H "Authorization: Bearer $TOK_A" | grep -i '^cache-control' || echo "(kein cache-control-Header)"
# Nur die erwarteten Dateien im Bucket (Service-Rolle sieht alles): nichts wurde trotz Ablehnung gespeichert
STRAY="$(for pre in "$PRA" "$PRA/$EX" "$PRA/$EXB" "$PRB" "$PRB/$EXB"; do list "$SERVICE_ROLE_KEY" "$pre" | sed "s#^#$pre/#"; done | grep '\.jpg$' || true)"
[ "$(sort <<<"$STRAY")" = "$(printf '%s\n%s' "$PATH_OK" "$PATH_ORPH" | sort)" ] && ok "im Bucket liegen genau die zwei erwarteten Dateien" || nok "unerwartete Dateien im Bucket: $(tr '\n' ' ' <<<"$STRAY")"
# Aufraeumen ueber die Storage-API: Waise und Bild durch Physio A (das ist zugleich der Loeschtest), Reste ueber den Servicekey
expect "$(del "$TOK_A" "$PATH_ORPH")" 200 "Physio A loescht die Waise"
denied "$(get "$TOK_A" "$PATH_ORPH")" "Waise geloescht"
expect "$(del "$TOK_A" "$PATH_OK")" 200 "Physio A loescht das Bild"
denied "$(get "$TOK_A" "$PATH_OK")" "Bild geloescht"
LEFT="$(grep -vxF -e "$PATH_OK" -e "$PATH_ORPH" <<<"$STRAY" || true)"
if [ -n "$LEFT" ]; then
  BODY="$(jq -Rn '{prefixes: [inputs | select(length > 0)]}' <<<"$LEFT")"
  expect "$(curl -s -o /dev/null -w '%{http_code}' -X DELETE "$API_URL/storage/v1/object/exercise-images" -H "apikey: $SERVICE_ROLE_KEY" \
            -H "Authorization: Bearer $SERVICE_ROLE_KEY" -H 'Content-Type: application/json' -d "$BODY")" 200 "Reste ueber die Storage-API (Servicekey) entfernt"
fi
if [ -s "$TMP/fatal" ]; then FAIL=1; echo "not ok - Serverfehler/unerwartete Antworten:"; sort "$TMP/fatal" | uniq -c; fi
[ "$FAIL" = "0" ] && echo "== DB-T68 Stack: alle Pruefungen bestanden" || { echo "== DB-T68 Stack: FEHLER"; exit 1; }
