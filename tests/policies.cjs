// Local policy regression tests. Only in-memory OS and persistence adapters are used.
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const assert = require('node:assert/strict');
const sdk = process.env.DEVECO_SDK_HOME || 'C:/Program Files/Huawei/DevEco Studio/sdk';
const ts = require(path.join(sdk, 'default/openharmony/ets/build-tools/ets-loader/node_modules/typescript'));
const root = path.resolve(__dirname, '../entry/src/main/ets');
const names = ['common/Constants', 'model/FoldPlan', 'services/NetworkPolicy', 'services/FoldService'];
const loaders = names.map(name => {
  const source = fs.readFileSync(path.join(root, name + '.ets'), 'utf8');
  const js = ts.transpileModule(source, {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 }
  }).outputText;
  return [name.split('/').pop(), new Function('require', 'exports', 'AppStorage', 'canIUse', js)];
});

function setup(saved = new Map()) {
  const state = new Map();
  const storage = {get: k => state.get(k), setOrCreate: (k, v) => state.set(k, v)};
  const events = [];
  const read = async (_, key, fallback) => saved.has(key) ? saved.get(key) : fallback;
  const settings = {
    getBoolean: read, getNumber: read, getString: read,
    async putString(_, key, value) {
      events.push(['write', key, value]);
      saved.set(key, value);
      return true;
    }
  };
  const rate = { cancelPending() { events.push(['cancel', state.get('app_network_allowed')]); } };
  const subscriptions = new Map();
  const region = { displayId: 7, creaseRects: [{left: 490, top: 0, width: 20, height: 800}] };
  const screen = {id: 7, width: 1000, height: 800, rotation: 0, getLiveCreaseRegion: () => region};
  const listeners = {
    on(name, fn) { subscriptions.set(name, fn); },
    off(name, fn) { assert.equal(subscriptions.get(name), fn); subscriptions.delete(name); }
  };
  const display = {
    ...listeners, isFoldable: () => true, getFoldStatus: () => 3,
    getDefaultDisplaySync: () => screen, getCurrentFoldCreaseRegion: () => region
  };
  const win = {
    ...listeners,
    getWindowProperties: () => ({windowRect: {top: 0, left: 0, width: screen.width, height: screen.height}}),
    getWindowAvoidArea: () => ({leftRect: {width:0}, rightRect: {width:0}, topRect: {height:0}, bottomRect: {height:0}})
  };
  const deviceInfo = {sdkApiVersion: 24};
  const modules = {
    SettingsService: { SettingsService: settings }, RateService: {RateService: rate},
    '@kit.ArkUI': { display, window: {AvoidAreaType: {TYPE_SYSTEM: 0, TYPE_NAVIGATION_INDICATOR: 1}} },
    '@kit.BasicServicesKit': { deviceInfo }
  };
  for (const [name, load] of loaders) {
    const exports = {};
    load(id => modules[id.split('/').pop()], exports, storage, () => true);
    modules[name] = exports;
  }
  return { state, saved, events, settings, display, screen, region, deviceInfo, win, subscriptions,
    bounds: () => JSON.parse(state.get('app_fold_bounds')),
    FoldPlan: modules.FoldPlan.FoldPlan, FoldService: modules.FoldService.FoldService,
    policy: modules.NetworkPolicy.NetworkPolicy, keys: modules.Constants.PrefKeys,
    intervals: modules.Constants.REFRESH_OPTIONS, fallback: modules.Constants.DEFAULT_REFRESH_MIN };
}

const vertical = (x, width = 0.02) => ({x, y: 0, width, height: 1});
const horizontal = (y, height = 0.02) => ({x: 0, y, width: 1, height});
const box = p => [p.x, p.y, p.width, p.height].map(v => Math.round(v * 1000)/1000);

test('book and tabletop modes leave ten vp on both sides of the physical crease', () => {
  const { FoldPlan } = setup();
  const book = new FoldPlan(1000, 800, [vertical(0.49)]);
  assert.deepEqual(box(book.side), [0, 0, 480, 800]);
  assert.deepEqual(box(book.main), [520, 0, 480, 800]);
  const desk = new FoldPlan(800, 1000, [horizontal(0.49)]);
  assert.deepEqual(box(desk.side), [0, 0, 800, 480]);
  assert.deepEqual(box(desk.main), [0, 520, 800, 480]);
});

test('unsorted parallel creases and overlapping segments never cut into the controls', () => {
  const { FoldPlan } = setup();
  for (const [width,height,bars] of [
    [1200,840,[vertical(.66),vertical(.32)]],
    [840,1200,[horizontal(.66),horizontal(.32)]],
    [1200,840,[vertical(.48,.04),vertical(.49,.04)]],
    [840,1200,[horizontal(.48,.04),horizontal(.49,.04)]]
  ]) {
    const plan = new FoldPlan(width, height, bars);
    assert.ok(plan.side);
    for (const p of [plan.main, plan.side]) {
      assert.ok(p.x >= 0 && p.y >= 0 && p.width > 0 && p.height > 0);
      assert.ok(p.x + p.width <= width + 1e-6 && p.y + p.height <= height + 1e-6);
      for (const bar of bars) {
        assert.ok(p.x + p.width <= width * bar.x - 9.99 || p.x >= width * (bar.x + bar.width) + 9.99 ||
          p.y + p.height <= height * bar.y - 9.99 || p.y >= height * (bar.y + bar.height) + 9.99);
      }
    }
  }
});

test('missing, offscreen, invalid or transient creases fall back to usable window bounds', () => {
  const { FoldPlan } = setup();
  for (const bars of [[], [vertical(-1), horizontal(2)], [vertical(.5,-.1)], [horizontal(NaN)]]) {
    const plan = new FoldPlan(340, 620, bars);
    assert.equal(plan.side, null);
    assert.deepEqual(box(plan.main), [0,0,340,620]);
  }
  assert.deepEqual(box(new FoldPlan(0,0,[vertical(.5)]).main), [0,0,0,0]);
  const edge = new FoldPlan(900, 800, [vertical(.85)]);
  assert.equal(edge.side, null);
  assert.deepEqual(box(edge.main), [0,0,755,800]);
  const small = new FoldPlan(544,320,[vertical(.48,.04)]);
  assert.equal(small.side,null);
  assert.ok(small.main.width >= 240 && small.main.width < 282);
  const zeroThickness = new FoldPlan(960, 800, [vertical(.5,0)]);
  assert.deepEqual(box(zeroThickness.main), [490,0,470,800]);
});

test('live fold events track orientation, window offsets and system insets, and detach safely', () => {
  const { FoldService, win, display, bounds, subscriptions } = setup();
  win.getWindowProperties = () => ({windowRect: {left: 80, top: 70, width: 840, height: 680}});
  win.getWindowAvoidArea = type => ({
    leftRect:{width: 20},rightRect:{width:20},topRect:{height:30},bottomRect:{height:type === 0 ? 0 : 50}
  });
  const service = new FoldService();
  service.attach(win);
  assert.equal(subscriptions.size,3);
  assert.equal(bounds()[0].x,390/800);
  assert.equal(bounds()[0].y,-100/600);
  assert.equal(bounds()[0].width,20/800);
  display.getFoldStatus = () => 1;
  subscriptions.get('foldStatusChange')();
  assert.deepEqual(bounds(), []);
  display.getFoldStatus = () => 3;
  subscriptions.get('windowRectChange')();
  assert.equal(bounds().length,1);
  service.detach();
  assert.equal(subscriptions.size,0);
  assert.deepEqual(bounds(), []);
});

test('natural portrait coordinates on API 12 rotate correctly to landscape', () => {
  const { FoldService, screen, win, bounds, deviceInfo } = setup();
  deviceInfo.sdkApiVersion = 12;
  screen.width = 800; screen.height = 1000;
  const service = new FoldService();
  for (const rotation of [1,3]) {
    screen.rotation = rotation;
    service.attach(win);
    assert.deepEqual(box(bounds()[0]), [0,.49,1,.02]);
    service.detach();
  }
});

test('an unavailable display or mismatched display ID cannot leak old hinge coordinates', () => {
  const { FoldService, win, display, bounds, region } = setup();
  const service = new FoldService();
  service.attach(win);
  assert.equal(bounds().length,1);
  region.displayId = 9;
  service.sync();
  assert.deepEqual(bounds(), []);
  display.getFoldStatus = () => { throw new Error('display changed'); };
  service.sync();
  assert.deepEqual(bounds(), []);
  service.detach();
});

test('multi-hinge display events use current screen coordinates and fall back to the static panel', () => {
  const { FoldService, screen, win, display, bounds, subscriptions } = setup();
  const service = new FoldService();
  screen.rotation = 1;
  screen.width = 800; screen.height = 1000;
  screen.getLiveCreaseRegion = () => ({
    displayId:7, creaseRects:[
      {left:0,top:315,width:800,height:20}, {left:0,top:665,width:800,height:20}
    ]
  });
  service.attach(win);
  for (const status of [13,21,22,23]) {
    display.getFoldStatus = () => status;
    subscriptions.get('foldDisplayModeChange')();
    assert.deepEqual(bounds().map(box), [[0,.315,1,.02], [0,.665,1,.02]]);
  }
  screen.getLiveCreaseRegion = () => { throw new Error('OS API unavailable'); };
  service.sync();
  assert.deepEqual(bounds().map(box), [[0,.49,1,.02]]);
  win.getWindowProperties = () => ({windowRect: {top:0,left:0,width:0,height:0}});
  service.sync();
  assert.deepEqual(bounds(), []);
  service.detach();
});

test('flat displays skip subscriptions and transient fold information cannot enable split mode', () => {
  const { FoldService, display, win, bounds, subscriptions } = setup();
  display.isFoldable = () => false;
  const service = new FoldService();
  service.attach(win);
  assert.equal(subscriptions.size, 0);
  service.sync();
  assert.deepEqual(bounds(), []);
  service.detach();
});

const now = Date.UTC(2026, 6, 9, 12);
const minute = 60000;

test('first launch, legacy acceptance and unknown settings never imply network consent', async () => {
  for (const choice of [undefined, '', 'true', 'unexpected']) {
    const { saved, keys, policy, events, state } = setup();
    if (choice !== undefined) {
      saved.set('privacy_agreed', true);
      saved.set(keys.NETWORK_CHOICE, choice);
    }
    await policy.restore({});
    assert.equal(state.get('app_auto_refresh'), true);
    assert.equal(state.get('app_network_allowed'), false);
    assert.equal(state.get('app_ask_network'), true);
    state.set('app_foreground', true);
    assert.equal(policy.shouldRefresh(now, 0), false);
    assert.equal(policy.ensureAllowed(), false);
    assert.deepEqual(events, []);
  }
});

test('consent survives relaunch, and an explicit refusal prompts again only for user actions', async () => {
  const { saved, keys, state, policy } = setup();
  await policy.restore({});
  state.set('app_ask_network', false);
  assert.equal(await policy.choose({}, true), true);
  assert.equal(policy.ensureAllowed(), true);
  assert.equal(state.get('app_ask_network'), false);
  assert.equal(saved.get(keys.NETWORK_CHOICE), 'yes');
  const reopened = setup(saved);
  await reopened.policy.restore({});
  assert.equal(reopened.state.get('app_network_allowed'), true);
  assert.equal(reopened.state.get('app_ask_network'), false);
  assert.equal(await reopened.policy.choose({}, false), true);
  assert.equal(saved.get(keys.NETWORK_CHOICE), 'no');
  const offline = setup(saved);
  await offline.policy.restore({});
  offline.state.set('app_foreground', true);
  assert.equal(offline.policy.shouldRefresh(now, 0), false);
  assert.equal(offline.state.get('app_ask_network'), false);
  assert.equal(offline.policy.ensureAllowed(), false);
  assert.equal(offline.state.get('app_ask_network'), true);
});

test('a failed write cannot grant access, and revocation cancels requests before waiting for disk', async () => {
  const { policy, state, settings, events, keys } = setup();
  settings.putString = async () => false;
  assert.equal(await policy.choose({}, true), false);
  assert.equal(state.get('app_network_allowed'), false);
  state.set('app_network_allowed', true);
  state.set('app_refresh_failed', true);
  let finish;
  settings.putString = (_, key, value) => new Promise(resolve => {
    events.push(['write', key, value]);
    finish = resolve;
  });
  const pending = policy.choose({}, false);
  assert.deepEqual(events, [['cancel', false], ['write', keys.NETWORK_CHOICE, 'no']]);
  assert.equal(state.get('app_network_allowed'), false);
  assert.equal(state.get('app_refresh_failed'), false);
  finish(false);
  assert.equal(await pending, false);
  assert.equal(state.get('app_network_allowed'), false);
});

test('manual consent and automatic refresh are independent', async () => {
  const { policy, saved, keys, state } = setup();
  saved.set(keys.NETWORK_CHOICE, 'yes');
  saved.set(keys.AUTO_REFRESH, false);
  await policy.restore({});
  state.set('app_foreground', true);
  assert.equal(policy.shouldRefresh(now, 0), false);
  assert.equal(policy.ensureAllowed(), true);
  state.set('app_auto_refresh', true);
  assert.equal(policy.shouldRefresh(now, 0), true);
  state.set('app_refreshing', true);
  assert.equal(policy.shouldRefresh(now, 0), false);
  state.set('app_refreshing', false);
  state.set('app_foreground', false);
  assert.equal(policy.shouldRefresh(now + 86400000, 0), false);
  state.set('app_foreground', true);
  assert.equal(policy.shouldRefresh(now + 86400000, 0), true);
});

test('all supported refresh boundaries apply on resume, with safe defaults for invalid settings', async () => {
  const { policy, saved, keys, state, intervals, fallback } = setup();
  saved.set(keys.NETWORK_CHOICE, 'yes');
  assert.deepEqual(intervals, [60,180,360,720,1440]);
  assert.equal(fallback, 360);
  for (const interval of [...intervals, -1, 0, NaN, 15, 9999999]) {
    saved.set(keys.REFRESH_INTERVAL, interval);
    await policy.restore({});
    const expected = intervals.includes(interval) ? interval : fallback;
    assert.equal(state.get('app_interval'), expected);
    const due = now + expected * minute;
    state.set('app_interval', interval);
    state.set('app_rate_ts', now);
    state.delete('app_foreground');
    assert.equal(policy.shouldRefresh(due, 0), false);
    state.set('app_foreground', false);
    assert.equal(policy.shouldRefresh(due, 0), false);
    state.set('app_foreground', true);
    assert.equal(policy.shouldRefresh(due - 1, 0), false);
    assert.equal(policy.shouldRefresh(due, 0), true);
  }
});

test('failed refreshes back off for fifteen minutes, and clock rollback cannot block recovery', async () => {
  const { policy, saved, keys, state } = setup();
  saved.set(keys.NETWORK_CHOICE, 'yes');
  await policy.restore({});
  state.set('app_foreground', true);
  for (const last of [undefined, 0, -1, now - 1440 * minute]) {
    state.set('app_rate_ts', last);
    assert.equal(policy.shouldRefresh(now, 0), true);
    assert.equal(policy.shouldRefresh(now, now), false);
    assert.equal(policy.shouldRefresh(now + 15 * minute - 1, now), false);
    assert.equal(policy.shouldRefresh(now + 15 * minute, now), true);
  }
  state.set('app_rate_ts', now + minute);
  assert.equal(policy.shouldRefresh(now, now + minute), true);
  state.set('app_rate_ts', now - minute);
  assert.equal(policy.shouldRefresh(now, now + minute), false);
});
