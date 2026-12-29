// Tests use a fake clock, in-memory preferences, and a local notification stub.
// No device settings, network or real financial data are used.
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const assert = require('node:assert/strict');
const sdk = process.env.DEVECO_SDK_HOME || 'C:/Program Files/Huawei/DevEco Studio/sdk';
const ts = require(path.join(sdk, 'default/openharmony/ets/build-tools/ets-loader/node_modules/typescript'));
const root = path.resolve(__dirname, '../entry/src/main');
const read = file => fs.readFileSync(path.join(root, file), 'utf8');
const classes = ['common/Constants', 'model/Currency', 'services/AlertService'].map(name => {
  const source = read('ets/' + name + '.ets');
  const js = ts.transpileModule(source, {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 }
  }).outputText;
  return [name.split('/').pop(), new Function('require', 'exports', 'AppStorage', 'Date', js)];
});

const ctx = {};
const DAY = 86400000;
const start = Date.parse('2026-01-01T08:00:00Z');
const day = n => new Date(start + n * DAY).toISOString().slice(0, 10);
function setup(saved = new Map()) {
  let now = start;
  class Clock extends Date { static now() { return now; } }
  const ui = new Map([['app_network_allowed', true], ['app_foreground', true], ['app_use_english', true]]);
  const posted = [];
  const system = {
    enabled: false, allow: true, prompts: 0, failSend: false, failWrite: false,
    isNotificationEnabled: async () => system.enabled,
    requestEnableNotification: async () => { system.prompts++; system.enabled = system.allow; },
    publish: async request => {
      if (system.failSend) throw new Error('simulated publish failure');
      posted.push(request);
    },
    SlotType: { SERVICE_INFORMATION: 2 },
    ContentType: { NOTIFICATION_CONTENT_BASIC_TEXT: 0 }
  };
  const pref = {
    getSync: (key, fallback) => saved.has(key) ? saved.get(key) : fallback,
    putSync: (key, value) => {
      saved.set(key, value);
      if (system.failOnce) {
        system.failOnce = false;
        throw new Error('synchronous write interrupted');
      }
    },
    async flush() { if (system.failWrite) throw new Error('storage failure'); }
  };
  const modules = {
    '@kit.NotificationKit': { notificationManager: system },
    '@kit.ArkData': { preferences: { getPreferencesSync: () => pref } }
  };
  const storage = {get: k => ui.get(k), setOrCreate: (k, v) => ui.set(k, v)};
  for (const [name, load] of classes) {
    const exports = {};
    load(id => modules[id.split('/').pop()], exports, storage, Clock);
    modules[name] = exports;
  }
  const S = modules.AlertService.AlertService;
  function quote(n = 0, rates = {CNY: 7, JPY: 140}, dates = {CNY: day(n), JPY: day(n)}, source = 'frankfurter.dev v2') {
    now = start + n * DAY;
    ui.set('app_rate_ts', now);
    ui.set('app_rate_source', source);
    ui.set('app_rates_json', JSON.stringify(rates));
    ui.set('app_rate_dates', JSON.stringify(dates));
    return [ctx, rates, dates, now];
  }
  quote();
  return { S, system, ui, posted, saved, quote, rows: () => S.list(ctx),
    add: () => S.add(ctx, 'USD', 'CNY', true, '7.1'),
    valid: modules.AlertService.validThreshold };
}

test('reject invalid, already-met and duplicate rules and respect notification denial', async () => {
  const { S, add, rows, valid, system, quote } = setup();
  for (const value of ['', '0', '0.', '0.00000000001', '-3', '1,0', '1e3', 'Infinity','9.12345678912', '123456789.1234567']) {
    assert.equal(valid(value), false, value);
  }
  assert.equal(valid('0.00003842'), true);
  assert.equal(await S.add(ctx, 'USD', 'USD', true, '5'), 'invalid');
  assert.equal(await S.add(ctx, 'USD', 'CNY', false, '7.1'), 'reached');
  quote(0, {CNY: 7}, {CNY: day(0)}, 'cache:frankfurter.dev v2');
  assert.equal(await add(), 'refresh');
  assert.equal(system.prompts, 0);
  quote();
  system.allow = false;
  assert.equal(await add(), 'denied');
  assert.equal(rows().length, 0);
  system.allow = true;
  assert.equal(await add(), 'ok');
  assert.equal(await S.add(ctx, 'USD', 'CNY', true, '7.10'), 'exists');
  assert.equal(rows().length, 1);
  assert.equal(system.prompts, 2);
});

test('ignore cache, stale fetch, stale dates, future quote, same-day values and background or withdrawn access', async () => {
  const { S, add, rows, system, posted, quote, ui } = setup();
  assert.equal(await add(), 'ok');
  await S.check(...quote(1, {CNY: 9}, {CNY: day(1)}, 'cache:open.er-api.com'));
  await S.check(...quote(1, {CNY: 9}, {CNY: day(0)}));
  await S.check(...quote(1, {CNY: 9}, {CNY: day(2)}));
  await S.check(...quote(5, {CNY: 9}, {CNY: day(2)}));
  const old = quote(6, {CNY: 9});
  quote(8);
  ui.set('app_rate_ts', old[3]);
  await S.check(...old);
  for (const name of ['app_foreground','app_network_allowed']) {
    ui.set(name, false);
    await S.check(...quote(9, {CNY: 9}));
    ui.set(name, true);
  }
  assert.equal(rows()[0].status, 'active');
  assert.equal(rows()[0].value, 7);
  assert.equal(posted.length, 0);
  assert.equal(system.prompts, 1);
});

test('fresh crossing posts once, even after concurrent refresh and simulated restart', async () => {
  const { S, add, posted, saved, quote, rows } = setup();
  await add();
  await S.check(...quote(1, {CNY: 7.06}));
  assert.equal(rows()[0].value, 7.06);
  assert.equal(rows()[0].status, 'active');
  const crossed = quote(2, {CNY: 7.1});
  await Promise.all([S.check(...crossed), S.check(...crossed)]);
  assert.equal(rows()[0].status, 'sent');
  assert.equal(posted.length, 1);
  assert.equal(posted[0].id, rows()[0].id);
  assert.match(posted[0].content.normal.text, /USD\/CNY.*7\.1.*2026-01-03/);
  assert.equal(posted[0].distributedOption.isDistributed, false);
  const second = setup(saved);
  second.system.enabled = true;
  await second.S.check(...second.quote(3, {CNY: 7.3}));
  assert.equal(second.posted.length, 0);
  assert.equal(await second.S.remove(ctx, rows()[0].id), 'ok');
  assert.equal(second.rows().length, 0);
});

test('cross-rate falling targets require a new quote date for each currency', async () => {
  const { S, posted, quote, rows, ui } = setup();
  ui.set('app_use_english', false);
  assert.equal(await S.add(ctx, 'CNY', 'JPY', false, '19.5'), 'ok');
  await S.check(...quote(1, {CNY: 7.5, JPY: 140}, {CNY: day(1), JPY: day(0)}));
  assert.equal(rows()[0].status, 'active');
  await S.check(...quote(2, {CNY: 7.5, JPY: 140}, {CNY: day(2), JPY: day(2)}, 'open.er-api.com'));
  assert.equal(rows()[0].status, 'sent');
  assert.equal(posted.length, 1);
  assert.match(posted[0].content.normal.title, /到价/);
  assert.match(posted[0].content.normal.text, /≤/);
});

test('failed deliveries stay visible through restart and retry explicitly', async () => {
  const { S, add, rows, system, saved, quote } = setup();
  await add();
  system.failSend = true;
  await S.check(...quote(1, {CNY: 7.2}));
  assert.equal(rows()[0].status, 'pending');
  const next = setup(saved);
  await next.S.check(...next.quote(2, {CNY: 6.9}));
  assert.equal(next.system.prompts, 0);
  assert.equal(next.posted.length, 0);
  assert.equal(next.rows()[0].value, 7.2);
  assert.equal(await next.S.retry(ctx, next.rows()[0].id), 'ok');
  assert.equal(next.rows()[0].status, 'sent');
  assert.equal(next.posted.length, 1);
  assert.match(next.posted[0].content.normal.text, /2026-01-02/);
});

test('durable record is required before publishing, and refresh never requests permission', async () => {
  const { S, add, rows, system, quote, posted } = setup();
  assert.equal(await add(), 'ok');
  system.failWrite = true;
  await S.check(...quote(1, {CNY: 7.5}));
  assert.equal(rows()[0].status, 'active');
  assert.equal(posted.length, 0);
  system.failWrite = false;
  system.enabled = false;
  await S.check(...quote(2, {CNY: 7.5}));
  assert.equal(system.prompts, 1);
  assert.equal(rows()[0].status, 'pending');
  assert.equal(posted.length, 0);
});

test('alert UI strings have complete English and Chinese coverage', () => {
  const required = new Set(Array.from(read('ets/components/AlertSettings.ets').matchAll(/app\.string\.(alert_\w+)/g), m => m[1]));
  for (const locale of ['base', 'en_US']) {
    const strings = JSON.parse(read('resources/' + locale + '/element/alerts.json')).string;
    assert.equal(strings.length, required.size);
    assert.deepEqual(new Set(strings.filter(s => s.value.trim()).map(s => s.name)), required);
  }
});


test('a synchronous failure restores the previous alert and unblocks the next edit', async () => {
  const { S, system, ui, add, rows } = setup();
  assert.equal(await add(), 'ok');
  const id = rows()[0].id;
  system.failOnce = true;
  assert.equal(await S.remove(ctx, id), 'error');
  assert.equal(ui.get('app_write_failed'), true);
  assert.equal(rows()[0].id, id);
  assert.equal(await S.remove(ctx, id), 'ok');
  assert.equal(rows().length, 0);
});
