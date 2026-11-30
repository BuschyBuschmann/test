// Runde 3: Screens nach b3-png/, Tafeln nach ../v4c-<variante>.png, Übersicht nach ../v4c-uebersicht.png
import { createRequire } from 'node:module'; const { chromium } = createRequire('/opt/node22/lib/node_modules/')('playwright');
import path from 'node:path'; import { fileURLToPath } from 'node:url';
const dir = path.dirname(fileURLToPath(import.meta.url));
const b = await chromium.launch();
for (const n of process.argv.slice(2)) {
  const tafel = n.startsWith('b3-tafel-') || n === 'b3-uebersicht' || n.startsWith('b3-vergleich');
  const p = await b.newPage({ viewport: tafel ? { width: 1400, height: 400 } : { width: 390, height: 844 }, deviceScaleFactor: tafel ? 1.5 : 2 });
  await p.goto('file://' + path.join(dir, n + '.html'));
  await p.evaluate(() => document.fonts.ready); await p.waitForTimeout(120);
  const out = n === 'b3-vergleich-moos' ? path.join(dir, '..', 'v4c-vergleich-moos.png') : n === 'b3-vergleich' ? path.join(dir, '..', 'v4c-vergleich-karmin-gruen.png') : n === 'b3-uebersicht' ? path.join(dir, '..', 'v4c-uebersicht.png') : tafel ? path.join(dir, '..', 'v4c-' + n.slice(9) + '.png') : path.join(dir, 'b3-png', n.slice(3) + '.png');
  await p.screenshot({ path: out, fullPage: tafel });
}
await b.close(); console.log('ok');
