#!/usr/bin/env node
// Klärung der offenen Web-Punkte aus Plan 12.5 (wiederholbar):
//  (a) Fake-Uhr mit CanvasKit: rendert Flutter weiter, folgen Dart-Timer?
//  (b) Browser-Signal Hoher Kontrast (forced-colors) und Bewegung reduzieren
//      (prefers-reduced-motion): kommt es als Systemsignal an, wirkt es?
//  (c) Physio-Vorschau (F2-7e, optional): dieselben Browser-Signale (forced-colors,
//      prefers-reduced-motion) und Fake-Uhr im Physio-Bereich.
// Aufruf: node tool/screens/web_checks.mjs [--base=http://127.0.0.1:8765]
//         [--physio-base=http://127.0.0.1:8767]  (Build von lib/main_physio_preview.dart)
//         [--physio-only]  nur Teil (c), ohne Build der Patienten-Vorschau
import crypto from 'node:crypto';

import { launch, openScenario } from './lib.mjs';

const base = (process.argv.find((a) => a.startsWith('--base=')) ?? '').slice(7) || 'http://127.0.0.1:8765';
const physioBase = (process.argv.find((a) => a.startsWith('--physio-base=')) ?? '').slice(14);
const NOW = '2026-10-07T23:59:50+02:00';
const results = [];
const check = (name, ok, detail) => {
  results.push({ name, ok, detail });
  console.log(`${ok ? 'ok     ' : 'FEHLER '} ${name}${detail ? ' – ' + detail : ''}`);
};
const info = (name, detail) => {
  results.push({ name, ok: null, detail });
  console.log(`info    ${name} – ${detail}`);
};
const md5 = (b) => crypto.createHash('md5').update(b).digest('hex').slice(0, 8);

const browser = await launch();
const ctxOptions = { viewport: { width: 390, height: 844 }, deviceScaleFactor: 1, timezoneId: 'Europe/Berlin', locale: 'de-DE' };

// (a) Fake-Uhr --------------------------------------------------------------
const patientPart = !process.argv.includes('--physio-only');
if (patientPart) {
{
  const ctx = await browser.newContext(ctxOptions);
  const s = await openScenario(ctx, base, { scenario: 'cmp-snackbar' }, { clock: 'fixed', now: NOW });
  check('(a) setFixedTime: Szenario rendert und wird ruhig', s.ready);
  check(
    '(a) setFixedTime: Dart-DateTime.now() = gesetzte Zeit',
    s.env?.dartNow === '2026-10-07T23:59:50.000',
    s.env?.dartNow,
  );
  const before = md5(await s.page.screenshot());
  await s.page.waitForTimeout(9500); // Snackbar-Timer (8 s) läuft in Echtzeit
  const after = md5(await s.page.screenshot());
  check('(a) setFixedTime: Dart-Timer und Frames laufen weiter (Snackbar endet nach 8 s)', before !== after);
  await ctx.close();
}
{
  const ctx = await browser.newContext(ctxOptions);
  const s = await openScenario(ctx, base, { scenario: 'cmp-snackbar' }, { clock: 'install', now: NOW });
  check('(a) clock.install: Szenario rendert und wird ruhig', s.ready);
  const before = md5(await s.page.screenshot());
  const t0 = await s.page.evaluate(() => new Date().toString());
  await s.page.clock.runFor(30000); // 30 s: über Mitternacht, Snackbar-Timer läuft ab
  await s.page.waitForTimeout(500);
  const t1 = await s.page.evaluate(() => new Date().toString());
  const after = md5(await s.page.screenshot());
  check('(a) clock.install: Zeitsprung über Mitternacht (Date)', t0.includes('Oct 07') && t1.includes('Oct 08'), `${t0.slice(0, 24)} -> ${t1.slice(0, 24)}`);
  check('(a) clock.install: Dart-Timer folgen der Fake-Uhr, Flutter rendert danach weiter', before !== after);
  await ctx.close();
}

// (b) Browser-Signale -------------------------------------------------------
{
  const normal = await openScenario(await browser.newContext(ctxOptions), base, { scenario: 'cmp-surfaces', dumpText: 1 });
  const forced = await openScenario(await browser.newContext({ ...ctxOptions, forcedColors: 'active' }), base, { scenario: 'cmp-surfaces', dumpText: 1 });
  check('(b) Ohne Emulation: highContrast=false, Text-Sonde liefert Texte mit Untergrund', normal.env?.system.highContrast === false && (normal.dump?.texts?.length ?? 0) > 0 && normal.dump.texts.every((t) => t.ground === 'opaque' && /^#[0-9A-F]{6}$/.test(t.groundColor ?? '')));
  check('(b) forced-colors: active kommt als Systemsignal highContrast=true an', forced.env?.system.highContrast === true);
  const a = md5(await normal.page.screenshot());
  const b = md5(await forced.page.screenshot());
  check('(b) forced-colors: Darstellung weicht ab', a !== b);
  const reduced = await openScenario(await browser.newContext({ ...ctxOptions, reducedMotion: 'reduce' }), base, { scenario: 'cmp-snackbar' });
  info('(b) prefers-reduced-motion: reduce -> Systemsignale', JSON.stringify(reduced.env?.system));
  check(
    '(b) prefers-reduced-motion: reduce kommt an (disableAnimations oder reduceMotion)',
    reduced.env?.system.disableAnimations === true || reduced.env?.system.reduceMotion === true,
  );
  try {
    const more = await openScenario(await browser.newContext({ ...ctxOptions, contrast: 'more' }), base, { scenario: 'cmp-surfaces' });
    info('(b) prefers-contrast: more -> Systemsignale', JSON.stringify(more.env?.system));
  } catch (e) {
    info('(b) prefers-contrast: more', 'nicht emulierbar: ' + e.message.split('\n')[0]);
  }
}

// (d) Übungsbilder der Patienten-App (L8, F2-9d): Liste, Detail, Session ------
{
  const NOWL = '2026-10-07T12:00:00+02:00';
  const row = await openScenario(await browser.newContext(ctxOptions), base, { scenario: 'ex-img-row' }, { clock: 'fixed', now: NOWL });
  check('(d) Liste mit Bildkachel: Szenario rendert, kein Skriptfehler', row.ready && !row.error, row.error ?? '');
  const rowFail = await openScenario(await browser.newContext(ctxOptions), base, { scenario: 'ex-img-row-failed' }, { clock: 'fixed', now: NOWL });
  check('(d) Liste: Bild ohne Abruf (Fehler) zeigt den Rückfall, nicht das Bild', md5(await row.page.screenshot()) !== md5(await rowFail.page.screenshot()));
  const det = await openScenario(await browser.newContext(ctxOptions), base, { scenario: 'ex-img-detail', a11y: 1 }, { clock: 'fixed', now: NOWL });
  check('(d) Detail mit Bildern: rendert, kein Skriptfehler', det.ready && !det.error, det.error ?? '');
  const alt = await det.page.getByLabel('Startposition: Sitzen auf der Stuhlkante', { exact: false }).first().waitFor({ state: 'attached', timeout: 8000 }).then(() => true, () => false);
  check('(d) Detail: Bildbeschreibung (Alt-Text) steht im Semantik-Baum', alt);
  const note = await det.page.getByText('Belastungshinweis', { exact: false }).first().waitFor({ state: 'attached', timeout: 5000 }).then(() => true, () => false);
  check('(d) Detail: „Belastungshinweis“ und Beschreibung stehen da', note);
  const detFail = await openScenario(await browser.newContext(ctxOptions), base, { scenario: 'ex-img-detail-failed', a11y: 1 }, { clock: 'fixed', now: NOWL });
  const failText = await detFail.page.getByText(/Bilder? konnten? nicht geladen werden/).first().waitFor({ state: 'attached', timeout: 8000 }).then(() => true, () => false);
  check('(d) Detail, Fehler: „Bild(er) konnte(n) nicht geladen werden“ (ein Block bei allen Bildfehlern)', failText);
  const detOff = await openScenario(await browser.newContext(ctxOptions), base, { scenario: 'ex-img-detail-offline', a11y: 1 }, { clock: 'fixed', now: NOWL });
  check('(d) Detail, offline: rendert ohne Skriptfehler', detOff.ready && !detOff.error, detOff.error ?? '');
  const ses = await openScenario(await browser.newContext(ctxOptions), base, { scenario: 'ex-img-session' }, { clock: 'fixed', now: NOWL });
  const sesNone = await openScenario(await browser.newContext(ctxOptions), base, { scenario: 'ex-img-session-none' }, { clock: 'fixed', now: NOWL });
  check('(d) Session: Titelbild und Rückfall unterscheiden sich', ses.ready && sesNone.ready && md5(await ses.page.screenshot()) !== md5(await sesNone.page.screenshot()));
  const hcDet = await openScenario(await browser.newContext({ ...ctxOptions, forcedColors: 'active' }), base, { scenario: 'ex-img-detail' }, { clock: 'fixed', now: NOWL });
  check('(d) Detail: forced-colors rendert', hcDet.ready && hcDet.env?.system.highContrast === true);
}
}
// (c) Physio-Vorschau --------------------------------------------------------
if (physioBase) {
  const desk = { ...ctxOptions, viewport: { width: 1280, height: 800 } };
  const q = { scenario: 'ph-list', a11y: 1, dumpText: 1 };
  const normal = await openScenario(await browser.newContext(desk), physioBase, q, { clock: 'fixed', now: '2026-12-21T11:00:00+01:00' });
  check('(c) Physio: Szenario rendert und wird ruhig, kein Skriptfehler', normal.ready && normal.settled !== false && !normal.error, normal.error ?? '');
  check(
    '(c) Physio: Text-Sonde liefert Texte mit deckendem Untergrund',
    (normal.dump?.texts?.length ?? 0) > 0 && normal.dump.texts.every((t) => t.ground === 'opaque' && /^#[0-9A-F]{6}$/.test(t.groundColor ?? '')),
  );
  const forced = await openScenario(await browser.newContext({ ...desk, forcedColors: 'active' }), physioBase, { scenario: 'ph-list' });
  check('(c) Physio: forced-colors: active kommt als highContrast=true an', forced.env?.system.highContrast === true);
  const a = md5(await normal.page.screenshot());
  const b = md5(await forced.page.screenshot());
  check('(c) Physio: forced-colors: Darstellung weicht ab', a !== b);
  const reduced = await openScenario(await browser.newContext({ ...desk, reducedMotion: 'reduce' }), physioBase, { scenario: 'ph-list' });
  check('(c) Physio: prefers-reduced-motion: reduce kommt an', reduced.env?.system.disableAnimations === true || reduced.env?.system.reduceMotion === true);
  const clk = await openScenario(await browser.newContext(desk), physioBase, { scenario: 'ph-login-empty' }, { clock: 'fixed', now: '2026-12-21T11:00:00+01:00' });
  check('(c) Physio: setFixedTime: Szenario rendert und wird ruhig', clk.ready);
  // Übersicht (F2-8d): Stresszustand, mit Text-Sonde und Kontrast-Override.
  const ov = await openScenario(await browser.newContext(desk), physioBase, { scenario: 'ph-ov-stress', a11y: 1, dumpText: 1 }, { clock: 'fixed', now: '2026-12-21T11:00:00+01:00' });
  check('(c) Physio: Übersicht (Stresszustand) rendert und wird ruhig', ov.ready && ov.settled !== false && !ov.error, ov.error ?? '');
  check('(c) Physio: Übersicht: Texte mit deckendem Untergrund', (ov.dump?.texts?.length ?? 0) > 0 && ov.dump.texts.every((t) => t.ground === 'opaque' && /^#[0-9A-F]{6}$/.test(t.groundColor ?? '')));
  const ovHc = await openScenario(await browser.newContext({ ...desk, forcedColors: 'active' }), physioBase, { scenario: 'ph-ov-stress' });
  check('(c) Physio: Übersicht: forced-colors kommt an und rendert', ovHc.ready && ovHc.env?.system.highContrast === true);
  const hc = await openScenario(await browser.newContext(desk), physioBase, { scenario: 'ph-list', hc: 1, scale: 2 }, { clock: 'fixed', now: '2026-12-21T11:00:00+01:00' });
  check('(c) Physio: Override hc=1 und scale=2 wirken (Umgebung meldet sie)', hc.env?.override.hc === true && hc.env?.override.scale === 2);

  // (e) Übungen (L8, F2-9d): Liste, Baukasten, Bilder, Zuweisung, Vorschau.
  const NOWP = { clock: 'fixed', now: '2026-12-21T11:00:00+01:00' };
  const phone = { ...ctxOptions };
  for (const id of ['ph-ex-list', 'ph-ex-new-errors', 'ph-ex-img-stored', 'ph-ex-img-panel', 'ph-ex-assign-two', 'ph-ex-save-conflict']) {
    for (const [label, opts] of [['Rechner', desk], ['Handy', phone]]) {
      const r = await openScenario(await browser.newContext(opts), physioBase, { scenario: id, a11y: 1, dumpText: 1 }, NOWP);
      check(`(e) Physio ${id} (${label}): rendert, kein Skriptfehler`, r.ready && r.settled !== false && !r.error, r.error ?? '');
      check(`(e) Physio ${id} (${label}): Texte mit deckendem Untergrund`, (r.dump?.texts?.length ?? 0) > 0 && r.dump.texts.every((t) => t.ground === 'opaque' && /^#[0-9A-F]{6}$/.test(t.groundColor ?? '')));
    }
  }
  const pv = await openScenario(await browser.newContext(desk), physioBase, { scenario: 'ph-ex-preview', a11y: 1 }, NOWP);
  const pvText = await pv.page.getByText('So sieht der Patient die Übung', { exact: false }).first().waitFor({ state: 'attached', timeout: 8000 }).then(() => true, () => false);
  check('(e) Physio: Vorschau-Spalte am Rechner', pv.ready && pvText);
  const pvHc = await openScenario(await browser.newContext({ ...desk, forcedColors: 'active' }), physioBase, { scenario: 'ph-ex-img-stored' }, NOWP);
  check('(e) Physio: Bildzeilen mit forced-colors', pvHc.ready && pvHc.env?.system.highContrast === true);
  const big = await openScenario(await browser.newContext(desk), physioBase, { scenario: 'ph-ex-new', a11y: 1, scale: 2 }, NOWP);
  check('(e) Physio: Baukasten bei 200 % Schrift rendert (Override scale=2)', big.ready && big.env?.override.scale === 2);
}
await browser.close();
const bad = results.filter((r) => r.ok === false);
console.log(`\n${results.length - bad.length}/${results.length} ohne Fehler`);
process.exit(bad.length ? 1 : 0);
