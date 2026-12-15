# Catchfall: Night Shift

Catchfall: Night Shift is a 45-second portrait browser game (720×1280, Godot 4.6 HTML5): you fall through a night city, drag the ring to catch embers to push the dark fog back, and every 4 embers lights one of tonight's 24 windows. Three stumbles and you're hauled up; a run lasts 30–50 seconds. Run 1 is clean — boosts unlock on run 2, nightly mutations start on run 3, extra hazards arrive later — and every 5 runs or 3 minutes the shift ends in Rimus's garage with a session summary and Rimus's 8 house rules.

A Rimus Lab experiment.

**Play now:** https://noonr48.github.io/catchfall-night-shift/ (opens straight into the game) or https://oddlittlemachines.itch.io/catchfall-night-shift (one click on Run game).

## Run the web build locally

This repository root is the prebuilt browser export (the same 9 files ship as `catchfall-web.zip`). Serve this folder over HTTP and open the server URL in a browser — the page loads `index.wasm` and `index.pck` at boot, so it needs to come from the server, not a file path:

```sh
python3 -m http.server 8791
# then open http://127.0.0.1:8791/ in a browser (mobile or desktop)
```

**Controls:** drag or tap to steer; touch to wake the ring (a run nobody touches keeps the ring closed). On desktop, the arrow keys or A/D steer too.

## What is in here

- Root: the web export (`index.html`, `index.js`, `index.wasm`, `index.pck`, images, audio worklets) — this is what GitHub Pages hosts and what the itch.io upload contains.
- `src/` — the Godot 4.6.1 project: `main.gd`, `main.tscn`, `project.godot`, `export_presets.cfg`, `web/shell.html` (custom page shell), `art/` (garage and sky textures), `audio/`.
- `.nojekyll` — tells GitHub Pages to serve the files as-is.

## Rebuild (from `src/` with the Godot web template)

- Export with Godot 4.6 and the slim web template wired in `src/export_presets.cfg`:
  `Godot_v4.6.1-stable_linux.x86_64 --headless --path src --export-release "Web" ../index.html`
- Headless gameplay checks live in the production workspace (`tools/verify_v3.test.mjs`: eight Godot headless flags + export gate).

Made by Rimus Lab.
