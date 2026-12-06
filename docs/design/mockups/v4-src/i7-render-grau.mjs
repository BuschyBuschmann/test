import { createRequire } from 'node:module'; const { chromium } = createRequire('/opt/node22/lib/node_modules/')('playwright');
import path from 'node:path'; import { fileURLToPath } from 'node:url';
const dir = path.dirname(fileURLToPath(import.meta.url)); const b = await chromium.launch();
const p = await b.newPage({ viewport:{width:820,height:844}, deviceScaleFactor:1 });
await p.goto('file://' + path.join(dir, 'i7-ausgelassene-phase.html')); await p.evaluate(() => document.fonts.ready);
await p.addStyleTag({ content: '#w{filter:grayscale(1)}' }); await p.waitForTimeout(150);
await p.screenshot({ path: path.join(dir, '..', 'v4i-ausgelassene-phase-grau.png') }); await b.close(); console.log('ok');
