#!/usr/bin/env node
/*
 * End-to-end test of the exported web build in real Chromium (Playwright).
 *
 *   export NODE_PATH="$HOME/Documents/tools/webtest/node_modules"
 *   /opt/homebrew/bin/node tools/webtest/web_test.js
 *
 * (Node >= 18 with Playwright and its Chromium build; override the browser
 * executable with CHROME_PATH if yours lives elsewhere.)
 *
 * Serves builds/web on a local port, then drives the game like a player:
 *   - iPhone 13 profile (390x844 @3x, touch): boot, CSS mobile guards, drag
 *     without scroll/zoom, Play, visibility-change auto pause, tap outside the
 *     pause card, Resume, hold/release jump, overcharged jump -> game over,
 *     Play again
 *   - Pixel 5 profile (393x851 @2.75x, touch): the same mobile flow
 *   - Desktop (1280x800, mouse + keyboard): click Play, Space hold/release
 *     jump, HUD pause button, Resume, second jump, resize to 900x1200
 *
 * Screenshots are written to tests/screenshots/web_*.png and the report to
 * tests/reports/web_test_report.txt. Because software WebGL frames are slow,
 * checks assert persistent outcomes (visible screen/score-region change,
 * continued play, modal/card presence) instead of exact mid-flight frames.
 * The browser is launched muted; audio output is therefore not verified here.
 *
 * Screenshots are written to tests/screenshots/web_*.png and a report to
 * tests/reports/web_test_report.txt. The build's console is checked for
 * errors; the process exits non-zero if any check fails.
 */
const fs = require('fs');
const http = require('http');
const path = require('path');
const zlib = require('zlib');
const playwright = require('playwright');
const ENGINE = process.env.WEB_TEST_ENGINE || 'chromium';
if (!['chromium', 'firefox', 'webkit'].includes(ENGINE)) throw new Error('Invalid WEB_TEST_ENGINE');

const ROOT = path.resolve(__dirname, '..', '..');
const WEB_DIR = path.resolve(process.env.WEB_OUTPUT_DIR || path.join(ROOT, 'builds', 'web'));
const SHOT_DIR = process.env.WEB_TEST_ARTIFACT_DIR || path.join(ROOT, 'tests', 'screenshots');
const REPORT = path.join(process.env.WEB_TEST_ARTIFACT_DIR || path.join(ROOT, 'tests', 'reports'), ENGINE === 'chromium' ? 'web_test_report.txt' : `web_test_report_${ENGINE}.txt`);
const CHROME = process.env.CHROME_PATH || undefined;

const MIME = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'application/javascript',
  '.wasm': 'application/wasm',
  '.pck': 'application/octet-stream',
  '.png': 'image/png',
  '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon',
  '.json': 'application/json',
  '.css': 'text/css',
};

const log = [];
let failures = 0;
let checks = 0;
function check(name, cond, detail = '') {
  checks++;
  const line = `${cond ? 'PASS' : 'FAIL'}  ${name} ${detail}`;
  if (!cond) failures++;
  log.push(line);
  console.log(line);
}
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

function startServer() {
  return new Promise((resolve) => {
    const compressed = new Map();
    for (const name of ['index.js', 'index.wasm', 'index.pck']) {
      const source = fs.readFileSync(path.join(WEB_DIR, name));
      compressed.set(name, zlib.gzipSync(source));
    }
    const server = http.createServer((req, res) => {
      let rel = decodeURIComponent(req.url.split('?')[0]);
      if (rel === '/') rel = '/index.html';
      const file = path.join(WEB_DIR, rel);
      if (!file.startsWith(WEB_DIR + path.sep) || !fs.existsSync(file) || fs.statSync(file).isDirectory()) {
        res.writeHead(404); res.end('not found'); return;
      }
      const payload = compressed.get(rel.slice(1));
      const canGzip = /(?:^|,)\s*gzip\s*(?:,|$)/i.test(req.headers['accept-encoding'] || '');
      res.writeHead(200, {
        'Content-Type': MIME[path.extname(file)] || 'application/octet-stream',
        'Cache-Control': 'no-store',
        ...(payload ? { Vary: 'Accept-Encoding' } : {}),
        ...(payload && canGzip ? { 'Content-Encoding': 'gzip', 'Content-Length': payload.length } : {}),
      });
      if (payload && canGzip) res.end(payload);
      else fs.createReadStream(file).pipe(res);
    });
    server.listen(0, '127.0.0.1', () => resolve({ server, port: server.address().port }));
  });
}

async function shot(page, name) {
  const file = path.join(SHOT_DIR, (ENGINE === 'chromium' ? name : name + '_' + ENGINE) + '.png');
  await page.screenshot({ path: file });
  log.push(`screenshot ${name}.png`);
}

/** Wait until the Godot loader overlay has been removed and the menu is up. */
async function waitForBoot(page, timeout = 90000) {
  await page.waitForFunction(() => !document.getElementById('status'), null, { timeout, polling: 100 });
  await sleep(1800); // menu fade-in (0.55 s) + camera settle
}

/**
 * Design canvas -> CSS pixel mapping for Godot's "canvas_items / expand" stretch.
 * In expand mode the design canvas itself grows to cw x ch (= viewport / s), so
 * a design-space point (dx, dy) maps to CSS (dx * s, dy * s).
 */
function designToCss(vw, vh, dx, dy) {
  const s = Math.min(vw / 720, vh / 1280);
  return { x: dx * s, y: dy * s, s, cw: vw / s, ch: vh / s };
}

/**
 * Locate the amber (primary) pill button in the screenshot, in CSS pixels.
 *
 * Primary buttons are ~404 design px wide solid amber pills; nothing else on
 * screen (sun glow, lit windows, HUD) forms a contiguous amber run that wide
 * (measured max ~200 design px), so the longest amber run in the middle band
 * of the screen uniquely identifies the button. The button centre is the
 * middle of the run horizontally and the middle of the amber band vertically
 * (text glyphs inside the pill create holes, so rows are counted not scanned).
 */
async function findPrimaryButton(page) {
  const buf = await page.screenshot();
  const dataUrl = 'data:image/png;base64,' + buf.toString('base64');
  return await page.evaluate(async ({ dataUrl }) => {
    const img = new Image(); img.src = dataUrl; await img.decode();
    const c = document.createElement('canvas'); c.width = img.width; c.height = img.height;
    const g = c.getContext('2d'); g.drawImage(img, 0, 0);
    const d = g.getImageData(0, 0, img.width, img.height).data;
    const W = img.width, H = img.height;
    const dpr = W / window.innerWidth;
    const s = Math.min(window.innerWidth / 720, window.innerHeight / 1280);
    const minRun = 280 * s * dpr;
    const isAmber = (i) => {
      const r = d[i], gg = d[i + 1], b = d[i + 2];
      return r > 225 && gg > 160 && gg < 238 && b > 80 && b < 180 && r - b > 65;
    };
    const y0 = Math.floor(0.25 * H), y1 = Math.floor(0.92 * H);
    let best = null;
    for (let y = y0; y < y1; y++) {
      let start = -1;
      for (let x = 0; x <= W; x++) {
        const on = x < W && isAmber((y * W + x) * 4);
        if (on && start < 0) start = x;
        else if (!on && start >= 0) {
          if (!best || (x - start) > best.len) best = { y, start, end: x, len: x - start };
          start = -1;
        }
      }
    }
    if (!best || best.len < minRun) return null;
    // Vertical band around the best row: rows where amber covers the run span.
    const xa = best.start, xb = best.end;
    const rowOk = (y) => {
      let n = 0;
      for (let x = xa; x < xb; x++) if (isAmber((y * W + x) * 4)) n++;
      return n >= (xb - xa) * 0.45;
    };
    let top = best.y, bottom = best.y;
    while (top > y0 && rowOk(top - 1)) top--;
    while (bottom < y1 - 1 && rowOk(bottom + 1)) bottom++;
    // Refine horizontal centre with amber pixel centroid on solid rows.
    let sumX = 0, n = 0;
    for (let y = top; y <= bottom; y++) {
      for (let x = 0; x < W; x++) {
        if (isAmber((y * W + x) * 4) && x >= Math.max(0, xa - 12) && x <= Math.min(W - 1, xb + 12)) { sumX += x; n++; }
      }
    }
    if (n === 0) return null;
    return {
      x: (sumX / n) / dpr,
      y: ((top + bottom) / 2) / dpr,
      h: Math.round((bottom - top + 1) / dpr),
      w: Math.round(best.len / dpr),
      dpr,
    };
  }, { dataUrl });
}

/**
 * Compare only the HUD score numeral region (design 30..330 x 60..185, top-left)
 * between two screenshots. Used to prove a jump scored without depending on
 * when a slow software-rendered screenshot was captured.
 */
async function scoreRegionDiff(page, a, b) {
  return await page.evaluate(async ({ a, b }) => {
    const load = async (b64) => {
      const img = new Image(); img.src = 'data:image/png;base64,' + b64; await img.decode();
      const c = document.createElement('canvas'); c.width = img.width; c.height = img.height;
      const g = c.getContext('2d'); g.drawImage(img, 0, 0); return { g, img };
    };
    const A = await load(a), B = await load(b);
    const dpr = A.img.width / window.innerWidth;
    const s = Math.min(window.innerWidth / 720, window.innerHeight / 1280);
    const x0 = 30 * s * dpr, x1 = 330 * s * dpr, y0 = 60 * s * dpr, y1 = 185 * s * dpr;
    const crop = (o) => o.g.getImageData(Math.floor(x0), Math.floor(y0), Math.floor(x1 - x0), Math.floor(y1 - y0)).data;
    const da = crop(A), db = crop(B);
    let diff = 0;
    for (let i = 0; i < da.length; i += 4) {
      if (Math.abs(da[i] - db[i]) + Math.abs(da[i + 1] - db[i + 1]) + Math.abs(da[i + 2] - db[i + 2]) > 60) diff++;
    }
    return diff / (da.length / 4);
  }, { a: a.toString('base64'), b: b.toString('base64') });
}

/** Collect console errors and page errors for a page. */
function watch(page, bag) {
  page.on('console', (m) => {
    if (m.type() === 'error') bag.errors.push(m.text());
  });
  page.on('pageerror', (e) => bag.errors.push('pageerror: ' + e.message));
  page.on('response', (response) => {
    if (!response.url().endsWith('/index.wasm')) return;
    const headers = response.headers();
    log.push(`WASM HTTP ${response.status()} ${headers['content-encoding'] || 'identity'} ${headers['content-length'] || 'unknown'} bytes`);
  });
  page.on('requestfailed', (r) => {
    if (!r.url().endsWith('favicon.ico')) bag.failed.push(r.url() + ' ' + (r.failure() && r.failure().errorText));
  });
}

/** Compare two screenshots (downscaled to 160x284) to prove the render changed. */
async function diffRatio(page, a, b) {
  return await page.evaluate(async ({ ba, bb }) => {
    const load = async (b64) => {
      const img = new Image(); img.src = 'data:image/png;base64,' + b64; await img.decode();
      const c = document.createElement('canvas'); c.width = 160; c.height = 284;
      const g = c.getContext('2d'); g.drawImage(img, 0, 0, 160, 284);
      return g.getImageData(0, 0, 160, 284).data;
    };
    const da = await load(ba), db = await load(bb);
    let diff = 0;
    for (let i = 0; i < da.length; i += 4) {
      if (Math.abs(da[i] - db[i]) + Math.abs(da[i + 1] - db[i + 1]) + Math.abs(da[i + 2] - db[i + 2]) > 40) diff++;
    }
    return diff / (da.length / 4);
  }, { ba: a.toString('base64'), bb: b.toString('base64') });
}

// ---------------------------------------------------------------------------
async function runMobile(browser, baseUrl, profile, prefix) {
  const bag = { errors: [], failed: [] };
  const ctx = await browser.newContext({ ...profile });
  const page = await ctx.newPage();
  watch(page, bag);
  // Delay the wasm once so the branded loader is visible for a screenshot.
  let delayed = false;
  await page.route('**/index.wasm', async (route) => {
    if (!delayed) { delayed = true; await sleep(1600); }
    await route.continue();
  });
  await page.goto(baseUrl, { waitUntil: 'commit' });
  await sleep(700);
  await shot(page, prefix + '_00_loading');
  await waitForBoot(page);
  const vp = page.viewportSize();
  const css = designToCss(vp.width, vp.height, 0, 0);
  log.push(`[${profile.label}] viewport ${vp.width}x${vp.height} scale=${css.s.toFixed(3)} design=${css.cw.toFixed(0)}x${css.ch.toFixed(0)}`);

  // Touch/mouse guards from CSS.
  const guards = await page.evaluate(() => {
    const b = getComputedStyle(document.body);
    const c = getComputedStyle(document.getElementById('canvas'));
    const meta = document.querySelector('meta[name=viewport]').content;
    return { touchAction: b.touchAction, canvasTouch: c.touchAction, overscroll: b.overscrollBehavior, userSelect: b.userSelect, meta };
  });
  check(`${prefix}: css_touch_action_none`, guards.touchAction === 'none' && guards.canvasTouch === 'none', JSON.stringify(guards.touchAction));
  check(`${prefix}: css_overscroll_and_select_blocked`, guards.overscroll.includes('none') && guards.userSelect === 'none');
  check(`${prefix}: viewport_meta_cover_no_zoom`, guards.meta.includes('viewport-fit=cover') && guards.meta.includes('user-scalable=no'));

  const menuShot = await page.screenshot();
  await shot(page, prefix + '_01_menu');

  // A touch drag must not scroll or zoom the page.
  const cdp = await ctx.newCDPSession(page);
  await cdp.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x: vp.width * 0.5, y: vp.height * 0.35, id: 1 }] });
  for (let i = 1; i <= 6; i++) {
    await cdp.send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: [{ x: vp.width * 0.5, y: vp.height * (0.35 + i * 0.05), id: 1 }] });
    await sleep(16);
  }
  await cdp.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
  await sleep(250);
  const scrolled = await page.evaluate(() => ({ y: window.scrollY, x: window.scrollX, scale: window.visualViewport ? window.visualViewport.scale : 1 }));
  check(`${prefix}: drag_does_not_scroll_or_zoom`, scrolled.y === 0 && scrolled.x === 0 && Math.abs(scrolled.scale - 1) < 0.001, JSON.stringify(scrolled));

  // Classic retains the fixed route used by this precision-jump suite.
  // Match MainMenu._layout: bottom settings, bonus row, then Classic.
  const classicY = css.ch - Math.max(24, Math.max(36, css.ch * 0.04) - 12) - 341;
  const play = designToCss(vp.width, vp.height, css.cw / 2, classicY);
  await page.touchscreen.tap(play.x, play.y);
  await sleep(1700);
  const startShot = await page.screenshot();
  await shot(page, prefix + '_02_gameplay');
  const startDiff = await diffRatio(page, menuShot, startShot);
  check(`${prefix}: tap_play_enters_gameplay`, startDiff > 0.2, `diff=${(startDiff * 100).toFixed(1)}%`);
  check(`${prefix}: no_modal_in_gameplay`, (await findPrimaryButton(page)) === null);

  // Visibility change (tab/app switch) must auto-pause the running game.
  await page.evaluate(() => {
    Object.defineProperty(document, 'hidden', { value: true, configurable: true });
    document.dispatchEvent(new Event('visibilitychange'));
  });
  await sleep(900);
  const pausedShot = await page.screenshot();
  await shot(page, prefix + '_03_auto_paused');
  const pauseDiff = await diffRatio(page, startShot, pausedShot);
  check(`${prefix}: visibility_hidden_pauses`, pauseDiff > 0.1, `diff=${(pauseDiff * 100).toFixed(1)}%`);
  await page.evaluate(() => {
    Object.defineProperty(document, 'hidden', { value: false, configurable: true });
    document.dispatchEvent(new Event('visibilitychange'));
  });
  const resume = await findPrimaryButton(page);
  check(`${prefix}: pause_card_has_resume_button`, !!resume, JSON.stringify(resume));
  check(`${prefix}: tap_outside_pause_card_does_nothing`, await (async () => {
    // A tap on the dimmed field (bottom-left, clear of the card on any aspect)
    // must neither resume nor start a charge.
    const p = designToCss(vp.width, vp.height, 26, css.ch - 60);
    await page.touchscreen.tap(p.x, p.y);
    await sleep(500);
    const s = await page.screenshot();
    return (await diffRatio(page, pausedShot, s)) < 0.02;
  })());
  if (resume) {
    await page.touchscreen.tap(resume.x, resume.y);
    await sleep(900);
    const resumedShot = await page.screenshot();
    await shot(page, prefix + '_04_resumed');
    check(`${prefix}: tap_resume_returns_to_game`, (await diffRatio(page, pausedShot, resumedShot)) > 0.1 && (await findPrimaryButton(page)) === null);
  }

  // Jump 1: a single uninterrupted touch hold. (No screenshots during the hold:
  // capture latency would change the charge. We also do not screenshot
  // mid-flight: software WebGL captures can take longer than the 0.5 s flight,
  // so we verify the persistent outcome: the run continues without a modal,
  // the score numeral changed and the scene differs from the start.)
  const field = designToCss(vp.width, vp.height, 360, 900);
  const holdMs = 970;
  await sleep(400);
  await cdp.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x: field.x, y: field.y, id: 1, radiusX: 12, radiusY: 12, force: 1 }] });
  await sleep(holdMs);
  await cdp.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
  await sleep(2300);
  const afterJumpShot = await page.screenshot();
  await shot(page, prefix + '_05_after_jump1');
  const modalAfterJump = await findPrimaryButton(page);
  const topChange = await scoreRegionDiff(page, startShot, afterJumpShot);
  check(`${prefix}: hold_release_lands_and_keeps_playing`, modalAfterJump === null && (await diffRatio(page, startShot, afterJumpShot)) > 0.08, JSON.stringify(modalAfterJump));
  check(`${prefix}: score_region_changed_after_jump`, topChange > 0.02, `diff=${(topChange * 100).toFixed(1)}%`);

  // Jump 2: capture the crouch, then deliberately hold past maximum charge.
  // Do not make the failure depend on screenshot latency.
  await cdp.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x: field.x, y: field.y, id: 1, radiusX: 12, radiusY: 12, force: 1 }] });
  await sleep(430);
  await shot(page, prefix + '_06_charging');
  await sleep(1200);
  await cdp.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
  await sleep(4200);
  const overShot = await page.screenshot();
  await shot(page, prefix + '_07_game_over');
  const playAgain = await findPrimaryButton(page);
  check(`${prefix}: overcharged_jump_ends_in_game_over`, !!playAgain, JSON.stringify(playAgain));

  // Play again from the game over card.
  if (playAgain) {
    await page.touchscreen.tap(playAgain.x, playAgain.y);
    await sleep(1800);
    const againShot = await page.screenshot();
    await shot(page, prefix + '_08_play_again');
    check(`${prefix}: tap_play_again_restarts`, (await diffRatio(page, overShot, againShot)) > 0.15 && (await findPrimaryButton(page)) === null);
  }

  check(`${prefix}: no_console_errors`, bag.errors.length === 0, bag.errors.slice(0, 3).join(' | '));
  check(`${prefix}: no_failed_requests`, bag.failed.length === 0, bag.failed.slice(0, 3).join(' | '));
  await ctx.close();
}

async function runDesktop(browser, baseUrl) {
  const bag = { errors: [], failed: [] };
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 800 }, deviceScaleFactor: 1 });
  const page = await ctx.newPage();
  watch(page, bag);
  await page.goto(baseUrl, { waitUntil: 'commit' });
  await waitForBoot(page);
  const vp = page.viewportSize();
  const css = designToCss(vp.width, vp.height, 0, 0);
  log.push(`[desktop] viewport ${vp.width}x${vp.height} scale=${css.s.toFixed(3)} design=${css.cw.toFixed(0)}x${css.ch.toFixed(0)}`);
  const menuShot = await page.screenshot();
  await shot(page, 'web_desktop_01_menu');

  // Classic, not the seeded Endless button or locked Bonus route.
  const classicY = css.ch - Math.max(24, Math.max(36, css.ch * 0.04) - 12) - 341;
  const play = designToCss(vp.width, vp.height, css.cw / 2, classicY);
  await page.mouse.click(play.x, play.y);
  await sleep(1700);
  const startShot = await page.screenshot();
  await shot(page, 'web_desktop_02_gameplay');
  check('desktop: click_play_enters_gameplay', (await diffRatio(page, menuShot, startShot)) > 0.15);
  check('desktop: no_modal_in_gameplay', (await findPrimaryButton(page)) === null);

  // Space hold/release for a precision jump. As on mobile, judge the persistent
  // outcome: software-rendered screenshots can lag behind the game frames.
  const field = designToCss(vp.width, vp.height, css.cw / 2, 900);
  await page.mouse.move(field.x, field.y);
  await page.keyboard.down('Space');
  await sleep(970);
  await page.keyboard.up('Space');
  await sleep(2300);
  const afterJumpShot = await page.screenshot();
  await shot(page, 'web_desktop_03_after_space_jump');
  const spaceTopChange = await scoreRegionDiff(page, startShot, afterJumpShot);
  check('desktop: space_hold_release_jumps_and_keeps_playing', (await diffRatio(page, startShot, afterJumpShot)) > 0.08 && (await findPrimaryButton(page)) === null);
  check('desktop: score_region_changed_after_space_jump', spaceTopChange > 0.02, `diff=${(spaceTopChange * 100).toFixed(1)}%`);

  // Pause button in the HUD (top-right): design x = cw - 38 - 33, y = safe_top - 6 + 33.
  const safeTop = Math.max(52, css.ch * 0.055);
  const pause = designToCss(vp.width, vp.height, css.cw - 38 - 33, safeTop - 6 + 33);
  const beforePause = await page.screenshot();
  await page.mouse.click(pause.x, pause.y);
  await sleep(800);
  const pausedShot = await page.screenshot();
  await shot(page, 'web_desktop_04_pause');
  const pauseDiff = await diffRatio(page, beforePause, pausedShot);
  const resume = await findPrimaryButton(page);
  check('desktop: hud_pause_button_opens_pause', pauseDiff > 0.08 && !!resume, `diff=${(pauseDiff * 100).toFixed(1)}% btn=${JSON.stringify(resume)}`);
  if (resume) {
    await page.mouse.click(resume.x, resume.y);
    await sleep(900);
    const resumed = await page.screenshot();
    await shot(page, 'web_desktop_05_resumed');
    check('desktop: click_resume_returns_to_game', (await diffRatio(page, pausedShot, resumed)) > 0.08 && (await findPrimaryButton(page)) === null);
  }

  // A second Space hold for the charging screenshot (screenshot latency is fine
  // here: this jump may overcharge and fail, which is allowed).
  await page.mouse.move(field.x, field.y);
  await page.keyboard.down('Space');
  await sleep(450);
  await shot(page, 'web_desktop_06_charging_space');
  await page.keyboard.up('Space');
  await sleep(4200);
  await shot(page, 'web_desktop_07_after_second_jump');

  // Resize to a tall window: layout must adapt without errors.
  await page.setViewportSize({ width: 900, height: 1200 });
  await sleep(1200);
  await shot(page, 'web_desktop_08_resized_900x1200');
  check('desktop: no_console_errors', bag.errors.length === 0, bag.errors.slice(0, 3).join(' | '));
  check('desktop: no_failed_requests', bag.failed.length === 0, bag.failed.slice(0, 3).join(' | '));
  await ctx.close();
}

(async () => {
  fs.mkdirSync(SHOT_DIR, { recursive: true });
  fs.mkdirSync(path.dirname(REPORT), { recursive: true });
  const { server, port } = await startServer();
  log.push(`engine=${ENGINE}; web_dir=${WEB_DIR}; server negotiates gzip for JS, WASM and PCK`);
  const baseUrl = `http://127.0.0.1:${port}/`;
  let browser;
  try {
    browser = await playwright[ENGINE].launch({
      executablePath: ENGINE === 'chromium' ? CHROME : undefined,
      headless: true,
      args: ENGINE === 'chromium' ? ['--use-fake-ui-for-media-stream', '--autoplay-policy=user-gesture-required', '--mute-audio', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] : [],
    });
    const iphone = {
      label: 'iPhone 13', viewport: { width: 390, height: 844 }, deviceScaleFactor: Number(process.env.WEB_TEST_DPR) || 3,
      isMobile: true, hasTouch: true,
      userAgent: 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1',
    };
    const pixel = {
      label: 'Pixel 5', viewport: { width: 393, height: 851 }, deviceScaleFactor: Number(process.env.WEB_TEST_DPR) || 2.75,
      isMobile: true, hasTouch: true,
      userAgent: 'Mozilla/5.0 (Linux; Android 14; Pixel 5) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Mobile Safari/537.36',
    };
    if (ENGINE === 'chromium' && !process.env.WEB_TEST_DESKTOP_ONLY) {
      await runMobile(browser, baseUrl, iphone, 'web_iphone');
      await runMobile(browser, baseUrl, pixel, 'web_android');
    }
    await runDesktop(browser, baseUrl);
  } catch (e) {
    failures++;
    log.push('FATAL  ' + (e && e.stack ? e.stack : String(e)));
  } finally {
    if (browser) await browser.close();
    server.close();
  }
  log.push('');
  log.push(`${checks} checks, ${failures} failed`);
  fs.writeFileSync(REPORT, log.join('\n') + '\n');
  console.log(log.filter(line => !/^(PASS|FAIL)  /.test(line)).join('\n'));
  process.exit(failures > 0 ? 1 : 0);
})();
