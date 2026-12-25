#!/usr/bin/env node
// Browserlauf der Bildaufbereitung im Baukasten (F2-9c1, Plan F2-9, 4.2 und
// Risiko 4): Dateien mit allen acht EXIF-Ausrichtungen werden über den echten
// Dateidialog (`file_selector_web`) gewählt, beim Speichern im Browser
// aufbereitet (Drehung einrechnen, verkleinern, als JPEG neu kodieren) und im
// Fake-Backend abgelegt. Danach wird jedes gespeicherte Bild im Bild-Panel
// geöffnet und die Lage der vier Farbfelder aus einem Bildschirmfoto gemessen:
// rot oben links, grün oben rechts, blau unten links, gelb unten rechts. Dazu
// die Dauer von „Speichern“ bis „Übung gespeichert“ (auch für ein 12-MP-Foto,
// falls `--photo=Pfad` gegeben ist).
//
//   export PATH=/opt/flutter/bin:$PATH
//   flutter build web --release --no-web-resources-cdn \
//     -t lib/main_physio_preview.dart --output=build/physio_preview_web
//   (cd build/physio_preview_web && python3 -m http.server 8767 --bind 127.0.0.1) &
//   node tool/screens/physio_image_checks.mjs [--base=http://127.0.0.1:8767] \
//     [--photo=/pfad/foto.jpg] [--out=DIR]
//
// Die Testbilder liegen in `test/fixtures/images/` (mit Pillow erzeugt, nur
// Farbfelder und erfundene Metadaten). Exit-Code 1 bei einem Fehler.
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
const photo = arg('photo', null);
const outDir = path.resolve(arg('out', path.join(appRoot, 'build', 'screens', 'physio-images')));
fs.mkdirSync(outDir, { recursive: true });
const fixtures = path.join(appRoot, 'test', 'fixtures', 'images');

const EMAIL = 'anna@praxis.test';
const PASSWORD = 'richtig';

let failed = 0;
function check(name, ok, detail) {
  if (!ok) failed++;
  console.log(`${ok ? 'ok     ' : 'FEHLER '} ${name}${detail ? ' – ' + detail : ''}`);
}
function info(name, detail) {
  console.log(`info    ${name} – ${detail}`);
}

const ROLES = ['button', 'radio', 'tab', 'link', 'switch', 'checkbox'];
function button(page, name, exact = true) {
  const sel = ROLES.map((r) => `flt-semantics[role="${r}"]`).join(', ');
  const byText = page.locator(sel, { hasText: exact ? new RegExp(`^${name}$`) : name });
  const byLabel = page.locator(ROLES.map((r) => `flt-semantics[role="${r}"][aria-label${exact ? '=' : '*='}"${name}"]`).join(', '));
  return byText.or(byLabel).first();
}
const node = (page, text) =>
  page.getByText(text, { exact: false }).or(page.getByLabel(text, { exact: false })).first();
async function seen(page, text, timeout = 15000) {
  try {
    await node(page, text).waitFor({ state: 'attached', timeout });
    return true;
  } catch {
    return false;
  }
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
  await page.waitForTimeout(400);
  await page.keyboard.press('Control+A');
  await page.keyboard.type(text, { delay: 10 });
  await page.waitForTimeout(300);
}

/** Schwerpunkte der vier Farbfelder im Bildschirmfoto (Seite zum Rechnen). */
async function centroids(calc, png) {
  return calc.evaluate(async (b64) => {
    const img = new Image();
    img.src = `data:image/png;base64,${b64}`;
    await img.decode();
    const c = document.createElement('canvas');
    c.width = img.width;
    c.height = img.height;
    const g = c.getContext('2d');
    g.drawImage(img, 0, 0);
    const d = g.getImageData(0, 0, c.width, c.height).data;
    const targets = { red: [230, 20, 20], green: [20, 200, 20], blue: [20, 20, 230], yellow: [240, 230, 20] };
    const out = {};
    for (const [name, t] of Object.entries(targets)) {
      let sx = 0, sy = 0, n = 0;
      for (let y = 0; y < c.height; y++) {
        for (let x = 0; x < c.width; x++) {
          const i = (y * c.width + x) * 4;
          if (Math.abs(d[i] - t[0]) < 40 && Math.abs(d[i + 1] - t[1]) < 40 && Math.abs(d[i + 2] - t[2]) < 40) {
            sx += x; sy += y; n++;
          }
        }
      }
      out[name] = n > 50 ? { x: sx / n, y: sy / n, n } : null;
    }
    return out;
  }, png.toString('base64'));
}

function upright(c) {
  if (!c.red || !c.green || !c.blue || !c.yellow) return false;
  return (
    c.red.x < c.green.x && c.blue.x < c.yellow.x && c.red.y < c.blue.y && c.green.y < c.yellow.y &&
    Math.abs(c.red.x - c.blue.x) < 12 && Math.abs(c.green.x - c.yellow.x) < 12 &&
    Math.abs(c.red.y - c.green.y) < 12 && Math.abs(c.blue.y - c.yellow.y) < 12
  );
}

const browser = await launch();
const calcCtx = await browser.newContext();
const calc = await calcCtx.newPage();
await calc.goto('about:blank');

async function openAndSignIn() {
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 }, timezoneId: 'Europe/Berlin', locale: 'de-DE' });
  const s = await openScenario(ctx, base, { scenario: 'ph-login-empty', a11y: 1 }, { clock: 'none' });
  const page = s.page;
  if (!s.ready) throw new Error(`Vorschau startet nicht: ${s.error ?? ''}`);
  await fill(page, 0, EMAIL);
  await fill(page, 1, PASSWORD);
  await click(page, button(page, 'Anmelden'), 1200);
  return { ctx, page };
}

async function newExerciseWithImages(page, name, files) {
  await click(page, button(page, 'Übungen'), 800);
  await click(page, button(page, 'Neue Übung', false), 800);
  await fill(page, 0, name);
  await fill(page, 1, 'Prüfung der Bildaufbereitung');
  const chooser = page.waitForEvent('filechooser');
  await click(page, button(page, 'Bild hinzufügen'), 100);
  await (await chooser).setFiles(files);
  await page.waitForTimeout(1500);
  const pending = await page.locator('flt-semantics', { hasText: 'Noch nicht hochgeladen' }).count();
  const t0 = Date.now();
  await click(page, button(page, 'Speichern'), 100);
  const saved = await seen(page, 'Übung gespeichert', 120000);
  return { pending, saved, ms: Date.now() - t0 };
}

async function readImages(page, name, count) {
  await click(page, node(page, name), 1500);
  const results = [];
  for (let i = 1; i <= count; i++) {
    // Die Zeile heißt für den Screenreader „Bild 2 von 4, Gespeichert …“.
    await click(page, button(page, `Bild ${i} von`, false), 1500);
    await waitForImages(page);
    await page.waitForTimeout(800);
    const png = await page.screenshot();
    fs.writeFileSync(path.join(outDir, `${name.replace(/\W+/g, '_')}_${i}.png`), png);
    results.push(await centroids(calc, png));
    await click(page, button(page, 'Schließen', false), 600);
  }
  return results;
}

try {
  // Ausrichtungen 1 bis 4 und 5 bis 8, je als eine Übung.
  for (const [name, orients] of [['Ausrichtung 1 bis 4', [1, 2, 3, 4]], ['Ausrichtung 5 bis 8', [5, 6, 7, 8]]]) {
    const { ctx, page } = await openAndSignIn();
    const files = orients.map((o) => path.join(fixtures, `orient_${o}.jpg`));
    const r = await newExerciseWithImages(page, name, files);
    check(`${name}: ${files.length} Dateien als Zeilen „Noch nicht hochgeladen“`, r.pending >= files.length, `Zeilen: ${r.pending}`);
    check(`${name}: Speichern meldet „Übung gespeichert“`, r.saved, `${r.ms} ms`);
    info(`${name}: Dauer Speichern (4 kleine Bilder, Aufbereitung im Browser)`, `${r.ms} ms`);
    if (r.saved) {
      const found = await readImages(page, name, files.length);
      found.forEach((c, i) => {
        check(`${name}: Bild ${i + 1} (EXIF ${orients[i]}) steht aufrecht`, upright(c), JSON.stringify(c));
      });
    }
    await ctx.close();
  }

  // Dateimeldungen, Bild-Panel, Reihenfolge, Entfernen mit Rückgängig, Alt-Text
  // (L8, F2-9d; UI-L8-17 bis UI-L8-20).
  {
    const { ctx, page } = await openAndSignIn();
    const gif = path.join(outDir, 'bild.gif');
    const huge = path.join(outDir, 'riesig.png');
    // Kleines GIF (nicht unterstütztes Format) und eine Datei über 20 MB.
    fs.writeFileSync(gif, Buffer.from('R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7', 'base64'));
    const big = Buffer.alloc(21 * 1048576);
    fs.readFileSync(path.join(fixtures, 'plain.png')).copy(big, 0);
    fs.writeFileSync(huge, big);
    await click(page, button(page, 'Übungen'), 800);
    await click(page, button(page, 'Neue Übung', false), 800);
    await fill(page, 0, 'Bildpanel');
    await fill(page, 1, 'Prüfung von Panel, Reihenfolge und Meldungen');
    const chooser = page.waitForEvent('filechooser');
    await click(page, button(page, 'Bild hinzufügen'), 100);
    await (await chooser).setFiles([path.join(fixtures, 'plain.png'), path.join(fixtures, 'plain.webp'), gif, huge]);
    await page.waitForTimeout(2500);
    check('Dateimeldung: zu große Datei wird benannt', await seen(page, 'riesig.png ist zu groß', 8000));
    check('Dateimeldung: falsches Format wird benannt', await seen(page, 'bild.gif hat ein nicht unterstütztes Format', 8000));
    const rows = await page.locator('flt-semantics', { hasText: 'Noch nicht hochgeladen' }).count();
    check('Nur die gültigen Dateien werden Zeilen (2 von 4 Bildern)', rows >= 2 && (await seen(page, '2 von 4 Bildern', 4000)), `Zeilen: ${rows}`);
    await click(page, button(page, 'Bild 2 von', false), 1200);
    check('Bild-Panel: Bildbeschreibung, Nach oben, Bild ersetzen, Bild entfernen', (await seen(page, 'Bildbeschreibung', 6000)) && (await seen(page, 'Bild ersetzen', 3000)) && (await seen(page, 'Bild entfernen', 3000)));
    await fill(page, 0, 'Endposition, Arme gestreckt');
    await click(page, button(page, 'Nach oben'), 800);
    check('Nach oben: das Panel zeigt jetzt „Bild 1“', await seen(page, 'Bild 1', 4000));
    check('Nach oben: am Rand ist „Nach oben“ nicht mehr wirksam (Ansage nennt den Anfang)', await seen(page, 'steht schon am Anfang', 3000));
    await page.keyboard.press('Escape');
    await page.waitForTimeout(800);
    await click(page, button(page, 'Bild 2 von', false), 1200);
    await click(page, button(page, 'Bild entfernen'), 900);
    check('Entfernen: „Bild entfernt“ mit „Rückgängig“', (await seen(page, 'Bild entfernt', 5000)) && (await seen(page, 'Rückgängig', 3000)));
    await click(page, button(page, 'Rückgängig'), 800);
    check('Rückgängig: wieder 2 von 4 Bildern', await seen(page, '2 von 4 Bildern', 5000));
    const t0 = Date.now();
    await click(page, button(page, 'Speichern'), 100);
    const saved = await seen(page, 'Übung gespeichert', 120000);
    check('Bildpanel-Übung: Speichern meldet „Übung gespeichert“', saved, `${Date.now() - t0} ms`);
    if (saved) {
      await click(page, node(page, 'Bildpanel'), 1500);
      await click(page, button(page, 'Bild 1 von', false), 1200);
      const alt = fields(page).first();
      await alt.waitFor({ state: 'attached', timeout: 8000 });
      await alt.click({ force: true });
      await page.waitForTimeout(600);
      const altValue = await alt.inputValue().catch(() => '');
      check('Alt-Text und Reihenfolge nach dem Speichern: Bild 1 trägt „Endposition, Arme gestreckt“', altValue === 'Endposition, Arme gestreckt', altValue);
    }
    fs.rmSync(huge, { force: true });
    await ctx.close();
  }
  if (photo && fs.existsSync(photo)) {
    const { ctx, page } = await openAndSignIn();
    const r = await newExerciseWithImages(page, 'Handyfoto', [photo]);
    check('Handyfoto: gespeichert', r.saved, `${r.ms} ms`);
    info(`Handyfoto ${(fs.statSync(photo).size / 1048576).toFixed(1)} MB: Dauer Speichern`, `${r.ms} ms`);
    await ctx.close();
  }
} catch (e) {
  failed++;
  console.log(`FEHLER Lauf abgebrochen – ${e && e.stack ? e.stack : e}`);
}
await browser.close();
console.log(failed === 0 ? 'ALLE PUNKTE OK' : `${failed} Punkt(e) fehlgeschlagen`);
process.exit(failed === 0 ? 1 - 1 : 1);
