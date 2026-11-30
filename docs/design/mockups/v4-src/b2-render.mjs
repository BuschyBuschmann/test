// node render.mjs <name...>  -> ../v4-<name>.png (390x844 @2x); "uebersicht" -> ../v4-uebersicht.png
import { createRequire } from 'node:module'; const { chromium } = createRequire('/opt/node22/lib/node_modules/')('playwright');
import path from 'node:path'; import { fileURLToPath } from 'node:url';
const dir = path.dirname(fileURLToPath(import.meta.url));
const b = await chromium.launch();
for (const n of process.argv.slice(2)) {
  const ov = n === 'b2-uebersicht';
  const p = await b.newPage({ viewport: ov ? { width: 1760, height: 1060 } : { width: 390, height: 844 }, deviceScaleFactor: ov ? 1.5 : 2 });
  await p.goto('file://' + path.join(dir, n + '.html'));
  await p.evaluate(() => document.fonts.ready);
  await p.waitForTimeout(150);
  await p.screenshot({ path: path.join(dir, '..', 'v4b-' + n.replace(/^b2-/,'') + '.png'), fullPage: ov });
  console.log('ok', n);
}
await b.close();
