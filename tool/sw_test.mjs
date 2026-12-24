// Tests of the offline copy, web/sw.js, in a small simulated browser (no
// network, no packages). Run from anywhere: node tool/sw_test.mjs
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import vm from 'node:vm';

const source = readFileSync(new URL('../web/sw.js', import.meta.url), 'utf8');
const SCOPE = 'https://nurses.test/app/';
const url = (path) => new URL(path, SCOPE).href;
const sha = (text) => createHash('sha256').update(text).digest('hex');

const V1 = {
  'index.html': '<html>one</html>',
  'main.dart.js': 'code one '.repeat(500),
  'engine.wasm': 'engine '.repeat(3000),
  'font.ttf': 'font '.repeat(100),
  'NOTICES': 'licences',
};
const V2 = { ...V1, 'index.html': '<html>two</html>', 'main.dart.js': 'code two '.repeat(500) };
// What the first opening waits for.
const REQUIRED = Object.keys(V1).filter((path) => path !== 'NOTICES');

// Large files in parts, as tool/build_web.ps1 makes them.
const PART = 4096;
function partsOf(path, body) {
  const dot = path.lastIndexOf('.');
  const parts = {};
  for (let i = 0; i * PART < body.length; i++) {
    parts[`${path.slice(0, dot)}.part-${String(i).padStart(3, '0')}${path.slice(dot)}`] = body.slice(i * PART, (i + 1) * PART);
  }
  return parts;
}
const SPLIT = ['engine.wasm', 'main.dart.js'];
const BIG1 = {
  ...V1,
  'engine.wasm': Array.from({ length: 5000 }, (_, i) => `engine ${i} `).join(''),
  'main.dart.js': Array.from({ length: 1500 }, (_, i) => `one ${i} `).join(''),
};
const BIG2 = { ...BIG1, 'index.html': '<html>two</html>', 'main.dart.js': Array.from({ length: 1500 }, (_, i) => `two ${i} `).join('') };
const partNames = (files, path) => Object.keys(partsOf(path, files[path]));
const withParts = (files) => Object.assign({}, files, ...SPLIT.map((path) => partsOf(path, files[path])));

class FakeCache {
  constructor(order) { this.items = new Map(); this.order = order; }
  async put(key, response) {
    const type = response.headers.get('Content-Type');
    this.items.set(key, { body: await response.arrayBuffer(), type });
    this.order.push(key);
  }
  async match(request, { ignoreSearch } = {}) {
    let key = typeof request === 'string' ? request : request.url;
    if (ignoreSearch) key = key.split('?')[0];
    const item = this.items.get(key);
    return item && new Response(item.body, { headers: item.type ? { 'Content-Type': item.type } : {} });
  }
  async delete(key) { return this.items.delete(key); }
  async keys() { return [...this.items.keys()].map((u) => ({ url: u })); }
}

// One phone and one server. The saved files (disk) outlive the workers.
class Phone {
  disk = new Map();
  order = [];
  server = {};
  online = true;
  fetched = [];
  messages = [];
  active = null;
  /** Lets a test answer a request itself: (path, cacheMode) => Response? */
  intercept = null;

  cache(name) {
    if (!this.disk.has(name)) this.disk.set(name, new FakeCache(this.order));
    return this.disk.get(name);
  }

  async fetch(target, { cache, signal } = {}) {
    const path = (typeof target === 'string' ? target : target.url).slice(SCOPE.length);
    this.fetched.push(path);
    const own = await this.intercept?.(path, cache, signal);
    if (own) return own;
    if (!this.online) throw new TypeError('Failed to fetch');
    const body = this.server[path];
    return body === undefined ? new Response('', { status: 404 })
      : new Response(body, { headers: { 'Content-Type': 'text/test' } });
  }

  /** Loads sw.js, filled as tool/build_web.ps1 does. split: files in parts. */
  worker(version, files, split = []) {
    const entry = ([p, body]) => [p, sha(body), body.length, Math.ceil(body.length / 3)];
    const list = Object.entries(files).map(([path, body]) => {
      const file = entry([path, body]);
      if (split.includes(path)) {
        const parts = Object.entries(partsOf(path, body)).map(entry);
        file[3] = parts.reduce((sum, part) => sum + part[3], 0);
        file.push(parts);
      }
      return file;
    });
    const code = source.replace('__CACHE_VERSION__', version).replace('__PRECACHE__', () => JSON.stringify(list));
    const handlers = {};
    const worker = { skipped: false, claimed: false };
    const phone = this;
    const self = {
      location: new URL(SCOPE),
      registration: { scope: SCOPE, get active() { return phone.active; } },
      clients: {
        matchAll: async () => [{ postMessage: (m) => phone.messages.push(m) }],
        claim: async () => { worker.claimed = true; },
      },
      skipWaiting: async () => { worker.skipped = true; },
      addEventListener: (type, handler) => { handlers[type] = handler; },
    };
    vm.runInNewContext(code, {
      self, Response, URL, AbortController, Uint8Array, Date, Math, Promise, crypto, clearTimeout,
      // Waiting times are shortened, their order is kept.
      setTimeout: (fn, ms) => setTimeout(fn, ms / 100),
      fetch: (target, options) => phone.fetch(target, options),
      caches: {
        open: async (name) => phone.cache(name),
        keys: async () => [...phone.disk.keys()],
        delete: async (name) => phone.disk.delete(name),
      },
    });
    const run = async (type, event = {}) => {
      const jobs = [];
      handlers[type]({ ...event, waitUntil: (job) => jobs.push(job) });
      await Promise.all(jobs);
    };
    worker.install = () => run('install');
    worker.activate = async () => { await run('activate'); phone.active = worker; };
    worker.ask = async (type) => {
      let answer;
      await run('message', { data: { type }, ports: [{ postMessage: (m) => { answer = m; } }] });
      return answer;
    };
    worker.get = async (path, mode = 'no-cors') => {
      let response;
      handlers.fetch({ request: { method: 'GET', url: url(path), mode }, respondWith: (r) => { response = r; } });
      return (await response).text();
    };
    return worker;
  }

  async installed(version, files, split = []) {
    this.server = split.length > 0 ? withParts(files) : files;
    const worker = this.worker(version, files, split);
    await worker.install();
    await worker.activate();
    this.fetched.length = 0;
    this.messages.length = 0;
    return worker;
  }

  savedIn(name) {
    return [...(this.disk.get(name)?.items.keys() ?? [])].map((u) => u.slice(SCOPE.length)).sort();
  }
}

const progress = (phone) => phone.messages.filter((m) => m.type === 'malnutrition-progress');
const failures = (phone) => phone.messages.filter((m) => m.type === 'malnutrition-failed').map((m) => m.reason);

test('first install saves every required file, with progress up to 100%, then works offline', async () => {
  const phone = new Phone();
  phone.server = V1;
  const worker = phone.worker('v1', V1);
  await worker.install();
  await worker.activate();
  assert.deepEqual(phone.savedIn('malnutrition-app-v1'), [...REQUIRED, '__complete__'].sort());
  const steps = progress(phone);
  assert.equal(steps[0].done, 0);
  assert.equal(steps.at(-1).done, steps.at(-1).total);
  assert.ok(worker.claimed);

  phone.online = false;
  assert.deepEqual({ ...await worker.ask('check') }, { complete: true });
  for (const path of REQUIRED) assert.equal(await worker.get(path), V1[path]);
  assert.equal(await worker.get('', 'navigate'), V1['index.html']);
  assert.equal(await worker.get('?source=icon', 'navigate'), V1['index.html']);
  assert.equal(await worker.get('font.ttf?v=1'), V1['font.ttf']);
});

test('the content type is kept (the engine needs it)', async () => {
  const phone = new Phone();
  await phone.installed('v1', V1);
  assert.equal((await phone.cache('malnutrition-app-v1').match(url('engine.wasm'))).headers.get('Content-Type'), 'text/test');
});

test('interrupted install keeps finished files and continues with the rest', async () => {
  const phone = new Phone();
  phone.server = V1;
  phone.intercept = (path) => { if (path === 'engine.wasm') throw new TypeError('connection lost'); };
  await assert.rejects(phone.worker('v1', V1).install());
  assert.deepEqual(failures(phone), ['network']);
  const kept = phone.savedIn('malnutrition-app-v1');
  assert.ok(kept.length >= 2 && !kept.includes('engine.wasm') && !kept.includes('__complete__'));

  phone.intercept = null;
  phone.fetched.length = 0;
  phone.messages.length = 0;
  await phone.worker('v1', V1).install();
  assert.deepEqual(phone.fetched.sort(), REQUIRED.filter((p) => !kept.includes(p)).sort());
  assert.ok(progress(phone)[0].done > 0, 'progress continues, not from zero');
});

test('a short drop is retried without failing', async () => {
  const phone = new Phone();
  phone.server = V1;
  let drops = 2;
  phone.intercept = (path) => {
    if (path === 'main.dart.js' && drops-- > 0) throw new TypeError('connection lost');
  };
  await phone.worker('v1', V1).install();
  assert.deepEqual(failures(phone), []);
});

test('a download that stops arriving is given up, not waited for forever', async () => {
  const phone = new Phone();
  phone.server = V1;
  phone.intercept = (path, _, signal) => path === 'engine.wasm' && new Response(new ReadableStream({
    start(stream) {
      stream.enqueue(new TextEncoder().encode('engine '));
      signal.addEventListener('abort', () => stream.error(new Error('aborted')));
    },
  }));
  await assert.rejects(phone.worker('v1', V1).install());
  assert.deepEqual(failures(phone), ['network']);
});

test('small files are saved first', async () => {
  const phone = new Phone();
  phone.server = V1;
  await phone.worker('v1', V1).install();
  assert.equal(phone.order.at(-2), url('engine.wasm'));
});

test('an update downloads only changed files and waits', async () => {
  const phone = new Phone();
  const old = await phone.installed('v1', V1);
  phone.server = V2;
  const next = phone.worker('v2', V2);
  await next.install();
  assert.deepEqual(phone.fetched.sort(), ['index.html', 'main.dart.js']);
  assert.equal(next.skipped, false);
  // The running version keeps answering from its own files.
  assert.equal(await old.get('main.dart.js'), V1['main.dart.js']);

  await next.ask('activate');
  assert.equal(next.skipped, true);
  await next.activate();
  assert.deepEqual([...phone.disk.keys()], ['malnutrition-app-v2']);
  phone.online = false;
  assert.equal(await next.get('main.dart.js'), V2['main.dart.js']);
  assert.equal(await next.get('engine.wasm'), V2['engine.wasm']);
});

test('from version 1.2.0: unchanged files are copied and it starts by itself', async () => {
  const phone = new Phone();
  for (const [path, body] of [['./', V1['index.html']], ...Object.entries(V1)]) {
    await phone.cache('malnutrition-0123456789ab').put(url(path), new Response(body, { headers: { 'Content-Type': 'text/old' } }));
  }
  phone.active = {};
  phone.server = V2;
  phone.intercept = (path) => { if (path === 'main.dart.js') throw new TypeError('connection lost'); };
  const first = phone.worker('v2', V2);
  await assert.rejects(first.install());
  assert.equal(first.skipped, false, 'never starts incomplete');
  assert.ok(phone.disk.has('malnutrition-0123456789ab'), 'the old version stays usable');

  phone.intercept = null;
  phone.fetched.length = 0;
  const second = phone.worker('v2', V2);
  await second.install();
  assert.deepEqual(phone.fetched, ['main.dart.js']);
  assert.equal(second.skipped, true);
  await second.activate();
  assert.deepEqual([...phone.disk.keys()], ['malnutrition-app-v2']);
});

test('an old copy in the browser is skipped, the right one is fetched again', async () => {
  const phone = new Phone();
  phone.server = V2;
  phone.intercept = (path, mode) => path === 'main.dart.js' && mode !== 'reload' && new Response(V1[path]);
  const worker = phone.worker('v2', V2);
  await worker.install();
  assert.equal(await worker.get('main.dart.js'), V2['main.dart.js']);
});

test('wrong content (Wi-Fi login page, other version) is never saved', async () => {
  const phone = new Phone();
  phone.intercept = () => new Response('<html>Please log in</html>');
  await assert.rejects(phone.worker('v1', V1).install());
  assert.deepEqual(phone.savedIn('malnutrition-app-v1'), []);
  assert.deepEqual(failures(phone), ['mismatch']);
});

test('server errors: 404 means another version, 503 means try later', async () => {
  for (const [status, reason] of [[404, 'mismatch'], [503, 'network']]) {
    const phone = new Phone();
    phone.intercept = () => new Response('', { status });
    await assert.rejects(phone.worker('v1', V1).install());
    assert.deepEqual(failures(phone), [reason]);
  }
});

test('a full device is reported as storage', async () => {
  const phone = new Phone();
  phone.server = V1;
  phone.cache('malnutrition-app-v1').put = async () => { throw new Error('QuotaExceededError'); };
  await assert.rejects(phone.worker('v1', V1).install());
  assert.deepEqual(failures(phone), ['storage']);
});

test('a missing file is noticed and only that file is downloaded', async () => {
  const phone = new Phone();
  const worker = await phone.installed('v1', V1);
  phone.cache('malnutrition-app-v1').items.delete(url('main.dart.js'));
  phone.online = false;
  assert.equal((await worker.ask('check')).complete, false);
  assert.deepEqual({ ...await worker.ask('save') }, { ok: false, reason: 'network' });
  phone.online = true;
  phone.fetched.length = 0;
  assert.deepEqual({ ...await worker.ask('save') }, { ok: true });
  assert.deepEqual(phone.fetched, ['main.dart.js']);
  assert.equal((await worker.ask('check')).complete, true);
});

// ---- Large files in parts ----

test('large files are downloaded in parts and joined', async () => {
  const phone = new Phone();
  phone.server = withParts(BIG1);
  const worker = phone.worker('v1', BIG1, SPLIT);
  await worker.install();
  await worker.activate();
  for (const path of SPLIT) assert.ok(!phone.fetched.includes(path), `${path} itself is not downloaded`);
  // The parts are gone, the whole files are there.
  assert.deepEqual(phone.savedIn('malnutrition-app-v1'), [...REQUIRED, '__complete__'].sort());
  const cache = phone.cache('malnutrition-app-v1');
  for (const [path, type] of [['engine.wasm', 'application/wasm'], ['main.dart.js', 'text/javascript']]) {
    const saved = await cache.match(url(path));
    assert.equal(saved.headers.get('Content-Type'), type);
    assert.equal(sha(Buffer.from(await saved.arrayBuffer())), sha(BIG1[path]));
  }
  const last = progress(phone).at(-1);
  assert.equal(last.done, last.total);
});

test('a drop in a large file: only the missing parts are downloaded, progress continues', async () => {
  const names = partNames(BIG1, 'engine.wasm');
  assert.ok(names.length > 8);
  const phone = new Phone();
  phone.server = withParts(BIG1);
  // The connection is lost for good once half the engine has arrived.
  let left = 6;
  phone.intercept = (path) => {
    if (names.includes(path) && left-- <= 0) throw new TypeError('connection lost');
  };
  await assert.rejects(phone.worker('v1', BIG1, SPLIT).install());
  assert.deepEqual(failures(phone), ['network']);
  const kept = phone.savedIn('malnutrition-app-v1');
  assert.equal(kept.filter((path) => names.includes(path)).length, 6);
  const cache = phone.cache('malnutrition-app-v1');
  let savedBytes = 0;
  for (const path of kept) savedBytes += Math.ceil((await (await cache.match(url(path))).arrayBuffer()).byteLength / 3);

  // The app is closed and opened again: a new worker, the same disk.
  phone.intercept = null;
  phone.fetched.length = 0;
  phone.messages.length = 0;
  const worker = phone.worker('v1', BIG1, SPLIT);
  await worker.install();
  const all = [...REQUIRED.filter((path) => !SPLIT.includes(path)), ...SPLIT.flatMap((path) => partNames(BIG1, path))];
  assert.deepEqual(phone.fetched.sort(), all.filter((path) => !kept.includes(path)).sort());
  assert.equal(progress(phone)[0].done, savedBytes, 'saved parts count from the start');
  assert.equal(await worker.get('engine.wasm'), BIG1['engine.wasm']);
});

test('a part damaged on the way is downloaded again', async () => {
  const [, second] = partNames(BIG1, 'engine.wasm');
  const phone = new Phone();
  phone.server = withParts(BIG1);
  phone.intercept = (path, mode) => path === second && mode !== 'reload' && new Response('damaged');
  const worker = phone.worker('v1', BIG1, SPLIT);
  await worker.install();
  assert.equal(phone.fetched.filter((path) => path === second).length, 2);
  assert.equal(await worker.get('engine.wasm'), BIG1['engine.wasm']);
});

test('a part damaged on the device is found when joining and downloaded again', async () => {
  const names = partNames(BIG1, 'engine.wasm');
  const phone = new Phone();
  for (const [path, body] of Object.entries(partsOf('engine.wasm', BIG1['engine.wasm']))) {
    await phone.cache('malnutrition-app-v1').put(url(path), new Response(path === names[2] ? 'damaged' : body));
  }
  phone.server = withParts(BIG1);
  await assert.rejects(phone.worker('v1', BIG1, SPLIT).install());
  assert.deepEqual(failures(phone), ['mismatch']); // the page tries again after some seconds
  phone.fetched.length = 0;
  const worker = phone.worker('v1', BIG1, SPLIT);
  await worker.install();
  assert.deepEqual(phone.fetched, [names[2]]);
  assert.equal(await worker.get('engine.wasm'), BIG1['engine.wasm']);
});

test('closed between joining and deleting the parts: nothing is downloaded again', async () => {
  const phone = new Phone();
  phone.server = withParts(BIG1);
  await phone.worker('v1', BIG1, SPLIT).install();
  const cache = phone.cache('malnutrition-app-v1');
  await cache.delete(url('__complete__'));
  for (const [path, body] of Object.entries(partsOf('engine.wasm', BIG1['engine.wasm']))) {
    await cache.put(url(path), new Response(body));
  }
  phone.fetched.length = 0;
  await phone.worker('v1', BIG1, SPLIT).install();
  assert.deepEqual(phone.fetched, []);
  assert.deepEqual(phone.savedIn('malnutrition-app-v1'), [...REQUIRED, '__complete__'].sort());
});

test('an update copies the unchanged large file and downloads the parts of the changed one', async () => {
  const phone = new Phone();
  await phone.installed('v1', BIG1, SPLIT);
  phone.server = withParts(BIG2);
  const next = phone.worker('v2', BIG2, SPLIT);
  await next.install();
  assert.deepEqual(phone.fetched.sort(), ['index.html', ...partNames(BIG2, 'main.dart.js')].sort());
  await next.activate();
  phone.online = false;
  assert.equal(await next.get('engine.wasm'), BIG2['engine.wasm']);
  assert.equal(await next.get('main.dart.js'), BIG2['main.dart.js']);
});

test('parts of an unfinished version are used by the next version', async () => {
  const names = partNames(BIG1, 'engine.wasm');
  const phone = new Phone();
  phone.server = withParts(BIG1);
  phone.intercept = (path) => { if (path === names.at(-1)) throw new TypeError('connection lost'); };
  await assert.rejects(phone.worker('v1', BIG1, SPLIT).install());
  const kept = phone.savedIn('malnutrition-app-v1').filter((path) => names.includes(path));
  assert.ok(kept.length > 0);
  phone.intercept = null;
  phone.server = withParts(BIG2);
  phone.fetched.length = 0;
  await phone.worker('v2', BIG2, SPLIT).install();
  assert.deepEqual(phone.fetched.filter((path) => names.includes(path)).sort(), names.filter((path) => !kept.includes(path)));
});

test('from version 1.2.1: whole files are copied, it waits, and no optional file is lost', async () => {
  // 1.2.1 saved everything whole, licences too, with the same marker.
  const phone = new Phone();
  const old = phone.cache('malnutrition-app-0123456789ab');
  for (const [path, body] of [...Object.entries(BIG1), ['__complete__', '1']]) {
    await old.put(url(path), new Response(body, { headers: { 'Content-Type': 'text/old' } }));
  }
  phone.active = {};
  phone.server = withParts(BIG2);
  const next = phone.worker('v2', BIG2, SPLIT);
  await next.install();
  assert.deepEqual(phone.fetched.sort(), ['index.html', ...partNames(BIG2, 'main.dart.js')].sort());
  assert.equal(next.skipped, false, 'waits for the page to ask, as before');
  await next.ask('activate');
  assert.equal(next.skipped, true);
  await next.activate();
  assert.deepEqual([...phone.disk.keys()], ['malnutrition-app-v2']);
  phone.online = false;
  assert.equal((await next.ask('check')).complete, true);
  for (const [path, body] of Object.entries(BIG2)) assert.equal(await next.get(path), body);
});

// ---- Files the app opens without ----

test('optional files do not block opening; they are saved when the app asks', async () => {
  const files = { ...V1, 'icons/Icon-512.png': 'icon', 'assets/x/OFL.txt': 'font licence', 'assets/brand/logo.png': 'logo' };
  const optional = ['NOTICES', 'assets/x/OFL.txt', 'icons/Icon-512.png'];
  const phone = new Phone();
  const worker = await phone.installed('v1', files);
  const saved = () => phone.savedIn('malnutrition-app-v1').filter((path) => optional.includes(path));
  assert.deepEqual(saved(), []);
  assert.ok(phone.savedIn('malnutrition-app-v1').includes('assets/brand/logo.png'), 'the logo is required');
  assert.equal((await worker.ask('check')).complete, true);

  // Offline: the app still opens, asking fails quietly.
  phone.online = false;
  await worker.ask('optional');
  assert.equal((await worker.ask('check')).complete, true);
  assert.equal(await worker.get('', 'navigate'), V1['index.html']);
  assert.deepEqual(saved(), []);

  // Next opening, online again.
  phone.online = true;
  phone.fetched.length = 0;
  await worker.ask('optional');
  assert.deepEqual(saved(), optional);
  assert.deepEqual(phone.fetched.sort(), optional, 'nothing else is downloaded');
  assert.deepEqual(phone.messages, [], 'no progress or failure is shown for them');
});

test('one optional file the server does not have does not stop the others', async () => {
  const files = { 'NOTICES': 'licences', ...V1, 'icons/Icon-512.png': 'icon' };
  const phone = new Phone();
  const worker = await phone.installed('v1', files);
  const { NOTICES, ...rest } = files;
  phone.server = rest;
  await worker.ask('optional');
  assert.ok(phone.savedIn('malnutrition-app-v1').includes('icons/Icon-512.png'));
});

test('progress counts only the required files', async () => {
  const phone = new Phone();
  phone.server = V1;
  await phone.worker('v1', V1).install();
  const size = (path) => Math.ceil(V1[path].length / 3);
  assert.equal(progress(phone)[0].total, REQUIRED.reduce((sum, path) => sum + size(path), 0));
});

test('other sites and non-GET requests are left alone', () => {
  let answered = false;
  const handlers = {};
  vm.runInNewContext(source.replace('__PRECACHE__', '[]'), {
    URL,
    self: { location: new URL(SCOPE), registration: { scope: SCOPE }, addEventListener: (t, h) => { handlers[t] = h; } },
  });
  const respondWith = () => { answered = true; };
  handlers.fetch({ request: { method: 'POST', url: url('x') }, respondWith });
  handlers.fetch({ request: { method: 'GET', url: 'https://elsewhere.test/x' }, respondWith });
  assert.equal(answered, false);
});
