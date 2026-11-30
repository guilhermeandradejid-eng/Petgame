// Teste da exportação web no Chromium do Playwright: node teste_web.js <perfil: iphone|iphone_l|pc> <acoes.json> <prefixo>
// ações: ["espera", ms] ["foto", nome] ["toque", x, y] ["segura", [[x,y],...], ms] ["arrasta", x0,y0,x1,y1,ms, [[x,y] dedos extra]]
//        ["tecla", tecla, ms] ["clique", x, y] ["espera_sel", seletor, estado, ms]
const { chromium } = require('playwright');
const fs = require('fs');
const [perfil, acoesArq, pref] = process.argv.slice(2);
const OUT = (process.env.CAPTURAS || require('path').join(__dirname, '../../demo_web_capturas')) + '/';
(async () => {
  const browser = await chromium.launch({ headless: true, args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--autoplay-policy=no-user-gesture-required'] });
  // perfis: iphone (em pé, 390x844), iphone_l (deitado, 844x390), pc (1280x720)
  const UA_IOS = 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1';
  const ctxOpts = perfil.startsWith('iphone')
    ? { viewport: perfil === 'iphone_l' ? { width: 844, height: 390 } : { width: 390, height: 844 }, deviceScaleFactor: 1, isMobile: true, hasTouch: true, userAgent: UA_IOS }
    : { viewport: { width: 1280, height: 720 } };
  const ctx = await browser.newContext(ctxOpts);
  const page = await ctx.newPage();
  const log = [];
  const t0 = Date.now();
  const st = () => ((Date.now() - t0) / 1000).toFixed(1) + 's';
  page.on('console', (m) => log.push(`[${st()}] ${m.type()}: ${m.text()}`));
  page.on('pageerror', (e) => log.push(`[${st()}] PAGEERROR: ${e.message}`));
  page.on('requestfailed', (r) => log.push(`[${st()}] REQFAIL: ${r.url()} ${r.failure() && r.failure().errorText}`));
  const cdp = await ctx.newCDPSession(page);
  const toque = async (tipo, pts) => cdp.send('Input.dispatchTouchEvent', { type: tipo, touchPoints: pts.map((p, i) => ({ x: p[0], y: p[1], id: i })) });
  await page.goto('http://127.0.0.1:8765/index.html' + (perfil === 'iphone' ? '' : ''), { waitUntil: 'domcontentloaded' });
  const acoes = JSON.parse(fs.readFileSync(acoesArq, 'utf8'));
  for (const a of acoes) {
    const [op, ...r] = a;
    log.push(`[${st()}] >> ${JSON.stringify(a)}`);
    try {
      if (op === 'espera') await page.waitForTimeout(r[0]);
      else if (op === 'espera_sel') await page.waitForSelector(r[0], { state: r[1], timeout: r[2] });
      else if (op === 'foto') await page.screenshot({ path: OUT + pref + '_' + r[0] + '.png', timeout: 240000 });
      else if (op === 'toque_btn') await page.tap(r[0]);
      else if (op === 'clique_btn') await page.click(r[0]);
      else if (op === 'toque') { await toque('touchStart', [[r[0], r[1]]]); await page.waitForTimeout(r[2] || 120); await toque('touchEnd', []); }
      else if (op === 'segura') { await toque('touchStart', r[0]); await page.waitForTimeout(r[1]); await toque('touchEnd', []); }
      else if (op === 'arrasta') {
        const [x0, y0, x1, y1, ms, extra] = r;
        await toque('touchStart', [[x0, y0]]);
        for (let i = 1; i <= 6; i++) { await toque('touchMove', [[x0 + (x1 - x0) * i / 6, y0 + (y1 - y0) * i / 6]]); await page.waitForTimeout(60); }
        if (extra) { for (const e of extra) { await toque('touchMove', [[x1, y1], e]); await page.waitForTimeout(200); await toque('touchMove', [[x1, y1]]); await page.waitForTimeout(250); } }
        await page.waitForTimeout(ms); await toque('touchEnd', []);
      }
      else if (op === 'tecla') { await page.keyboard.down(r[0]); await page.waitForTimeout(r[1] || 100); await page.keyboard.up(r[0]); }
      else if (op === 'clique') await page.mouse.click(r[0], r[1]);
      else if (op === 'fps') { const v = await page.evaluate(() => new Promise((res) => { let n = 0; const t = performance.now(); const f = () => { n++; if (performance.now() - t < 3000) requestAnimationFrame(f); else res(n / 3); }; requestAnimationFrame(f); })); log.push(`[${st()}] rAF fps ~ ${v.toFixed(1)}`); }
    } catch (e) { log.push(`[${st()}] FALHOU ${op}: ${e.message}`); }
  }
  fs.writeFileSync(OUT + pref + '_console.log', log.join('\n'));
  console.log(log.filter((l) => /error|PAGEERROR|REQFAIL|FALHOU|fps|warn/i.test(l)).slice(0, 60).join('\n'));
  await browser.close();
})();
