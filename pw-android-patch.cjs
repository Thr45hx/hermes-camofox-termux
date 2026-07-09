// Termux/Android: Node reports process.platform === "android", which playwright-core
// and camoufox-js reject / mis-detect. Force "linux" so they treat this as a normal
// glibc Linux host. Our Camoufox binary is a linux-arm64 glibc build, so this is correct.
'use strict';
const os = require('os');
try { Object.defineProperty(process, 'platform', { value: 'linux', configurable: true }); } catch (e) {}
const _plat = os.platform.bind(os);
os.platform = () => 'linux';
