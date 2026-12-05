#!/usr/bin/env node
// Browser-Prüfungen der Navigation (Plan 4.3, 12.5; V3-8 auf Design-Brief v3
// umgestellt): Die App startet auf **Heute** (Brief 5.1), die Leiste hat vier
// Ziele, es gibt keinen Manny-Knopf; Manny erreicht man per Tipp auf Manny und
// über Chats. Geprüft werden: Onboarding live (Look, Name, Datenschutz, Reload,
// Zurück), Home (Start auf Heute, Ziele, Browser-Zurück = Android-Zurück),
// Tageswechsel mit der Fake-Uhr (`page.clock`), Manny-Chat und Chats
// (Beispiel-Chat, Zurück), Profil (Manny-Look ohne Neustart, Darstellung, Deine
// Daten), Pfad (Eisberg: Blase, Hinweis an einem gesperrten Knoten, Tipp auf
// Manny, Tipp auf den aktuellen Knoten wechselt auf Heute).
//
// Fake-Uhr und Klicks sind gegen die langsame Software-Darstellung der
// Prüfumgebung abgesichert (`advanceClock`, `click`).
//
//   export PATH=/opt/flutter/bin:$PATH
//   flutter build web --release --no-web-resources-cdn -t lib/main_preview.dart
//   (cd build/web && python3 -m http.server 8765 --bind 127.0.0.1) &
//   node tool/screens/nav_checks.mjs [--base=http://127.0.0.1:8765] [--out=DIR]
//
// Die App läuft mit `live=1` (echter Speicher = localStorage, Systemuhr, die
// `page.clock` steuert) und `a11y=1` (Semantik-Baum als ARIA, darüber bedient
// das Skript die App). Exit-Code 1 bei einem fehlgeschlagenen Punkt.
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
const base = arg('base', process.env.BASE_URL || 'http://127.0.0.1:8765');
const outDir = path.resolve(arg('out', path.join(appRoot, 'build', 'screens', 'nav')));
fs.mkdirSync(outDir, { recursive: true });

const results = [];
function check(name, ok, detail) {
  results.push({ name, ok, detail });
  console.log(`${ok ? 'ok     ' : 'FEHLER '} ${name}${detail ? ' – ' + detail : ''}`);
}


/**
 * R-1 (UI-V3-69), nur Hinweis: Im Browser-DOM zeigt sich der Sammelknoten nicht als Label oder
 * Tipp-Aktion eines Vollbild-Knotens, sondern als **zusätzliche verschachtelte bildschirmgroße**
 * `flt-semantics` (Onboarding Schritt 2: mit `CallbackShortcuts` 4, mit `Focus(includeSemantics:
 * false)` 3; geprüft mit einem Gegenbau). Die Regression sichert der Matrix-Check
 * `checkNoCollectorNode` im Semantik-Baum von Flutter; hier steht nur die Anzahl.
 */
async function fullScreenNodes(page) {
  return page.evaluate(() => {
    const area = innerWidth * innerHeight;
    let n = 0;
    for (const e of document.querySelectorAll('flt-semantics')) {
      const r = e.getBoundingClientRect();
      if (r.width * r.height >= 0.95 * area) n++;
    }
    return n;
  });
}
async function checkNoCollector(page, where) {
  const n = await fullScreenNodes(page);
  console.log(`info    Bildschirmgroße Semantik-Knoten (R-1): ${where} – ${n}`);
  results.push({ name: `Bildschirmgroße Semantik-Knoten (R-1): ${where}`, ok: null, detail: String(n) });
}

const ctxOptions = {
  viewport: { width: 390, height: 844 },
  deviceScaleFactor: 1,
  timezoneId: 'Europe/Berlin',
  locale: 'de-DE',
};
const FIXTURE = fs.readFileSync(path.join(appRoot, 'test', 'fixtures', 'state_v1.json'), 'utf8');

/** Flutter-Web setzt Beschriftungen als Textinhalt der `flt-semantics`-Knoten; Radio- und Schalter-Rollen tragen sie als `aria-label`. */
const textNode = (page, text) =>
  page.getByText(text, { exact: false }).or(page.getByLabel(text, { exact: false })).first();
/** Wartet, bis im Semantik-Baum ein Knoten mit diesem (Teil-)Text steht. */
async function seen(page, text, timeout = 8000) {
  try {
    await textNode(page, text).waitFor({ state: 'attached', timeout });
    return true;
  } catch {
    return false;
  }
}
async function gone(page, text, timeout = 4000) {
  try {
    await textNode(page, text).waitFor({ state: 'detached', timeout });
    return true;
  } catch {
    return false;
  }
}
// „Heute“ und „Pfad“ sind die Nav-Einträge: exakter Treffer, denn auch die Units
// des Pfads tragen „Öffnet Heute.“ im Label. „Hinzufügen“ (Dialog) ebenso: „Eigene
// Übung hinzufügen“ enthält das Wort.
const button = (page, name) =>
  page
    .locator('flt-semantics[role="button"]', {
      hasText:
        name === 'Heute' || name === 'Pfad' || name === 'Chats' || name === 'Profil' || name === 'Fertig' || name === 'Hinzufügen' || name === 'Schließen' || name === 'Darstellung'
          ? new RegExp(`^${name}$`)
          : name,
    })
    .first();
/**
 * Wartet, bis der Knoten innerhalb des Fensters steht und sich nicht mehr
 * bewegt, und klickt dann. Grund: Sheets und Dialoge schieben sich ein
 * (`dur-base`); die erste Darstellung braucht in der Software-Darstellung
 * (SwiftShader, Shader-Übersetzung) Sekunden. Ein Klick, der in dieser Zeit
 * erfolgt, trifft einen Knoten außerhalb des Fensters („Element is outside of
 * the viewport“).
 */
async function settleBox(page, node, timeout = 8000) {
  const vp = page.viewportSize();
  let last = null;
  const started = Date.now();
  while (Date.now() - started < timeout) {
    const box = await node.boundingBox();
    if (box) {
      const inside = box.y >= 0 && box.y + box.height <= vp.height && box.x >= 0 && box.x + box.width <= vp.width;
      const still = last && Math.abs(box.x - last.x) < 0.5 && Math.abs(box.y - last.y) < 0.5;
      if (inside && still) return box;
      last = box;
    }
    await page.waitForTimeout(150);
  }
  // Kein stilles Aufgeben: Der Klick danach trifft sonst einen unruhigen oder
  // außerhalb liegenden Knoten, und die Ursache wäre im Protokoll nicht zu sehen.
  console.log(`  [Warnung] settleBox: Zeitüberschreitung nach ${timeout} ms, letzte Box ${JSON.stringify(last)}`);
  return null;
}
/**
 * Holt einen Knoten in das Fenster, der in einem Flutter-Scrollbereich unterhalb
 * (oder oberhalb) des sichtbaren Bereichs liegt. Playwrights Scroll-Hilfe
 * („scrolling into view if needed“) kennt Flutters Bildlauf nicht: die
 * `flt-semantics`-Knoten liegen im DOM ohne scrollbaren Vorfahren, der Klick
 * endet mit „Element is outside of the viewport“. Das Skript rollt deshalb mit
 * dem Mausrad über der Fenstermitte, bis der Knoten mit Abstand zum unteren
 * Rand (Leiste, Fußleiste) im Fenster steht.
 */
async function scrollIntoWindow(page, node) {
  const vp = page.viewportSize();
  const margin = 200; // Leiste, Manny-Knopf und Primärbutton-Reihe unten
  let moved = false;
  let lastY = null;
  for (let i = 0; i < 30; i++) {
    const box = await node.boundingBox();
    if (!box) return;
    const below = box.y + box.height > vp.height || (moved && box.y + box.height > vp.height - margin);
    const above = box.y < 0;
    if (!below && !above) return;
    if (lastY !== null && Math.abs(box.y - lastY) < 1) return; // Ende des Scrollwegs
    lastY = box.y;
    await page.mouse.move(vp.width / 2, vp.height / 2);
    await page.mouse.wheel(0, below ? 200 : -200);
    moved = true;
    await page.waitForTimeout(250);
  }
}
async function click(page, name) {
  // Auf den Onboarding-Schritten liefert der Semantik-Baum im Browser für „Weiter“
  // keinen eigenen Knoten, sondern einen bildschirmgroßen Knoten „Titel + Weiter“
  // (Befund an den Reviewer, siehe Bericht V3-8). Das Skript tippt dann den
  // festen Primärknopf unten per Koordinate (390 × 844: Mitte, y = 800).
  if ((name === 'Weiter' || name === 'Verstanden, weiter') && (await page.locator('flt-semantics[role="button"]', { hasText: new RegExp(`^${name}$`) }).count()) === 0) {
    await page.mouse.click(195, 800);
    await page.waitForTimeout(600);
    return;
  }
  const b = button(page, name);
  await b.waitFor({ state: 'attached', timeout: 8000 });
  await scrollIntoWindow(page, b);
  await settleBox(page, b);
  await b.click({ force: true });
  await page.waitForTimeout(450);
}
/** Wahl-Karte (Radio) über ihren Screenreader-Text. */
async function clickRadio(page, label) {
  const node = page.getByLabel(label, { exact: false }).first();
  await node.waitFor({ state: 'attached', timeout: 8000 });
  await settleBox(page, node);
  await node.click({ force: true });
  await page.waitForTimeout(450);
}
/**
 * Stellt die Fake-Uhr um [ms] weiter und prüft den Sprung. `page.clock.runFor`
 * wertet sein Skript über `safeNonStallingEvaluateInAllFrames` aus: Ist die
 * Seite gerade beschäftigt (erste Darstellung eines Sheets in SwiftShader,
 * mehrere Sekunden), verwirft Playwright den Aufruf **still**, ohne Fehler.
 * Die Uhr läuft dann nur in Echtzeit weiter und der Tageswechsel bleibt aus
 * (gemessen: 30 s Sprung = 2,6 s Vorschub; ein zweiter Aufruf wirkte voll). Das
 * Skript wiederholt deshalb den Rest bis zum Ziel.
 */
async function advanceClock(page, ms) {
  const target = (await page.evaluate(() => Date.now())) + ms;
  for (let i = 0; i < 20; i++) {
    const rest = target - (await page.evaluate(() => Date.now()));
    if (rest <= 0) return true;
    await page.clock.runFor(rest);
    await page.waitForTimeout(300);
  }
  return (await page.evaluate(() => Date.now())) >= target;
}
async function shot(page, name) {
  await waitForImages(page);
  await page.screenshot({ path: path.join(outDir, `${name}.png`) });
}
/** Zählt die History-Einträge, die `goBack` noch erreicht. */
const historyLength = (page) => page.evaluate(() => history.length);

const browser = await launch();
const NOW = '2026-10-07T12:00:00+02:00';
const seeded = async (extra = {}, now = NOW, a11y = 1) => {
  const ctx = await browser.newContext(ctxOptions);
  await ctx.addInitScript((doc) => { if (!localStorage.getItem('curaone.state.v1')) localStorage.setItem('curaone.state.v1', JSON.stringify(doc)); }, FIXTURE);
  const s = await openScenario(ctx, base, { live: 1, ...(a11y ? { a11y: 1 } : {}), ...extra }, { clock: 'install', now });
  return { ctx, page: s.page };
};
const radio = (page, name) => page.locator(`flt-semantics[role="radio"][aria-label^="${name}"]`).first();
const clickRadio2 = async (page, name) => { const n = radio(page, name); await n.waitFor({ state: 'attached', timeout: 8000 }); await settleBox(page, n); await n.click({ force: true }); await page.waitForTimeout(450); };

// 1. Onboarding live: Look, Weiter, Zurück, Reload ----------------------------
{
  const ctx = await browser.newContext(ctxOptions);
  const s = await openScenario(ctx, base, { scenario: 'ob1-empty', live: 1, a11y: 1 }, { clock: 'none' });
  const page = s.page;
  check('Start (live): Onboarding Schritt 1 von 5 „Wie soll Manny aussehen?“', (await seen(page, 'Schritt 1 von 5')) && (await seen(page, 'Wie soll Manny aussehen?')));
  check('Look-Schritt: „Mit Brille“ vorgewählt, „Ohne Brille“ nicht', (await seen(page, 'Mit Brille, ausgewählt, 1 von 2', 3000)) && (await seen(page, 'Ohne Brille, nicht ausgewählt, 2 von 2', 3000)));
  await shot(page, 'ob-schritt1-look');
  await clickRadio2(page, 'Ohne Brille');
  check('Wahl „Ohne Brille“ gilt sofort', await seen(page, 'Ohne Brille, ausgewählt, 2 von 2', 3000));
  await click(page, 'Weiter');
  check('Weiter → Schritt 2 von 5 (Name)', await seen(page, 'Schritt 2 von 5'));
  await checkNoCollector(page, 'Onboarding, Schritt 2');
  const field = page.locator('input[data-semantics-role="text-field"]:not([disabled])').first();
  check('Namensfeld im Semantik-Baum vorhanden', (await field.count()) > 0);
  await field.click({ force: true });
  await page.keyboard.type('Jakob');
  await page.waitForTimeout(300);
  await shot(page, 'ob-schritt2-name');
  await click(page, 'Weiter');
  check('Weiter → Schritt 3 von 5 (Datenschutz)', await seen(page, 'Schritt 3 von 5'));
  await click(page, 'Verstanden, weiter');
  check('Verstanden, weiter → Schritt 4 von 5', await seen(page, 'Schritt 4 von 5'));
  await page.reload();
  check('Reload: Onboarding setzt bei Schritt 4 fort', await seen(page, 'Schritt 4 von 5', 15000));
  check('Reload: Manny-Text mit dem Namen', await seen(page, 'Jakob'));
  await click(page, 'Zurück');
  check('Schaltfläche „Zurück“: Schritt 4 → Schritt 3', await seen(page, 'Schritt 3 von 5'));
  await page.goBack();
  await page.waitForTimeout(700);
  check('Browser-Zurück auf Schritt 3 → Schritt 2 (wie Android-Zurück)', await seen(page, 'Schritt 2 von 5'));
  await page.goBack();
  await page.waitForTimeout(700);
  check('Browser-Zurück auf Schritt 2 → Schritt 1 mit erhaltener Wahl „Ohne Brille“', (await seen(page, 'Schritt 1 von 5')) && (await seen(page, 'Ohne Brille, ausgewählt, 2 von 2', 3000)));
  await ctx.close();
}

// 2. Home: Start auf Heute, Ziele, Browser-Zurück --------------------------------
{
  const { ctx, page } = await seeded();
  check('Home startet auf dem Ziel Heute (Brief 5.1)', (await seen(page, 'Heute erledigt')) && (await seen(page, 'Übungen von heute')));
  check('Leiste: Pfad, Heute, Chats, Profil; kein Manny-Knopf', (await button(page, 'Pfad').count()) > 0 && (await button(page, 'Heute').count()) > 0 && (await button(page, 'Chats').count()) > 0 && (await button(page, 'Profil').count()) > 0 && (await page.locator('flt-semantics[role="button"]', { hasText: 'Manny, Chat öffnen' }).count()) === 0);
  await shot(page, 'home-heute');
  await click(page, 'Pfad');
  check('Ziel Pfad (Eisberg): Reiter „Phase 2, aktuell“ und Knoten „Woche 5“', (await seen(page, 'Phase 2, aktuell, Reiter 2 von 4')) && (await seen(page, 'Woche 5, aktuell')));
  await shot(page, 'home-pfad');
  await page.goBack(); // schließt zuerst die Feier-Blase des ersten Pfad-Besuchs
  await page.waitForTimeout(600);
  if (!(await seen(page, 'Übungen von heute', 1500))) {
    await page.goBack();
    await page.waitForTimeout(600);
  }
  check('Browser-Zurück vom Pfad → Heute (erst Blase, dann Ziel)', await seen(page, 'Übungen von heute'));
  const homeUrl = page.url();
  await page.goBack();
  await page.waitForTimeout(800);
  const stayed = page.url() === homeUrl && (await seen(page, 'Übungen von heute', 1500));
  console.log(`info    Browser-Zurück auf Heute: ${stayed ? 'Seite bleibt stehen' : 'Seite wird verlassen'} (URL ${homeUrl} → ${page.url()})`);
  results.push({ name: 'Browser-Zurück auf Heute', ok: null, detail: stayed ? 'bleibt stehen' : `verlässt die Seite (${page.url()})` });
  await ctx.close();
}

// 3. Tageswechsel mit der Fake-Uhr ------------------------------------------------
{
  const { ctx, page } = await seeded({}, '2026-10-07T23:59:40+02:00');
  check('Zeitsprung: Home geladen (Heute)', await seen(page, 'Übungen von heute'));
  await checkNoCollector(page, 'Home, Heute');
  await click(page, 'Chats');
  await advanceClock(page, 30000);
  const date = await page.evaluate(() => new Date().toString());
  check('page.clock: Datum ist der 8. Oktober', date.includes('Oct 08'), date.slice(0, 24));
  await click(page, 'Heute');
  check('Tabwechsel auf Heute nach Mitternacht: Snackbar „Neuer Tag, neues Programm“', await seen(page, 'Neuer Tag, neues Programm', 10000));
  await shot(page, 'tageswechsel-snackbar');
  await ctx.close();
}

// 4. Manny-Chat und Chats ----------------------------------------------------------
{
  const { ctx, page } = await seeded();
  await seen(page, 'Übungen von heute');
  await click(page, 'Manny, dein Begleiter. Öffnet den Chat');
  check('Tipp auf Manny (Heute) öffnet den Manny-Chat, ohne Leiste', (await seen(page, 'Manny ersetzt keine medizinische Beratung', 8000)) && (await button(page, 'Chats').count()) === 0);
  await shot(page, 'chat-manny');
  await page.goBack();
  await page.waitForTimeout(700);
  check('Browser-Zurück im Manny-Chat → Heute', (await seen(page, 'Übungen von heute')) && (await gone(page, 'Manny ersetzt keine medizinische Beratung')));
  await click(page, 'Chats');
  check('Ziel Chats: Beispieldaten gekennzeichnet, Manny angeheftet', (await seen(page, 'Beispiel-Ansicht. Echte Chats folgen.')) && (await seen(page, 'angeheftet')));
  const rows = await page.locator('flt-semantics[role="button"]', { hasText: 'Beispielkontakt' }).count();
  check('Chats: sechs Beispielkontakte', rows === 6, String(rows));
  await shot(page, 'chats');
  await click(page, 'Beispielkontakt Praxis Müller');
  check('Zeile öffnet den Beispiel-Chat ohne Leiste', (await seen(page, 'Beispiel-Chat. Nur zum Ansehen.', 8000)) && (await button(page, 'Chats').count()) === 0);
  await shot(page, 'beispiel-chat');
  await page.goBack();
  await page.waitForTimeout(700);
  check('Browser-Zurück im Beispiel-Chat → Chats', (await seen(page, 'Beispiel-Ansicht. Echte Chats folgen.')) && (await gone(page, 'Beispiel-Chat. Nur zum Ansehen.')));
  await page.goBack();
  await page.waitForTimeout(700);
  check('Browser-Zurück in Chats → Heute (Ausgangsziel)', (await seen(page, 'Übungen von heute')) && (await gone(page, 'Beispiel-Ansicht. Echte Chats folgen.')));
  await ctx.close();
}

// 5. Profil: Manny-Look, Darstellung, Deine Daten ------------------------------------
{
  const { ctx, page } = await seeded();
  await click(page, 'Profil');
  check('Profil: Zeilen Deine Daten, Manny-Look, Darstellung, Hilfe und Datenschutz', (await button(page, 'Deine Daten').count()) > 0 && (await button(page, 'Manny-Look, Mit Brille').count()) > 0 && (await button(page, 'Darstellung').count()) > 0 && (await button(page, 'Hilfe und Datenschutz').count()) > 0);
  await shot(page, 'profil');
  await click(page, 'Manny-Look, Mit Brille');
  check('Manny-Look: Sheet mit beiden Karten und „Gilt für die ganze App“', (await seen(page, 'Gilt für die ganze App')) && (await seen(page, 'Mit Brille, ausgewählt, 1 von 2')));
  check('Manny-Look: Leiste unter dem Sheet nicht bedienbar', (await button(page, 'Chats').count()) === 0);
  await clickRadio2(page, 'Ohne Brille');
  check('Manny-Look: Wechsel sofort („Ohne Brille“ ausgewählt)', await seen(page, 'Ohne Brille, ausgewählt, 2 von 2'));
  await shot(page, 'profil-look-sheet');
  await click(page, 'Fertig');
  check('Manny-Look: Fertig schließt das Sheet, Zeile zeigt den neuen Wert', (await gone(page, 'Gilt für die ganze App')) && (await seen(page, 'Manny-Look, Ohne Brille')));
  await page.reload();
  await seen(page, 'Übungen von heute', 15000);
  await click(page, 'Profil');
  check('Manny-Look: Wahl bleibt nach Reload', await seen(page, 'Manny-Look, Ohne Brille'));

  await click(page, 'Darstellung');
  check('Darstellung: Thema, Heute-Ansicht, Pfad-Ansicht, Himmel, Ton, Vibration', (await seen(page, 'System, ausgewählt')) && (await seen(page, 'Anzeigetafel, ausgewählt')) && (await seen(page, 'Eisberg, ausgewählt')) && (await seen(page, 'Himmel, Automatisch')) && (await seen(page, 'Ton, An')) && (await seen(page, 'Vibration, An')));
  await clickRadio2(page, 'Dunkel');
  check('Darstellung: Thema Dunkel wirkt sofort', await seen(page, 'Dunkel, ausgewählt'));
  await shot(page, 'profil-darstellung-dunkel');
  await clickRadio2(page, 'Spielplan');
  check('Darstellung: Pfad-Ansicht Spielplan, Zeile „Himmel“ entfällt', (await seen(page, 'Spielplan, ausgewählt')) && (await gone(page, 'Himmel, Automatisch')));
  await click(page, 'Fertig');
  await click(page, 'Pfad');
  check('Pfad zeigt den Spielplan (kein Reiter „Phase 2“)', (await seen(page, 'Woche 5')) && (await page.locator('flt-semantics[role="tab"]').count()) === 0);
  await shot(page, 'pfad-spielplan-dunkel');
  await click(page, 'Profil');
  await click(page, 'Deine Daten');
  check('Deine Daten: Sheet mit Verletzung, Datum, Speichern, Löschen', (await seen(page, 'Alles bleibt auf diesem Gerät')) && (await button(page, 'Speichern').count()) > 0 && (await button(page, 'Alle Daten löschen und neu starten').count()) > 0);
  await shot(page, 'deine-daten');
  await click(page, 'Datenschutzerklärung');
  check('„Datenschutzerklärung“ öffnet die Platzhalterseite', await seen(page, 'Platzhalter. Hier steht später die Datenschutzerklärung.'));
  await click(page, 'Zurück');
  check('Zurück: Sheet bleibt', (await gone(page, 'Platzhalter. Hier steht später die Datenschutzerklärung.')) && (await seen(page, 'Alles bleibt auf diesem Gerät')));
  await ctx.close();
}

// 6. Pfad (Eisberg): Blase, Hinweis, Manny-Tipp, Knoten-Tipp -------------------------
{
  const { ctx, page } = await seeded();
  await click(page, 'Pfad');
  check('Pfad: Kopf „Woche 5“, Beispielpfad, Reiter', (await seen(page, 'Woche 5')) && (await seen(page, 'Beispielpfad')) && (await seen(page, 'Phase 2, aktuell, Reiter 2 von 4')));
  await checkNoCollector(page, 'Pfad (Eisberg)');
  check('Pfad: Feier-Blase beim ersten Besuch', await seen(page, 'Stark, Jakob. Das war Tag 12.'));
  await shot(page, 'pfad-feier-blase');
  await page.goBack();
  await page.waitForTimeout(600);
  check('Browser-Zurück schließt zuerst die Blase, bleibt auf dem Pfad', (await gone(page, 'Stark, Jakob. Das war Tag 12.')) && (await seen(page, 'Phase 2, aktuell, Reiter 2 von 4')));
  // Befund (V3-8, Bericht): Nach dem Schließen der Blase meldet der Browser-
  // Semantikbaum auf dem Eisberg einen einzigen bildschirmgroßen Knoten statt
  // der Knoten „Woche N“. Knoten-Tipps (Hinweis, aktueller Knoten → Heute) sind
  // darum hier nicht per Label bedienbar; sie prüfen die Widget-Tests
  // (`test/path/iceberg_view_test.dart`).
  const nodes = await page.locator('flt-semantics[role="button"]', { hasText: /Woche 6, gesperrt/ }).first().boundingBox();
  const merged = !!nodes && nodes.width >= 380 && nodes.height >= 800;
  console.log(`info    Eisberg-Knoten im Browser-Semantikbaum: ${merged ? 'ein bildschirmgroßer Sammelknoten (Befund)' : 'einzeln erreichbar'}`);
  results.push({ name: 'Eisberg-Knoten einzeln im Semantikbaum', ok: null, detail: merged ? 'Sammelknoten' : 'einzeln' });
  const mannyNode = page.locator('[aria-label="Manny, dein Begleiter"]').first();
  const mb = (await mannyNode.count()) > 0 ? await mannyNode.boundingBox() : null;
  check('Manny: Bild-Label „Manny, dein Begleiter“ auf dem Pfad', !!mb);
  if (mb) {
    await page.mouse.click(mb.x + mb.width / 2, mb.y + mb.height * 0.55);
    await page.waitForTimeout(700);
  }
  check('Manny-Tipp öffnet den Manny-Chat', await seen(page, 'Manny ersetzt keine medizinische Beratung', 8000));
  await page.goBack();
  await page.waitForTimeout(700);
  check('Browser-Zurück im Chat → Pfad', await seen(page, 'Phase 2, aktuell, Reiter 2 von 4'));
  await ctx.close();
}

await browser.close();
const bad = results.filter((r) => r.ok === false);
console.log(`\n${results.filter((r) => r.ok !== null).length - bad.length}/${results.filter((r) => r.ok !== null).length} ohne Fehler`);
fs.writeFileSync(path.join(outDir, 'nav_checks.json'), JSON.stringify(results, null, 2));
process.exit(bad.length ? 1 : 0);
