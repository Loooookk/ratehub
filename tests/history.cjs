// Exercise the actual ETS service and UI logic with synthetic records only.
'use strict';
const assert = require('node:assert/strict');
const { test } = require('node:test');
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const sdk = process.env.DEVECO_SDK_HOME || 'C:/Program Files/Huawei/DevEco Studio/sdk';
const ts = require(path.join(sdk, 'default/openharmony/ets/build-tools/ets-loader/node_modules/typescript'));
const root = path.resolve(__dirname, '../entry/src/main');
const read = filename => fs.readFileSync(path.join(root, filename), 'utf8');
const names = ['common/Constants', 'model/Amount', 'model/Viewport', 'model/Currency', 'services/SettingsService',
  'services/NetworkPolicy', 'services/RateService', 'services/HistoryService', 'components/ConvertTab', 'components/HistorySettings'];
const loaders = names.map(name => {
  let code = read('ets/' + name + '.ets');
  if (name.startsWith('components/')) {
    code = code.split('\n  @Builder')[0].replace('@Component\nexport struct', 'export class')
      .replace(/@(StorageLink\('[^']+'\)|Watch\('[^']+'\)|State) /g, '') + '\n}';
  }
  const js = ts.transpileModule(code, {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 }
  }).outputText;
  return [name.split('/').pop(), new Function('require', 'exports', 'AppStorage', 'Date', 'setTimeout', 'clearTimeout',
    'TabsController', 'Scroller', 'TextInputController', js)];
});

const initial = Date.parse('2026-05-23T14:00:00Z');
const ctx = {};
function setup(disk = new Map()) {
  let now = initial;
  let seq = 0;
  const timers = new Map();
  const options = {fail: false, maxBytes: 0};
  const state = new Map();
  const storage = {get: k => state.get(k), setOrCreate: (k, v) => state.set(k, v)};
  const timeout = (fn, ms) => { timers.set(++seq, {due: now + ms, fn}); return seq; };
  const preferences = {
    getPreferencesSync(_, {name}) {
      assert.equal(name, 'history_local_v1');
      if (!disk.has(name)) disk.set(name, new Map());
      const data = disk.get(name);
      return {
        getAllSync: () => Object.fromEntries(data),
        getSync: (k, def) => data.has(k) ? data.get(k) : def,
        putSync: (k, v) => {
          assert.ok(Buffer.byteLength(k) <= 80);
          assert.ok(Buffer.byteLength(v) <= 8192);
          options.maxBytes = Math.max(options.maxBytes, Buffer.byteLength(v));
          data.set(k, v);
        },
        deleteSync: k => data.delete(k),
        async flush() { if (options.fail) throw new Error('injected failure'); }
      };
    }
  };
  const modules = {
    '@kit.ArkData': {preferences},
    '@kit.ArkTS': {util:{ TextEncoder: class { encodeInto(input) { return new TextEncoder().encode(input); } } }},
    '@kit.CryptoArchitectureKit': {cryptoFramework:{ createMd(algorithm) {
      const h = crypto.createHash(algorithm);
      return { updateSync: input => h.update(input.data), digestSync: () => ({data:h.digest()}) };
    }}}
  };
  class Clock extends Date { static now() { return now; } }
  class Dummy { stopEditing() {} }
  for (const [name, load] of loaders) {
    const exports = {};
    load(id => modules[id.split('/').pop()] || {}, exports, storage, Clock, timeout, id => timers.delete(id),
      Dummy, Dummy, Dummy);
    modules[name] = exports;
  }
  const S = modules.HistoryService.HistoryService;
  const converter = new modules.ConvertTab.ConvertTab();
  const settings = new modules.HistorySettings.HistorySettings();
  converter.getUIContext = settings.getUIContext = () => ({ getHostContext: () => ctx });
  const defaults = {input:'100.01', base:'USD', codes:['USD','CNY','JPY'],
    rates:'{"CNY":7,"JPY":140}', dates:'{"CNY":"2026-05-23","JPY":"2026-05-22"}',
    source:'frankfurter.dev v2', fetched:initial};
  Object.assign(converter, {selected:defaults.codes,
    ratesJson:defaults.rates, datesJson:defaults.dates, rateSource:defaults.source, rateTs:initial, networkAllowed:true});
  const save = (changes = {}) => {
    const r = {...defaults, token:S.token(), ...changes};
    return S.record(ctx,r.token,r.input,r.base,r.codes,r.rates,r.dates,r.source,r.fetched);
  };
  const tick = async ms => {
    now += ms;
    for (const [id, timer] of timers) {
      if (timer.due <= now) {
        timers.delete(id);
        timer.fn();
      }
    }
    await S.tail;
  };
  const view = (page=0) => S.page(ctx,page);
  const enable = () => S.setEnabled(ctx,true);
  return {S, converter, settings, options, state, disk, save, tick, view, enable, clock:Clock, rates:modules.RateService.RateService,
    codes:modules.Currency.CURRENCIES.map(c => c.code)};
}

test('saving is opt-in, local across restarts and independent of network consent', async () => {
  const { S, save, view, enable, disk } = setup();
  assert.equal(view().enabled, false);
  assert.equal(await save(), false);
  assert.equal(view().count, 0);
  assert.ok(await enable());
  assert.ok(await save());
  const reboot = setup(disk);
  assert.equal(reboot.view().enabled, true);
  assert.equal(reboot.view().count, 1);
  assert.equal(reboot.view().items[0].input, '100.01');
  assert.ok(await S.setEnabled(ctx, false));
  assert.equal(await save({input:'300'}), false);
  assert.equal(view().count, 1);
  assert.equal(setup(disk).view().enabled, false);
  assert.equal(setup().view().count, 0);
});

test('debounce saves one edit and no intermediate digits, invalid, withdrawn, stale or cancelled input', async () => {
  const { S, converter, tick, view, enable } = setup();
  converter.edited('9');
  await enable();
  await tick(2000);
  assert.equal(view().count, 0);
  for (const partial of ['1', '12', '12.', '12.3', '12.34']) {
    converter.edited(partial);
    await tick(150);
  }
  await tick(849);
  assert.equal(view().count, 0);
  await tick(1);
  assert.deepEqual(view().items.map(item => item.input), ['12.34']);
  converter.edited('13');
  converter.edited('13.1234567');
  await tick(1200);
  converter.edited('14');
  converter.aboutToDisappear();
  await tick(1200);
  converter.edited('15');
  await S.setEnabled(ctx, false);
  await enable();
  await tick(1200);
  converter.edited('16');
  converter.base = 'JPY';
  await tick(1200);
  converter.base = 'USD';
  assert.equal(view().count,1);
  converter.edited('17');
  await S.clear(ctx);
  await tick(1200);
  assert.equal(view().count, 0);
  converter.networkAllowed = false;
  converter.edited('18');
  await tick(1200);
  assert.equal(view().items[0].source, 'cache:frankfurter.dev v2');
});

test('conversion snapshots retain exact results, cache source, fetch time and two quote dates', async () => {
  const { view, save, tick, enable } = setup();
  await enable();
  await tick(6000);
  assert.ok(await save({input:'123456789012.35', source:'cache:open.er-api.com', rates:'{"VND":26000}',
    dates:'{"VND":"2026-05-22"}', codes:['USD','VND','CNY','VND','XXX']}));
  const item = view().items[0];
  assert.equal(item.input, '123456789012.35');
  assert.equal(item.time, initial+6000);
  assert.equal(item.fetched, initial);
  assert.equal(item.source, 'cache:open.er-api.com');
  assert.deepEqual(item.quotes, [{code:'VND',result:'3,209,876,514,321,100.00',date:'2026-05-22'}]);
  assert.ok(await save({base:'CNY',input:'.005'}));
  assert.equal(view().items[0].quotes[1].date, '2026-05-22 – 2026-05-23');
  assert.equal(view().items[0].quotes[1].result, '0.1000');
});

test('invalid amounts, dates, quotes, base and source are not saved', async () => {
  const {view, save, enable} = setup();
  await enable();
  for (const input of ['', '.', '0.', '12.', '-23', '0', 'Infinity', '1e2', '1,000', '1.2345678','123456789012.1234']) {
    assert.equal(await save({input}), false, input);
  }
  for (const bad of [{dates:'{}'}, {dates:'{"CNY":"2026-02-30"}'}, {dates:'{"CNY":"yesterday"}'},
    {rates:'{'}, {rates:'{"CNY":-1}'}, {base:'XYZ'}, {base:'KRW'}, {codes:['USD']},
    {source:'unknown'}, {fetched:0}, {fetched: initial + 1}]) {
    assert.equal(await save(bad), false);
  }
  assert.equal(view().count, 0);
});

test('dedupe equivalent amounts even across cache and repeated rates, including concurrent saves', async () => {
  const {view, save, enable, tick} = setup();
  await enable();
  const results = await Promise.all([save(),save(),save({input:'0100.0100',source:'cache:frankfurter.dev v2'})]);
  assert.deepEqual(results, [true,false,false]);
  await tick(500);
  await save({input:'200'});
  await tick(500);
  await save({input:'100.010'});
  assert.deepEqual(view().items.map(i => i.input), ['100.010','200']);
  assert.equal(view().count,2);
  assert.ok(await save({rates:'{"CNY":7.1,"JPY":140}'}));
  assert.equal(view().count,3);
});

test('100 full conversions fit Preferences, newest first, paging five at a time', async () => {
  const {S, view, save, enable, options, disk, codes} = setup();
  await enable();
  assert.equal(codes.length,52);
  const rates = JSON.stringify(Object.fromEntries(codes.map(c => [c, c === 'KWD' ? .31 : 26000])));
  const dates = JSON.stringify(Object.fromEntries(codes.map(c => [c, c === 'KWD' ? '2026-05-22' : '2026-05-23'])));
  for(let i=0;i<107;i++) {
    assert.ok(await save({base:'KWD',input:String(100000000000+i)+'.12',codes,rates,dates}));
  }
  assert.equal(view().count, 100);
  assert.equal(view().pages, 20);
  assert.equal(view().items.length, 5);
  assert.equal(view().items[0].input, '100000000106.12');
  assert.equal(view().items[0].quotes.length, 51);
  assert.equal(view(100).items[4].input, '100000000007.12');
  assert.ok(options.maxBytes <= 8192);
  assert.equal([...disk.values()][0].size, 102);
  assert.ok(await S.remove(ctx,view().items[0].id));
  assert.equal(view().count,99);
  assert.equal(view().items[0].input,'100000000105.12');
  assert.equal(await S.remove(ctx,'enabled'),false);
});

test('old profile data cannot enable local history and is never read, merged or changed', async () => {
  const old = setup();
  await old.enable();
  await old.save({input:'12345'});
  const previous = new Map(old.disk.get('history_local_v1'));
  const copy = [...previous.entries()];
  const disk = new Map([['history_v1_' + '1'.repeat(64), previous]]);
  const { S, view, save, enable } = setup(disk);
  assert.equal(view().enabled,false);
  assert.equal(view().count,0);
  assert.equal(await save(),false);
  await enable();
  await save({input:'23'});
  assert.deepEqual(view().items.map(i => i.input), ['23']);
  assert.ok(await S.clear(ctx));
  assert.equal(view().count,0);
  assert.deepEqual([...previous.entries()],copy);
});

test('the history controls require explicit confirmation and work after stopping new entries', async () => {
  const {settings, view, save} = setup();
  settings.aboutToAppear();
  assert.equal(settings.view.enabled,false);
  await settings.change('toggle');
  assert.equal(settings.view.enabled,true);
  await save();
  await save({input:'54'});
  settings.reload();
  assert.equal(settings.view.count,2);
  settings.showing = true;
  await settings.change('toggle');
  assert.equal(settings.view.enabled,false);
  assert.equal(settings.view.count,2);
  await settings.change('clear');
  assert.equal(view().count,2);
  settings.expanded = settings.view.items[0].id;
  settings.confirming = settings.view.items[1].id;
  await settings.change('remove');
  assert.equal(view().count,2);
  settings.confirming = settings.expanded = settings.view.items[0].id;
  await settings.change('remove');
  assert.equal(view().count,1);
  assert.equal(settings.view.items[0].input,'100.01');
  settings.confirming = 'clear';
  await settings.change('clear');
  assert.equal(view().count,0);
  assert.equal(settings.showing,false);
  assert.equal(settings.view.enabled,false);
  settings.aboutToDisappear();
});

test('failed flush rolls back enable, record, deletion and clear operations', async () => {
  const {S, state, view, save, enable, options} = setup();
  options.fail = true;
  assert.equal(await enable(),false);
  assert.equal(view().enabled,false);
  assert.equal(state.get('app_write_failed'),true);
  options.fail = false;
  await enable();
  await save();
  const item = view().items[0];
  options.fail = true;
  assert.equal(await save({input:'200'}),false);
  assert.equal(await S.remove(ctx, item.id),false);
  assert.equal(await S.clear(ctx),false);
  assert.deepEqual(view().items,[item]);
  assert.equal(view().enabled,true);
});

test('invalid stored data stays hidden and can still be cleared', async () => {
  const {S, view, save, enable, disk} = setup();
  await enable();
  await save();
  const store = [...disk.values()][0];
  store.set(view().items[0].id, '{"input":"bad"}');
  assert.equal(view().items.length,0);
  assert.equal(view().damaged, true);
  store.set('order', 'not-json');
  assert.equal(view().items.length,0);
  assert.equal(view().damaged, true);
  assert.ok(await S.clear(ctx));
  assert.equal(store.size,1);
  assert.equal(view().damaged, false);
  assert.equal(view().enabled,true);
});

test('history is wired only to real edit paths with complete matched translations', () => {
  const ui = read('ets/components/ConvertTab.ets');
  assert.match(ui, /\.onPaste\([\s\S]+?this\.edited\(digits\)/);
  assert.match(ui, /\.onChange\([\s\S]+?this\.edited\(value\)/);
  assert.equal((ui.match(/this\.edited\(/g)||[]).length,2);
  const names = new Set(Array.from(read('ets/components/HistorySettings.ets').matchAll(/app\.string\.(history_\w+)/g),m=>m[1]));
  const load = locale => {
    const rows = JSON.parse(read('resources/'+locale+'/element/history.json')).string;
    const strings = new Map(rows.map(row => [row.name,row.value]));
    assert.equal(rows.length, strings.size);
    assert.deepEqual(new Set(strings.keys()),names);
    return strings;
  };
  const zh = load('base'), en = load('en_US');
  for (const key of names) {
    assert.deepEqual(zh.get(key).match(/%s/g),en.get(key).match(/%s/g));
  }
});

test('30 and 90 day charts are available without saving personal history, with network consent only', async () => {
  const {converter:c, state, rates, disk} = setup();
  const requests = [];
  rates.fetchHistory = async (base,codes,days) => {
    requests.push([base,codes,days]);
    return {dates:['2026-05-22','2026-05-23'],series:{CNY:[7.1,7.2]}};
  };
  await c.openChart('CNY', 90);
  assert.equal(requests.length, 0);
  assert.equal(state.get('app_ask_network'), true);
  state.set('app_network_allowed',true);
  await c.openChart('CNY');
  assert.equal(c.chartDays, 30);
  await c.openChart('CNY', 90);
  assert.equal(c.chartDays, 90);
  assert.deepEqual(c.chartValues, [7.1,7.2]);
  c.resized(280,170);
  c.resized(960,670);
  assert.equal(c.chartDays,90);
  await c.openChart('CNY',30);
  assert.equal(c.chartDays,30);
  assert.deepEqual(requests,[['USD',['CNY'],30],['USD',['CNY'],90],['USD',['CNY'],30]]);
  assert.equal(disk.size,0);
});

test('switching chart range discards stale results and retry preserves the chosen range', async () => {
  const {converter:c, state, rates} = setup();
  state.set('app_network_allowed',true);
  const pending = [];
  rates.fetchHistory = (base,codes,days) => new Promise(resolve=>pending.push({days,resolve}));
  const old = c.openChart('CNY');
  const current = c.openChart('CNY',90);
  const dates = ['2026-05-22','2026-05-23'];
  pending[1].resolve(null);
  await current;
  pending[0].resolve({dates,series:{CNY:[6.9,7]}});
  await old;
  assert.equal(c.chartDays,90);
  assert.equal(c.chartLoading,false);
  assert.deepEqual(c.chartValues,[]);
  const retry = c.openChart(c.chartTarget,c.chartDays);
  assert.deepEqual(pending.map(p => p.days), [30,90,90]);
  pending[2].resolve({dates,series:{CNY:[7.1,7.2]}});
  await retry;
  assert.deepEqual(c.chartValues,[7.1,7.2]);
  const ui = read('ets/components/ConvertTab.ets');
  assert.ok(ui.includes('this.chartRange(30)') && ui.includes('this.chartRange(90)'));
  assert.ok(ui.includes('this.openChart(this.chartTarget, this.chartDays)'));
});
