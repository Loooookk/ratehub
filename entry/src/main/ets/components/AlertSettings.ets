import { SkinPalette } from '../common/SkinPalette';
import { common } from '@kit.AbilityKit';
import { AlertService, AlertItem, alertDate, validThreshold } from '../services/AlertService';
import { GlassCard } from './GlassCard';

@Component
export struct AlertSettings {
  @StorageLink('app_skin') skin: string = 'default';
  @StorageLink('app_selected_currencies') codes: string[] = [];
  @StorageLink('app_base_currency') base: string = 'USD';
  @StorageLink('app_alert_revision') @Watch('load') revision: number = 0;
  @StorageLink('app_network_allowed') online: boolean = false;
  @StorageLink('app_rate_ts') fetched: number = 0;
  @StorageLink('app_rate_source') source: string = '';
  @State rows: AlertItem[] = [];
  @State editing: boolean = false;
  @State picker: string = '';
  @State from: string = 'USD';
  @State to: string = 'CNY';
  @State rise: boolean = true;
  @State limit: string = '';
  @State busy: boolean = false;
  @State error: string = '';

  private context(): common.UIAbilityContext {
    return this.getUIContext().getHostContext() as common.UIAbilityContext;
  }

  aboutToAppear(): void {
    this.load();
  }

  private load(): void {
    this.rows = AlertService.list(this.context());
  }

  private start(): void {
    this.from = this.base;
    this.to = this.codes.find((code: string) => code !== this.from) ?? '';
    this.error = '';
    this.limit = '';
    this.picker = '';
    this.rise = true;
    this.editing = true;
  }

  private choose(code: string): void {
    if (this.picker === 'from') {
      if (this.to === code) {
        this.to = this.from;
      }
      this.from = code;
    } else {
      if (this.from === code) {
        this.from = this.to;
      }
      this.to = code;
    }
    this.limit = '';
    this.picker = '';
    this.error = '';
  }

  private current(): string {
    if (!this.fetched || !this.source || this.source.startsWith('cache:')) {
      return '';
    }
    const item = AlertService.baseline(this.from, this.to);
    return item ? this.quote(item) : '';
  }

  private quote(item: AlertItem): string {
    return '1 ' + item.base + ' = ' + Number(item.value.toPrecision(15)).toString() +
      ' ' + item.target + '  ·  ' + alertDate(item);
  }

  private async submit(action: string, id: number): Promise<void> {
    if (this.busy) {
      return;
    }
    this.busy = true;
    this.error = '';
    try {
      let result = 'error';
      if (action === 'add') {
        if (!this.codes.includes(this.from) || !this.codes.includes(this.to)) {
          this.error = 'invalid';
          return;
        }
        result = await AlertService.add(this.context(), this.from, this.to, this.rise, this.limit);
      } else if (action === 'retry') {
        result = await AlertService.retry(this.context(), id);
      } else {
        result = await AlertService.remove(this.context(), id);
      }
      if (result === 'ok') {
        if (action === 'add') {
          this.editing = false;
        }
        this.load();
      } else {
        this.error = result;
      }
    } catch {
      this.error = 'error';
    } finally {
      this.busy = false;
    }
  }

  private message(): Resource {
    switch (this.error) {
      case 'denied': return $r('app.string.alert_denied');
      case 'refresh': return $r('app.string.alert_details');
      case 'invalid': return $r('app.string.alert_invalid');
      case 'reached': return $r('app.string.alert_reached');
      case 'full': return $r('app.string.alert_full');
      case 'exists': return $r('app.string.alert_exists');
      case 'pending': return $r('app.string.alert_pending');
      default: return $r('app.string.alert_error');
    }
  }

  @Builder
  chooseDirection(up: boolean) {
    Button({ type: ButtonType.Normal }) {
      Text(up ? $r('app.string.alert_rise') : $r('app.string.alert_fall'))
        .fontSize(14)
        .textAlign(TextAlign.Center)
        .fontColor(this.rise === up ? $r('app.color.text_on_accent') : SkinPalette.textPrimary(this.skin))
    }
    .layoutWeight(1)
    .constraintSize({ minHeight: 44 })
    .padding(6)
    .borderRadius(14)
    .backgroundColor(this.rise === up ? SkinPalette.actionBg(this.skin) : SkinPalette.keyBg(this.skin))
    .onClick(() => {
      this.rise = up;
      this.error = '';
    })
  }

  @Builder
  selector(part: string) {
    Button((part === 'from' ? this.from : this.to) + '  ▾')
      .layoutWeight(1)
      .height(44)
      .fontSize(15)
      .backgroundColor(SkinPalette.accentSoft(this.skin))
      .fontColor(SkinPalette.accent(this.skin))
      .onClick(() => { this.picker = this.picker === part ? '' : part; })
  }

  @Builder
  editor() {
    Column({ space: 10 }) {
      Row({ space: 8 }) {
        this.selector('from')
        Text('→').fontSize(18).fontColor(SkinPalette.textSecondary(this.skin))
        this.selector('to')
      }.width('100%')
      if (this.picker) {
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.codes, (code: string) => {
            Button(code).fontSize(14).height(44).margin({ right: 6, bottom: 6 })
              .backgroundColor(SkinPalette.keyBg(this.skin)).fontColor(SkinPalette.textPrimary(this.skin))
              .onClick(() => { this.choose(code); })
          }, (code: string) => code)
        }.width('100%')
      }
      if (this.current()) {
        Text(this.current()).fontSize(14).fontColor(SkinPalette.textPrimary(this.skin)).width('100%')
      } else {
        Text($r('app.string.alert_details')).fontSize(13).fontColor(SkinPalette.textSecondary(this.skin)).width('100%')
      }
      Row({ space: 6 }) {
        this.chooseDirection(true)
        this.chooseDirection(false)
      }.width('100%')
      TextInput({ text: this.limit, placeholder: $r('app.string.alert_limit') })
        .type(InputType.NUMBER_DECIMAL)
        .height(48)
        .fontSize(16)
        .fontColor(SkinPalette.textPrimary(this.skin))
        .backgroundColor(SkinPalette.keyBg(this.skin))
        .onPaste((value: string, event: PasteEvent) => {
          event.preventDefault?.();
          const text = value.trim();
          this.limit = validThreshold(text) ? text : '';
          this.error = this.limit ? '' : 'invalid';
        })
        .onChange((value: string) => {
          this.limit = value;
          this.error = '';
        })
      Text($r('app.string.alert_privacy')).fontSize(13).fontColor(SkinPalette.textSecondary(this.skin)).width('100%')
      Button($r('app.string.alert_save'))
        .width('100%').height(46).fontSize(15)
        .backgroundColor(SkinPalette.actionBg(this.skin)).fontColor($r('app.color.text_on_accent'))
        .onClick(() => { this.submit('add', 0); })
      Button($r('app.string.alert_cancel'))
        .width('100%').height(44).fontSize(15)
        .backgroundColor(SkinPalette.keyBg(this.skin)).fontColor(SkinPalette.textPrimary(this.skin))
        .onClick(() => { this.editing = false; this.error = ''; })
    }
    .width('100%')
  }

  @Builder
  record(item: AlertItem) {
    Column({ space: 6 }) {
      Divider().color(SkinPalette.divider(this.skin)).margin({ top: 5, bottom: 5 })
      Text(item.base + '/' + item.target + (item.rise ? ' ≥ ' : ' ≤ ') + item.limit)
        .fontSize(16).fontWeight(FontWeight.Medium).fontColor(SkinPalette.textPrimary(this.skin)).width('100%')
      Text(this.quote(item)).fontSize(13).fontColor(SkinPalette.textSecondary(this.skin)).width('100%')
      Text(item.status === 'active' ? $r('app.string.alert_active') :
        (item.status === 'sent' ? $r('app.string.alert_sent') : $r('app.string.alert_pending')))
        .fontSize(13).fontColor(item.status === 'pending' ? $r('app.color.danger') : SkinPalette.accent(this.skin))
        .width('100%')
      Flex({ justifyContent: FlexAlign.End, wrap: FlexWrap.Wrap }) {
        if (item.status === 'pending') {
          Button($r('app.string.alert_retry')).fontSize(14).height(44).margin({ right: 8 })
            .backgroundColor(SkinPalette.accentSoft(this.skin)).fontColor(SkinPalette.accent(this.skin))
            .onClick(() => { this.submit('retry', item.id); })
        }
        Button($r('app.string.alert_remove')).fontSize(14).height(44)
          .backgroundColor(SkinPalette.keyBg(this.skin)).fontColor($r('app.color.danger'))
          .onClick(() => { this.submit('remove', item.id); })
      }.width('100%')
    }.width('100%')
  }

  build() {
    GlassCard() {
      Column({ space: 10 }) {
        Text($r('app.string.alert_title')).fontSize(14).fontWeight(FontWeight.Bold)
          .fontColor(SkinPalette.accent(this.skin)).width('100%')
        Text($r('app.string.alert_description')).fontSize(13).fontColor(SkinPalette.textSecondary(this.skin)).width('100%')
        if (!this.online) {
          Text($r('app.string.offline_hint')).fontSize(14).fontColor(SkinPalette.textSecondary(this.skin)).width('100%')
        } else if (this.editing) {
          this.editor()
        } else {
          Button($r('app.string.alert_new')).width('100%').height(44).fontSize(15)
            .backgroundColor(SkinPalette.accentSoft(this.skin)).fontColor(SkinPalette.accent(this.skin))
            .onClick(() => { this.start(); })
        }
        if (this.error) {
          Text(this.message()).fontSize(14).fontColor($r('app.color.danger')).width('100%')
        }
        ForEach(this.rows, (item: AlertItem) => {
          this.record(item)
        }, (item: AlertItem) => item.id + '-' + item.status + '-' + item.stamp)
      }
      .enabled(!this.busy)
      .width('100%')
      .padding(16)
    }
  }
}
