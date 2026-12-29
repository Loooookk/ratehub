// Run with "node tests/rates.cjs". Uses DevEco Studio's TS compiler and no network.
// Optional RATEHUB_FIXTURES points at captured p.json, f.json, h.json, h2.json, h3.json
// for today's live sources (see the final test). No live data ships in this project.
'use strict';

const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const assert = require('node:assert/strict');
const sdk = process.env.DEVECO_SDK_HOME || 'C:/Program Files/Huawei/DevEco Studio/sdk';
const ts = require(path.join(sdk, 'default/openharmony/ets/build-tools/ets-loader/node_modules/typescript'));
const root = path.resolve(__dirname, '../entry/src/main/ets');
const files = ['common/Constants', 'model/Currency', 'services/SettingsService', 'services/RateService'];
const compiled = files.map(name => {
  const source = fs.readFileSync(path.join(root, name + '.ets'), 'utf8');
  const js = ts.transpileModule(source, {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 },
  }).outputText;
  return [name.split('/').pop(), new Function('require', 'exports', 'AppStorage', 'console', js)];
});

function setup() {
  const saved = new Map();
  const ui = new Map([['app_network_allowed', true]]);
  const requests = [];
  const responses = [];
  let opened = 0;
  let closed = 0;
  const store = {
    getSync: (k, d) => saved.has(k) ? saved.get(k) : d,
    get: (k, d) => saved.has(k) ? saved.get(k) : d,
    putSync: (k, v) => saved.set(k, v),
    flush() {},
  };
  const modules = {
    AlertService: { AlertService: {check: async () => {}} },
    '@kit.ArkData': {preferences: {getPreferencesSync: () => store, getPreferences: () => store}},
    '@kit.NetworkKit': {http: {
      RequestMethod: {GET: 'GET'}, HttpDataType: {STRING: 'string'},
      createHttp() {
        opened++;
        return {
          destroy() { closed++; },
          async request(url, options) {
            requests.push({url, options});
            const next = responses.shift();
            if (typeof next === 'function') return next();
            return next || {responseCode: 503};
          },
        };
      },
    }},
  };
  const storage = {get: k => ui.get(k), setOrCreate: (k, v) => ui.set(k, v)};
  for (const [name, load] of compiled) {
    const exports = {};
    load(id => modules[id.split('/').pop()], exports, storage, {warn() {}});
    modules[name] = exports;
  }
  return { ...modules.Currency, R: modules.RateService.RateService, K: modules.Constants.PrefKeys,
    urls: modules.Constants.RateSources, saved, ui, store, responses, requests,
    closedAll() { assert.equal(opened, closed); },
  };
}

const today = new Date();
const midnight = Date.UTC(today.getFullYear(), today.getMonth(), today.getDate());
const day = n => new Date(midnight + n * 86400000).toISOString().slice(0,10);
const row = (quote, rate, offset = 0, base = 'USD') => ({date: day(offset), base, quote, rate});
const ok = body => ({responseCode: 200, result: JSON.stringify(body)});
const backup = rates => ({result:'success', time_last_update_unix:Math.floor(Date.now()/1000), base_code:'USD', rates:{USD:1, ...rates}});
const full = model => model.CURRENCIES.filter(c => c.code !== 'USD').map((c,i) => row(c.code, i + 1, -(i % 2)));

test('input limits never truncate a value or accept pasted junk', () => {
  const {isValidAmountInput: valid} = setup();
  for (const s of ['', '.', '.5', '0.', '1.123456', '123456789012.35', '999999999999.999']) {
    assert.equal(valid(s), true, s);
  }
  for (const s of ['1e5', '1.2.3', '-1', '1,2', ' 12', '1234567890123', '1.1234567','123456789012.3456']) {
    assert.equal(valid(s), false, s);
  }
});

test('exact decimal display rounds only once, including large results beyond Number.MAX_SAFE_INTEGER', () => {
  const {R, formatAmount, formatRate} = setup();
  const rates = {CNY:7, JPY:150, VND:26000, KWD:0.3};
  assert.equal(R.convert(70,'CNY','JPY',rates),1500);
  assert.equal(R.convertText('123456789012.35','USD','CNY',rates),'864,197,523,086.45');
  assert.equal(R.convertText('999999999999.999','USD','VND',rates),'25,999,999,999,999,974.00');
  assert.equal(R.convertText('1.005','USD','USD',rates),'1.01');
  assert.equal(R.convertText('1.0049','USD','USD',rates),'1.00');
  assert.equal(R.convertText('0.','USD','VND',rates),'0.00');
  assert.equal(R.convertText('1','VND','USD',rates),'0.00003846');
  assert.ok(Number(R.convertText('0.000001','VND','KWD',rates)) > 0);
  assert.ok(Number(formatRate(R.convert(1,'VND','USD',rates))) > 0);
  assert.equal(formatAmount(1.005),'1.01');
  assert.equal(formatAmount(NaN),'--');
  assert.equal(R.convertText('1','XXX','XXX',rates),'--');
  assert.equal(R.convertText('1','EUR','JPY',rates),'--');
  assert.equal(R.convertText('1.23.4','CNY','JPY',rates),'--');
  assert.equal(R.convertText('','USD','JPY',rates),'--');
  for (const bad of [0, -1, NaN, Infinity, '7', null]) {
    assert.equal(R.convertText('1','CNY','USD',{CNY:bad}),'--');
    assert.ok(Number.isNaN(R.convert(1,'CNY','USD',{CNY:bad})));
  }
});

test('full USD response covers all 52 currencies, deduplicates concurrent requests and keeps per-currency dates', async () => {
  const t = setup();
  assert.equal(new Set(t.CURRENCIES.map(c=>c.code)).size,52);
  assert.equal(t.getCurrency('BGN'),undefined);
  t.responses.push(ok(full(t)));
  assert.deepEqual(await Promise.all([t.R.refresh({}), t.R.refresh({})]),[true,true]);
  assert.equal(t.requests.length,1);
  assert.equal(t.requests[0].url,t.urls.PRIMARY);
  assert.equal(t.requests[0].options.usingCache,false);
  assert.equal(t.ui.get('app_refreshing'),false);
  const dates = JSON.parse(t.ui.get('app_rate_dates'));
  assert.equal(t.R.quoteDate('USD','CNY',dates),day(-1));
  assert.equal(t.R.quoteDate('EUR','USD',dates),day(0));
  assert.equal(t.R.quoteDate('EUR','CNY',dates),day(-1)+' – '+day(0));
  assert.equal(t.R.quoteDate('CNY','EUR',{}),'');
  assert.ok(Buffer.byteLength(t.saved.get(t.K.RATE_CACHE)) < 8192);
  const cache = await t.R.loadFromCache({});
  assert.deepEqual(cache.dates,dates);
  assert.deepEqual(cache.rates,JSON.parse(t.ui.get('app_rates_json')));
  t.closedAll();
});

test('ignore bad dates, unknown and duplicate quotes, invalid rates and wrong bases', async () => {
  const t = setup();
  t.responses.push(ok([row('JPY',150), row('CNY',1), row('CNY',2), row('AAA',4),
    row('USD',5), row('TWD',13,0,'EUR'), row('RUB',1,-100), row('KRW',5,5), row('VND',-3),
    row('IDR',0),row('SGD','3'), {...row('HKD',5),date:'2026-02-30'}, null]));
  const data = await t.R.fetchLatest();
  assert.deepEqual(data.rates,{JPY:150});
  assert.deepEqual(data.dates,{JPY:day(0)});
  t.closedAll();
});

test('use one complete fallback without mixing, preserve its date and enforce 1 hour backoff after restart', async () => {
  const t = setup();
  t.responses.push(ok([row('CNY',8)]),ok(backup({CNY:7,EUR:0.9})));
  assert.equal(await t.R.refresh({}),true);
  assert.equal(t.ui.get('app_rate_source'),'open.er-api.com');
  assert.deepEqual(JSON.parse(t.ui.get('app_rates_json')),{CNY:7,EUR:0.9});
  const cached = await t.R.loadFromCache({});
  assert.equal(cached.dates.CNY,new Date().toISOString().slice(0,10));
  const after = setup();
  for (const [k,v] of t.saved) after.saved.set(k,v);
  assert.equal(await after.R.refresh({}),false);
  assert.equal(after.requests.length,1);
  assert.equal(after.ui.get('app_rate_source'),'cache:open.er-api.com');
  assert.equal(after.ui.get('app_rate_ts'),cached.timestamp);
  t.closedAll(); after.closedAll();
});

test('select the most useful single snapshot and never overwrite cache when no requested pair is available', async () => {
  const t = setup();
  t.ui.set('app_base_currency','CNY');
  t.ui.set('app_selected_currencies',['CNY','JPY','VND']);
  t.responses.push(ok([row('CNY',7),row('JPY',150)]),ok(backup({VND:26000,JPY:155,EUR:0.9})));
  assert.equal(await t.R.refresh({}),true);
  assert.equal(t.ui.get('app_rate_source'),'frankfurter.dev v2');
  assert.deepEqual(JSON.parse(t.ui.get('app_rates_json')),{CNY:7,JPY:150});
  const saved = t.saved.get(t.K.RATE_CACHE);
  t.responses.push(ok([row('CNY',6),row('EUR',1)]));
  assert.equal(await t.R.refresh({}),false);
  assert.equal(t.ui.get('app_rate_source'),'cache:frankfurter.dev v2');
  assert.equal(t.saved.get(t.K.RATE_CACHE),saved);
  const second = setup();
  second.ui.set('app_base_currency','JPY');
  second.ui.set('app_selected_currencies',['JPY','CNY','VND']);
  second.responses.push(ok([row('CNY',7),row('USD',1),row('EUR',1),row('VND',26000)]),
    ok(backup({JPY:150,CNY:6.9})));
  assert.equal(await second.R.refresh({}),true);
  assert.equal(second.ui.get('app_rate_source'),'open.er-api.com');
  t.closedAll(); second.closedAll();
});

test('malformed API responses, mismatched USD and invalid cache do not create results', async () => {
  for (const invalid of [{...backup({CNY:7}),base_code:'EUR'},backup({USD:2,CNY:7}),
    {...backup({CNY:7}),result:'error'}, {...backup({CNY:7}),time_last_update_unix:0}]) {
    const t = setup();
    t.responses.push({responseCode:200,result:'{'},ok(invalid));
    assert.equal(await t.R.refresh({}),false);
    assert.equal(t.ui.has('app_rate_ts'),false);
    assert.equal(t.ui.get('app_refreshing'),false);
    for (const cache of ['!', '{}', JSON.stringify({base:'EUR',source:'open.er-api.com',timestamp:Date.now(),rates:{CNY:7}})]) {
      t.saved.set(t.K.RATE_CACHE,cache);
      assert.equal(await t.R.loadFromCache({}),null);
    }
    t.closedAll();
  }
});

test('offline failure preserves memory, marks fallback, keeps original fetch time and clears spinner', async () => {
  const t = setup();
  t.responses.push(ok(full(t)));
  t.store.putSync = () => { throw new Error('disk full'); };
  assert.equal(await t.R.refresh({}),true);
  const stamp = t.ui.get('app_rate_ts'), rates = t.ui.get('app_rates_json');
  t.responses.push(() => Promise.reject(new Error('timeout')));
  assert.equal(await t.R.refresh({}),false);
  assert.equal(await t.R.refresh({}),false);
  assert.equal(t.ui.get('app_rates_json'),rates);
  assert.equal(t.ui.get('app_rate_ts'),stamp);
  assert.equal(t.ui.get('app_rate_source'),'cache:frankfurter.dev v2');
  assert.equal(t.ui.get('app_refreshing'),false);
  assert.equal(t.ui.get('app_write_failed'),true);
  t.closedAll();
});

test('no network before opt-in and no fallback or caching after revocation', async () => {
  const t = setup();
  t.ui.delete('app_network_allowed');
  assert.equal(await t.R.fetchHistory('USD',['CNY'],30),null);
  assert.equal(await t.R.refresh({}),false);
  assert.equal(await t.R.fetchLatest(),null);
  assert.equal(t.requests.length,0);
  t.ui.set('app_network_allowed',true);
  let finish;
  t.responses.push(() => new Promise(resolve => { finish = resolve; }));
  const pending = t.R.refresh({});
  t.ui.set('app_network_allowed',false);
  t.R.cancelPending();
  t.ui.set('app_network_allowed',true);
  finish(ok(full(t)));
  assert.equal(await pending,false);
  assert.equal(t.requests.length,1);
  assert.equal(t.saved.has(t.K.RATE_CACHE),false);
  assert.equal(t.ui.get('app_refreshing'),false);
  t.closedAll();
});

test('v2 history excludes missing, invalid and conflicting rows and aligns all series chronologically', async () => {
  const t = setup();
  t.responses.push(ok([row('JPY',120),row('CNY',7),row('CNY',6,-1),row('JPY',0,-1),
    row('JPY',1,-2),row('JPY',2,-2),row('CNY',5,-2),row('JPY',100,-3),row('CNY',5,-3),
    row('JPY',105,-5),row('CNY',3,-5,'JPY'),row('JPY',110,-40),row('CNY',4,-40),
    row('JPY',109,1),row('CNY',5,1)]));
  const data = await t.R.fetchHistory('USD',['CNY','JPY'],30);
  assert.equal(t.requests[0].url,'https://api.frankfurter.dev/v2/rates?base=USD&quotes=CNY,JPY&from='+day(-29)+'&to='+day(0));
  assert.deepEqual(data.dates,[day(-3),day(0)]);
  assert.deepEqual(data.series,{CNY:[5,7],JPY:[100,120]});
  t.responses.push(ok([row('CNY',7)]));
  assert.equal(await t.R.fetchHistory('USD',['CNY'],30),null);
  for(const [base,codes] of [['USD',['USD']], ['XXX',['USD']], ['CNY',['USD','USD']], ['USD',[]], ['USD',['CNY&x=1']]]) {
    assert.equal(await t.R.fetchHistory(base,codes,30),null);
  }
  assert.equal(t.requests.length,2);
  t.closedAll();
});

if (process.env.RATEHUB_FIXTURES) {
  test('live snapshots: all selectable codes covered by both APIs, non-core and inverse histories available', async () => {
    const fixture = name => ok(JSON.parse(fs.readFileSync(path.join(process.env.RATEHUB_FIXTURES,name+'.json'),'utf8')));
    const t = setup();
    t.responses.push(fixture('p'),{responseCode:503},fixture('f'),fixture('h'),fixture('h2'),fixture('h3'));
    for(const source of ['frankfurter.dev v2','open.er-api.com']) {
      const data = await t.R.fetchLatest();
      assert.equal(data.source,source);
      assert.ok(Buffer.byteLength(JSON.stringify(data)) < 8192);
      for(const c of t.CURRENCIES) {
        if(c.code==='USD') continue;
        assert.ok(data.rates[c.code] > 0 && data.dates[c.code],c.code);
      }
      for (const base of t.CURRENCIES) for (const to of t.CURRENCIES) {
        const output = t.R.convertText('0.000001',base.code,to.code,data.rates);
        assert.ok(Number(output.replace(/,/g,'')) > 0,base.code+'/'+to.code+' '+output);
      }
    }
    for(const [base, codes] of [['VND',['USD']], ['RUB',['CNY','TWD','MNT']], ['USD',['CNY']]]) {
      const history = await t.R.fetchHistory(base,codes,30);
      assert.ok(history.dates.length>=2);
      for (const code of codes) assert.ok(history.series[code].every(v=>v>0));
      console.log(base+' → '+codes.join(',')+' '+history.dates.length+' points');
    }
    t.closedAll();
  });
}
