/**
 * 素月 PureMoon 设计系统令牌
 * 柔和暖白 + 莫兰迪珊瑚粉 / 鼠尾草绿
 */
export class AppColors {
  // 背景与卡片层级
  static readonly BG_CANVAS: string = '#FAF7F4';
  static readonly BG_CARD: string = '#FFFFFF';
  static readonly BG_SOFT: string = '#F4EFEA';
  static readonly BG_ELEVATED: string = '#FCF9F6';
  static readonly BORDER_LIGHT: string = '#EFE8E1';
  static readonly DIVIDER: string = '#F0EAE4';

  // 文字墨色层级
  static readonly INK_PRIMARY: string = '#2F2A28';
  static readonly INK_SECONDARY: string = '#786D68';
  static readonly INK_MUTED: string = '#A89E98';
  static readonly INK_ON_ACCENT: string = '#FFFFFF';

  // 经期 · 莫兰迪珊瑚粉
  static readonly CORAL: string = '#D97C7E';
  static readonly CORAL_DEEP: string = '#BE6164';
  static readonly CORAL_SOFT: string = '#FAEAE9';
  static readonly CORAL_TINT: string = '#F5D6D5';
  static readonly CORAL_PREDICT_BORDER: string = '#E5A3A4';

  // 易孕期 / 排卵 · 鼠尾草绿
  static readonly SAGE: string = '#6E9C87';
  static readonly SAGE_DEEP: string = '#4F7E68';
  static readonly SAGE_SOFT: string = '#E8F3EE';
  static readonly SAGE_TINT: string = '#D4E9DF';

  // 排卵日 / 强阳点缀 · 暖琥珀金
  static readonly AMBER: string = '#D89E59';
  static readonly AMBER_SOFT: string = '#FBF2E4';

  // 情绪与安全期 · 暖石色
  static readonly STONE: string = '#9B8F89';
  static readonly STONE_SOFT: string = '#F2EDE8';

  // 状态提示色
  static readonly DANGER: string = '#C95D5F';
  static readonly DANGER_SOFT: string = '#FBE8E8';
  static readonly SUCCESS: string = '#5F937B';
}

export class AppMetrics {
  static readonly RADIUS_SM: number = 10;
  static readonly RADIUS_MD: number = 14;
  static readonly RADIUS_LG: number = 20;
  static readonly RADIUS_XL: number = 28;
  static readonly RADIUS_PILL: number = 999;

  static readonly PAGE_PADDING: number = 16;
  static readonly CARD_PADDING: number = 16;
  static readonly SECTION_GAP: number = 14;
}
