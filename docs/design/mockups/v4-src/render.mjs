// node render.mjs <name...>  -> ../v4-<name>.png (390x844 @2x); "uebersicht" -> ../v4-uebersicht.png
import { chromium } from 'playwright';
import path from 'node:path'; import { fileURLToPath } from 'node:url';
const dir = path.dirname(fileURLToPath(import.meta.url));
const b = await chromium.launch();
for (const n of process.argv.slice(2)) {
  const ov = n === 'uebersicht';
  const p = await b.newPage({ viewport: ov ? { width: 1760, height: 1180 } : { width: 390, height: 844 }, deviceScaleFactor: ov ? 1.5 : 2 });
  await p.goto('file://' + path.join(dir, n + '.html'));
  await p.evaluate(() => document.fonts.ready);
  await p.waitForTimeout(150);
  await p.screenshot({ path: path.join(dir, '..', 'v4-' + n + '.png'), fullPage: ov });
  console.log('ok', n);
}
await b.close();
