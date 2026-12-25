#!/usr/bin/env node
// Rauchtest des Produktions-Einstiegs `lib/main.dart` im Browser (U2b):
// startet die echte App (echter Speicher, Systemuhr), prüft Onboarding Schritt 1
// (Look-Wahl, F2-R4), Schritt 2 (Name), Eingabe, Weiter und Fortsetzen nach Reload. Kein Szenario, keine Overrides.
//
//   flutter build web --release --no-web-resources-cdn -t lib/main.dart --output=<Verzeichnis>
//   (cd <Verzeichnis> && python3 -m http.server 8766 --bind 127.0.0.1) &
//   CHROME_EXECUTABLE=... node tool/screens/main_smoke.mjs [--base=http://127.0.0.1:8766] [--out=DIR]
//
// Mit `--physio-base=http://127.0.0.1:8768` zusätzlich (`--physio-only` lässt den Teil der Patienten-App aus) der Produktions-Einstieg
// des Physio-Bereichs (F2-7e): ohne Konfiguration zeigt `lib/main_physio.dart`
// „Zugang nicht eingerichtet“ (kein Demo-Modus, A8) und lädt keine Fake-Daten:
//   flutter build web --release --no-web-resources-cdn -t lib/main_physio.dart --output=build/physio_web
//   (cd build/physio_web && python3 -m http.server 8768 --bind 127.0.0.1) &
import fs from 'node:fs';
import path from 'node:path';

import { launch, trackImages, waitForImages } from './lib.mjs';

const arg = (name, fallback) => {
  const hit = process.argv.find((a) => a.startsWith(`--${name}=`));
  return hit ? hit.slice(name.length + 3) : fallback;
};
const base = arg('base', 'http://127.0.0.1:8766');
const physioBase = arg('physio-base', '');
const outDir = path.resolve(arg('out', 'build/screens/main'));
fs.mkdirSync(outDir, { recursive: true });

const errors = [];
let failed = 0;
const check = (name, ok, detail = '') => {
  if (!ok) failed++;
  console.log(`${ok ? 'ok     ' : 'FEHLER '} ${name}${detail ? ' – ' + detail : ''}`);
};

/**
 * Das Produktions-Bundle enthält keine Szenario- und Fake-Daten der Übungen
 * (L8, F2-9d): weder Namen der Beispielübungen noch Kennungen der Szenarien
 * noch Texte der Prüf-Bilder. Gelesen wird die ausgelieferte `main.dart.js`.
 */
const FAKE_EXERCISE_MARKERS = ['Seitschritt mit Band', 'Beckenheben einbeinig', 'Rudern mit Theraband', 'Schulterkreisen mit Stab', 'ph-ex-', 'ex-img-row', 'ex-img-detail', 'Dehnung der Wadenmuskulatur an der Wand'];
async function bundleHasNoExerciseFakes(label, baseUrl) {
  const res = await fetch(`${baseUrl}/main.dart.js`);
  const js = await res.text();
  const hits = FAKE_EXERCISE_MARKERS.filter((m) => js.includes(m));
  check(`${label}: Bundle main.dart.js geladen (${(js.length / 1048576).toFixed(1)} MB)`, res.ok && js.length > 100000);
  check(`${label}: keine Fake-Übungen und Szenario-Kennungen im Bundle`, hits.length === 0, hits.join(', '));
}

const browser = await launch();
const ctx = await browser.newContext({ viewport: { width: 390, height: 844 }, timezoneId: 'Europe/Berlin', locale: 'de-DE' });
const page = await ctx.newPage();
trackImages(page);
page.on('pageerror', (e) => errors.push(String(e)));
page.on('console', (m) => {
  if (m.type() === 'error') errors.push(m.text());
});

async function open() {
  await page.goto(base + '/');
  // Flutter Web legt den Semantik-Baum erst nach dem Platzhalter-Klick an.
  const placeholder = page.locator('flt-semantics-placeholder');
  await placeholder.waitFor({ state: 'attached', timeout: 30000 });
  await placeholder.dispatchEvent('click');
}
const seen = async (text, timeout = 15000) =>
  // Text im DOM oder als Semantik-Label (Flutter Web legt Beschriftungen als
  // aria-label ab, ein Sammelknoten trägt mehrere Zeilen).
  page
    .locator(`[aria-label*="${text}"], :text("${text}")`)
    .first()
    .waitFor({ state: 'attached', timeout })
    .then(() => true, () => false);

if (!process.argv.includes('--physio-only')) {
await bundleHasNoExerciseFakes('Patienten-App main.dart', base);
await open();
check('main.dart startet: Onboarding Schritt 1 von 5 (Look-Wahl)', (await seen('Schritt 1 von 5')) && (await seen('Wie soll Manny aussehen?')));
await waitForImages(page);
await page.screenshot({ path: path.join(outDir, 'main-schritt1.png') });
await page.locator('flt-semantics[role="button"]:has-text("Weiter"), flt-semantics[role="button"][aria-label*="Weiter"]').first().click({ force: true });
check('Weiter → Schritt 2 von 5 (Name)', await seen('Schritt 2 von 5'));
const field = page.locator('input[data-semantics-role="text-field"]:not([disabled])').first();
await field.click({ force: true });
await page.keyboard.type('Jakob');
await page.waitForTimeout(300);
await page.locator('flt-semantics[role="button"]:has-text("Weiter"), flt-semantics[role="button"][aria-label*="Weiter"]').first().click({ force: true });
check('Weiter → Schritt 3 von 5', await seen('Schritt 3 von 5'));
await page.reload();
await open();
check('Reload: Fortsetzen bei Schritt 3 (echter Speicher)', await seen('Schritt 3 von 5'));
check('Reload: Name im Manny-Text', await seen('Jakob'));
await waitForImages(page);
await page.screenshot({ path: path.join(outDir, 'main-nach-reload.png') });

// Kaputtes Dokument im Speicher (R-U3 MINOR-3): Hinweis beim Start, danach vom
// Löscher entfernt, nach Reload kein Hinweis mehr. Prüft die Verdrahtung von
// `lib/main.dart` (Speicher in der Löscher-Liste).
const ctx2 = await browser.newContext({ viewport: { width: 390, height: 844 }, timezoneId: 'Europe/Berlin', locale: 'de-DE' });
await ctx2.addInitScript(() => {
  if (!sessionStorage.getItem('smoke-seeded')) {
    // `shared_preferences` (web) legt Strings JSON-kodiert ab.
    localStorage.setItem('curaone.state.v1', JSON.stringify('{das ist kein Dokument'));
    sessionStorage.setItem('smoke-seeded', '1');
  }
});
const page2 = await ctx2.newPage();
page2.on('pageerror', (e) => errors.push(String(e)));
await page2.goto(base + '/');
const placeholder2 = page2.locator('flt-semantics-placeholder');
await placeholder2.waitFor({ state: 'attached', timeout: 30000 });
await placeholder2.dispatchEvent('click');
const seen2 = (text, timeout = 15000) =>
  page2.getByText(text, { exact: false }).first().waitFor({ state: 'attached', timeout }).then(() => true, () => false);
check('kaputtes Dokument: Onboarding Schritt 1', await seen2('Schritt 1 von 5'));
check('kaputtes Dokument: Hinweis „nicht lesbar“', await seen2('nicht lesbar'));
check('kaputtes Dokument: aus dem Speicher entfernt', (await page2.evaluate(() => localStorage.getItem('curaone.state.v1'))) === null);
await page2.reload();
await placeholder2.waitFor({ state: 'attached', timeout: 30000 });
await placeholder2.dispatchEvent('click');
check('Reload: Schritt 1 wieder da', await seen2('Schritt 1 von 5'));
check('Reload: kein Hinweis mehr', !(await seen2('nicht lesbar', 4000)));
check('keine Seiten- oder Konsolenfehler', errors.length === 0, errors.slice(0, 3).join(' | '));

}

// Physio-Einstieg (Produktion, ohne Konfiguration) -----------------------------
if (physioBase) {
  const perrors = [];
  const ctx3 = await browser.newContext({ viewport: { width: 1280, height: 800 }, timezoneId: 'Europe/Berlin', locale: 'de-DE' });
  const page3 = await ctx3.newPage();
  page3.on('pageerror', (e) => perrors.push(String(e)));
  page3.on('console', (m) => {
    if (m.type() === 'error') perrors.push(m.text());
  });
  await page3.goto(physioBase + '/');
  const placeholder3 = page3.locator('flt-semantics-placeholder');
  await placeholder3.waitFor({ state: 'attached', timeout: 30000 });
  await placeholder3.dispatchEvent('click');
  const seen3 = (text, timeout = 15000) =>
    page3.locator(`[aria-label*="${text}"], :text("${text}")`).first().waitFor({ state: 'attached', timeout }).then(() => true, () => false);
  check('Physio main_physio.dart startet: „Zugang nicht eingerichtet“', await seen3('Zugang nicht eingerichtet'));
  check('Physio: keine Anmeldung ohne Konfiguration (kein Demo-Modus)', !(await seen3('Passwort', 1500)));
  check('Physio: keine Fake-Daten im Produktions-Bundle (Jonas Keller)', !(await seen3('Jonas Keller', 1500)));
  check('Physio: keine Fake-Daten der Übersicht im Produktions-Bundle (Frage des Patienten)', !(await seen3('Darf ich wieder joggen', 1500)));
  await bundleHasNoExerciseFakes('Physio main_physio.dart', physioBase);
  check('Physio: keine Übungen und kein „Übungen“-Reiter ohne Anmeldung', !(await seen3('Neue Übung', 1500)));
  check('Physio: Titel der Seite gesetzt', (await page3.title()).length > 0, await page3.title());
  await page3.screenshot({ path: path.join(outDir, 'physio-nicht-eingerichtet.png') });
  check('Physio: keine Seiten- oder Konsolenfehler', perrors.length === 0, perrors.slice(0, 3).join(' | '));
  await ctx3.close();
}
await browser.close();
process.exit(failed ? 1 : 0);
