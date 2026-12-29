// Static resource references let HarmonyOS pick the correct light or dark variant.
export class SkinPalette {
  static bgGradientTop(skin: string): Resource {
    return skin === 'glass' ? $r('app.color.glass_bg_gradient_top') :
      skin === 'celadon' ? $r('app.color.celadon_bg_gradient_top') :
      skin === 'sunset' ? $r('app.color.sunset_bg_gradient_top') :
      $r('app.color.bg_gradient_top');
  }

  static bgGradientBottom(skin: string): Resource {
    return skin === 'glass' ? $r('app.color.glass_bg_gradient_bottom') :
      skin === 'celadon' ? $r('app.color.celadon_bg_gradient_bottom') :
      skin === 'sunset' ? $r('app.color.sunset_bg_gradient_bottom') :
      $r('app.color.bg_gradient_bottom');
  }

  static textPrimary(skin: string): Resource {
    return skin === 'glass' ? $r('app.color.glass_text_primary') :
      skin === 'celadon' ? $r('app.color.celadon_text_primary') :
      skin === 'sunset' ? $r('app.color.sunset_text_primary') :
      $r('app.color.text_primary');
  }

  static textSecondary(skin: string): Resource {
    return skin === 'glass' ? $r('app.color.glass_text_secondary') :
      skin === 'celadon' ? $r('app.color.celadon_text_secondary') :
      skin === 'sunset' ? $r('app.color.sunset_text_secondary') :
      $r('app.color.text_secondary');
  }

  static textTertiary(skin: string): Resource {
    return skin === 'glass' ? $r('app.color.glass_text_tertiary') :
      skin === 'celadon' ? $r('app.color.celadon_text_tertiary') :
      skin === 'sunset' ? $r('app.color.sunset_text_tertiary') :
      $r('app.color.text_tertiary');
  }

  static glassFill(skin: string): Resource {
    return skin === 'glass' ? $r('app.color.glass_glass_fill') :
      skin === 'celadon' ? $r('app.color.celadon_glass_fill') :
      skin === 'sunset' ? $r('app.color.sunset_glass_fill') :
      $r('app.color.glass_fill');
  }

  static glassFillStrong(skin: string): Resource {
    return skin === 'glass' ? $r('app.color.glass_glass_fill_strong') :
      skin === 'celadon' ? $r('app.color.celadon_glass_fill_strong') :
      skin === 'sunset' ? $r('app.color.sunset_glass_fill_strong') :
      $r('app.color.glass_fill_strong');
  }

  static glassBorder(skin: string): Resource {
    return skin === 'glass' ? $r('app.color.glass_glass_border') :
      skin === 'celadon' ? $r('app.color.celadon_glass_border') :
      skin === 'sunset' ? $r('app.color.sunset_glass_border') :
      $r('app.color.glass_border');
  }

  static glassHighlight(skin: string): Resource {
    return skin === 'glass' ? $r('app.color.glass_glass_highlight') :
      skin === 'celadon' ? $r('app.color.celadon_glass_highlight') :
      skin === 'sunset' ? $r('app.color.sunset_glass_highlight') :
      $r('app.color.glass_highlight');
  }

  static divider(skin: string): Resource {
    return skin === 'glass' ? $r('app.color.glass_divider') :
      skin === 'celadon' ? $r('app.color.celadon_divider') :
      skin === 'sunset' ? $r('app.color.sunset_divider') :
      $r('app.color.divider');
  }

  static accent(skin: string): Resource {
    return skin === 'glass' ? $r('app.color.glass_accent') :
      skin === 'celadon' ? $r('app.color.celadon_accent') :
      skin === 'sunset' ? $r('app.color.sunset_accent') :
      $r('app.color.accent');
  }

  static accentSoft(skin: string): Resource {
    return skin === 'glass' ? $r('app.color.glass_accent_soft') :
      skin === 'celadon' ? $r('app.color.celadon_accent_soft') :
      skin === 'sunset' ? $r('app.color.sunset_accent_soft') :
      $r('app.color.accent_soft');
  }

  static actionBg(skin: string): Resource {
    return skin === 'glass' ? $r('app.color.glass_action_bg') :
      skin === 'celadon' ? $r('app.color.celadon_action_bg') :
      skin === 'sunset' ? $r('app.color.sunset_action_bg') :
      $r('app.color.action_bg');
  }

  static shadow(skin: string): Resource {
    return skin === 'glass' ? $r('app.color.glass_shadow') :
      skin === 'celadon' ? $r('app.color.celadon_shadow') :
      skin === 'sunset' ? $r('app.color.sunset_shadow') :
      $r('app.color.shadow');
  }

  static keyBg(skin: string): Resource {
    return skin === 'glass' ? $r('app.color.glass_key_bg') :
      skin === 'celadon' ? $r('app.color.celadon_key_bg') :
      skin === 'sunset' ? $r('app.color.sunset_key_bg') :
      $r('app.color.key_bg');
  }

  static panel(skin: string): Resource {
    return skin === 'glass' ? $r('app.color.glass_panel') :
      skin === 'celadon' ? $r('app.color.celadon_panel') :
      skin === 'sunset' ? $r('app.color.sunset_panel') :
      $r('app.color.panel');
  }

  static tabUnselected(skin: string): Resource {
    return skin === 'glass' ? $r('app.color.glass_text_secondary') :
      skin === 'celadon' ? $r('app.color.celadon_text_secondary') :
      skin === 'sunset' ? $r('app.color.sunset_text_secondary') :
      $r('app.color.tab_unselected');
  }

  static artwork(skin: string): Resource {
    return skin === 'glass' ? $r('app.media.skin_glass') :
      skin === 'celadon' ? $r('app.media.skin_celadon') : $r('app.media.skin_sunset');
  }
}
