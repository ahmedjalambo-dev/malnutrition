// Offline support for the web version (iPhone "Add to Home Screen").
//
// Every app file is saved on the device; after that the app is answered from
// those copies, so it works without internet. The app makes no other network
// calls. tool/build_web.ps1 fills in the version and the file list at build
// time. Tests: node tool/sw_test.mjs
//
// - Files are saved one by one. If the connection drops or the app is closed,
//   the next try downloads only what is missing.
// - A file that did not change is copied from the version already on the
//   device instead of being downloaded again.
// - Every file is checked against its SHA-256, so files of two versions are
//   never mixed and a Wi-Fi login page is never saved as an app file.
// - A new version waits until the page asks for it ("Update", or the next
//   opening), so files never change while the app is loading.

const PREFIX = 'malnutrition-';
const APP_PREFIX = PREFIX + 'app-';
const CACHE = APP_PREFIX + '__CACHE_VERSION__';

// [path, SHA-256, size, size when compressed for download]
const FILES = __PRECACHE__;

// Saved last: marks a version whose files are all on the device.
const COMPLETE = '__complete__';

// The app opens without these; if one goes missing it is fetched quietly.
const OPTIONAL = /(NOTICES|OFL\.txt|\.png|manifest\.json)$/;

const PARALLEL = 4;
const RETRY_DELAYS = [1000, 3000];
const STALL_MS = 30000;

const urlOf = (path) => new URL(path, self.registration.scope).href;
const wait = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

// reason: 'network' (try again later), 'mismatch' (the server has another
// version, or something else answered), 'storage' (the device cannot save).
class SaveError extends Error {
  constructor(reason, message) {
    super(message);
    this.reason = reason;
  }
}
const reasonOf = (error) => (error instanceof SaveError ? error.reason : 'storage');

async function sha256(bytes) {
  const digest = await crypto.subtle.digest('SHA-256', bytes);
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, '0')).join('');
}

async function tellPages(message) {
  const pages = await self.clients.matchAll({ includeUncontrolled: true, type: 'window' });
  for (const page of pages) page.postMessage(message);
}

async function missingFiles(cache) {
  const saved = new Set((await cache.keys()).map((request) => request.url));
  return FILES.filter(([path]) => !saved.has(urlOf(path)));
}

// The same file from another version on this device, if it did not change.
async function fromOtherVersion(path, hash) {
  for (const key of await caches.keys()) {
    if (!key.startsWith(PREFIX) || key === CACHE) continue;
    const saved = await (await caches.open(key)).match(urlOf(path));
    if (!saved) continue;
    const bytes = await saved.arrayBuffer();
    if (await sha256(bytes) === hash) return { bytes, type: saved.headers.get('Content-Type') };
  }
  return null;
}

// One download. Gives up when nothing arrives for STALL_MS.
async function download(path, cacheMode, onBytes) {
  const abort = new AbortController();
  let timer;
  const alive = () => {
    clearTimeout(timer);
    timer = setTimeout(() => abort.abort(), STALL_MS);
  };
  try {
    alive();
    const response = await fetch(urlOf(path), { cache: cacheMode, signal: abort.signal });
    if (!response.ok) {
      const temporary = response.status >= 500 || response.status === 429 || response.status === 408;
      throw new SaveError(temporary ? 'network' : 'mismatch', `${path}: ${response.status}`);
    }
    const type = response.headers.get('Content-Type');
    if (!response.body) return { bytes: await response.arrayBuffer(), type };
    const reader = response.body.getReader();
    const parts = [];
    let received = 0;
    for (;;) {
      const { done, value } = await reader.read();
      if (done) break;
      alive();
      parts.push(value);
      received += value.length;
      onBytes(received);
    }
    const bytes = new Uint8Array(received);
    let offset = 0;
    for (const part of parts) {
      bytes.set(part, offset);
      offset += part.length;
    }
    return { bytes: bytes.buffer, type };
  } catch (error) {
    throw error instanceof SaveError ? error : new SaveError('network', `${path}: ${error}`);
  } finally {
    clearTimeout(timer);
  }
}

// 'no-cache' asks the server whether the browser's copy is still current.
// If the content is still wrong, 'reload' skips the browser's copy.
async function downloadChecked(path, hash, onBytes) {
  let networkErrors = 0;
  let mode = 'no-cache';
  for (;;) {
    try {
      const file = await download(path, mode, onBytes);
      if (await sha256(file.bytes) === hash) return file;
      throw new SaveError('mismatch', `${path}: other content`);
    } catch (error) {
      onBytes(0);
      if (error.reason === 'mismatch' && mode === 'no-cache') {
        mode = 'reload';
      } else if (error.reason === 'network' && networkErrors < RETRY_DELAYS.length) {
        await wait(RETRY_DELAYS[networkErrors++]);
      } else {
        throw error;
      }
    }
  }
}

async function saveAll() {
  const cache = await caches.open(CACHE);
  const missing = await missingFiles(cache);
  const total = FILES.reduce((sum, file) => sum + file[3], 0);
  let saved = total - missing.reduce((sum, file) => sum + file[3], 0);
  const arriving = new Map();
  let lastReport = 0;

  const report = (now) => {
    if (!now && Date.now() - lastReport < 150) return;
    lastReport = Date.now();
    let done = saved;
    for (const bytes of arriving.values()) done += bytes;
    tellPages({ type: 'malnutrition-progress', done: Math.min(done, total), total }).catch(() => {});
  };
  report(true);

  // Small files first: they are finished, and kept, soonest.
  const queue = [...missing].sort((a, b) => a[3] - b[3]);
  let failure = null;
  const saveNext = async () => {
    while (queue.length > 0 && !failure) {
      const [path, hash, size, compressed] = queue.shift();
      try {
        const file = await fromOtherVersion(path, hash) ??
          await downloadChecked(path, hash, (bytes) => {
            arriving.set(path, size > 0 ? compressed * Math.min(1, bytes / size) : 0);
            report(false);
          });
        const headers = { 'Content-Type': file.type || 'application/octet-stream' };
        await cache.put(urlOf(path), new Response(file.bytes, { headers }));
        saved += compressed;
      } catch (error) {
        failure ??= error;
      }
      arriving.delete(path);
      report(false);
    }
  };
  await Promise.all(Array.from({ length: PARALLEL }, saveNext));
  if (failure) throw failure;

  await cache.put(urlOf(COMPLETE), new Response('1'));
  report(true);
}

// One save at a time, however many pages ask.
let saving = null;
function save() {
  saving ??= saveAll().finally(() => { saving = null; });
  return saving;
}

// Version 1.2.0 and older cannot ask a waiting version to start, so after
// those the new version starts by itself (their page then shows "Update").
async function replacesOldFormat() {
  if (!self.registration.active) return false;
  for (const key of await caches.keys()) {
    if (key.startsWith(APP_PREFIX) && await (await caches.open(key)).match(urlOf(COMPLETE))) return false;
  }
  return true;
}

self.addEventListener('install', (event) => {
  event.waitUntil((async () => {
    try {
      const startNow = await replacesOldFormat();
      await save();
      if (startNow) await self.skipWaiting();
    } catch (error) {
      await tellPages({ type: 'malnutrition-failed', reason: reasonOf(error) }).catch(() => {});
      throw error;
    }
  })());
});

// A new version replaces the old copies.
self.addEventListener('activate', (event) => {
  event.waitUntil((async () => {
    for (const key of await caches.keys()) {
      if (key.startsWith(PREFIX) && key !== CACHE) await caches.delete(key);
    }
    await self.clients.claim();
  })());
});

// Questions from the loading screen (web/index.html).
self.addEventListener('message', (event) => {
  const reply = (answer) => event.ports[0]?.postMessage(answer);
  switch (event.data?.type) {
    case 'check': // can the app open from the saved files?
      event.waitUntil(caches.open(CACHE).then(missingFiles).then((missing) => {
        const complete = missing.every(([path]) => OPTIONAL.test(path));
        reply({ complete });
        if (complete && missing.length > 0) return save();
      }).catch(() => reply({ complete: false })));
      break;
    case 'save': // download what is missing
      event.waitUntil(save()
        .then(() => reply({ ok: true }), (error) => reply({ ok: false, reason: reasonOf(error) })));
      break;
    case 'activate':
      event.waitUntil(self.skipWaiting());
      break;
  }
});

// Saved copy first; the network only for a file that is not saved.
async function answer(request) {
  try {
    const cache = await caches.open(CACHE);
    const saved = await cache.match(request, { ignoreSearch: true }) ??
      (request.mode === 'navigate' ? await cache.match(urlOf('index.html')) : undefined);
    if (saved) return saved;
  } catch (_) {
    // Storage not readable: use the network.
  }
  return fetch(request);
}

self.addEventListener('fetch', (event) => {
  const request = event.request;
  if (request.method !== 'GET') return;
  if (new URL(request.url).origin !== self.location.origin) return;
  event.respondWith(answer(request));
});
