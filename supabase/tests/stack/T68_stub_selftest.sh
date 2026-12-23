#!/usr/bin/env bash
# Selbsttest der Statusauswertung von T68_storage_exercise_images.sh (kein Stack noetig).
# Ersetzt curl, supabase und psql durch Stubs, die das ERWARTETE Verhalten des Stacks nachspielen, und prueft:
#   ok         -> das Skript besteht (Auswertung der Erwartungen laeuft durch);
#   sign500    -> 500 bei einer signierten URL fuer Fremde: das Skript scheitert (kein "bestandene Ablehnung");
#   list500    -> 500 bei der Auflistung fuer Fremde: das Skript scheitert (kein "leeres Listing");
#   list403    -> 403 statt 200 mit leerem Array bei der Auflistung: das Skript scheitert (leer nur bei HTTP 200);
#   get500     -> 500 beim Lesen durch Fremde: das Skript scheitert.
# Das belegt NICHT, dass der echte Stack so antwortet (das ist X2-8); es belegt nur, dass das Skript Serverfehler nicht
# als bestandene Ablehnung wertet. Aufruf: bash supabase/tests/stack/T68_stub_selftest.sh   (benoetigt bash, jq, Linux)
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
command -v jq >/dev/null || { echo "jq noetig"; exit 2; }
W="$(mktemp -d)"; trap 'rm -rf "$W"' EXIT
mkdir -p "$W/bin"
cat >"$W/bin/supabase" <<'STUB'
#!/usr/bin/env bash
echo 'API_URL="http://127.0.0.1:54321"'; echo 'ANON_KEY="anonkey"'; echo 'SERVICE_ROLE_KEY="svckey"'; echo 'DB_URL="postgresql://stub"'
STUB
cat >"$W/bin/psql" <<'STUB'
#!/usr/bin/env bash
# merkt sich die uebergebenen -v name=wert
while [ $# -gt 0 ]; do case "$1" in -v) echo "$2" >>"$STUBDIR/vars"; shift 2;; *) shift;; esac; done
exit 0
STUB
cat >"$W/bin/curl" <<'STUB'
#!/usr/bin/env bash
# Stub fuer curl: spielt Auth- und Storage-API nach (erwartetes Verhalten) und kann je STUB_MODE Serverfehler liefern.
url=""; method="GET"; auth=""; mime=""; out=""; wfmt=""; body=""; size=0; dump=0
while [ $# -gt 0 ]; do
  case "$1" in
    -X) method="$2"; shift 2;;
    -H) case "$2" in Authorization:*) auth="${2#Authorization: Bearer }";; Content-Type:*) mime="${2#Content-Type: }";; esac; shift 2;;
    -o) out="$2"; shift 2;;
    -w) wfmt="$2"; shift 2;;
    -d) body="$2"; shift 2;;
    --data-binary) f="${2#@}"; size="$(wc -c <"$f")"; method="${method/GET/POST}"; shift 2;;
    -D) dump=1; shift 2;;
    http*) url="$1"; shift;;
    *) shift;;
  esac
done
D="$STUBDIR"; mkdir -p "$D/obj"
v() { grep "^$1=" "$D/vars" | head -1 | cut -d= -f2-; }
pra="$(v pra)"; prb="$(v prb)"; ex="$(v ex)"; exb="$(v exb)"; img="$(v img)"
reply() {  # code body
  [ -n "$out" ] && printf '%s' "$2" >"$out"
  [ -z "$out" ] && printf '%s' "$2"
  [ -n "$wfmt" ] && printf '%s' "$1"
  exit 0; }
path="${url#*://*/}"; path="/$path"
# --- Auth-API ---
case "$path" in
  /auth/v1/admin/users) email="$(jq -r .email <<<"$body")"; reply 200 "{\"id\":\"$(cat /proc/sys/kernel/random/uuid)\",\"email\":\"$email\"}";;
  /auth/v1/token*) email="$(jq -r .email <<<"$body")"; n="${email#t68-}"; n="${n%%-*}"; reply 200 "{\"access_token\":\"tok-$n\"}";;
  /auth/v1/signup) c="$(cat "$D/anoncount" 2>/dev/null || echo 0)"; c=$((c + 1)); echo $c >"$D/anoncount"
     case $c in 1) n=p;; 2) n=p2;; *) n=u;; esac
     reply 200 "{\"user\":{\"id\":\"$(cat /proc/sys/kernel/random/uuid)\"},\"access_token\":\"tok-$n\"}";;
  /storage/v1/bucket/exercise-images) reply 200 '{"public":false,"file_size_limit":5242880,"allowed_mime_types":["image/jpeg"]}';;
esac
who="$auth"   # tok-a, tok-b, tok-p, tok-p2, tok-u, svckey, anonkey, ""
low() { [ "$1" = "$(tr A-Z a-z <<<"$1")" ]; }
fail500() { reply 500 '{"error":"stub server error"}'; }
case "$path" in
  /storage/v1/object/sign/exercise-images/*)
    p="${path#/storage/v1/object/sign/exercise-images/}"
    if [ "$method" = "POST" ]; then
      ok=0
      [ -f "$D/obj/$(tr / _ <<<"$p")" ] && { [ "$who" = tok-a ] && [[ "$p" == "$pra/"* ]] && ok=1; [ "$who" = tok-p ] && [ "$p" = "$pra/$ex/$img.jpg" ] && ok=1; }
      [ $ok = 1 ] && reply 200 "{\"signedURL\":\"/object/sign/exercise-images/$p?token=stub\"}"
      [ "$STUB_MODE" = sign500 ] && fail500
      reply 400 '{"error":"not allowed"}'
    else
      [[ "$url" == *token=stub ]] && reply 200 'JPEG' || reply 400 '{}'
    fi;;
  /storage/v1/object/list/exercise-images)
    pre="$(jq -r .prefix <<<"$body")"
    if [ "$who" = svckey ]; then ok=all; elif [ "$who" = tok-a ]; then ok=a; elif [ "$who" = tok-p ]; then ok=p; else ok=none; fi
    if [ $ok = none ]; then
      [ "$STUB_MODE" = list500 ] && fail500
      [ "$STUB_MODE" = list403 ] && reply 403 '{"error":"denied"}'
      reply 200 '[]'
    fi
    names=""
    for f in "$D"/obj/*; do [ -e "$f" ] || continue
      full="$(basename "$f" | tr _ /)"; [[ "$full" == "$pre/"* ]] || continue
      rest="${full#"$pre"/}"; [ "$ok" = p ] && [ "$full" != "$pra/$ex/$img.jpg" ] && continue
      [ "$ok" = a ] && [[ "$full" != "$pra/"* ]] && continue
      names+="\"${rest%%/*}\","
    done
    reply 200 "[$(sed 's/,$//' <<<"$names" | sed 's/\("[^"]*"\)/{"name":\1}/g')]";;
  /storage/v1/object/public/*) reply 400 '{"error":"bucket is private"}';;
  /storage/v1/object/authenticated/exercise-images/*)
    p="${path#/storage/v1/object/authenticated/exercise-images/}"
    [ -z "$who" ] || [ "$who" = anonkey ] && reply 400 '{"error":"no session"}'
    f="$D/obj/$(tr / _ <<<"$p")"
    if [ "$dump" = 1 ]; then echo "cache-control: no-cache"; exit 0; fi
    ok=0; [ -f "$f" ] && { [ "$who" = tok-a ] && [[ "$p" == "$pra/"* ]] && ok=1; [ "$who" = tok-p ] && [ "$p" = "$pra/$ex/$img.jpg" ] && ok=1; }
    [ $ok = 1 ] && reply 200 JPEG
    [ "$STUB_MODE" = get500 ] && [ "$who" = tok-b ] && fail500
    reply 404 '{"error":"not found"}';;
  /storage/v1/object/exercise-images/*)
    p="${path#/storage/v1/object/exercise-images/}"; f="$D/obj/$(tr / _ <<<"$p")"
    if [ "$method" = "POST" ]; then
      ok=0
      [ "$who" = tok-a ] && [[ "$p" == "$pra/$ex/"* ]] && ok=1
      [ "$who" = tok-b ] && [[ "$p" == "$prb/$exb/"* ]] && ok=1
      [[ "$p" == *..* ]] && ok=0; low "$p" || ok=0
      [ "$mime" = image/jpeg ] || ok=0; [ "$size" -le 5242880 ] || ok=0; [ -f "$f" ] && ok=0
      [ $ok = 1 ] && { : >"$f"; reply 200 '{"Key":"ok"}'; }
      reply 400 '{"error":"denied"}'
    else
      [ "$who" = tok-a ] && [[ "$p" == "$pra/"* ]] && [ -f "$f" ] && { rm -f "$f"; reply 200 '{}'; }
      reply 403 '{"error":"denied"}'
    fi;;
  /storage/v1/object/exercise-images)   # Sammel-Loeschen (Servicekey)
    for p in $(jq -r '.prefixes[]' <<<"$body"); do rm -f "$D/obj/$(tr / _ <<<"$p")"; done; reply 200 '[]';;
esac
reply 404 '{"error":"stub: unbekannte Anfrage"}'
STUB
chmod +x "$W/bin/"*
run() {  # Modus -> Exitcode des Skripts
  rm -rf "$W/state"; mkdir -p "$W/state"
  PATH="$W/bin:$PATH" STUBDIR="$W/state" STUB_MODE="$1" bash "$HERE/T68_storage_exercise_images.sh" >"$W/out.$1" 2>&1
}
FAIL=0
run ok; rc=$?
if [ $rc -eq 0 ] && grep -q 'alle Pruefungen bestanden' "$W/out.ok"; then echo "ok - Stub-Lauf mit erwartetem Verhalten besteht ($(grep -c '^ok - ' "$W/out.ok") Pruefungen)"
else echo "not ok - Stub-Lauf mit erwartetem Verhalten (Exit $rc)"; grep -E '^not ok|FEHLER|fehlt' "$W/out.ok" | head; FAIL=1; fi
for m in sign500 list500 list403 get500; do
  run "$m"; rc=$?
  if [ $rc -ne 0 ] && grep -q 'FEHLER' "$W/out.$m"; then echo "ok - Modus $m: Skript scheitert wie verlangt (Exit $rc)"
  else echo "not ok - Modus $m: Skript bestand trotz Serverfehler/Fehlstatus (Exit $rc)"; FAIL=1; fi
done
[ $FAIL = 0 ] && echo "== T68-Selbsttest: bestanden" || { echo "== T68-Selbsttest: FEHLER"; exit 1; }
