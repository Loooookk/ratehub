// Run with node tests/front-end.cjs. Exercise actual ETS methods, not rendered ArkUI.
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const assert = require('node:assert/strict');
const sdk = process.env.DEVECO_SDK_HOME || 'C:/Program Files/Huawei/DevEco Studio/sdk';
const ts = require(path.join(sdk, 'default/openharmony/ets/build-tools/ets-loader/node_modules/typescript'));
const root = path.resolve(__dirname, '../entry/src/main');
const read = file => fs.readFileSync(path.join(root, file), 'utf8');
const scripts = ['common/Constants', 'model/Currency', 'model/Amount', 'model/Viewport', 'services/SettingsService',
  'services/RateService', 'services/NetworkPolicy', 'components/CurrencyTab', 'components/ConvertTab', 'components/ChartCard'];
const classes = scripts.map(name => {
  let source = read('ets/' + name + '.ets');
  if (name.startsWith('components/')) {
    // Extract the original logic before the first ArkUI builder, leaving imports intact.
    source = source.split('\n  @Builder')[0]
      .replace('@Component\nexport struct', 'export class')
      .replace(/@(StorageLink\('[^']+'\)|State|Prop) /g, '') + '\n}';
  }
  const js = ts.transpileModule(source, {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 }
  }).outputText;
  const module = new Function('require', 'exports', 'AppStorage', '$r', 'TabsController', 'Scroller',
    'CanvasRenderingContext2D', 'RenderingContextSettings', 'TextInputController', 'ScrollAlign', js);
  return [name.split('/').pop(), module];
});

function setup() {
  const modules = {};
  const state = new Map();
  const storage = { get: k => state.get(k), setOrCreate: (k, v) => state.set(k, v) };
  class Dummy { stopEditing() {} }
  for (const [name, init] of classes) {
    const exports = {};
    init(id => modules[id.split('/').pop()] || {}, exports, storage, k => k, Dummy, Dummy, Dummy, Dummy, Dummy, {START: 0});
    modules[name] = exports;
  }
  const saved = new Map();
  modules.SettingsService.SettingsService.putString = async (_, k, v) => { saved.set(k, v); return true; };
  const converter = new modules.ConvertTab.ConvertTab();
  const picker = new modules.CurrencyTab.CurrencyTab();
  converter.getUIContext = picker.getUIContext = () => ({ getHostContext: () => ({}) });
  return { converter, picker, chart: new modules.ChartCard.ChartCard(), state, saved,
    amount: modules.Amount.pastedAmount, service: modules.RateService.RateService, keys: modules.Constants.PrefKeys,
    view: modules.Viewport };
}

test('width threshold, usable column widths, compact heights and chart dimensions', () => {
  const { view } = setup();
  for (const width of [280, 320, 360, 412, 600, 679.9, 680, 720, 800, 1024, 1280]) {
    assert.equal(view.useColumns(width), width >= 680);
    if (width < 680) assert.equal(view.leftColumn(width), 0);
    else {
      const left = view.leftColumn(width);
      assert.ok(left >= 304 && left <= 480 && width - left >= 360);
    }
  }
  for (const height of [156, 224, 300, 419, 420, 740, 1200]) {
    assert.equal(view.useShortHeader(height), height < 420);
    assert.ok(view.plotHeight(height) >= 88 && view.plotHeight(height) <= 240);
  }
});

test('fold and unfold keep the same visible result, amount, selection and chart request', () => {
  const { converter: c, state, service } = setup();
  state.set('app_network_allowed', true);
  service.fetchHistory = service.refresh = () => assert.fail('resize must not access network');
  c.selected = ['USD', 'CNY', 'JPY', 'EUR', 'VND', 'KRW'];
  c.base = 'CNY';
  c.amount = '123456789012.35';
  c.chartTarget = 'EUR';
  c.showSheet = true;
  c.rateTs = 5;
  c.firstRow = 4;
  const indices = [];
  c.resultScroller = {scrollToIndex: i => indices.push(i)};
  for (const [w,h] of [[320,670],[740,320],[1280,800],[0,0],[400,210],[320,670]]) {
    c.resized(w, h);
    c.restoreScroll();
    assert.equal(c.base, 'CNY');
    assert.equal(c.amount, '123456789012.35');
    assert.equal(c.selected.length, 6);
    assert.equal(c.chartTarget, 'EUR');
    assert.equal(c.showSheet, true);
    assert.equal(c.requestId, 0);
  }
  assert.deepEqual(indices, [3,4]);
  c.closeSheet();
  assert.equal(c.showSheet, false);
  assert.equal(c.requestId, 1);
});

test('paste takes a full decimal number, or rejects the entire input', () => {
  const { amount } = setup();
  for (const [text, expected] of [[' 1,234.56 ', '1234.56'], ['123,456,789,012.35', '123456789012.35'],
    ['123456789012.35', '123456789012.35'], ['0.000001', '0.000001'], ['.3', '.3'], ['1.', '1.']]) {
    assert.equal(amount(text), expected);
  }
  for (const bad of ['.', '', '-12', '1x2', '1.2.3', '1,23', '1,23,456', '12,345.0000001', '2e5',
    '1.000,00', '123456789012.3456', '1234567890123', '42 USD', '$100']) {
    assert.equal(amount(bad), '', JSON.stringify(bad));
  }
});

test('selection always contains base plus at least one other, and uses bilingual search', () => {
  const { picker, saved, keys } = setup();
  picker.selected = ['USD', 'CNY'];
  for (const code of ['USD', 'CNY', 'XXX']) picker.toggle(code);
  assert.deepEqual(picker.selected, ['USD', 'CNY']);
  picker.toggle('VND');
  picker.toggle('CNY');
  assert.deepEqual(JSON.parse(saved.get(keys.SELECTED)), ['USD', 'VND']);
  for (const keyword of ['人民币', 'cny', 'Chinese Yuan']) {
    picker.keyword = keyword;
    assert.equal(picker.matches()[0].code, 'CNY');
  }
});

test('converter preserves long decimals, suppresses invalid amounts, updates rates and dates together', () => {
  const { converter: c, saved, keys } = setup();
  c.selected = ['USD', 'CNY','VND'];
  c.ratesJson = JSON.stringify({CNY: 7, VND: 26000});
  c.datesJson = JSON.stringify({CNY: '2026-08-10', VND: '2026-08-09'});
  c.amount = '123456789012.35';
  assert.equal(c.result('CNY'), '864,197,523,086.45');
  c.amount = '123456789012.3456';
  assert.equal(c.result('CNY'), '—');
  c.amount = '1';
  c.setBase('EUR');
  assert.equal(c.base, 'USD');
  assert.equal(c.quoteDate('CNY'), '2026-08-10');
  c.setBase('VND');
  assert.equal(saved.get(keys.BASE), 'VND');
  assert.match(c.rateHint('USD'), /0\.000038/);
  assert.equal(c.quoteDate('CNY'), '2026-08-09 – 2026-08-10');
  c.ratesJson = JSON.stringify({CNY: 7, VND: 20000});
  assert.equal(c.result('USD'), '0.00005000');
  c.useEnglish = true;
  assert.equal(c.currencyName('CNY'), 'Chinese Yuan');
  c.useEnglish = false;
  assert.equal(c.currencyName('CNY'), '人民币');
});

test('pull, refresh and history all respect network consent and show a stale result on failure', async () => {
  const { converter: c, state, service } = setup();
  let attempts = 0;
  service.refresh = async () => { attempts++; return false; };
  service.fetchHistory = async () => { attempts++; return null; };
  c.pulling = true;
  await c.requestUpdate();
  await c.openChart('JPY');
  assert.equal(c.pulling, false);
  assert.equal(c.showSheet, false);
  assert.equal(attempts, 0);
  assert.equal(state.get('app_ask_network'), true);
  c.networkAllowed = true;
  state.set('app_network_allowed', true);
  await c.requestUpdate();
  assert.equal(c.refreshFailed, true);
  await c.openChart('JPY');
  assert.equal(attempts, 2);
  assert.equal(c.chartLoading, false);
  assert.deepEqual(c.chartValues, []);
  service.refresh = async () => true;
  await c.requestUpdate();
  assert.equal(c.refreshFailed, false);
});

test('out-of-order chart responses and abandoned requests never overwrite the new currency pair', async () => {
  const { converter: c, state, service } = setup();
  c.networkAllowed = true;
  state.set('app_network_allowed', true);
  const pending = [];
  service.fetchHistory = () => new Promise(resolve => pending.push(resolve));
  const old = c.openChart('JPY');
  const current = c.openChart('CNY');
  const dates = ['2026-08-09', '2026-08-10'];
  pending[1]({ dates, series: { CNY: [6.9, 7] } });
  await current;
  pending[0]({ dates, series: { JPY: [140, 141] } });
  await old;
  assert.deepEqual(c.chartValues, [6.9, 7]);
  assert.equal(c.chartTarget, 'CNY');
  const closed = c.openChart('EUR');
  c.aboutToDisappear();
  pending[2]({ dates, series: { EUR: [1.1, 1.2] } });
  await closed;
  assert.deepEqual(c.chartValues, []);
});

test('chart endpoints are in bounds, including very small and constant rates', () => {
  const { chart } = setup();
  for (const values of [[0.0000384, 0.0000384], [6.8, 6.85], [7, 6.2]]) {
    const points = [];
    const record = (x, y) => points.push([x, y]);
    chart.ctx = {width: 180, height: 120, clearRect() {}, createLinearGradient() { return {addColorStop() {}}; },
      beginPath() {}, closePath() {}, moveTo: record, lineTo: record, arc: record, fill() {}, stroke() {}};
    chart.dates = ['2026-08-09', '2026-08-10'];
    chart.values = values;
    chart.draw();
    assert.equal(points.length, 5);
    for (const [x, y] of points) assert.ok(x > 0 && x < 180 && y > 0 && y < 120);
  }
});

test('every conversion string has matching translations, formats and a caller', () => {
  const names = new Set();
  for (const file of ['ConvertTab','CurrencyTab','ChartCard','GlassCard']) {
    for (const hit of read('ets/components/' + file + '.ets').matchAll(/app\.string\.(cv_\w+)/g)) names.add(hit[1]);
  }
  const resource = locale => {
    const rows = JSON.parse(read('resources/' + locale + '/element/conversion.json')).string;
    const result = new Map(rows.map(s => [s.name, s.value]));
    assert.equal(rows.length, result.size);
    assert.deepEqual(new Set(result.keys()), names);
    return result;
  };
  const zh = resource('base');
  const en = resource('en_US');
  for (const key of names) {
    assert.ok(en.get(key).length && zh.get(key).length);
    assert.deepEqual(zh.get(key).match(/%[sd]/g), en.get(key).match(/%[sd]/g));
  }
});
