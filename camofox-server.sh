#!/data/data/com.termux/files/usr/bin/bash
# Camofox browser server (@askjo/camofox-browser) wired to our native Camoufox.
# Serves the HTTP API Hermes' "Camofox" browser provider calls (CAMOFOX_URL).
set -euo pipefail
CF=/data/data/com.termux/files/home/browsers/camoufox
HERMES=/data/data/com.termux/files/home/.hermes/hermes-agent
export CAMOFOX_PORT="${CAMOFOX_PORT:-9377}"
export CAMOUFOX_INSTALL_DIR="$CF/cjroot"            # our version.json/properties.json/wrapper
export NODE_OPTIONS="--require $CF/tools/pw-android-patch.cjs"   # android->linux for playwright
export NODE_PATH="$HERMES/node_modules"
# self-heal: re-apply the Termux node_modules patches if an npm/Hermes update clobbered them
"$CF/ensure-camofox-patches.sh" || true
cd "$HERMES"
exec node "$HERMES/node_modules/@askjo/camofox-browser/server.js"
