// Run offline with node --test tests/skin-display.cjs.
const {test} = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const root = path.join(__dirname, '../entry/src/main');
const read = file => fs.readFileSync(path.join(root, file),'utf8');
const codes = ['glass', 'celadon', 'sunset'];
const tones = ['text_primary','text_secondary','text_tertiary','accent','accent_soft','action_bg','panel',
  'bg_gradient_top','bg_gradient_bottom','glass_fill','glass_fill_strong','glass_border','glass_highlight','shadow','divider','key_bg'];
const rgb = hex => hex.slice(-6).match(/../g).map(s => parseInt(s,16));
function composite(hex, bg) {
  const a = hex.length === 9 ? parseInt(hex.slice(1,3),16)/255 : 1;
  return rgb(hex).map((channel,i) => channel*a+bg[i]*(1-a));
}
function luminance(pixels) {
  return pixels.map(s => s/255).map(c=>c<=0.04045?c/12.92:Math.pow((c+.055)/1.055,2.4))
    .reduce((sum,part,i)=>sum+part*[.2126,.7152,.0722][i],0);
}
function contrast(a,b) {
  const l1=luminance(a), l2=luminance(b);
  return (Math.max(l1,l2)+.05)/(Math.min(l1,l2)+.05);
}
for (const mode of ['base','dark']) {
  const list = JSON.parse(read('resources/'+mode+'/element/skin_colors.json')).color;
  const colors = new Map(list.map(row => [row.name,row.value]));
  assert.equal(colors.size,list.length);
  for (const id of codes) test(id+' '+mode+': artwork, resource pairs and basic control contrast',()=>{
    const svg = read('resources/'+mode+'/media/skin_'+id+'.svg');
    assert.match(svg,/<svg [^>]*viewBox="0 0 420 900"/);
    assert.doesNotMatch(svg,/href=|<script|<image|foreignObject/i);
    const get = tone => colors.get(id+'_'+tone);
    for(const tone of tones) assert.match(get(tone),/^#[0-9A-F]{6}([0-9A-F]{2})?$/);
    // Baseline palette tests. Actual material blur and artwork are checked separately in screenshots.
    const panel=rgb(get('panel'));
    for (const name of ['text_primary','text_secondary','accent']) {
      assert.ok(contrast(rgb(get(name)),panel)>=4.5,name+' on panel');
    }
    assert.ok(contrast(rgb(get('accent')),composite(get('accent_soft'),panel))>=4.5,'accent on button');
    assert.ok(contrast(rgb('#FFFFFF'),rgb(get('action_bg')))>=4.5,'white on primary action');
    for (const bg of ['bg_gradient_top','bg_gradient_bottom']) {
      assert.ok(contrast(rgb(get('text_primary')),rgb(get(bg)))>=4.5,'heading on base');
    }
  });
}
test('all appearance choices are available in Settings, including in offline mode',()=>{
  const main = read('ets/pages/Index.ets');
  assert.match(main,/SkinService\.sync\(ctx\);\s*await NetworkPolicy\.restore\(ctx\)/);
  assert.match(main,/if \(this.active && this.ready\) \{\s*SkinService\.sync\(this\.context\(\)\)/);
  const settings = read('ets/components/SettingsTab.ets');
  assert.match(settings,/Divider\(\).*\s+SkinPicker\(\)\s+Divider\(\)/);
  assert.match(settings,/HistorySettings\(\)/);
  assert.match(settings,/AlertSettings\(\)/);
  const picker = read('ets/components/SkinPicker.ets');
  assert.match(picker,/'Skins' : '界面皮肤'/);
  assert.match(picker,/SkinService\.select\(ctx, id\)/);
  assert.doesNotMatch(picker,/app_network_allowed|NetworkPolicy/);
  for (const id of ['default',...codes]) assert.ok(picker.includes("this.choice('"+id+"'"));
  for (const file of ['ConvertTab','ChartCard','CurrencyTab','SettingsTab','HistorySettings','SkinPicker','FoldSummary','AlertSettings','GlassCard']) {
    const component = read('ets/components/'+file+'.ets');
    assert.ok(component.includes("@StorageLink('app_skin')"),file);
    assert.ok(component.includes('SkinPalette.'),file);
  }
});

test('bottom navigation respects the active palette, compact space, contrast and press cancellation',()=>{
  const page = read('ets/pages/Index.ets');
  const tabs = page.match(/\.tabBar\(this\.tabIcon\(.*\)\)/g);
  assert.equal(tabs.length,3);
  assert.match(page,/this\.plan\.main\.height < 420 && this\.plan\.main\.width >= 400/);
  assert.match(page,/barHeight\(this\.plan\.main\.height < 420 \? 48 : 62\)/);
  assert.match(page,/barBackgroundColor\(this\.skin === 'default' \? SkinPalette.panel\(this.skin\) : SkinPalette.glassFillStrong\(this.skin\)\)/);
  assert.match(page,/TouchType\.Cancel.*\{\s*this.pressedTab = -1/);
  assert.match(page,/accessibilityGroup\(true\).accessibilityText\(label\)/);
  assert.ok(!page.includes('.barOverlap(true)'));
  const colors = page.substring(page.indexOf('private navTop('),page.indexOf('  @Builder\n  navContents')).match(/#[A-F0-9]{6}/g);
  assert.equal(colors.length,6);
  for (const c of colors) assert.ok(contrast(rgb(c),rgb('#FFFFFF'))>=4.5,c);
});
