// Exercise the platform-independent behavior of the real service with a Preferences adapter.
'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const sdk = process.env.DEVECO_SDK_HOME || 'C:/Program Files/Huawei/DevEco Studio/sdk';
const ts = require(path.join(sdk, 'default/openharmony/ets/build-tools/ets-loader/node_modules/typescript'));
const file = path.join(__dirname, '../entry/src/main/ets/services/SkinService.ets');
const js = ts.transpileModule(fs.readFileSync(file, 'utf8'), {
  compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 }
}).outputText;
const load = new Function('exports', 'require', 'AppStorage', js);

function fixture(disk = new Map()) {
  const ctx = {};
  const ui = new Map(), cache = new Map(disk);
  const state = { attempts: 0, loads: 0, fail: false, pause: undefined, readFail: false };
  const storage = { get: key => ui.get(key), setOrCreate: (key, value) => ui.set(key, value) };
  const prefs = {
    getSync: (key, fallback) => {
      if (state.getFail) throw Error('preference unreadable');
      return cache.get(key) ?? fallback;
    },
    putSync: (key, value) => cache.set(key, value),
    deleteSync: key => cache.delete(key),
    async flush() {
      state.attempts++;
      if (state.pause) await state.pause;
      if (state.fail) throw Error('storage unavailable');
      disk.clear();
      for (const [key, value] of cache) disk.set(key, value);
    }
  };
  const preferences = {
    getPreferencesSync(context, options) {
      state.loads++;
      assert.equal(context, ctx);
      assert.equal(options.name, 'ratehub_local_skin_v1');
      if (state.readFail) throw Error('read failed');
      return prefs;
    }
  };
  const modules = {};
  load(modules, id => {
    assert.equal(id, '@kit.ArkData');
    return { preferences };
  }, storage);
  const sync = () => modules.SkinService.sync(ctx);
  const select = id => modules.SkinService.select(ctx, id);
  const active = () => ui.get('app_skin');
  return { ui, cache, disk, state, sync, select, active };
}

test('fresh offline installation uses Classic without writing to storage', () => {
  const f = fixture();
  f.sync();
  assert.equal(f.active(), 'default');
  assert.equal(f.state.attempts, 0);
  assert.deepEqual([...f.ui.keys()], ['app_skin']);
});

test('each appearance persists locally across restarts and switching back to Classic clears it', async () => {
  const disk = new Map();
  for (const id of ['glass', 'celadon', 'sunset', 'default']) {
    const f = fixture(disk);
    f.sync();
    assert.equal(await f.select(id), true);
    assert.equal(f.active(), id);
    assert.deepEqual([...f.disk.entries()], id === 'default' ? [] : [['selection', id]]);
    const restarted = fixture(disk);
    restarted.sync();
    assert.equal(restarted.active(), id);
  }
});

test('unrecognized input never opens the preference store', async () => {
  const f = fixture();
  for (const id of ['', ' ', 'Glass', 'celadon ', null, 4, {}, ['sunset']]) {
    assert.equal(await f.select(id), false);
  }
  assert.equal(f.state.loads, 0);
  assert.equal(f.state.attempts, 0);
});

test('unrelated saved keys cannot select a skin and are preserved when switching', async () => {
  const other = 'skin_' + 'a'.repeat(64);
  const f = fixture(new Map([[other, 'sunset']]));
  f.sync();
  assert.equal(f.active(), 'default');
  await f.select('glass');
  assert.equal(f.disk.get(other), 'sunset');
  assert.equal(f.active(), 'glass');
});

test('a foreground sync never exposes an uncommitted selection, and failure rolls back the cache', async () => {
  const f = fixture();
  await f.select('glass');
  let resume;
  f.state.pause = new Promise(resolve => { resume = resolve; });
  const save = f.select('sunset');
  await Promise.resolve();
  f.sync();
  assert.equal(f.active(), 'glass');
  assert.equal(f.cache.get('selection'), 'sunset');
  f.state.fail = true;
  resume();
  assert.equal(await save, false);
  f.sync();
  assert.equal(f.active(), 'glass');
  assert.equal(f.cache.get('selection'), 'glass');
  assert.equal(f.disk.get('selection'), 'glass');
  assert.equal(f.ui.get('app_write_failed'), true);
  f.state.fail = false;
  assert.equal(await f.select('celadon'), true);
  assert.equal(f.active(), 'celadon');
});

test('overlapping selections are committed in order', async () => {
  const f = fixture();
  let resume;
  f.state.pause = new Promise(resolve => { resume = resolve; });
  const first = f.select('celadon'), second = f.select('glass'), third = f.select('sunset');
  await Promise.resolve();
  assert.equal(f.state.attempts, 1);
  assert.equal(f.cache.get('selection'), 'celadon');
  resume();
  assert.deepEqual(await Promise.all([first, second, third]), [true, true, true]);
  assert.equal(f.state.attempts, 3);
  assert.equal(f.active(), 'sunset');
  assert.equal(f.disk.get('selection'), 'sunset');
});

test('a failed first write leaves no preference, and a failed reset keeps the previous appearance', async () => {
  const f = fixture();
  f.sync();
  f.state.fail = true;
  assert.equal(await f.select('glass'), false);
  assert.equal(f.cache.size, 0);
  assert.equal(f.active(), 'default');
  f.state.fail = false;
  await f.select('sunset');
  f.state.fail = true;
  assert.equal(await f.select('default'), false);
  f.sync();
  assert.equal(f.active(), 'sunset');
  assert.equal(f.disk.get('selection'), 'sunset');
});

test('unavailable storage or corrupted data falls back safely', async () => {
  const f = fixture();
  await f.select('glass');
  f.state.readFail = true;
  f.sync();
  assert.equal(f.active(), 'default');
  assert.equal(await f.select('sunset'), false);
  assert.equal(f.ui.get('app_write_failed'), true);
  f.state.readFail = false;
  f.sync();
  assert.equal(f.active(), 'glass');
  for (const value of ['invalid', 7, false, ['celadon']]) {
    f.cache.set('selection', value);
    f.sync();
    assert.equal(f.active(), 'default');
  }
});

test('a failed preference read cannot overwrite a previously saved skin', async () => {
  const f = fixture();
  assert.equal(await f.select('celadon'), true);
  f.state.getFail = true;
  assert.equal(await f.select('sunset'), false);
  assert.equal(f.state.attempts, 1);
  assert.equal(f.active(), 'celadon');
  assert.equal(f.disk.get('selection'), 'celadon');
});
