#!/usr/bin/env node
/*
 * End-to-end test of the exported web build (Playwright).
 *
 *   export NODE_PATH="$HOME/Documents/tools/webtest/node_modules"
 *   node tools/webtest/web_test.js
 *
 * (Node >= 18 with Playwright and its Chromium build; override the browser
 * executable with CHROME_PATH if yours lives elsewhere. WEB_TEST_ENGINE=webkit
 * or firefox runs the desktop flow in that Playwright engine, if installed.)
 *
 * What runs where. The "iPhone 13" and "Pixel 5" profiles are Chromium device
 * EMULATION: viewport, device pixel ratio, touch and user agent of the phone,
 * rendered by Chromium (here with SwiftShader software WebGL). They are not
 * Safari, not WebKit and not a phone; iOS Safari and real devices are still
 * open and are listed as such in the report.
 *
 * The page is opened with ?e2e=1, which makes the build publish a read-only
 * snapshot of its state to window.krovoviE2E every frame (scripts/systems/
 * e2e_probe.gd; absent without the parameter). Checks wait on that state
 * (screen, game state, charge, landings, run end) instead of pixel diffs and
 * fixed sleeps. Waits are budgeted in game time (the probe's process clock),
 * so a slow software renderer gets the same number of game seconds as a fast
 * one, never a longer timeout. Every action is real browser input: CDP touch
 * events, Playwright mouse clicks and keyboard events.
 *
 * Per profile:
 *   - boot, CSS mobile guards, a drag does not scroll or zoom (mobile)
 *   - real input reaches the game: press starts a charge with the right input
 *     kind, release launches a jump whose hold matches the time between the
 *     page handling the press and the release (within two host frames)
 *   - successful landing (separate test): release when the game's own charge
 *     is inside the landing window the probe publishes, with room for the
 *     frames a release can still add; the landing is a success and the score
 *     goes up
 *   - intentional loss (separate test): hold past the maximum charge, release,
 *     the run ends by a fall and the game over card opens; Play again restarts
 *   - pause: visibility change (mobile) or the HUD button (desktop), a tap
 *     outside the card does nothing, Resume returns to the game
 *   - no console errors, no failed requests
 *
 * A check this host cannot decide (frames too long for the landing window or
 * for a meaningful hold comparison, or a release the browser delivered more
 * than a frame late) is reported as BLOCK with the measured numbers. BLOCK is
 * never a pass.
 *
 * Screenshots go to tests/screenshots/web_*.png and the report to
 * tests/reports/web_test_report.txt (WEB_TEST_ARTIFACT_DIR overrides both).
 * Exit code: 0 all passed, 1 any check failed, 2 none failed but some were
 * blocked. The browser is muted; audio output is not verified here.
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
let blockedChecks = 0;
function check(name, cond, detail = '') {
  checks++;
  const line = `${cond ? 'PASS' : 'FAIL'}  ${name} ${detail}`;
  if (!cond) failures++;
  log.push(line);
  console.log(line);
}
/**
 * A check this host cannot decide, with the measured reason (for example a
 * frame rate so low that one frame of charge is wider than the landing
 * window). It is not a pass: the report counts it separately and the process
 * exits non-zero. Only used where the precondition is measured, never to
 * excuse a failure that the host could have decided.
 */
function blocked(name, reason) {
  checks++;
  blockedChecks++;
  const line = `BLOCK ${name} ${reason}`;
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

/** Wall-clock frame times seen during gameplay, for the profile's report. */
let frameSamples = new Map();

/** Current probe snapshot, or null before the game publishes one. */
async function state(page) {
  const s = await page.evaluate(() => window.krovoviE2E || null);
  if (s && s.screen === 'gameplay' && s.frame_ms > 0) frameSamples.set(s.frame, s.frame_ms);
  return s;
}

/** Log the browser's measured gameplay frame time for this profile. */
function logFrameTimes(label) {
  const v = [...frameSamples.values()].sort((a, b) => a - b);
  frameSamples = new Map();
  if (v.length === 0) return;
  const at = (q) => v[Math.min(v.length - 1, Math.floor(q * v.length))];
  log.push(`[${label}] gameplay frame time in this browser: median ${at(0.5).toFixed(0)} ms (${(1000 / at(0.5)).toFixed(1)} fps), p90 ${at(0.9).toFixed(0)} ms, ${v.length} frames sampled`);
}

/**
 * Wait until pred(state) holds, budgeted in GAME seconds (the probe's process
 * clock). Returns { ok, s, game, ms }. hardMs only stops a hung page.
 */
async function waitState(page, pred, gameSeconds, hardMs = 180000) {
  const t0 = Date.now();
  let first = null;
  let s = null;
  while (Date.now() - t0 < hardMs) {
    s = await state(page);
    if (s) {
      if (first === null) first = s.game_time;
      if (pred(s)) return { ok: true, s, game: s.game_time - first, ms: Date.now() - t0 };
      if (s.game_time - first > gameSeconds) break;
    }
    await sleep(40);
  }
  return { ok: false, s, game: s && first !== null ? s.game_time - first : 0, ms: Date.now() - t0 };
}

/** Wait for a number of game seconds to pass (state-based, no fixed sleep). */
async function passGameTime(page, seconds) {
  const s0 = await state(page);
  return await waitState(page, (s) => s.game_time - s0.game_time >= seconds, seconds + 1);
}

function brief(s) {
  if (!s) return 'state=null';
  return `screen=${s.screen} state=${s.state} jumps=${s.jumps} score=${s.score} charge=${s.charge} window=${JSON.stringify(s.window)} ` +
    `launches=${s.launches} landings=${s.landings} last=${s.last_landing} failure=${s.failure} launch_hold=${s.launch_hold} ` +
    `stall=${s.stall_added} input=${s.input} ended=${s.runs_ended}/${s.last_end} frame_ms=${s.frame_ms} fps=${s.fps}`;
}

/**
 * Times of the real input events on the page clock (ms), recorded in the
 * capture phase before Godot sees them: t = the event's own timestamp (when
 * the browser created it), h = when the page's main thread handled it. h - t
 * is the browser's input delivery delay. Installed in every page.
 */
function recordInputTimes() {
  window.__krovoviInput = { down: [], up: [] };
  const down = (e) => window.__krovoviInput.down.push({ t: e.timeStamp, h: performance.now() });
  const up = (e) => window.__krovoviInput.up.push({ t: e.timeStamp, h: performance.now() });
  window.addEventListener('touchstart', down, true);
  window.addEventListener('mousedown', down, true);
  window.addEventListener('keydown', (e) => { if (e.code === 'Space' && !e.repeat) down(e); }, true);
  window.addEventListener('touchend', up, true);
  window.addEventListener('touchcancel', up, true);
  window.addEventListener('mouseup', up, true);
  window.addEventListener('keyup', (e) => { if (e.code === 'Space') up(e); }, true);
}

async function lastInputTimes(page) {
  return await page.evaluate(() => {
    const r = window.__krovoviInput;
    const none = { t: NaN, h: NaN };
    return { down: r.down[r.down.length - 1] || none, up: r.up[r.up.length - 1] || none };
  });
}

/** Wait until the Godot loader overlay is gone and the menu is up (state). */
async function waitForBoot(page) {
  await page.waitForFunction(() => !document.getElementById('status'), null, { timeout: 120000, polling: 100 });
  const r = await waitState(page, (s) => s.screen === 'menu', 4);
  return r;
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

// ---------------------------------------------------------------------------
// Input drivers: each returns press/release functions for one real input path.
function touchInput(cdp, field) {
  const point = { x: field.x, y: field.y, id: 1, radiusX: 12, radiusY: 12, force: 1 };
  return {
    kind: 'touch',
    down: () => cdp.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [point] }),
    up: () => cdp.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] }),
  };
}

function keyInput(page) {
  return { kind: 'key', down: () => page.keyboard.down('Space'), up: () => page.keyboard.up('Space') };
}

/** CSS pixel centre of a UI target the probe reports (normalized to viewport). */
async function uiPoint(page, key) {
  const s = await state(page);
  const t = s && s.ui && s.ui[key];
  if (!Array.isArray(t) || t.length !== 2) return null;
  const vp = page.viewportSize() || await page.evaluate(() => ({ width: window.innerWidth, height: window.innerHeight }));
  return { x: t[0] * vp.width, y: t[1] * vp.height, s, t };
}

/** Wait for a named UI target and return its CSS pixel centre once settled. */
async function waitUi(page, key, gameSeconds = 4) {
  const r = await waitState(page, (s) => !!(s.ui && s.ui[key]), gameSeconds);
  if (!r.ok) return null;
  // Let the screen transition finish so the button is not still moving.
  await passGameTime(page, 0.45);
  return await uiPoint(page, key);
}

/**
 * From the title screen to Classic: the menu's Journey button opens the
 * chapter screen, where Classic starts the fixed route. The probe reports the
 * real button rectangles, so the test does not guess design coordinates.
 */
async function openClassic(page, tap, prefix) {
  const journey = await waitUi(page, 'journey');
  if (!journey) {
    log.push(`[${prefix}] Journey button not found on the menu`);
    return null;
  }
  await tap(journey.x, journey.y);
  const classic = await waitUi(page, 'classic');
  if (!classic) {
    log.push(`[${prefix}] Classic button not found on the chapter screen`);
    return null;
  }
  await tap(classic.x, classic.y);
  return await waitState(page, (s) => s.screen === 'gameplay' && s.running && s.state === 'IDLE', 4);
}

/** The run is at IDLE on a roof; restarts from the game over card if needed. */
async function ensureIdle(page, tap, prefix) {
  // Wait for a settled state first: a fall or teeter plays its animation
  // before the game over card opens.
  const settled = await waitState(page, (x) => x.screen === 'game_over' || (x.screen === 'gameplay' && x.running && x.state === 'IDLE'), 6);
  const s = settled.s;
  if (s && s.screen === 'game_over') {
    const again = await findPrimaryButton(page);
    if (again) {
      await tap(again.x, again.y);
      await waitState(page, (x) => x.screen === 'gameplay', 4);
    }
  }
  const r = await waitState(page, (x) => x.screen === 'gameplay' && x.running && x.state === 'IDLE', 6);
  if (!r.ok) log.push(`[${prefix}] could not reach IDLE: ${brief(r.s)}`);
  return r.ok;
}

/**
 * Real input reaches the game, and the game's hold matches the time the finger
 * or key was really down. "Really down" is the browser's own timestamp of the
 * touch/key events (recordInputTimes), not the test's clock: a CDP dispatch
 * can wait for a slow frame before it returns. The game samples input once
 * per frame, so its hold may differ from the browser's by up to one frame at
 * the press and one at the release, plus the charge's frame stand-in: the
 * tolerance is two of the longest wall-clock frames seen during the hold, plus
 * 10 ms. When those frames are so long that the tolerance exceeds a quarter
 * of the maximum charge, the comparison says nothing and is reported BLOCKED
 * with the measured frame time.
 */
async function testRealInput(page, input, tap, prefix) {
  if (!(await ensureIdle(page, tap, prefix))) {
    check(`${prefix}: input_press_starts_charge`, false, 'no run at IDLE');
    return;
  }
  const before = await state(page);
  const holdMs = 600;
  let longest = before.frame_ms;
  const t0 = Date.now();
  await input.down();
  const charging = await waitState(page, (s) => { longest = Math.max(longest, s.frame_ms); return s.state === 'CHARGING'; }, 2);
  check(`${prefix}: input_press_starts_charge`, charging.ok && charging.s.input === input.kind, brief(charging.s));
  const wait = holdMs - (Date.now() - t0);
  if (wait > 0) await sleep(wait);
  await input.up();
  const launched = await waitState(page, (s) => { longest = Math.max(longest, s.frame_ms); return s.launches > before.launches; }, 2);
  check(`${prefix}: input_release_launches_jump`, launched.ok, brief(launched.s));
  if (launched.ok) {
    // The game can only see what the page handled, so its hold is compared
    // with the time between the page handling the press and the release. The
    // events' own timestamps and the delivery delays are reported alongside.
    const t = await lastInputTimes(page);
    const max = launched.s.max_charge;
    const handled = (t.up.h - t.down.h) / 1000;
    const real = Math.min(Math.max(handled, 0), max);
    const tol = 2 * longest / 1000 + 0.010;
    const err = launched.s.launch_hold - real;
    const detail = `game ${launched.s.launch_hold.toFixed(3)} s vs page-handled ${handled.toFixed(3)} s` +
      ` (clamped ${real.toFixed(3)}; err ${(err * 1000).toFixed(0)} ms, tolerance ${(tol * 1000).toFixed(0)} ms from the longest frame ${longest.toFixed(0)} ms;` +
      ` event timestamps ${((t.up.t - t.down.t) / 1000).toFixed(3)} s, delivery delay press ${(t.down.h - t.down.t).toFixed(0)} ms / release ${(t.up.h - t.up.t).toFixed(0)} ms; stall_added ${launched.s.stall_added})`;
    if (tol > 0.25 * max) {
      blocked(`${prefix}: input_hold_matches_real_hold`, `frames too long to compare holds: ${detail}`);
    } else {
      check(`${prefix}: input_hold_matches_real_hold`, Math.abs(err) <= tol, detail);
    }
  }
  // Let the jump resolve either way; the next test restarts if it fell.
  await waitState(page, (s) => s.landings > before.landings, 3);
  await passGameTime(page, 1.2);
}

/**
 * Successful landing, a separate test from the intentional loss. The probe
 * publishes the charge window that lands the next jump (the game's own launch
 * geometry and landing rule; tests/e2e_probe_check.gd plays both ends through
 * the real Game). The release is handled at the start of the next frame or the
 * one after, so the jump gets the charge seen now or one frame more: the test
 * releases at the first frame where both lie inside the window, like a player
 * timing the meter. On a host whose frames are longer than 2.5 charge deltas
 * (deltas are capped at 133 ms, so frames over ~333 ms), the game also adds
 * the real time since the last charge update when the release is handled
 * (ChargeTimer.release, STALL_FACTOR 2.5): the hold can then reach one more
 * frame, and the test asks for room for both.
 *
 * If no frame qualifies, because one frame of charge (measured) is wider than
 * what is left of the window, this host cannot aim the landing: the success
 * check is BLOCKED with the numbers, never passed. Independent of that, the
 * outcome must agree with the window: a hold inside lands, a hold outside does
 * not (landing_matches_window).
 */
async function testLanding(page, input, tap, prefix, shotName) {
  if (!(await ensureIdle(page, tap, prefix))) {
    check(`${prefix}: landing_success`, false, 'no run at IDLE');
    return;
  }
  const before = await state(page);
  const [lo0, hi0] = before.window;
  if (!(lo0 >= 0 && hi0 > lo0)) {
    check(`${prefix}: landing_success`, false, `the probe found no landing window: ${brief(before)}`);
    return;
  }
  await input.down();
  let step = 0;
  let ticks = 0;
  let lastFrame = -1;
  let minDt = Infinity;
  let reach = 0;
  let win = before.window;
  let missed = null;
  const aimed = await waitState(page, (x) => {
    if (x.state !== 'CHARGING') return true;
    if (x.frame !== lastFrame) {
      lastFrame = x.frame;
      ticks++;
      step = Math.max(step, x.step);
      minDt = Math.min(minDt, x.dt);
      win = x.window;
    }
    if (ticks < 2) return false;
    // Mirrors ChargeTimer.release(): a release gap of at least 2.5 "normal"
    // frames (the smaller of the first and last delta, at least 1/240 s) adds
    // the gap. The smallest delta seen is at most that normal frame, so this
    // never underestimates.
    const releaseAddsGap = x.frame_ms / 1000 >= 2.5 * Math.max(minDt, 1 / 240);
    reach = step * (releaseAddsGap ? 2 : 1);
    const [lo, hi] = win;
    if (x.charge >= lo && x.charge + reach <= hi) return true;
    if (x.charge + reach > hi) { missed = x; return true; }
    return false;
  }, 3);
  await input.up();
  const launched = await waitState(page, (x) => x.launches > before.launches, 2);
  const landed = await waitState(page, (x) => x.landings > before.landings, 3);
  const s = landed.s;
  const [lo, hi] = win;
  const ratio = launched.ok ? launched.s.launch_hold / launched.s.max_charge : -1;
  const success = landed.ok && (s.last_landing === 'PERFECT' || s.last_landing === 'NORMAL');
  // The aim assumes the page handles the release within one frame of the
  // test sending it. Measure that: if the browser held the event back longer,
  // the game could not have seen the release in time.
  const io = await lastInputTimes(page);
  const delay = io.up.h - io.up.t;
  const frame = aimed.s ? aimed.s.frame_ms : 0;
  const late = Number.isFinite(delay) && frame > 0 && delay > frame + 20;
  const aim = `window=[${lo}, ${hi}] released_at=${aimed.s && aimed.s.charge} step=${step.toFixed(4)} reach=${reach.toFixed(4)} launch_ratio=${ratio.toFixed(4)} release_delivery_delay=${Number.isFinite(delay) ? delay.toFixed(0) : '?'} ms frame=${frame} ms`;
  if (missed && !success) {
    blocked(`${prefix}: landing_success`, `the charge the release can still add (${reach.toFixed(3)} of the meter, frames of ${missed.frame_ms} ms) is wider than what was left of the landing window; ${aim} ${brief(s)}`);
  } else if (late && !success) {
    blocked(`${prefix}: landing_success`, `the browser handed the release to the page ${delay.toFixed(0)} ms after creating it, more than one frame (${frame} ms), so the game could not see it in time; ${aim} ${brief(s)}`);
  } else {
    check(`${prefix}: landing_success`, success, `${aim} ${brief(s)}`);
  }
  // The window must agree with the game whatever the frame rate (half a
  // sample, 1 ms of hold, of slack at either end).
  const slack = 0.001 / (before.max_charge || 1.4);
  const inside = ratio >= lo - slack && ratio <= hi + slack;
  const clear = ratio < lo - slack || ratio > hi + slack || (ratio >= lo + slack && ratio <= hi - slack);
  if (landed.ok && clear) {
    check(`${prefix}: landing_matches_window`, inside === success, `${aim} outcome=${s.last_landing}`);
  } else {
    check(`${prefix}: landing_matches_window`, landed.ok, `${aim} (on a window edge or no landing) ${brief(s)}`);
  }
  const settled = await waitState(page, (x) => x.state === 'IDLE' || !x.running, 3);
  const after = settled.s;
  const keeps = after.running && after.screen === 'gameplay' && after.score > before.score && after.jumps === before.jumps + 1;
  if ((missed || late) && !success) {
    blocked(`${prefix}: landing_scores_and_keeps_playing`, 'no landing to score (see landing_success)');
  } else {
    check(`${prefix}: landing_scores_and_keeps_playing`, success && keeps, brief(after));
  }
  if (shotName) await shot(page, shotName);
}

/** Intentional loss: hold past the maximum charge; the run ends by a fall. */
async function testLoss(page, input, tap, prefix, chargeShot, overShot) {
  if (!(await ensureIdle(page, tap, prefix))) {
    check(`${prefix}: overcharge_falls`, false, 'no run at IDLE');
    return null;
  }
  const before = await state(page);
  await input.down();
  const full = await waitState(page, (s) => s.state === 'CHARGING' && s.charge >= 1.0, 3);
  if (chargeShot) await shot(page, chargeShot);
  await passGameTime(page, 0.4);
  await input.up();
  const ended = await waitState(page, (s) => s.runs_ended > before.runs_ended, 6);
  check(`${prefix}: overcharge_reaches_full_charge`, full.ok, brief(full.s));
  check(`${prefix}: overcharge_falls`, ended.ok && ended.s.last_end === 'fall' && ended.s.last_landing === 'FALL' && ended.s.failure === 'too_far', brief(ended.s));
  const card = await waitState(page, (s) => s.screen === 'game_over', 4);
  check(`${prefix}: game_over_card_opens`, card.ok, brief(card.s));
  if (overShot) await shot(page, overShot);
  return card.ok;
}

async function testPlayAgain(page, tap, prefix, shotName) {
  const again = await findPrimaryButton(page);
  if (!again) {
    check(`${prefix}: play_again_restarts`, false, 'no Play again button found');
    return;
  }
  await tap(again.x, again.y);
  const r = await waitState(page, (s) => s.screen === 'gameplay' && s.running && s.state === 'IDLE' && s.jumps === 0, 4);
  check(`${prefix}: play_again_restarts`, r.ok, brief(r.s));
  if (shotName) await shot(page, shotName);
}

async function profileHeader(page, label, emulation) {
  const info = await page.evaluate(() => {
    const c = document.createElement('canvas');
    const g = c.getContext('webgl2') || c.getContext('webgl');
    const e = g && g.getExtension('WEBGL_debug_renderer_info');
    return { gl: e ? g.getParameter(e.UNMASKED_RENDERER_WEBGL) : 'unknown', ua: navigator.userAgent, dpr: window.devicePixelRatio };
  });
  log.push(`[${label}] ${emulation}`);
  log.push(`[${label}] WebGL renderer: ${info.gl}; DPR ${info.dpr}`);
}

// ---------------------------------------------------------------------------
async function runMobile(browser, baseUrl, profile, prefix) {
  const bag = { errors: [], failed: [] };
  const ctx = await browser.newContext({ ...profile });
  await ctx.addInitScript(recordInputTimes);
  const page = await ctx.newPage();
  watch(page, bag);
  // Delay the wasm once so the branded loader is visible for a screenshot.
  let delayed = false;
  await page.route('**/index.wasm', async (route) => {
    if (!delayed) { delayed = true; await sleep(1600); }
    await route.continue();
  });
  await page.goto(baseUrl + '?e2e=1', { waitUntil: 'commit' });
  await sleep(700);
  await shot(page, prefix + '_00_loading');
  const boot = await waitForBoot(page);
  check(`${prefix}: boots_to_menu`, boot.ok, brief(boot.s));
  await profileHeader(page, profile.label, profile.emulation);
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
  await shot(page, prefix + '_01_menu');

  // A touch drag must not scroll or zoom the page, nor leave the menu.
  const cdp = await ctx.newCDPSession(page);
  await cdp.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x: vp.width * 0.5, y: vp.height * 0.35, id: 1 }] });
  for (let i = 1; i <= 6; i++) {
    await cdp.send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: [{ x: vp.width * 0.5, y: vp.height * (0.35 + i * 0.05), id: 1 }] });
    await sleep(16);
  }
  await cdp.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
  await passGameTime(page, 0.3);
  const scrolled = await page.evaluate(() => ({ y: window.scrollY, x: window.scrollX, scale: window.visualViewport ? window.visualViewport.scale : 1 }));
  check(`${prefix}: drag_does_not_scroll_or_zoom`, scrolled.y === 0 && scrolled.x === 0 && Math.abs(scrolled.scale - 1) < 0.001, JSON.stringify(scrolled));

  const tap = (x, y) => page.touchscreen.tap(x, y);
  // Classic (fixed route): Journey on the menu, then Classic on the chapter screen.
  const started = await openClassic(page, tap, prefix);
  check(`${prefix}: tap_play_starts_classic`, !!started && started.ok && started.s.route === 'main', brief(started && started.s));
  await shot(page, prefix + '_02_gameplay');

  // Visibility change (tab/app switch) must auto-pause the running game.
  await page.evaluate(() => {
    Object.defineProperty(document, 'hidden', { value: true, configurable: true });
    document.dispatchEvent(new Event('visibilitychange'));
  });
  const paused = await waitState(page, (s) => s.screen === 'paused', 2);
  check(`${prefix}: visibility_hidden_pauses`, paused.ok, brief(paused.s));
  await page.evaluate(() => {
    Object.defineProperty(document, 'hidden', { value: false, configurable: true });
    document.dispatchEvent(new Event('visibilitychange'));
  });
  await shot(page, prefix + '_03_auto_paused');
  // A tap on the dimmed field (bottom-left, clear of the card) must neither
  // resume nor start a charge.
  const outside = designToCss(vp.width, vp.height, 26, css.ch - 60);
  await tap(outside.x, outside.y);
  await passGameTime(page, 0.6);
  const still = await state(page);
  check(`${prefix}: tap_outside_pause_card_does_nothing`, still.screen === 'paused' && still.state !== 'CHARGING' && still.input === '', brief(still));
  const resume = await findPrimaryButton(page);
  check(`${prefix}: pause_card_has_resume_button`, !!resume, JSON.stringify(resume));
  if (resume) {
    await tap(resume.x, resume.y);
    const back = await waitState(page, (s) => s.screen === 'gameplay' && s.running, 2);
    check(`${prefix}: tap_resume_returns_to_game`, back.ok, brief(back.s));
    await shot(page, prefix + '_04_resumed');
  }

  const field = designToCss(vp.width, vp.height, 360, 900);
  const touch = touchInput(cdp, field);
  await testLanding(page, touch, tap, prefix, prefix + '_05_after_landing_test');
  await testRealInput(page, touch, tap, prefix);
  const over = await testLoss(page, touch, tap, prefix, prefix + '_06_charging', prefix + '_07_game_over');
  if (over) await testPlayAgain(page, tap, prefix, prefix + '_08_play_again');

  check(`${prefix}: no_console_errors`, bag.errors.length === 0, bag.errors.slice(0, 3).join(' | '));
  check(`${prefix}: no_failed_requests`, bag.failed.length === 0, bag.failed.slice(0, 3).join(' | '));
  logFrameTimes(profile.label);
  await ctx.close();
}

async function runDesktop(browser, baseUrl) {
  const bag = { errors: [], failed: [] };
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 800 }, deviceScaleFactor: 1 });
  await ctx.addInitScript(recordInputTimes);
  const page = await ctx.newPage();
  watch(page, bag);
  await page.goto(baseUrl + '?e2e=1', { waitUntil: 'commit' });
  const boot = await waitForBoot(page);
  check('desktop: boots_to_menu', boot.ok, brief(boot.s));
  await profileHeader(page, 'desktop', `${ENGINE} desktop window 1280x800, mouse and keyboard`);
  const vp = page.viewportSize();
  const css = designToCss(vp.width, vp.height, 0, 0);
  log.push(`[desktop] viewport ${vp.width}x${vp.height} scale=${css.s.toFixed(3)} design=${css.cw.toFixed(0)}x${css.ch.toFixed(0)}`);
  await shot(page, 'web_desktop_01_menu');

  const tap = (x, y) => page.mouse.click(x, y);
  // Classic (fixed route): Journey on the menu, then Classic on the chapter screen.
  const started = await openClassic(page, tap, 'desktop');
  check('desktop: click_play_starts_classic', !!started && started.ok && started.s.route === 'main', brief(started && started.s));
  await shot(page, 'web_desktop_02_gameplay');

  const field = designToCss(vp.width, vp.height, css.cw / 2, 900);
  await page.mouse.move(field.x, field.y);
  const space = keyInput(page);
  await testLanding(page, space, tap, 'desktop', 'web_desktop_03_after_landing_test');
  await testRealInput(page, space, tap, 'desktop');

  // Pause button in the HUD (top-right): design x = cw - 38 - 33, y = safe_top - 6 + 33.
  await ensureIdle(page, tap, 'desktop');
  const safeTop = Math.max(52, css.ch * 0.055);
  const pause = designToCss(vp.width, vp.height, css.cw - 38 - 33, safeTop - 6 + 33);
  await tap(pause.x, pause.y);
  const paused = await waitState(page, (s) => s.screen === 'paused', 2);
  check('desktop: hud_pause_button_opens_pause', paused.ok, brief(paused.s));
  await shot(page, 'web_desktop_04_pause');
  const resume = await findPrimaryButton(page);
  if (resume) {
    await tap(resume.x, resume.y);
    const back = await waitState(page, (s) => s.screen === 'gameplay' && s.running, 2);
    check('desktop: click_resume_returns_to_game', back.ok, brief(back.s));
    await shot(page, 'web_desktop_05_resumed');
  } else {
    check('desktop: click_resume_returns_to_game', false, 'no Resume button found');
  }

  const over = await testLoss(page, space, tap, 'desktop', 'web_desktop_06_charging_space', 'web_desktop_07_game_over');
  if (over) await testPlayAgain(page, tap, 'desktop', null);

  // Resize to a tall window: layout must adapt without errors.
  await page.setViewportSize({ width: 900, height: 1200 });
  const resized = await passGameTime(page, 0.6);
  check('desktop: resize_keeps_running', resized.ok && resized.s.screen === 'gameplay', brief(resized.s));
  await shot(page, 'web_desktop_08_resized_900x1200');
  check('desktop: no_console_errors', bag.errors.length === 0, bag.errors.slice(0, 3).join(' | '));
  check('desktop: no_failed_requests', bag.failed.length === 0, bag.failed.slice(0, 3).join(' | '));
  logFrameTimes('desktop');
  await ctx.close();
}

(async () => {
  fs.mkdirSync(SHOT_DIR, { recursive: true });
  fs.mkdirSync(path.dirname(REPORT), { recursive: true });
  const { server, port } = await startServer();
  log.push(`engine=${ENGINE}; web_dir=${WEB_DIR}; server negotiates gzip for JS, WASM and PCK`);
  log.push('Not covered here: iOS Safari / WebKit on iPhone, physical iPhone and Android devices, hardware WebGL.');
  const baseUrl = `http://127.0.0.1:${port}/`;
  let browser;
  try {
    browser = await playwright[ENGINE].launch({
      executablePath: ENGINE === 'chromium' ? CHROME : undefined,
      headless: true,
      args: ENGINE === 'chromium' ? ['--use-fake-ui-for-media-stream', '--autoplay-policy=user-gesture-required', '--mute-audio', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] : [],
    });
    const iphone = {
      label: 'iPhone 13', emulation: 'Chromium device emulation of an iPhone 13 (viewport, DPR, touch, Safari user agent); NOT Safari/WebKit, NOT a device',
      viewport: { width: 390, height: 844 }, deviceScaleFactor: Number(process.env.WEB_TEST_DPR) || 3,
      isMobile: true, hasTouch: true,
      userAgent: 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1',
    };
    const pixel = {
      label: 'Pixel 5', emulation: 'Chromium device emulation of a Pixel 5 (viewport, DPR, touch, Chrome Android user agent); not a device',
      viewport: { width: 393, height: 851 }, deviceScaleFactor: Number(process.env.WEB_TEST_DPR) || 2.75,
      isMobile: true, hasTouch: true,
      userAgent: 'Mozilla/5.0 (Linux; Android 14; Pixel 5) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Mobile Safari/537.36',
    };
    if (ENGINE === 'chromium' && !process.env.WEB_TEST_DESKTOP_ONLY) {
      await runMobile(browser, baseUrl, iphone, 'web_iphone');
      await runMobile(browser, baseUrl, pixel, 'web_android');
    }
    await runDesktop(browser, baseUrl);
    log.push(`browser ${ENGINE} ${browser.version()}`);
  } catch (e) {
    failures++;
    log.push('FATAL  ' + (e && e.stack ? e.stack : String(e)));
  } finally {
    if (browser) await browser.close();
    server.close();
  }
  log.push('');
  log.push(`${checks} checks: ${checks - failures - blockedChecks} passed, ${failures} failed, ${blockedChecks} blocked by this host (not passed)`);
  fs.writeFileSync(REPORT, log.join('\n') + '\n');
  console.log(log.filter(line => !/^(PASS|FAIL|BLOCK) /.test(line)).join('\n'));
  process.exit(failures > 0 ? 1 : blockedChecks > 0 ? 2 : 0);
})();
