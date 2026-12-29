import { common } from '@kit.AbilityKit';
import { SkinPalette } from '../common/SkinPalette';
import { SkinService } from '../services/SkinService';

@Component
export struct SkinPicker {
  @StorageLink('app_skin') skin: string = 'default';
  @StorageLink('app_use_english') english: boolean = false;
  @State saving: boolean = false;

  private async choose(id: string): Promise<void> {
    if (this.saving || this.skin === id) {
      return;
    }
    this.saving = true;
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      if (!await SkinService.select(ctx, id)) {
        this.getUIContext().getPromptAction().showToast({ message: $r('app.string.error_setting') });
      }
    } catch {
      AppStorage.setOrCreate<boolean>('app_write_failed', true);
    } finally {
      this.saving = false;
    }
  }

  @Builder
  choice(id: string, name: string) {
    Button({ type: ButtonType.Normal }) {
      Column() {
        Stack() {
          if (id !== 'default') {
            Image(SkinPalette.artwork(id)).objectFit(ImageFit.Cover).width('100%').height('100%')
              .draggable(false).hitTestBehavior(HitTestMode.None)
          }
          Row({ space: 6 }) {
            Text('¥').height(24).width(24).borderRadius(id === 'celadon' ? 7 : 12)
              .backgroundColor(SkinPalette.accentSoft(id)).fontColor(SkinPalette.accent(id)).textAlign(TextAlign.Center)
            Column({ space: 5 }) {
              Row().height(4).width('85%').borderRadius(2).backgroundColor(SkinPalette.accent(id))
              Row().height(3).width('54%').borderRadius(2).backgroundColor(SkinPalette.textSecondary(id))
            }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          }.padding(6).width('74%').constraintSize({ maxWidth: 116 })
          .borderRadius(id === 'glass' ? 20 : 10).backgroundColor(SkinPalette.glassFillStrong(id))
          .border({ color: SkinPalette.glassBorder(id), width: 1 })
        }.width('100%').height(64)
        .linearGradient({ angle: 145, colors: [[SkinPalette.bgGradientTop(id), 0], [SkinPalette.bgGradientBottom(id), 1]] })
        Row({ space: 4 }) {
          Text(name).fontSize(13).fontWeight(FontWeight.Medium).layoutWeight(1)
            .fontColor(SkinPalette.textPrimary(id)).maxLines(2).minFontSize(11).maxFontSize(13)
          if (this.skin === id) {
            Text('✓').fontSize(13).fontWeight(FontWeight.Bold).height(20).width(20).borderRadius(10)
              .textAlign(TextAlign.Center).fontColor(Color.White).backgroundColor(SkinPalette.actionBg(id))
          }
        }.padding({ left: 9, right: 8, top: 5, bottom: 5 }).constraintSize({ minHeight: 34 }).width('100%')
        .backgroundColor(SkinPalette.panel(id))
      }.width('100%').borderRadius(12).clip(true)
    }.layoutWeight(1).padding(2).borderRadius(16)
    .border({ width: 2, radius: 16, color: this.skin === id ? SkinPalette.accent(id) : Color.Transparent })
    .backgroundColor(Color.Transparent)
    .accessibilityText(name + (this.skin === id ? (this.english ? ', selected' : '，已选中') : ''))
    .enabled(!this.saving).onClick(() => { this.choose(id); })
  }

  build() {
    Column({ space: 6 }) {
      Text(this.english ? 'Skins' : '界面皮肤').fontSize(14).fontWeight(FontWeight.Bold)
        .width('100%').fontColor(SkinPalette.accent(this.skin))
      Row({ space: 6 }) {
        this.choice('default', this.english ? 'Classic' : '经典')
        this.choice('glass', this.english ? 'Liquid Glass' : '液态玻璃')
      }.width('100%')
      Row({ space: 6 }) {
        this.choice('celadon', this.english ? 'Celadon' : '青瓷')
        this.choice('sunset', this.english ? 'Sunset' : '暮霞')
      }.width('100%')
    }.width('100%')
  }
}
