#!/usr/bin/env python3
"""Post-process the Godot web export into a mobile-friendly page.

Usage:
    python3 tools/postprocess_web.py [builds/web/index.html]

Godot's generated loader is kept intact (engine bootstrap, progress wiring),
but the head metadata and stylesheet are replaced with KROVOVI's own:

* viewport meta with viewport-fit=cover, no zoom, standalone web-app tags
* fixed, non-scrolling, non-selectable page with safe-area padding
* branded midnight-blue loading screen (wordmark + amber progress bar)
* a small error card style for #status-notice

The script is idempotent: running it twice gives the same output.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_HTML = ROOT / "builds" / "web" / "index.html"

HEAD_META = """\t\t<meta charset="utf-8">
\t\t<meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no, viewport-fit=cover">
\t\t<meta name="theme-color" content="#101827">
\t\t<meta name="color-scheme" content="dark">
\t\t<meta name="description" content="KROVOVI (ROOFTOPS) - a charming cat leaps across the twilight rooftops of Sarajevo, Istanbul, and Paris. Hold to charge, release to jump.">
\t\t<meta name="mobile-web-app-capable" content="yes">
\t\t<meta name="apple-mobile-web-app-capable" content="yes">
\t\t<meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">
\t\t<meta name="apple-mobile-web-app-title" content="KROVOVI">
\t\t<meta name="format-detection" content="telephone=no">
\t\t<meta property="og:title" content="KROVOVI — ROOFTOPS">
\t\t<meta property="og:description" content="A charming cat leaps across the twilight rooftops of Sarajevo, Istanbul, and Paris. Hold to charge, release to jump.">
\t\t<meta property="og:type" content="website">
\t\t<meta property="og:image" content="icon-512.png">
\t\t<meta name="twitter:card" content="summary">
\t\t<link rel="manifest" href="manifest.webmanifest">
\t\t<link rel="icon" type="image/png" href="index.icon.png">
\t\t<link rel="apple-touch-icon" href="index.apple-touch-icon.png">
\t\t<title>KROVOVI — ROOFTOPS</title>
\t\t<script src="monetization_bridge.js"></script>
\t\t<script>
(function () {
\tif (!('serviceWorker' in navigator)) return;
\tif (!(location.protocol === 'https:' || location.hostname === 'localhost' || location.hostname === '127.0.0.1')) return;
\twindow.addEventListener('load', function () {
\t\tnavigator.serviceWorker.register('sw.js', { updateViaCache: 'none' }).catch(function () {});
\t\tvar tries = 0;
\t\tvar timer = setInterval(function () {
\t\t\ttries++;
\t\t\tif (document.getElementById('status') && tries < 900) return;
\t\t\tclearInterval(timer);
\t\t\tnavigator.serviceWorker.ready.then(function () {
\t\t\t\treturn caches.keys();
\t\t\t}).then(function (keys) {
\t\t\t\tvar name = keys.filter(function (k) { return k.indexOf('krovovi-') === 0; })[0];
\t\t\t\tif (!name) return null;
\t\t\t\treturn caches.open(name).then(function (cache) {
\t\t\t\t\treturn Promise.all(['index.wasm', 'index.pck'].map(function (url) {
\t\t\t\t\t\treturn cache.match(url).then(function (hit) {
\t\t\t\t\t\t\tif (hit) return null;
\t\t\t\t\t\t\treturn fetch(url).then(function (response) {
\t\t\t\t\t\t\t\tif (response && response.ok) return cache.put(url, response);
\t\t\t\t\t\t\t\treturn null;
\t\t\t\t\t\t\t});
\t\t\t\t\t\t});
\t\t\t\t\t}));
\t\t\t\t});
\t\t\t}).catch(function () {});
\t\t}, 1000);
\t});
})();
\t\t</script>
"""

STYLE = """\t\t<style>
:root {
\t--midnight: #101827;
\t--deep: #0b111d;
\t--twilight: #24354b;
\t--terracotta: #bc7860;
\t--amber: #f2c27a;
\t--cream: #f4ebdd;
\t--lavender: #85998f;
}

*, *::before, *::after { box-sizing: border-box; }

html, body {
\tmargin: 0;
\tpadding: 0;
\twidth: 100%;
\theight: 100%;
\toverflow: hidden;
\tbackground: var(--midnight);
\toverscroll-behavior: none;
\t-webkit-text-size-adjust: 100%;
\ttext-size-adjust: 100%;
\t-webkit-user-select: none;
\tuser-select: none;
\t-webkit-touch-callout: none;
\t-webkit-tap-highlight-color: transparent;
\ttouch-action: none;
\tposition: fixed;
\tinset: 0;
}

body {
\tcolor: var(--cream);
\tfont-family: "Poppins", system-ui, -apple-system, "Segoe UI", Roboto, sans-serif;
}

#canvas {
\tdisplay: block;
\tposition: absolute;
\ttop: 0;
\tleft: 0;
\toutline: none;
\ttouch-action: none;
\tbackground: var(--midnight);
}

#canvas:focus { outline: none; }

/* ---------------------------------------------------------------- loader */
#status {
\tposition: fixed;
\tinset: 0;
\tz-index: 10;
\tdisplay: flex;
\tflex-direction: column;
\tjustify-content: center;
\talign-items: center;
\tpadding: env(safe-area-inset-top) env(safe-area-inset-right) env(safe-area-inset-bottom) env(safe-area-inset-left);
\tbackground:
\t\tradial-gradient(120% 70% at 67% 96%, rgba(244, 199, 125, 0.30) 0%, rgba(184, 108, 82, 0.16) 32%, rgba(24, 36, 59, 0) 62%),
\t\tradial-gradient(90% 60% at 50% 8%, #22314f 0%, var(--midnight) 62%, var(--deep) 100%);
\tvisibility: hidden;
\t-webkit-user-select: none;
\tuser-select: none;
}

#status::before {
\torder: 1;
\tcontent: "KROVOVI";
\tfont-family: "Iowan Old Style", "Palatino Linotype", Palatino, Georgia, "Times New Roman", serif;
\tfont-weight: 700;
\tletter-spacing: 0.045em;
\tfont-size: clamp(46px, 14.5vw, 108px);
\tline-height: 1;
\tcolor: var(--cream);
\ttext-shadow: 0 6px 0 rgba(15, 24, 41, 0.45), 0 0 34px rgba(244, 199, 125, 0.18);
\tanimation: krovovi-rise 650ms cubic-bezier(0.2, 0.7, 0.2, 1) both;
}

#status::after {
\torder: 2;
\tcontent: "R O O F T O P S";
\tmargin-top: 14px;
\tfont-size: clamp(11px, 2.9vw, 16px);
\tletter-spacing: 0.34em;
\ttext-indent: 0.34em;
\tcolor: rgba(244, 233, 215, 0.72);
\tanimation: krovovi-rise 800ms cubic-bezier(0.2, 0.7, 0.2, 1) both;
}

#status-splash { display: none !important; }

#status-progress {
\torder: 3;
\tdisplay: none;
\tposition: relative;
\tmargin-top: clamp(28px, 6vh, 44px);
\twidth: min(230px, 46vw);
\theight: 4px;
\tborder: 0;
\tborder-radius: 999px;
\tbackground: rgba(244, 233, 215, 0.14);
\toverflow: hidden;
\t-webkit-appearance: none;
\tappearance: none;
}

#status-progress::-webkit-progress-bar { background: rgba(244, 233, 215, 0.14); border-radius: 999px; }
#status-progress::-webkit-progress-value { background: linear-gradient(90deg, var(--terracotta), var(--amber)); border-radius: 999px; }
#status-progress::-moz-progress-bar { background: linear-gradient(90deg, var(--terracotta), var(--amber)); border-radius: 999px; }

#status-notice {
\torder: 4;
\tdisplay: none;
\tposition: relative;
\tmax-width: min(440px, 86vw);
\tmargin-top: 26px;
\tpadding: 16px 20px;
\tborder-radius: 16px;
\tborder: 1px solid rgba(184, 108, 82, 0.7);
\tbackground: rgba(15, 24, 41, 0.82);
\tcolor: var(--cream);
\tfont-size: 14px;
\tline-height: 1.45;
\ttext-align: center;
\twhite-space: pre-line;
}

@keyframes krovovi-rise {
\tfrom { opacity: 0.4; transform: translateY(10px); }
\tto { opacity: 1; transform: translateY(0); }
}

@media (prefers-reduced-motion: reduce) {
\t#status::before, #status::after { animation: none; }
}

/* Landscape phones: keep the loader compact. */
@media (max-height: 480px) {
\t#status::before { font-size: clamp(36px, 9vh, 64px); }
\t#status::after { margin-top: 8px; }
\t#status-progress { margin-top: 18px; }
}
\t\t</style>
"""

VIEWPORT_RE = re.compile(r'\t\t<meta name="viewport"[^>]*>\n')
TITLE_RE = re.compile(r"\t\t<title>.*?</title>\n")
STYLE_RE = re.compile(r"\t\t<style>.*?</style>\n", re.S)


def main() -> int:
    html_path = Path(sys.argv[1]) if len(sys.argv) > 1 else DEFAULT_HTML
    if not html_path.exists():
        print(f"error: {html_path} not found. Export the Web preset first.", file=sys.stderr)
        return 1
    html = html_path.read_text(encoding="utf-8")

    if "id=\"canvas\"" not in html or "GODOT_CONFIG" not in html:
        print("error: unexpected export HTML (no Godot loader found).", file=sys.stderr)
        return 1

    # Replace the charset+viewport+title head block.
    head_re = re.compile(r"\t\t<meta charset=\"utf-8\">\n\t\t<meta name=\"viewport\"[^>]*>\n\t\t<title>.*?</title>\n", re.S)
    if not head_re.search(html):
        print("error: could not locate the head block to replace.", file=sys.stderr)
        return 1
    html = head_re.sub(lambda _m: HEAD_META, html, count=1)

    if not STYLE_RE.search(html):
        print("error: could not locate the <style> block to replace.", file=sys.stderr)
        return 1
    html = STYLE_RE.sub(lambda _m: STYLE, html, count=1)

    html = html.replace('<html lang="en">', '<html lang="en" translate="no">', 1)
    html_path.write_text(html, encoding="utf-8")
    print(f"post-processed {html_path} ({len(html)} bytes)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
