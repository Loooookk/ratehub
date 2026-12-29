import { SkinPalette } from '../common/SkinPalette';
/**
 * Keep the highlight behind card content so it cannot wash out text or intercept gestures.
 * No percentage-height overlay inside the auto-sized list rows.
 */
@Component
export struct GlassCard {
  @StorageLink('app_skin') skin: string = 'default';
  @Prop radius: number = 22;
  @Prop strong: boolean = false;
  @Prop sheen: boolean = true;
  @BuilderParam content: () => void;

  build() {
    Column() {
      this.content();
    }
    .width('100%')
    .backgroundBlurStyle(this.skin === 'default' ? BlurStyle.COMPONENT_THICK :
      this.skin === 'glass' ? BlurStyle.COMPONENT_ULTRA_THIN : BlurStyle.NONE,
      { scale: this.skin === 'glass' ? 0.14 : 1 })
    .linearGradient({
      angle: this.skin === 'glass' ? 128 : this.skin === 'sunset' ? 60 : 155,
      colors: [
        [this.sheen || this.skin === 'glass' ? SkinPalette.glassHighlight(this.skin) : SkinPalette.glassFill(this.skin), 0.0],
        [this.strong ? SkinPalette.glassFillStrong(this.skin) : SkinPalette.glassFill(this.skin), this.skin === 'glass' ? 0.32 : 0.6],
        [SkinPalette.glassFill(this.skin), 1.0]
      ]
    })
    .borderRadius(this.skin === 'glass' ? this.radius + 7 : this.skin === 'celadon' ? 13 : this.radius)
    .border({ width: this.skin === 'glass' ? 1.6 : 1, color: SkinPalette.glassBorder(this.skin) })
    .shadow({
      radius: this.skin === 'celadon' ? 3 : this.strong ? 16 : 8,
      color: SkinPalette.shadow(this.skin),
      offsetY: this.strong ? 5 : 2
    })
  }
}
