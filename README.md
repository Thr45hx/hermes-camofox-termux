# hermes-camofox-termux

[![platform: Termux/Android](https://img.shields.io/badge/platform-Termux%2FAndroid-3DDC84?logo=android&logoColor=white)](https://termux.dev)
[![no proot / no root](https://img.shields.io/badge/no%20proot-no%20root-success)](#)
[![requires: camoufox-termux-native](https://img.shields.io/badge/requires-camoufox--termux--native-8A2BE2)](https://github.com/Thr45hx/camoufox-termux-native)
[![license: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)

> **Part of a two-repo set:**
> [**camoufox-termux-native**](https://github.com/Thr45hx/camoufox-termux-native) (the browser engine — **prerequisite**) ·
> **hermes-camofox-termux** (this repo — the Hermes agent integration)
>
> [![← engine: camoufox-termux-native](https://img.shields.io/badge/%E2%86%90%20engine-camoufox--termux--native-blue)](https://github.com/Thr45hx/camoufox-termux-native)

Wire the **[Hermes](https://github.com/NousResearch/hermes)** agent's built-in **"Camofox"**
browser provider to a **native Termux Camoufox** — giving a Hermes agent running natively on
Android real, anti-detect browser automation with **no proot and no root**.

Hermes' "Camofox" mode talks HTTP to a [`@askjo/camofox-browser`](https://www.npmjs.com/package/@askjo/camofox-browser)
server (`CAMOFOX_URL`, default `http://localhost:9377`) which drives Camoufox via `camoufox-js` +
`playwright-core`. On Termux that server never worked, because it couldn't obtain a runnable
`arm64` Camoufox engine. This repo assumes you've solved that half with
**[camoufox-termux-native](https://github.com/Thr45hx/camoufox-termux-native)**, and fixes
everything on the Node side so the server runs headless and Hermes can drive it.

```
Hermes agent → tools/browser_camofox.camofox_navigate → HTTP :9377
  → @askjo/camofox-browser → camoufox-js + playwright-core → native headless Camoufox
  → accessibility snapshot back to Hermes
```

> Proven: `camofox_navigate("https://example.org")` from Hermes returns
> `{success:true, snapshot:"- heading \"Example Domain\" …"}` — the structured a11y format Hermes
> agents consume to read/click pages. Non-root.

---

## Prerequisite

A working native Camoufox from **camoufox-termux-native** (patched `libxul.so` + private glibc).
This repo's scripts expect it under `~/browsers/camoufox/` (`run-bin/camoufox-bin`, `debian-lib/`,
`properties.json`). Adjust the `CF=` paths at the top of each script if yours differs.

## One-shot setup

```bash
./wire-hermes-camofox.sh
```

Idempotent. It handles the five Termux gotchas the Node stack hits:

1. **Install the server** — `npm i @askjo/camofox-browser --ignore-scripts` (the `--ignore-scripts`
   skips the doomed ~300 MB ARM64 browser download; we supply the engine ourselves).
2. **`better-sqlite3`** — native build (used for WebGL fingerprint sampling), via the
   `GYP_DEFINES=android_ndk_path=…` node-gyp workaround for Node's `process.platform==="android"`
   cross-compile assumption.
3. **`impit`** — a native Rust HTTP addon with **no android-arm64 prebuild**; only used for optional
   geoip, so it's **stubbed** (`node_modules/impit/index.wrapper.js` → dummy `Impit`).
4. **Headless** — the server's Xvfb virtual-display path is broken on Termux (its `.get()` returns
   an un-awaited Promise → `DISPLAY=[object Promise]`). We patch its `createVirtualDisplay` factory
   in `server.js` to throw, which triggers the server's own built-in **true-headless fallback**.
5. **Install dir** — a `cjroot/` with a **wrapper `camoufox-bin`** (forces `LD_LIBRARY_PATH`,
   unsets `LD_PRELOAD`, execs the real patched binary), plus `version.json` and `properties.json`;
   driven by `CAMOUFOX_INSTALL_DIR=cjroot` and `NODE_OPTIONS=--require pw-android-patch.cjs`.

**`pw-android-patch.cjs`** is a Node preload that forces `process.platform`/`os.platform()` to
`"linux"` — `playwright-core` and `camoufox-js` reject/mis-detect `"android"`.

### One extra manual patch (protocol skew)

`playwright-core` ≥ 1.58 is newer than Camoufox `150.0.2-beta.25`'s Juggler and sends a
`viewport.isMobile` field the older schema rejects (*"not described in this scheme"*). Add
`isMobile: t.Optional(t.Boolean)` (and `hasTouch`) to the `Viewport` type in
`chrome/juggler/content/protocol/Protocol.js` **inside `omni.ja`** of your Camoufox, then repack
`omni.ja`. (A future `camoufox-js`/`playwright-core` bump may introduce new skew needing another
such add.)

## Run

The server is best run as a supervised **runit** service:

```bash
# $PREFIX/var/service/camofox-server/run  ->  exec .../camofox-server.sh
sv status camofox-server
```

`camofox-server.sh` runs `ensure-camofox-patches.sh` before starting — so the *light* patches
(impit stub, headless patch, `cjroot/`, `CAMOFOX_URL`) **self-repair on every (re)start**, which
means an npm/Hermes update that clobbers `node_modules` heals itself on the next restart. Heavy
deps (the package itself, the `better-sqlite3` build) are WARN-logged, not rebuilt at start — if a
full wipe happens, re-run `wire-hermes-camofox.sh` once.

`boot/10-termux-services` (drop into `~/.termux/boot/`, needs the **Termux:Boot** app) starts the
runit supervisor at device boot so the service comes up without a login shell.

## Hermes config

- `CAMOFOX_URL=http://localhost:9377` in `~/.hermes/.env` (the wiring script adds it)
- `browser.cloud_provider: camofox` in `~/.hermes/config.yaml`
- `hermes doctor` → `✓ browser`

## Naming

"Camofox" (`@askjo/camofox-browser`, the HTTP server) is **not** the same as "Camoufox" (daijro's
anti-detect Firefox). The server just wraps Camoufox.

## License

MIT
