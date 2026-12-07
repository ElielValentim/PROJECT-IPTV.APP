// Captura quadros das animações do protótipo nos instantes 0%, 10% … 100%.
// Uso: node capturar.mjs [item ...]
// Saída: docs/comparacao/animacoes/quadros/prototipo/<item>/NN.png + valores.json
//
// Cada animação/transição é pausada com a Web Animations API
// (document.getAnimations(), currentTime) e lida com getComputedStyle.
import { chromium } from 'playwright-core';
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

const raiz = path.resolve('../..');
const html = path.join(raiz, 'docs/referencias/VNEXUS-PLAY-catalogo-virtual.html');
const saida = path.join(raiz, 'docs/comparacao/animacoes/quadros/prototipo');
const chrome = process.env.CHROME ?? 'C:/Program Files/Google/Chrome/Application/chrome.exe';

const PLAYER = `go('player',{kind:'vod',id:MOVIES[0].id});`;

/** Itens: dev, preparo (JS), gatilho (JS que inicia a transição), alvo (seletor do recorte),
 *  dur (ms), filtro (nome da animação ou propriedade da transição), props lidas. */
const ITENS = {
  'splash-pop': { dev: 'tv', prep: `S.screen='splash';render();`, alvo: '.app', dur: 1200, filtro: ['pop'], ler: ['.splash .lg', ['opacity', 'transform', 'filter']] },
  'splash-ld': { dev: 'tv', prep: `S.screen='splash';render();`, alvo: '.splash .ld', pad: 20, dur: 1100, filtro: ['ld'], ler: ['.splash .ld i', ['transform']] },
  'foco-tv': {
    dev: 'tv', prep: `S.screen='movies';render();document.querySelector('.grid .pcard').scrollIntoView({block:'center'});`, alvo: '.grid .pcard', pad: 40, dur: 180,
    gatilho: `document.querySelector('.grid .pcard').focus({preventScroll:true});`, ler: ['.grid .pcard', ['transform', 'box-shadow']],
  },
  'foco-botao-tv': {
    dev: 'tv', prep: `S.screen='details';S.params={id:MOVIES[0].id};render();`, alvo: '.det .acts .btn:nth-child(2)', pad: 40, dur: 180,
    gatilho: `document.querySelector('.det .acts .btn:nth-child(2)').focus({preventScroll:true});`, ler: ['.det .acts .btn:nth-child(2)', ['transform', 'box-shadow']],
  },
  'carrossel': {
    dev: 'mobile', prep: `S.screen='home';render();`, alvo: '.cf', pad: 10, dur: 550,
    gatilho: `S.cfI++;rerenderCF(true);`, ler: ['.cf .it[data-cf="1"]', ['transform', 'opacity', 'filter']],
  },
  'pontos-carrossel': {
    dev: 'mobile', prep: `S.screen='home';render();`, alvo: '.cf-nav', pad: 8, dur: 300,
    gatilho: `S.cfI++;rerenderCF(true);document.querySelectorAll('.cf-nav i').forEach(i=>{i.getBoundingClientRect()});`, ler: ['.cf-nav i:nth-child(2)', ['width']],
  },
  'ao-vivo-pulse': { dev: 'tv', prep: `S.screen='live';render();`, alvo: '.pv-vid .live-dot', pad: 8, dur: 1200, filtro: ['pulse'], ler: null },
  'cursor-busca': { dev: 'tv', prep: `S.screen='search';render();`, alvo: '.s-box', pad: 6, dur: 1000, filtro: ['pulse'], ler: ['.s-box .caret', ['opacity']] },
  'ken-burns': { dev: 'tv', prep: `S.screen='live';render();`, alvo: '.pv-vid', pad: 0, dur: 18000, filtro: ['kb', 'sh'], ler: ['.pv-vid .fakevid .art', ['transform']] },
  'toast': {
    dev: 'mobile', prep: `S.screen='home';render();`, alvo: '#toast', pad: 30, dur: 300,
    gatilho: `toast('Adicionado à Minha lista');`, ler: ['#toast', ['opacity', 'transform']],
  },
  'chave-tg': {
    dev: 'tv', prep: `S.screen='settings';S.setTab='Player';render();`, alvo: '.tg', pad: 10, dur: 200,
    gatilho: `document.querySelector('.tg').classList.toggle('on');`, ler: ['.tg', ['background-color']],
  },
  'dica-menu': {
    dev: 'tv', prep: `S.screen='home';render();`, alvo: '.rail', pad: 0, largura: 260, dur: 150,
    gatilho: `document.querySelectorAll('.rail button')[2].focus({preventScroll:true});`, ler: ['.rail button:nth-of-type(3) .tip', ['opacity']],
  },
  'gaveta-tv': {
    dev: 'tv', prep: PLAYER, alvo: '.app', dur: 300,
    gatilho: `const d=document.querySelector('#drawer');d.innerHTML=drawerHTML('speed');d.classList.add('open');`, ler: ['#drawer', ['transform']],
  },
  'gaveta-celular': {
    dev: 'mobile', prep: PLAYER, alvo: '.app', dur: 300,
    gatilho: `const d=document.querySelector('#drawer');d.innerHTML=drawerHTML('speed');d.classList.add('open');`, ler: ['#drawer', ['transform']],
  },
  'osd': { dev: 'tv', prep: PLAYER, alvo: '.app', dur: 350, gatilho: `document.querySelector('#player').classList.add('hide');`, ler: ['.player .osd', ['opacity']] },
  'pular-abertura': {
    dev: 'tv', prep: PLAYER, alvo: '.app', dur: 300,
    gatilho: `const b=document.createElement('button');b.className='p-skip';b.textContent='Pular abertura';document.querySelector('#player').appendChild(b);`,
    filtro: ['din'], ler: ['.p-skip', ['opacity', 'transform']],
  },
  'ripple-10s': {
    dev: 'tv', prep: PLAYER, alvo: '.app', dur: 300,
    gatilho: `const r=document.createElement('div');r.className='p-rip r';r.innerHTML='<b>+10 s</b>';document.querySelector('#player').appendChild(r);`,
    filtro: ['pop'], ler: ['.p-rip', ['opacity', 'transform']],
  },
  'giro-carregando': {
    dev: 'tv', prep: PLAYER, alvo: '.p-load i', pad: 12, dur: 900,
    gatilho: `document.querySelector('#pload').innerHTML='<div class="p-load"><i></i><b>Título</b><span>Carregando…</span></div>';`,
    filtro: ['spin'], ler: ['.p-load i', ['transform']],
  },
  'wipe-contagem': {
    dev: 'tv', prep: PLAYER, alvo: '.btn.wipe', pad: 10, dur: 10000,
    gatilho: `const b=document.createElement('button');b.className='btn pri wipe';b.style.cssText='--cd:10s;position:absolute;left:400px;top:300px;overflow:hidden';b.innerHTML='<span>Próximo em <em>10</em></span>';document.querySelector('#player').appendChild(b);`,
    filtro: ['wipe'], ler: null,
  },
  'destaque-tv': {
    dev: 'tv', prep: `S.screen='home';render();`, alvo: '.hero', pad: 0, dur: 500,
    gatilho: `const bd=document.querySelector('#herobd'),tx=document.querySelector('#herotxt');bd.style.transition=tx.style.transition='opacity .5s';bd.getBoundingClientRect();bd.style.opacity=tx.style.opacity=0;`,
    ler: ['#herobd', ['opacity']],
  },
};

const pedidos = process.argv.slice(2);
const nomes = pedidos.length ? pedidos : Object.keys(ITENS);

const navegador = await chromium.launch({ executablePath: chrome });
const pagina = await navegador.newPage({ viewport: { width: 1800, height: 1200 } });
await pagina.goto(pathToFileURL(html).href);
await pagina.waitForTimeout(400);

for (const nome of nomes) {
  const it = ITENS[nome];
  if (!it) { console.log('item desconhecido:', nome); continue; }
  const pasta = path.join(saida, nome);
  fs.rmSync(pasta, { recursive: true, force: true });
  fs.mkdirSync(pasta, { recursive: true });

  await pagina.evaluate(({ dev }) => {
    if (S.device !== dev) document.querySelector(`#devSeg button[data-dev="${dev}"]`).click();
  }, it);
  await pagina.evaluate(({ prep }) => { clearT(); eval(prep); }, it);
  await pagina.waitForTimeout(250);
  // Tamanho real (sem a escala da moldura) e tudo parado, inclusive os timers.
  await pagina.evaluate(({ gatilho, filtro }) => {
    document.querySelectorAll('.dev-scaler').forEach(e => { e.style.transform = 'none'; });
    clearT();
    document.getAnimations().forEach(a => { if (!filtro || !filtro.includes(a.animationName)) { a.pause(); a.currentTime = 0; } });
    if (document.activeElement && document.activeElement !== document.body) document.activeElement.blur();
    if (gatilho) eval(gatilho);
  }, it);
  await pagina.waitForTimeout(30);

  const valores = [];
  for (let k = 0; k <= 10; k++) {
    const ms = Math.round(it.dur * k / 10);
    const v = await pagina.evaluate(({ ms, filtro, ler, gatilho }) => {
      const an = document.getAnimations().filter(a => {
        if (filtro) return filtro.includes(a.animationName);
        return gatilho ? a instanceof CSSTransition : false;
      });
      an.forEach(a => { a.pause(); a.currentTime = Math.min(ms, (a.effect.getTiming().duration ?? ms) * 1 || ms); });
      if (!ler) return { n: an.length };
      const el = document.querySelector(ler[0]);
      if (!el) return { n: an.length, erro: 'sem ' + ler[0] };
      const cs = getComputedStyle(el);
      const o = { n: an.length };
      for (const p of ler[1]) o[p] = cs.getPropertyValue(p);
      return o;
    }, { ms, filtro: it.filtro ?? null, ler: it.ler, gatilho: it.gatilho ?? null });
    valores.push({ k, ms, ...v });
    const caixa = await pagina.evaluate(({ alvo, pad, largura }) => {
      const r = document.querySelector(alvo).getBoundingClientRect();
      const p = pad ?? 0;
      return { x: Math.max(0, r.x - p), y: Math.max(0, r.y - p), width: (largura ?? r.width) + 2 * p, height: r.height + 2 * p };
    }, it);
    await pagina.screenshot({ path: path.join(pasta, String(k).padStart(2, '0') + '.png'), clip: caixa });
  }
  fs.writeFileSync(path.join(pasta, 'valores.json'), JSON.stringify({ item: nome, dur: it.dur, valores }, null, 1));
  console.log(nome, 'ok', valores[0].n, 'animações');
}
await navegador.close();
