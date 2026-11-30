import { createRequire } from 'node:module'; const { chromium } = createRequire('/opt/node22/lib/node_modules/')('playwright');
import path from 'node:path'; import { fileURLToPath } from 'node:url';
const dir = path.dirname(fileURLToPath(import.meta.url)); const b = await chromium.launch();
for (const n of process.argv.slice(2)) { const p = await b.newPage({ viewport:{width:390,height:844}, deviceScaleFactor:2 });
 await p.goto('file://' + path.join(dir, n + '.html')); await p.evaluate(() => document.fonts.ready); await p.waitForTimeout(120);
 await p.screenshot({ path: path.join(dir, '..', 'v4e-' + n.slice(3) + '.png') }); }
await b.close(); console.log('ok');
