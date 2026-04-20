/**
 * 壶记 设计系统
 * Theme / Color / Typography / Spacing / Radius
 */

export class HuJiColor {
  // 背景
  static readonly BG_PRIMARY: string = '#0F0B08';
  static readonly BG_SECONDARY: string = '#1A130D';
  static readonly SURFACE: string = '#221912';
  static readonly SURFACE_ELEVATED: string = '#2C2018';

  // 品牌
  static readonly BRAND_PRIMARY: string = '#B8743D';   // 老段泥红棕
  static readonly BRAND_SECONDARY: string = '#8C4A2B'; // 底槽清深紫砂
  static readonly BRAND_ACCENT: string = '#D4AF7A';    // 烫金点缀
  static readonly BRAND_DARK: string = '#5C3220';

  // 文字
  static readonly TEXT_PRIMARY: string = '#F5EEE3';
  static readonly TEXT_SECONDARY: string = '#C5B8A5';
  static readonly TEXT_TERTIARY: string = '#7A6F60';
  static readonly TEXT_INVERSE: string = '#1A130D';

  // 状态
  static readonly DIVIDER: string = '#33271D';
  static readonly SUCCESS: string = '#7FA666';
  static readonly WARNING: string = '#D4A24A';
  static readonly ERROR: string = '#C04848';

  // 半透明
  static readonly OVERLAY_30: string = '#4D000000';
  static readonly OVERLAY_50: string = '#80000000';
  static readonly OVERLAY_70: string = '#B3000000';
  static readonly GLASS: string = '#1AFFFFFF';
}

export class HuJiSize {
  // 间距
  static readonly SPACE_XS: number = 4;
  static readonly SPACE_S: number = 8;
  static readonly SPACE_M: number = 12;
  static readonly SPACE_L: number = 16;
  static readonly SPACE_XL: number = 20;
  static readonly SPACE_XXL: number = 24;
  static readonly SPACE_XXXL: number = 32;
  static readonly SPACE_HUGE: number = 48;

  // 字号
  static readonly FONT_DISPLAY: number = 36;
  static readonly FONT_TITLE_L: number = 28;
  static readonly FONT_TITLE_M: number = 22;
  static readonly FONT_TITLE_S: number = 18;
  static readonly FONT_BODY_L: number = 16;
  static readonly FONT_BODY_M: number = 14;
  static readonly FONT_CAPTION: number = 12;

  // 圆角
  static readonly RADIUS_S: number = 8;
  static readonly RADIUS_M: number = 12;
  static readonly RADIUS_L: number = 16;
  static readonly RADIUS_XL: number = 20;
  static readonly RADIUS_XXL: number = 28;

  // 高度
  static readonly TAB_BAR_HEIGHT: number = 64;
  static readonly NAV_BAR_HEIGHT: number = 56;
  static readonly BUTTON_HEIGHT: number = 52;
}

export class HuJiFont {
  static readonly WEIGHT_REGULAR: number = 400;
  static readonly WEIGHT_MEDIUM: number = 500;
  static readonly WEIGHT_SEMIBOLD: number = 600;
  static readonly WEIGHT_BOLD: number = 700;

  // 中式衬线字体(系统优先序)
  static readonly FAMILY_SERIF: string = 'HarmonyOS Sans SC, serif';
  static readonly FAMILY_SANS: string = 'HarmonyOS Sans, sans-serif';
}

/**
 * 通用渐变 stops(直接传入 ArkUI linearGradient.colors)
 */
export class HuJiGradient {
  static readonly BRAND: Array<[ResourceColor, number]> = [
    ['#B8743D', 0],
    ['#8C4A2B', 1]
  ];

  static readonly DARK_OVERLAY: Array<[ResourceColor, number]> = [
    ['#FF000000', 0],
    ['#00000000', 1]
  ];

  static readonly GOLD: Array<[ResourceColor, number]> = [
    ['#D4AF7A', 0],
    ['#B8743D', 1]
  ];
}
