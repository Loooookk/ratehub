'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const root = path.resolve(__dirname, '..');
const source = 'entry/src/main/';
const read = name => fs.readFileSync(path.join(root, name), 'utf8');
function files(below) {
  return fs.readdirSync(path.join(root, below), {withFileTypes:true})
    .flatMap(item => item.isDirectory() ? files(path.join(below, item.name)) : [path.join(below, item.name)]);
}
test('the free build has no sign-in configuration, commerce dependency, or additional permission', () => {
  for (const f of ['oh-package.json5','entry/oh-package.json5']) {
    const meta = JSON.parse(read(f));
    assert.deepEqual(meta.dependencies, {});
  }
  const app = JSON.parse(read(source+'module.json5')).module;
  assert.deepEqual(app.requestPermissions.map(p => p.name), ['ohos.permission.INTERNET']);
  assert.ok(!app.metadata?.some(x => x.name === 'client_id'));
  assert.equal(JSON.parse(read('AppScope/app.json5')).app.bundleName, 'com.yyxie.ratehub');
  for (const name of files(source)) {
    assert.doesNotMatch(name, /(?:ratehub-services|agconnect-services)\.json$|(?:AccountSettings|AccountService|HuaweiSession|SubscriptionService)\.ets$/i);
    if (/\.(?:ets|json5?)$/.test(name)) {
      assert.doesNotMatch(read(name), /@hw-agconnect|@kit\.(?:Account|IAP)Kit|app_(?:vip|uid|has_accounts)|ratehub\.vip|\/v1\/(?:vip|account|iap)\/|会员|购买恢复|\bVIP\b/i, name);
    }
  }
});
test('the only app data endpoints are the two quote services', () => {
  const hosts = new Set();
  for (const f of files(source+'ets').filter(f => f.endsWith('.ets') && !f.endsWith('LegalText.ets'))) {
    for (const match of read(f).matchAll(/https?:\/\/[a-z0-9.-]+/gi)) {
      const u = new URL(match[0]);
      assert.equal(u.protocol, 'https:');
      if (['beian.miit.gov.cn','www.exchangerate-api.com','frankfurter.dev'].includes(u.hostname)) continue;
      hosts.add(u.hostname);
    }
  }
  assert.deepEqual([...hosts].sort(), ['api.frankfurter.dev','open.er-api.com']);
});
test('offline skin selection and local history are in settings, with both trend ranges in the converter', () => {
  const settings = read(source+'ets/components/SettingsTab.ets');
  for(const c of ['SkinPicker', 'HistorySettings', 'AlertSettings']) assert.ok(settings.includes(c+'()'),c);
  const view = read(source+'ets/components/ConvertTab.ets');
  assert.ok(view.includes('this.chartRange(30)') && view.includes('this.chartRange(90)'));
  for (const locale of ['', '.en']) {
    const doc = read('docs/policy/privacy-policy'+locale+'.txt');
    assert.match(doc, locale ? /free/i : /免费/);
    assert.match(doc, /100/);
  }
});
