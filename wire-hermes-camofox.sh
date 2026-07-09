#!/data/data/com.termux/files/usr/bin/bash
# Wire Hermes' "Camofox" browser provider to our native Termux Camoufox.
#
# Prereq: Camoufox itself already works natively (fix_relr.py + patch_glibc_seccomp.py;
# see HANDOFF). This script installs @askjo/camofox-browser (the HTTP server Hermes
# talks to via CAMOFOX_URL) and applies the Termux fixes it needs. Idempotent.
#
# The chain: Hermes -> HTTP :9377 -> @askjo/camofox-browser -> camoufox-js + playwright-core
#            -> our patched native Camoufox (headless).
set -euo pipefail
CF=/data/data/com.termux/files/home/browsers/camoufox
HERMES=/data/data/com.termux/files/home/.hermes/hermes-agent
NM="$HERMES/node_modules"

echo "[1/6] install @askjo/camofox-browser (no scripts; avoids the doomed ARM64 browser download)"
cd "$HERMES"
[ -d "$NM/@askjo/camofox-browser" ] || npm install @askjo/camofox-browser --workspaces=false --ignore-scripts --no-audit --no-fund

echo "[2/6] build better-sqlite3 (native; needed for webgl fingerprint sampling)"
if [ ! -f "$NM/better-sqlite3/build/Release/better_sqlite3.node" ]; then
  ( cd "$NM/better-sqlite3"
    GYP_DEFINES="android_ndk_path=/data/data/com.termux/files/usr" CC=clang CXX=clang++ \
      npx --no-install node-gyp rebuild --release )
fi

echo "[3/6] stub impit (native Rust HTTP addon, no android-arm64 prebuild; only used for optional geoip)"
IMPIT="$NM/impit/index.wrapper.js"
if ! grep -q "impit stub (Termux)" "$IMPIT" 2>/dev/null; then
  [ -f "$IMPIT.orig" ] || cp "$IMPIT" "$IMPIT.orig"
  cat > "$IMPIT" <<'EOF'
'use strict';
class Impit { constructor(o){ this.options=o||{}; } async fetch(){ throw new Error('impit stub (Termux): geoip unavailable — run without geoip.'); } }
module.exports = { Impit, ImpitOptions: {}, HttpMethod: {} };
EOF
fi

echo "[4/6] force headless in the server (its Xvfb virtual-display path is broken on Termux)"
SRV="$NM/@askjo/camofox-browser/server.js"
if ! grep -q "Xvfb disabled (Termux native)" "$SRV"; then
  [ -f "$SRV.orig" ] || cp "$SRV" "$SRV.orig"
  python3 - "$SRV" <<'PY'
import sys
p=sys.argv[1]; s=open(p).read()
old="  createVirtualDisplay: () => new VirtualDisplay(),"
new="  createVirtualDisplay: () => { throw new Error('Xvfb disabled (Termux native): using true headless'); },"
assert old in s; open(p,'w').write(s.replace(old,new,1))
PY
fi

echo "[5/6] install-dir for camoufox-js (wrapper binary + version.json + properties.json)"
CJROOT="$CF/cjroot"; mkdir -p "$CJROOT"
cat > "$CJROOT/camoufox-bin" <<EOF
#!/data/data/com.termux/files/usr/bin/sh
exec env -u LD_PRELOAD -u LD_PRELOAD_64 -u LD_PRELOAD_32 \\
  LD_LIBRARY_PATH="$CF/run-bin:$CF/debian-lib" "$CF/run-bin/camoufox-bin" "\$@"
EOF
chmod +x "$CJROOT/camoufox-bin"
printf '{"version":"150.0.2","release":"beta.25"}\n' > "$CJROOT/version.json"
ln -sf "$CF/properties.json" "$CJROOT/properties.json"

echo "[6/6] Hermes config: CAMOFOX_URL + provider"
grep -q "^CAMOFOX_URL=" "$HOME/.hermes/.env" 2>/dev/null || echo "CAMOFOX_URL=http://localhost:9377" >> "$HOME/.hermes/.env"

echo "DONE. Start the server:  $CF/camofox-server.sh   (or via runit service camofox-server)"
echo "Hermes' browser tools now route through it (config.yaml browser.cloud_provider: camofox)."
