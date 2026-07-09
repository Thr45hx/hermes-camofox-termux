#!/data/data/com.termux/files/usr/bin/bash
# Self-heal the camofox-browser Termux patches. Runs at every server (re)start,
# so a Hermes/npm update that clobbers node_modules is auto-repaired on the next
# start. Only FAST, idempotent file ops here — no npm install, no native builds
# (those are heavy: if they're missing we warn and point at wire-hermes-camofox.sh).
# Exit 0 always (never block server start); real breakage is logged as WARN.
CF=/data/data/com.termux/files/home/browsers/camoufox
HERMES=/data/data/com.termux/files/home/.hermes/hermes-agent
NM="$HERMES/node_modules"
CB="$NM/@askjo/camofox-browser"
warn(){ echo "[ensure-camofox] WARN: $*" >&2; }

# --- heavy deps: check only, warn (don't build at start/boot) ---
if [ ! -d "$CB" ]; then
  warn "@askjo/camofox-browser missing — run $CF/wire-hermes-camofox.sh"; exit 0
fi
if [ ! -f "$NM/better-sqlite3/build/Release/better_sqlite3.node" ]; then
  warn "better-sqlite3 native module missing (webgl fingerprint) — run $CF/wire-hermes-camofox.sh"
fi

# --- light patches: re-apply idempotently ---
# impit stub
IMPIT="$NM/impit/index.wrapper.js"
if [ -f "$IMPIT" ] && ! grep -q "impit stub (Termux)" "$IMPIT" 2>/dev/null; then
  [ -f "$IMPIT.orig" ] || cp "$IMPIT" "$IMPIT.orig"
  cat > "$IMPIT" <<'EOF'
'use strict';
class Impit { constructor(o){ this.options=o||{}; } async fetch(){ throw new Error('impit stub (Termux): geoip unavailable — run without geoip.'); } }
module.exports = { Impit, ImpitOptions: {}, HttpMethod: {} };
EOF
  echo "[ensure-camofox] re-applied impit stub"
fi

# server.js: force headless (kill the broken Xvfb path)
SRV="$CB/server.js"
if [ -f "$SRV" ] && ! grep -q "Xvfb disabled (Termux native)" "$SRV"; then
  [ -f "$SRV.orig" ] || cp "$SRV" "$SRV.orig"
  python3 - "$SRV" <<'PY' && echo "[ensure-camofox] re-applied headless patch"
import sys
p=sys.argv[1]; s=open(p).read()
old="  createVirtualDisplay: () => new VirtualDisplay(),"
new="  createVirtualDisplay: () => { throw new Error('Xvfb disabled (Termux native): using true headless'); },"
if old in s: open(p,'w').write(s.replace(old,new,1))
else: sys.exit(1)
PY
fi

# cjroot install dir (wrapper + version + properties)
CJROOT="$CF/cjroot"; mkdir -p "$CJROOT"
if ! grep -q "run-bin/camoufox-bin" "$CJROOT/camoufox-bin" 2>/dev/null; then
  cat > "$CJROOT/camoufox-bin" <<EOF
#!/data/data/com.termux/files/usr/bin/sh
exec env -u LD_PRELOAD -u LD_PRELOAD_64 -u LD_PRELOAD_32 \\
  LD_LIBRARY_PATH="$CF/run-bin:$CF/debian-lib" "$CF/run-bin/camoufox-bin" "\$@"
EOF
  chmod +x "$CJROOT/camoufox-bin"; echo "[ensure-camofox] rewrote cjroot wrapper"
fi
[ -f "$CJROOT/version.json" ] || printf '{"version":"150.0.2","release":"beta.25"}\n' > "$CJROOT/version.json"
[ -e "$CJROOT/properties.json" ] || ln -sf "$CF/properties.json" "$CJROOT/properties.json"

# Hermes env
grep -q "^CAMOFOX_URL=" "$HOME/.hermes/.env" 2>/dev/null || echo "CAMOFOX_URL=http://localhost:9377" >> "$HOME/.hermes/.env"
exit 0
