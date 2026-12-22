# Web build (browser)

State as of 2026-12-22: the **Web** export preset and `tools/web_export.sh`
exist and the first local browser pass passed on Chromium (Edge 158, headless,
software GL, 1600 x 900). **It is not deployed yet.** The project is still
GDScript only (no .NET, no GDExtension).

## Build

One-off: install Godot's export templates for 4.7.2 (Editor -> Manage Export
Templates -> Download and Install).

```bash
GODOT=/path/to/godot bash tools/web_export.sh
```

This writes `build/web/` (ignored by git): `index.html`, `index.js`,
`index.wasm`, `index.pck`, the boot/icon images and the audio worklets.
The preset in `export_presets.cfg` is:

- **single-threaded** (`variant/thread_support=false`), so the pages do not
  need `Cross-Origin-Opener-Policy` / `Cross-Origin-Embedder-Policy` headers;
- desktop VRAM texture compression (S3TC/BPTC), no mobile ETC2/ASTC;
- adaptive canvas (`html/canvas_resize_policy=2`), PWA off;
- the same `include_filter` / `exclude_filter` as the desktop presets, so
  the JSON/TXT/BIN data files and `CHANGELOG.md` ship (the tests, `dev/` and
  `tools/*.py` do not).

Godot 4.7 web exports always run the **Compatibility** renderer (WebGL 2),
even though the project's base renderer is Forward+. No project setting is
needed for that; it is chosen at startup (the browser console logs
`OpenGL API ... Compatibility`).

## Test locally

```bash
python -m http.server 8000 --directory build/web
# open http://localhost:8000/
```

Python 3.13 serves `.wasm` as `application/wasm`. Click the game once to
capture the mouse and unlock Web Audio.

## First browser pass (2026-12-22, Edge 158 headless, 1600 x 900)

Passed, with zero console errors and all requests HTTP 200:

- boots straight into the Earth-orbit sortie (~60 fps rendered, software GL);
- click captures the pointer, mouse-look and keyboard flight (W pitch) work;
- Tab tactical drawer, clicking the **Call rescue tow** button (twice) opens
  the debrief and the **Earth Shipyard**, the **Ship dealer** catalogue
  renders (dealer shots are written to `user://dealer_shots` and loaded back),
  and **Launch** returns to flight;
- Esc opens Settings; Save Data, backups and the SAVE DATA tab work;
- Web Audio: the `AudioContext` is `running` (44.1 kHz) after the first click,
  with no errors from the Ogg samples or the synthesised WAV fallbacks;
- saves persist in browser storage: `user://` is IndexedDB (`/userfs`), and
  `profile.json`, backups, debriefs and dealer shots survived a reload and
  were loaded back.

## Known gaps before shipping

- **Missing glyphs on the web.** The UI uses `SystemFont` lookups
  (`CyberTheme.sans()/mono()`, `hud.tscn`, `shipyard.tscn`); browsers expose
  no system fonts, so Godot falls back to its built-in font, which lacks
  `■ ▲ ◆ ✕ ○ ●` and other symbols. Parts of the HUD, overview legend,
  shipyard and settings show empty boxes. Fix by bundling fonts (OFL files
  such as Space Grotesk / JetBrains Mono, with a symbols-capable fallback) or
  otherwise providing a web fallback font; this adds third-party assets and
  licence/credits entries, so it has not been done yet.
- **Earth looks greener / paler** under the Compatibility renderer than
  Forward+ (a known renderer difference, noted in `KNOWN_ISSUES.md`). Needs
  an art pass on the planet shader or an accepted web look.
- **Not verified yet:** Firefox and Safari; entering fullscreen with F11 in a
  real windowed browser (headless has no fullscreen); gamepad; UI scales
  other than 100 %; long or large fights (single-threaded WASM is slower than
  native - four carriers already run at ~20 fps on desktop); mobile and
  touch (there are no touch controls; the game is keyboard/mouse/gamepad).
- **Hosting:** serve `build/web/` over HTTPS with `application/wasm` for
  `.wasm`; enable gzip/Brotli (about 49 MB down: `.pck` ~39 MB, `.wasm`
  ~10 MB gzipped; JS + images are small). Nothing is deployed and there is no
  CI job yet.
- **Browser storage:** saves live in this origin's IndexedDB; clearing site
  data, private windows or blocked third-party storage in an iframe lose
  them. "Back up now" keeps dated copies in browser storage, but there is no
  way yet to download a profile out of the browser.
