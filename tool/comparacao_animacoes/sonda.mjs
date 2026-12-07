// Sonda: lê valores calculados do protótipo em instantes da animação.
import { chromium } from 'playwright-core';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

const html = path.resolve('../../docs/referencias/VNEXUS-PLAY-catalogo-virtual.html');
const b = await chromium.launch({ executablePath: 'C:/Program Files/Google/Chrome/Application/chrome.exe' });
const p = await b.newPage({ viewport: { width: 1700, height: 1100 } });
await p.goto(pathToFileURL(html).href);
await p.waitForTimeout(300);
const r = await p.evaluate(async () => {
  S.device = 'tv'; S.screen = 'splash'; render();
  const lg = document.querySelector('.splash .lg');
  const an = document.getAnimations();
  const out = [];
  an.forEach(a => a.pause());
  for (const f of [0, .1, .25, .5, .75, 1]) {
    an.forEach(a => a.currentTime = f * 1200);
    const cs = getComputedStyle(lg);
    out.push([f, cs.opacity, cs.transform, cs.filter]);
  }
  const sc = document.querySelector('.dev-scaler');
  return { out, n: an.length, names: an.map(a => a.animationName), sc: sc && sc.style.transform, appRect: app.getBoundingClientRect().toJSON() };
});
console.log(JSON.stringify(r, null, 1));
await b.close();
