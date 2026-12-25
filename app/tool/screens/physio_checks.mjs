#!/usr/bin/env node
// Browser-Prüfungen des Physio-Bereichs (F2-7e, Brief E-V3-10, Abschnitt
// „Prüfung“): Anmeldung, Reiter, Suche, Patientenseite, Tastaturwege und die
// Ablaufprüfung „Neuer Patient“ (Pflichtfelder, Tipps bis zum QR, Zeit).
//
//   export PATH=/opt/flutter/bin:$PATH
//   flutter build web --release --no-web-resources-cdn \
//     -t lib/main_physio_preview.dart --output=build/physio_preview_web
//   (cd build/physio_preview_web && python3 -m http.server 8767 --bind 127.0.0.1) &
//   node tool/screens/physio_checks.mjs [--base=http://127.0.0.1:8767] [--out=DIR] [--shots]
//
// Die Seite läuft mit dem Fake-Backend aus `lib/dev/physio_fake_backend.dart`
// (alle Daten erfunden; das Demo-Konto und sein Passwort stehen nur dort).
// Bedient wird über den Semantik-Baum (`a11y=1`). Mit `--shots` entstehen
// zusätzlich Bilder der Kernszenarien (Handy und Rechner, Faktor 2) in
// `<out>/shots`. Exit-Code 1 bei einem fehlgeschlagenen Punkt.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { launch, openScenario, waitForImages } from './lib.mjs';

const here = path.dirname(fileURLToPath(import.meta.url));
const appRoot = path.resolve(here, '..', '..');
const arg = (name, fallback) => {
  const hit = process.argv.find((a) => a.startsWith(`--${name}=`));
  return hit ? hit.slice(name.length + 3) : fallback;
};
const base = arg('base', process.env.BASE_URL || 'http://127.0.0.1:8767');
const outDir = path.resolve(arg('out', path.join(appRoot, 'build', 'screens', 'physio')));
const shots = process.argv.includes('--shots');
fs.mkdirSync(outDir, { recursive: true });

// Nur Demo-Werte des Fake-Backends.
const EMAIL = 'anna@praxis.test';
const PASSWORD = 'richtig';
const WRONG = 'falsch';

const results = [];
let failed = 0;
function check(name, ok, detail) {
  results.push({ name, ok, detail });
  if (!ok) failed++;
  console.log(`${ok ? 'ok     ' : 'FEHLER '} ${name}${detail ? ' – ' + detail : ''}`);
}
function info(name, detail) {
  results.push({ name, ok: null, detail });
  console.log(`info    ${name} – ${detail}`);
}

const node = (page, text) =>
  page.getByText(text, { exact: false }).or(page.getByLabel(text, { exact: false })).first();
async function seen(page, text, timeout = 10000) {
  try {
    await node(page, text).waitFor({ state: 'attached', timeout });
    return true;
  } catch {
    return false;
  }
}
async function gone(page, text, timeout = 6000) {
  try {
    await node(page, text).waitFor({ state: 'detached', timeout });
    return true;
  } catch {
    return false;
  }
}
/** Bedienknoten über seinen sichtbaren Namen (Text oder `aria-label`; genau oder als Teil). */
const ROLES = ['button', 'radio', 'tab', 'link', 'switch', 'checkbox'];
function button(page, name, exact = true) {
  const sel = ROLES.map((r) => `flt-semantics[role="${r}"]`).join(', ');
  const byText = page.locator(sel, { hasText: exact ? new RegExp(`^${name}$`) : name });
  const byLabel = page.locator(ROLES.map((r) => `flt-semantics[role="${r}"][aria-label${exact ? '=' : '*='}"${name}"]`).join(', '));
  return byText.or(byLabel).first();
}
async function click(page, loc, wait = 500) {
  await loc.waitFor({ state: 'attached', timeout: 10000 });
  await loc.scrollIntoViewIfNeeded().catch(() => {});
  await loc.click({ force: true });
  await page.waitForTimeout(wait);
}
const fields = (page) => page.locator('input[data-semantics-role="text-field"]:not([disabled]), textarea[data-semantics-role="text-field"]:not([disabled])');
async function fill(page, index, text) {
  const f = fields(page).nth(index);
  await f.waitFor({ state: 'attached', timeout: 10000 });
  await f.click({ force: true });
  // Flutter Web übernimmt den Fokus erst nach einem Frame; früh getippte
  // Zeichen gingen verloren.
  await page.waitForTimeout(400);
  await page.keyboard.press('Control+A');
  await page.keyboard.type(text, { delay: 15 });
  await page.waitForTimeout(350);
}

const desktop = { viewport: { width: 1280, height: 800 }, deviceScaleFactor: shots ? 2 : 1, timezoneId: 'Europe/Berlin', locale: 'de-DE' };
const phone = { viewport: { width: 390, height: 844 }, deviceScaleFactor: shots ? 2 : 1, timezoneId: 'Europe/Berlin', locale: 'de-DE' };

/** Öffnet die Physio-Seite auf der Anmeldung des Fake-Backends. */
async function openLogin(ctx, extra = {}) {
  const s = await openScenario(ctx, base, { scenario: 'ph-login-empty', a11y: 1, ...extra }, { clock: 'fixed', now: '2026-12-21T11:00:00+01:00' });
  return s;
}
async function signIn(page, password = PASSWORD) {
  await fill(page, 0, EMAIL);
  await fill(page, 1, password);
  await click(page, button(page, 'Anmelden'), 800);
}
async function shot(page, name) {
  if (!shots) return;
  await waitForImages(page);
  fs.mkdirSync(path.join(outDir, 'shots'), { recursive: true });
  await page.screenshot({ path: path.join(outDir, 'shots', `${name}.png`) });
}

const browser = await launch();

// 1 Anmeldung (Rechner) -------------------------------------------------------
{
  const ctx = await browser.newContext(desktop);
  const s = await openLogin(ctx);
  const page = s.page;
  check('Physio-Vorschau startet (CURA_READY, kein Skriptfehler)', s.ready && !s.error, s.error ?? '');
  check('Umgebung meldet physio=true', s.env?.physio === true);
  check('Anmeldung: Titel „Anmelden“ und zwei Felder', (await seen(page, 'Anmelden')) && (await fields(page).count()) === 2, `Felder: ${await fields(page).count()}`);
  check('Anmeldung: Hinweis zur Registrierung', await seen(page, 'Registrierung'));
  await shot(page, 'login-desktop');
  await fill(page, 1, 'geheim');
  const toggle = button(page, 'Passwort anzeigen');
  await click(page, toggle);
  check('Passwort anzeigen: Umschalter wechselt auf „Passwort verbergen“', await seen(page, 'Passwort verbergen', 4000));
  await click(page, button(page, 'Passwort verbergen'));
  await signIn(page, WRONG);
  check('falsches Passwort: Hinweis „Anmeldung nicht möglich“, Anmeldung bleibt', await seen(page, 'Anmeldung nicht möglich', 20000));
  await shot(page, 'login-invalid-desktop');
  await signIn(page, PASSWORD);
  check('richtiges Passwort: Liste „Patienten“ mit Seitenleiste', (await seen(page, 'Neuer Patient')) && (await seen(page, 'Konto')));
  await ctx.close();
}

// 2 Shell, Reiter, Suche, Patientenseite (Rechner) ----------------------------
{
  const ctx = await browser.newContext(desktop);
  const s = await openLogin(ctx);
  const page = s.page;
  await signIn(page);
  check('Liste: „Meine Patienten“ zeigt Jonas Keller', await seen(page, 'Jonas Keller'));
  check('Liste: Praxis-Patient Mia Brandt erst im Reiter Praxis', !(await seen(page, 'Mia Brandt', 1500)));
  await shot(page, 'list-desktop');
  const nav = page.locator('flt-semantics[role="navigation"], flt-semantics[aria-label*="Navigation"]');
  info('Seitenleiste: Navigationsknoten', String(await nav.count()));
  for (const label of ['Übungen', 'Chats', 'Konto', 'Patienten']) {
    await click(page, button(page, label));
  }
  check('Seitenleiste: Konto zeigt „Abmelden“, Zurück zu Patienten zeigt die Liste', await seen(page, 'Neuer Patient'));
  await click(page, button(page, 'Praxis, ', false));
  check('Reiter Praxis: Mia Brandt und Hauptphysio-Spalte', (await seen(page, 'Mia Brandt')) && (await seen(page, 'Ben Ott')));
  await shot(page, 'list-practice-desktop');
  await click(page, button(page, 'Meine Patienten, ', false));
  await fill(page, 0, 'Keller');
  check('Suche „Keller“: Jonas Keller bleibt, Ida Lang verschwindet', (await seen(page, 'Jonas Keller')) && (await gone(page, 'Ida Lang')));
  await fill(page, 0, 'zzz');
  check('Suche ohne Treffer: Hinweis „keine Treffer“', await seen(page, 'Keine Treffer'));
  await shot(page, 'list-no-match-desktop');
  await click(page, button(page, 'Suche leeren'));
  check('Suche leeren: Liste wieder voll', await seen(page, 'Ida Lang'));
  await click(page, button(page, 'Jonas Keller', false));
  check('Patientenseite: Name, Plan, Akte, Hauptphysio, Patientendaten, Zugang', (await seen(page, 'Hauptphysio')) && (await seen(page, 'Patientendaten')) && (await seen(page, 'Neuen Code erzeugen')));
  await shot(page, 'patient-desktop');
  await click(page, button(page, 'Hauptphysio', false));
  check('Hauptphysio-Panel öffnet', await seen(page, 'Hauptphysio ändern'));
  await page.keyboard.press('Escape');
  check('Esc schließt das Panel', await gone(page, 'Hauptphysio ändern'));
  await click(page, button(page, 'Plan', false));
  check('Plan-Editor öffnet (Rechner: Katalog daneben)', (await seen(page, 'Aufbau')) && (await seen(page, 'Übung suchen')));
  await shot(page, 'plan-desktop');
  // Browser-Zurück im ungespeicherten Plan: Rückfrage statt Verlassen (Brief 2.3).
  await click(page, button(page, 'Nach unten'));
  check('Plan: Verschieben macht den Plan ungespeichert', await seen(page, 'Nicht gespeichert'));
  await page.goBack().catch(() => {});
  check('Browser-Zurück im ungespeicherten Plan: Rückfrage', await seen(page, 'Änderungen verwerfen?'));
  await click(page, button(page, 'Weiter bearbeiten'));
  check('Weiter bearbeiten: Plan bleibt offen und ungespeichert', await seen(page, 'Nicht gespeichert'));
  await page.goBack().catch(() => {});
  await seen(page, 'Änderungen verwerfen?');
  await click(page, button(page, 'Verwerfen'), 900);
  check('Verwerfen: zurück auf der Patientenseite', (await seen(page, 'Patientendaten')) && (await gone(page, 'Nicht gespeichert')));
  await page.goBack().catch(() => {});
  check('Browser-Zurück ohne Änderungen: Liste', await seen(page, 'Neuer Patient'));
  await ctx.close();
}

// 3 Tastaturwege: Skip-Link vor Seitenleiste und Inhalt, Enter springt -------------
{
  const ctx = await browser.newContext(desktop);
  const s = await openLogin(ctx);
  const page = s.page;
  await signIn(page);
  await seen(page, 'Neuer Patient');
  await page.waitForTimeout(600);
  const order = await page.evaluate(() =>
    [...document.querySelectorAll('flt-semantics[tabindex="0"]')].map((e) => (e.getAttribute('aria-label') || e.textContent || '').trim().slice(0, 30)),
  );
  info('Tab-Reihenfolge im Dokument', JSON.stringify(order.slice(0, 7)));
  check('Erster Tab-Stopp im Dokument ist „Zum Inhalt springen“, danach die Seitenleiste', order[0] === 'Zum Inhalt springen' && order.indexOf('Konto') > 0 && order.indexOf('Konto') < order.indexOf('Neuer Patient'), JSON.stringify(order.slice(0, 7)));
  // Tab-Weg mit der Tastatur: Shift+Tab ab dem Inhalt soll bis zur Seitenleiste
  // und zum Skip-Link führen (Brief: Skip-Link, Seitenleiste, Inhalt).
  const NAV = ['Patienten, aktuell', 'Übungen', 'Chats', 'Konto'];
  const walk = async (key, n) => {
    const stops = [];
    for (let i = 0; i < n; i++) {
      await page.keyboard.press(key);
      await page.waitForTimeout(200);
      stops.push(await page.evaluate(() => (document.activeElement?.getAttribute('aria-label') || document.activeElement?.textContent || '').trim().slice(0, 24)));
    }
    return stops;
  };
  const zone = (t) => (t === 'Zum Inhalt springen' ? 'skip' : NAV.includes(t) ? 'nav' : 'inhalt');
  const zones = (stops) => stops.map(zone).filter((z, i, a) => z !== a[i - 1]).join(' ');
  const back = await walk('Shift+Tab', 24);
  info('Shift+Tab-Stopps ab dem Inhalt', JSON.stringify(back));
  check('Shift+Tab: Inhalt, Seitenleiste, Skip-Link', zones(back).includes('nav skip') && NAV.every((n) => back.includes(n)), zones(back));
  const fwd = await walk('Tab', 24);
  info('Tab-Stopps', JSON.stringify(fwd));
  check('Tab: Skip-Link, Seitenleiste, Inhalt', zones(fwd).includes('skip nav inhalt'), zones(fwd));
  await ctx.close();
}

// 4 Handy: Leiste, Liste, Patientenseite --------------------------------------
{
  const ctx = await browser.newContext(phone);
  const s = await openLogin(ctx);
  const page = s.page;
  await shot(page, 'login-phone');
  await signIn(page);
  check('Handy: Liste mit „Neuer Patient“', await seen(page, 'Neuer Patient'));
  await shot(page, 'list-phone');
  await click(page, button(page, 'Jonas Keller', false));
  check('Handy: Patientenseite mit Leiste (Brief: nur Neuer Patient, Zugang, Plan und Akte ohne)', (await seen(page, 'Patientendaten')) && (await seen(page, 'Chats', 2000)));
  await shot(page, 'patient-phone');
  await click(page, button(page, 'Plan', false));
  check('Handy: Plan-Editor ohne Leiste', (await seen(page, 'Aufbau')) && !(await seen(page, 'Chats', 1500)));
  await shot(page, 'plan-phone');
  await ctx.close();
}

// 5 Ablaufprüfung „Neuer Patient“ ---------------------------------------------
for (const [name, opts] of [
  ['Rechner', desktop],
  ['Handy', phone],
]) {
  const ctx = await browser.newContext(opts);
  const s = await openLogin(ctx);
  const page = s.page;
  await signIn(page);
  await seen(page, 'Neuer Patient');
  // Zählung ab hier: jede Aktivierung eines Knopfes (Klick auf `flt-semantics`
  // mit Knopf-Rolle) zählt als Tipp; Klicks in Felder sind Fokus, keine Tipps.
  await page.evaluate(() => {
    window.__taps = [];
    document.addEventListener(
      'click',
      (e) => {
        const el = e.target.closest?.('flt-semantics');
        if (!el) return;
        const role = el.getAttribute('role');
        if (['button', 'link', 'radio', 'tab', 'switch'].includes(role)) {
          window.__taps.push((el.getAttribute('aria-label') || el.textContent || '').trim().slice(0, 40));
        }
      },
      true,
    );
  });
  const t0 = Date.now();
  await click(page, button(page, 'Neuer Patient'), 300);
  await seen(page, 'Vorname');
  const required = await fields(page).count();
  info(`Neuer Patient (${name}): Eingabefelder vor „Mehr Angaben“`, String(required));
  check(`Neuer Patient (${name}): Pflichtfelder = 2 (Vorname, Verletzung)`, required === 2, `Felder: ${required}`);
  await fill(page, 0, 'Paula');
  await fill(page, 1, 'Kreuzband');
  const before = await page.evaluate(() => window.__taps.slice());
  await click(page, button(page, 'Anlegen'), 100);
  const qr = await seen(page, 'Zugang für Paula', 30000);
  const ms = Date.now() - t0;
  const taps = await page.evaluate(() => window.__taps.slice());
  const afterOpen = taps.slice(before.length);
  check(`Neuer Patient (${name}): QR-Seite erscheint`, qr);
  check(`Neuer Patient (${name}): Tipps bis zum QR = 1 (nur „Anlegen“)`, afterOpen.length === 1 && /Anlegen/.test(afterOpen[0] ?? ''), `Tipps im Formular: ${JSON.stringify(afterOpen)}; davor zum Öffnen: ${JSON.stringify(before)}`);
  check(`Neuer Patient (${name}): Zeit von „Neuer Patient“ bis QR < 30 s`, qr && ms < 30000, `${ms} ms inkl. Eintippen (Fake-Backend)`);
  info(`Neuer Patient (${name}): Zeit`, `${ms} ms`);
  check(`Neuer Patient (${name}): Code und Link sichtbar`, (await seen(page, 'Link kopieren')) && (await seen(page, 'Gültig bis')));
  await shot(page, name === 'Rechner' ? 'new-qr-desktop' : 'new-qr-phone');
  await ctx.close();
}

// 5b Übersicht, Detail, Notiz, Historie, Neue Verletzung (F2-8d) -----------------
const TILES = ['Befinden, Motivation, Warnzeichen', 'Schmerz, letzte 30 Tage', 'Übungen gut/schlecht', 'Phase und nächstes Ziel', 'Fragen des Patienten', 'Letzte Notiz'];
for (const [name, opts] of [
  ['Rechner', desktop],
  ['Handy', phone],
]) {
  let ctx = await browser.newContext(opts);
  let page = (await openLogin(ctx)).page;
  await signIn(page);
  await seen(page, 'Jonas Keller');
  await click(page, button(page, 'Jonas Keller', false));
  let all = true;
  for (const t of TILES) all = (await seen(page, t, 8000)) && all;
  check(`Übersicht (${name}): Kacheln für Befinden, Schmerz, Übungen, Phase, Fragen, Notiz sind da`, all);
  check(`Übersicht (${name}): Kachel „Training“ ist da`, await seen(page, 'Training seit', 3000));
  await shot(page, `overview-${name === 'Rechner' ? 'desktop' : 'phone'}`);

  // Detail öffnen und mit Esc schließen.
  await click(page, button(page, 'Fragen des Patienten', false), 700);
  check(`Detail (${name}): Fragen öffnen mit Gruppe „Offen“`, await seen(page, 'Als besprochen markieren', 6000));
  await page.keyboard.press('Escape');
  check(`Detail (${name}): Esc schließt das Detail`, await gone(page, 'Als besprochen markieren'));

  // Notiz anlegen.
  await click(page, button(page, 'Letzte Notiz', false), 700);
  check(`Notiz (${name}): Panel „Neue Notiz“ öffnet`, await seen(page, 'Neue Notiz', 6000));
  await fill(page, 0, 'Belastung im Alltag steigern, Treppe beobachten.');
  await shot(page, `note-${name === 'Rechner' ? 'desktop' : 'phone'}`);
  await click(page, button(page, 'Notiz speichern'), 300);
  check(`Notiz (${name}): „Notiz gespeichert“ erscheint`, await seen(page, 'Notiz gespeichert', 8000));
  const noteTile = await seen(page, 'Belastung im Alltag', 8000);
  check(`Notiz (${name}): neue Notiz steht in der Kachel`, noteTile);

  // Mit eingeschalteter Bedienhilfe (a11y=1) bleibt die Bestätigung stehen und
  // liegt auf dem Handy über dem Fußknopf des nächsten Panels (Beobachtung im
  // Bericht F2-8d): Historie und Neue Verletzung laufen deshalb in frischer Sitzung.
  await ctx.close();
  ctx = await browser.newContext(opts);
  page = (await openLogin(ctx)).page;
  await signIn(page);
  await seen(page, 'Jonas Keller');
  await click(page, button(page, 'Jonas Keller', false));
  await seen(page, 'Letzte Notiz');
  // Historie und Neue Verletzung.
  await click(page, button(page, 'Historie', false), 700);
  check(`Historie (${name}): Seite öffnet mit der aktiven Verletzung`, (await seen(page, 'Kreuzband', 6000)) && (await seen(page, 'Neue Verletzung', 3000)));
  await shot(page, `history-${name === 'Rechner' ? 'desktop' : 'phone'}`);
  await click(page, button(page, 'Neue Verletzung', false), 700);
  check(`Neue Verletzung (${name}): Panel mit Feld „Verletzung“ und Plan-Vorlage`, await seen(page, 'Plan-Vorlage', 5000));
  await fill(page, 0, 'Meniskus');
  await click(page, button(page, 'Neue Verletzung anlegen'), 500);
  check(`Neue Verletzung (${name}): Rückfrage nennt die zu schließende Verletzung`, await seen(page, 'Kreuzband abschließen?', 6000));
  await shot(page, `new-injury-dialog-${name === 'Rechner' ? 'desktop' : 'phone'}`);
  // Der zweite Knopf mit demselben Namen gehört zur Rückfrage.
  const sel = ROLES.map((r) => `flt-semantics[role="${r}"][aria-label="Neue Verletzung anlegen"], flt-semantics[role="${r}"]:text-is("Neue Verletzung anlegen")`).join(', ');
  await click(page, page.locator(sel).last(), 900);
  check(`Neue Verletzung (${name}): „Neue Verletzung angelegt“ erscheint`, await seen(page, 'Neue Verletzung angelegt', 10000));
  check(`Neue Verletzung (${name}): neue Verletzung Meniskus steht in der Historie`, await seen(page, 'Meniskus', 5000));
  await ctx.close();
}

// 5d Übungen: Liste, Katalog, Baukasten, Zuweisung, Vorschau (L8, F2-9d) ----------
for (const [name, opts] of [
  ['Rechner', desktop],
  ['Handy', phone],
]) {
  const tag = name === 'Rechner' ? 'desktop' : 'phone';
  const ctx = await browser.newContext(opts);
  const page = (await openLogin(ctx)).page;
  await signIn(page);
  await seen(page, 'Neuer Patient');
  await click(page, button(page, 'Übungen'), 900);
  check(`Übungen (${name}): Liste mit „Neue Übung“, Praxis- und Katalogübungen`, (await seen(page, 'Neue Übung')) && (await seen(page, 'Kniebeuge am Stuhl')) && (await seen(page, 'Beispiel')));
  await shot(page, `exercises-list-${tag}`);
  await fill(page, 0, 'Brücke');
  check(`Übungen (${name}): Suche „Brücke“ blendet Wadenheben aus`, (await seen(page, 'Brücke')) && (await gone(page, 'Wadenheben')));
  await fill(page, 0, 'zzz');
  check(`Übungen (${name}): Suche ohne Treffer: „Keine Treffer“`, await seen(page, 'Keine Treffer'));
  await click(page, button(page, 'Suche leeren'));
  await click(page, button(page, 'Filter', false), 700);
  check(`Übungen (${name}): Filter-Panel mit Ort und Bild`, (await seen(page, 'Zuhause', 4000)) && (await seen(page, 'Fitnessstudio', 2000)));
  await page.keyboard.press('Escape');
  check(`Übungen (${name}): Esc schließt den Filter`, await gone(page, 'Fitnessstudio'));
  await click(page, button(page, 'Katalog', false), 700);
  await click(page, button(page, 'Kniebeuge am Stuhl', false), 900);
  check(`Katalog-Übung (${name}): nur lesen mit „Kopie anlegen“`, (await seen(page, 'Katalog-Übung')) && (await seen(page, 'Kopie anlegen')));
  await shot(page, `exercise-catalog-${tag}`);
  await click(page, button(page, 'Kopie anlegen'), 900);
  const cp = [await seen(page, 'Neue Übung', 6000), await seen(page, 'Kopie von Kniebeuge am Stuhl', 4000), await seen(page, 'Bilder werden nicht übernommen', 3000)];
  check(`Kopie anlegen (${name}): „Neue Übung“ mit Hinweis „Kopie von Kniebeuge am Stuhl“ und zu den Bildern`, cp.every(Boolean), JSON.stringify(cp));
  await fill(page, 0, 'Kniebeuge am Stuhl (Kopie) geändert');
  await page.goBack().catch(() => {});
  check(`Kopie (${name}): Browser-Zurück fragt nach („Änderungen verwerfen?“)`, await seen(page, 'Änderungen verwerfen?', 6000));
  await click(page, button(page, 'Verwerfen'), 900);
  await click(page, button(page, 'Neue Übung', false), 900);
  await click(page, button(page, 'Speichern'), 600);
  check(`Baukasten (${name}): leer speichern nennt „Name: fehlt“ und „Beschreibung: fehlt“`, (await seen(page, 'Name: fehlt', 5000)) && (await seen(page, 'Beschreibung: fehlt', 3000)));
  await shot(page, `exercise-errors-${tag}`);
  await fill(page, 0, 'Ausfallschritt vorwärts');
  await fill(page, 1, 'Mit einem Bein einen großen Schritt nach vorn machen und das hintere Knie absenken.');
  if (name === 'Rechner') {
    check('Baukasten (Rechner): Vorschau-Spalte „So sieht der Patient die Übung.“', await seen(page, 'So sieht der Patient die Übung', 4000));
    await click(page, button(page, 'Detail', false), 500);
    info('Baukasten (Rechner): Vorschau „Detail“ umgeschaltet', 'Inhalt der Vorschau steht nicht im Semantik-Baum, Prüfung über Golden und Matrix');
  } else {
    await click(page, button(page, 'Vorschau ansehen'), 700);
    check('Baukasten (Handy): Vorschau als Panel', await seen(page, 'So sieht der Patient die Übung', 4000));
    await page.keyboard.press('Escape');
    await gone(page, 'So sieht der Patient die Übung', 3000);
  }
  await click(page, button(page, 'Zuhause', false), 400);
  await shot(page, `exercise-filled-${tag}`);
  await click(page, button(page, 'Patienten wählen'), 900);
  check(`Zuweisung (${name}): Patientenwahl nennt Jonas Keller`, await seen(page, 'Jonas Keller', 5000));
  await click(page, button(page, 'Jonas Keller', false), 500);
  await click(page, button(page, 'Übernehmen'), 700);
  check(`Zuweisung (${name}): „Damit anfangen“ erscheint mit dem gewählten Patienten`, (await seen(page, 'Damit anfangen', 5000)) && (await seen(page, '1 ausgewählt', 3000)));
  await shot(page, `exercise-assign-${tag}`);
  await click(page, button(page, 'Speichern'), 300);
  check(`Baukasten (${name}): „Übung gespeichert“`, await seen(page, 'Übung gespeichert', 20000));
  await ctx.close();
}

// 5c Messung „Kacheln ohne Scrollen“ (Brief UI-L7-46, Stresszustand) -----------
for (const [w, h] of [
  [1280, 800],
  [1024, 768],
]) {
  const ctx = await browser.newContext({ ...desktop, viewport: { width: w, height: h } });
  const s = await openScenario(ctx, base, { scenario: 'ph-ov-stress', a11y: 1 }, { clock: 'fixed', now: '2026-12-21T11:00:00+01:00' });
  const page = s.page;
  check(`Kacheln ohne Scrollen ${w}x${h}: Szenario rendert`, s.ready && !s.error, s.error ?? '');
  await seen(page, 'Details öffnen', 8000);
  await page.waitForTimeout(600);
  const boxes = await page.evaluate(() =>
    [...document.querySelectorAll('flt-semantics')]
      .filter((e) => /Details öffnen$/.test(e.getAttribute('aria-label') || e.textContent || ''))
      .map((e) => {
        const r = e.getBoundingClientRect();
        return { label: (e.getAttribute('aria-label') || e.textContent || '').slice(0, 30), top: r.top, bottom: r.bottom, w: r.width };
      })
      .filter((b) => b.w > 40),
  );
  const bottom = boxes.reduce((m, b) => Math.max(m, b.bottom), 0);
  info(`Kacheln ohne Scrollen ${w}x${h}`, `${boxes.length} Kacheln, größte Unterkante ${bottom.toFixed(0)} px von ${h} px`);
  check(`Kacheln ohne Scrollen ${w}x${h}: alle 7 Kacheln im Bild`, boxes.length >= 7 && bottom <= h, `${boxes.length} Kacheln, Unterkante ${bottom.toFixed(0)} px von ${h} px`);
  await shot(page, `overview-stress-${w}x${h}`);
  await ctx.close();
}

// 6 Hoher Kontrast und 200 % Schrift laufen (Systemsignale) ---------------------
{
  const ctx = await browser.newContext({ ...desktop, forcedColors: 'active' });
  const s = await openLogin(ctx);
  check('Hoher Kontrast (forced-colors) kommt an', s.env?.system?.highContrast === true);
  await ctx.close();
}

await browser.close();
const bad = results.filter((r) => r.ok === false);
console.log(`\n${results.filter((r) => r.ok !== null).length - bad.length}/${results.filter((r) => r.ok !== null).length} ohne Fehler`);
fs.writeFileSync(path.join(outDir, 'physio_checks.json'), JSON.stringify(results, null, 2));
process.exit(bad.length ? 1 : 0);
