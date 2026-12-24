// Offline support for the web version (iPhone "Add to Home Screen").
//
// Every app file is saved on the device; after that the app is answered from
// those copies, so it works without internet. The app makes no other network
// calls. tool/build_web.ps1 fills in the version and the file list at build
// time. Tests: node tool/sw_test.mjs
//
// - Files are saved one by one. If the connection drops or the app is closed,
//   the next try downloads only what is missing.
// - Large files (the engine and the app code) come in parts. Each part is
//   saved as soon as it is checked, so a drop costs a part, not the whole
//   file. When all parts are here they are joined into the original file.
// - Files the app opens without (licences, icons) are not part of the first
//   download; the page asks for them after the app's first screen.
// - A file that did not change is copied from the version already on the
//   device instead of being downloaded again.
// - Every file is checked against its SHA-256, so files of two versions are
//   never mixed and a Wi-Fi login page is never saved as an app file.
// - A new version waits until the page asks for it ("Update", or the next
//   opening), so files never change while the app is loading.

const PREFIX = 'malnutrition-';
const APP_PREFIX = PREFIX + 'app-';
const CACHE = APP_PREFIX + '__CACHE_VERSION__';

// [path, SHA-256, size, size when compressed for download, parts]
// parts: only for large files; each part is [path, SHA-256, size, compressed].
const FILES = __PRECACHE__;

// The app opens and works offline without these; they are fetched quietly.
const OPTIONAL = /(^|\/)(NOTICES|OFL\.txt)$|^icons\/|^(favicon\.png|manifest\.json)$/;
const REQUIRED_FILES = FILES.filter(([path]) => !OPTIONAL.test(path));
const OPTIONAL_FILES = FILES.filter(([path]) => OPTIONAL.test(path));

// Saved last: marks a version whose required files are all on the device.
const COMPLETE = '__complete__';

// A joined file has no server answer to take the type from. The browser
// needs the right one, above all for the engine.
const TYPES = { wasm: 'application/wasm', js: 'text/javascript' };

const PARALLEL = 4;
const PARALLEL_PARTS = 2; // fewer unfinished parts are lost when it drops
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

async function savedUrls(cache) {
  return new Set((await cache.keys()).map((request) => request.url));
}

function store(cache, path, { bytes, type }) {
  const headers = { 'Content-Type': type || 'application/octet-stream' };
  return cache.put(urlOf(path), new Response(bytes, { headers }));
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

// Makes the original file from its saved parts, then deletes the parts.
async function joinParts(cache, [path, hash, size, , parts]) {
  const bytes = new Uint8Array(size);
  let offset = 0;
  let damaged = false;
  for (const [part, partHash, partSize] of parts) {
    const saved = await (await cache.match(urlOf(part)))?.arrayBuffer();
    if (saved && await sha256(saved) === partHash) {
      bytes.set(new Uint8Array(saved), offset);
    } else {
      // Damaged on the device: the next try downloads this part again.
      await cache.delete(urlOf(part));
      damaged = true;
    }
    offset += partSize;
  }
  if (damaged || await sha256(bytes) !== hash) {
    throw new SaveError('mismatch', `${path}: parts do not make the file`);
  }
  await store(cache, path, { bytes, type: TYPES[path.split('.').pop()] });
  for (const [part] of parts) await cache.delete(urlOf(part));
}

// Saves the required files.
async function saveAll() {
  const cache = await caches.open(CACHE);
  const saved = await savedUrls(cache);
  const isSaved = ([path]) => saved.has(urlOf(path));
  const keep = async (file, content) => {
    await store(cache, file[0], content);
    saved.add(urlOf(file[0]));
  };

  // Progress in compressed bytes. A split file counts its saved parts.
  const sum = (files, size) => files.reduce((total, file) => total + size(file), 0);
  const savedSize = (file) => (isSaved(file) ? file[3] : sum(file[4] ?? [], savedSize));
  const total = sum(REQUIRED_FILES, (file) => file[3]);
  const arriving = new Map();
  let lastReport = 0;
  const report = (now) => {
    if (!now && Date.now() - lastReport < 150) return;
    lastReport = Date.now();
    let done = sum(REQUIRED_FILES, savedSize);
    for (const bytes of arriving.values()) done += bytes;
    tellPages({ type: 'malnutrition-progress', done: Math.min(done, total), total }).catch(() => {});
  };
  report(true);

  const queue = [];
  const split = [];
  for (const file of REQUIRED_FILES) {
    const [path, hash, , , parts] = file;
    if (isSaved(file)) {
      // Closed just after joining: the parts are not needed any more.
      for (const part of parts ?? []) if (isSaved(part)) await cache.delete(urlOf(part[0]));
    } else if (!parts) {
      queue.push(file);
    } else {
      const same = await fromOtherVersion(path, hash);
      if (same) {
        await keep(file, same);
        for (const part of parts) if (isSaved(part)) await cache.delete(urlOf(part[0]));
      } else {
        split.push(file);
        queue.push(...parts.filter((part) => !isSaved(part)));
      }
    }
  }

  // Small files first: they are finished, and kept, soonest.
  queue.sort((a, b) => a[3] - b[3]);
  let failure = null;
  const partPaths = new Set(split.flatMap((file) => file[4].map(([path]) => path)));
  const saveNext = async (_, line) => {
    while (queue.length > 0 && !failure) {
      if (line >= PARALLEL_PARTS && partPaths.has(queue[0][0])) return;
      const file = queue.shift();
      const [path, hash, size, compressed] = file;
      try {
        await keep(file, await fromOtherVersion(path, hash) ??
          await downloadChecked(path, hash, (bytes) => {
            arriving.set(path, size > 0 ? compressed * Math.min(1, bytes / size) : 0);
            report(false);
          }));
      } catch (error) {
        failure ??= error;
      }
      arriving.delete(path);
      report(false);
    }
  };
  await Promise.all(Array.from({ length: PARALLEL }, saveNext));
  if (failure) throw failure;
  for (const file of split) {
    await joinParts(cache, file);
    saved.add(urlOf(file[0]));
  }

  // The older version is deleted when this one starts, so its unchanged
  // optional files are taken over now. No download, and no reason to fail.
  try {
    for (const file of OPTIONAL_FILES) {
      const same = isSaved(file) ? null : await fromOtherVersion(file[0], file[1]);
      if (same) await keep(file, same);
    }
  } catch (_) {}

  await cache.put(urlOf(COMPLETE), new Response('1'));
  report(true);
}

// Licences and icons, after the app has opened. Failing is fine: the page
// asks again on the next opening.
async function saveOptional() {
  const cache = await caches.open(CACHE);
  const saved = await savedUrls(cache);
  for (const [path, hash] of OPTIONAL_FILES) {
    if (saved.has(urlOf(path))) continue;
    try {
      await store(cache, path, await downloadChecked(path, hash, () => {}));
    } catch (error) {
      if (reasonOf(error) !== 'mismatch') return;
    }
  }
}

// One save at a time, however many pages ask.
let saving = null;
function save() {
  saving ??= saveAll().finally(() => { saving = null; });
  return saving;
}
let savingOptional = null;
function saveOptionalOnce() {
  savingOptional ??= saveOptional().catch(() => {}).finally(() => { savingOptional = null; });
  return savingOptional;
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
      event.waitUntil(caches.open(CACHE).then(savedUrls).then((saved) => {
        reply({ complete: REQUIRED_FILES.every(([path]) => saved.has(urlOf(path))) });
      }).catch(() => reply({ complete: false })));
      break;
    case 'save': // download what is missing
      event.waitUntil(save()
        .then(() => reply({ ok: true }), (error) => reply({ ok: false, reason: reasonOf(error) })));
      break;
    case 'optional': // the app is open: fetch what it did not wait for
      event.waitUntil(saveOptionalOnce());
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
