/**
 * 币种页：管理已选货币（添加/移除），支持搜索
 */
import { promptAction } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { GlassCard } from './GlassCard';
import { SettingsService } from '../services/SettingsService';
import { CURRENCIES, CurrencyDef } from '../model/Currency';
import { PrefKeys } from '../common/Constants';

@Component
export struct CurrencyTab {
  @StorageLink('app_selected_currencies') selected: string[] = [];
  @State keyword: string = '';

  private persistSelected(): void {
    const ctx = getContext(this) as common.UIAbilityContext;
    SettingsService.putString(ctx, PrefKeys.SELECTED, JSON.stringify(this.selected));
  }

  private addCurrency(code: string): void {
    if (this.selected.includes(code)) {
      return;
    }
    this.selected = [...this.selected, code];
    this.persistSelected();
  }

  private removeCurrency(code: string): void {
    if (this.selected.length <= 1) {
      promptAction.showToast({ message: $r('app.string.min_one_currency') });
      return;
    }
    this.selected = this.selected.filter((c: string) => c !== code);
    this.persistSelected();
  }

  private match(c: CurrencyDef, kw: string): boolean {
    if (!kw) {
      return true;
    }
    const k = kw.toLowerCase();
    return c.code.toLowerCase().includes(k) ||
      c.zh.includes(kw) ||
      c.en.toLowerCase().includes(k);
  }

  private selectedDefs(): CurrencyDef[] {
    const defs: CurrencyDef[] = [];
    for (let i = 0; i < this.selected.length; i++) {
      const c = CURRENCIES.find((d: CurrencyDef) => d.code === this.selected[i]);
      if (c) {
        defs.push(c);
      }
    }
    return defs;
  }

  build() {
    Column() {
      Text($r('app.string.add_currencies'))
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .width('100%')
        .padding({ left: 20, right: 20, top: 12, bottom: 4 })

      // 搜索框
      GlassCard({ radius: 20, sheen: false }) {
        Row({ space: 8 }) {
          Text('🔍').fontSize(16)
          TextInput({ text: this.keyword, placeholder: $r('app.string.search_hint') })
            .fontSize(15)
            .fontColor($r('app.color.text_primary'))
            .placeholderColor($r('app.color.text_tertiary'))
            .caretColor($r('app.color.accent'))
            .backgroundColor(Color.Transparent)
            .layoutWeight(1)
            .onChange((v: string) => {
              this.keyword = v;
            })
        }
        .width('100%')
        .padding({ left: 14, right: 14, top: 10, bottom: 10 })
      }
      .margin({ left: 16, right: 16, bottom: 10 })

      List({ space: 8 }) {
        // 已选区块
        ListItem() {
          Column({ space: 8 }) {
            Text($r('app.string.selected_count', this.selected.length))
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary'))
              .width('100%')

            ForEach(this.selectedDefs(), (c: CurrencyDef) => {
              Row({ space: 12 }) {
                Text(c.flag).fontSize(22)
                Column({ space: 2 }) {
                  Text(`${c.code} · ${c.zh}`)
                    .fontSize(15)
                    .fontColor($r('app.color.text_primary'))
                  Text(c.en)
                    .fontSize(11)
                    .fontColor($r('app.color.text_tertiary'))
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                Button() {
                  Text($r('app.string.remove'))
                    .fontSize(12)
                    .fontColor($r('app.color.danger'))
                }
                .height(30)
                .backgroundColor($r('app.color.glass_fill_weak'))
                .borderRadius(15)
                .onClick(() => {
                  this.removeCurrency(c.code);
                })
              }
              .width('100%')
              .padding({ left: 14, right: 14, top: 10, bottom: 10 })
              .borderRadius(16)
              .backgroundColor($r('app.color.glass_fill_weak'))
            }, (c: CurrencyDef) => c.code)
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }

        // 全部货币区块
        ListItem() {
          Column({ space: 8 }) {
            Text($r('app.string.all_currencies'))
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary'))
              .width('100%')

            ForEach(CURRENCIES.filter((c: CurrencyDef) => this.match(c, this.keyword)), (c: CurrencyDef) => {
              Row({ space: 12 }) {
                Text(c.flag).fontSize(22)
                Column({ space: 2 }) {
                  Text(`${c.code} · ${c.zh}`)
                    .fontSize(15)
                    .fontColor($r('app.color.text_primary'))
                  Text(c.en)
                    .fontSize(11)
                    .fontColor($r('app.color.text_tertiary'))
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                if (this.selected.includes(c.code)) {
                  Text($r('app.string.added'))
                    .fontSize(12)
                    .fontColor($r('app.color.success'))
                } else {
                  Button() {
                    Text($r('app.string.select'))
                      .fontSize(12)
                      .fontColor($r('app.color.text_on_accent'))
                  }
                  .height(30)
                  .backgroundColor($r('app.color.accent'))
                  .borderRadius(15)
                  .onClick(() => {
                    this.addCurrency(c.code);
                  })
                }
              }
              .width('100%')
              .padding({ left: 14, right: 14, top: 10, bottom: 10 })
              .borderRadius(16)
              .backgroundColor($r('app.color.glass_fill_weak'))
            }, (c: CurrencyDef) => c.code)
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }
      }
      .width('100%')
      .layoutWeight(1)
      .padding({ left: 16, right: 16, bottom: 8 })
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
    }
    .width('100%')
    .height('100%')
  }
}
