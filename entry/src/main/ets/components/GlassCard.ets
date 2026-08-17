/**
 * 液态玻璃卡片组件
 *
 * 效果分层（自下而上）：
 *  1. backgroundBlurStyle —— 对卡片后方内容做系统级毛玻璃模糊（HarmonyOS 6 上即为原生液态玻璃质感）
 *  2. 半透明玻璃底色 + 1px 高亮描边
 *  3. 顶部斜向高光（模拟玻璃反光）+ 底部内阴影
 *  4. 柔和投影
 *
 * 用法：
 *  GlassCard({ radius: 24 }) {
 *    Column() { ... }
 *  }
 */
@Component
export struct GlassCard {
  /** 圆角半径，默认 24 */
  @Prop radius: number = 24;
  /** 是否加深玻璃填充（用于主卡片） */
  @Prop strong: boolean = false;
  /** 是否显示顶部高光 */
  @Prop sheen: boolean = true;
  /** 内容 */
  @BuilderParam content: () => void;

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Column() {
        this.content();
      }
      .width('100%')

      if (this.sheen) {
        // 斜向镜面高光：只在卡片上半部分叠加，营造液态玻璃反光
        Column()
          .width('100%')
          .height('45%')
          .linearGradient({
            angle: 160,
            colors: [
              [$r('app.color.glass_highlight'), 0.0],
              [$r('app.color.glass_highlight'), 0.28],
              [$r('app.color.glass_fill_weak'), 1.0]
            ]
          })
          .borderRadius({ topLeft: this.radius, topRight: this.radius })
          .hitTestBehavior(HitTestMode.None)
      }
    }
    .width('100%')
    .backgroundBlurStyle(BlurStyle.COMPONENT_ULTRA_THICK)
    .backgroundColor(this.strong ? $r('app.color.glass_fill_strong') : $r('app.color.glass_fill'))
    .borderRadius(this.radius)
    .border({
      width: 1,
      color: $r('app.color.glass_border')
    })
    .shadow({
      radius: 20,
      color: $r('app.color.shadow'),
      offsetX: 0,
      offsetY: 6
    })
  }
}
