import { ColorSchemeMode, CyclePhase, ThemePaletteId } from '../model/CycleModels';

/**
 * 素月 PureMoon 静态默认配色（向后兼容暖月珊瑚浅色令牌）
 */
export class AppColors {
  static readonly BG_CANVAS: string = '#FAF7F4';
  static readonly BG_CARD: string = '#FFFFFF';
  static readonly BG_SOFT: string = '#F4EFEA';
  static readonly BG_ELEVATED: string = '#FCF9F6';
  static readonly BORDER_LIGHT: string = '#EFE8E1';
  static readonly BORDER_STRONG: string = '#D8CEC4';
  static readonly DIVIDER: string = '#F0EAE4';

  static readonly INK_PRIMARY: string = '#2F2A28';
  static readonly INK_SECONDARY: string = '#786D68';
  static readonly INK_MUTED: string = '#A89E98';
  static readonly INK_DISABLED: string = '#CFC7C1';
  static readonly INK_ON_ACCENT: string = '#FFFFFF';

  static readonly CORAL: string = '#D97C7E';
  static readonly CORAL_DEEP: string = '#BE6164';
  static readonly CORAL_SOFT: string = '#FAEAE9';
  static readonly CORAL_TINT: string = '#F5D6D5';
  static readonly CORAL_PREDICT_BORDER: string = '#E5A3A4';

  static readonly SAGE: string = '#6E9C87';
  static readonly SAGE_DEEP: string = '#4F7E68';
  static readonly SAGE_SOFT: string = '#E8F3EE';
  static readonly SAGE_TINT: string = '#D4E9DF';

  static readonly AMBER: string = '#D89E59';
  static readonly AMBER_SOFT: string = '#FBF2E4';

  static readonly STONE: string = '#9B8F89';
  static readonly STONE_SOFT: string = '#F2EDE8';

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

export class ThemeSwatchMeta {
  id: ThemePaletteId;
  name: string;
  tagline: string;
  primaryHex: string;
  secondaryHex: string;
  canvasLightHex: string;
  canvasDarkHex: string;

  constructor(
    id: ThemePaletteId,
    name: string,
    tagline: string,
    primaryHex: string,
    secondaryHex: string,
    canvasLightHex: string,
    canvasDarkHex: string
  ) {
    this.id = id;
    this.name = name;
    this.tagline = tagline;
    this.primaryHex = primaryHex;
    this.secondaryHex = secondaryHex;
    this.canvasLightHex = canvasLightHex;
    this.canvasDarkHex = canvasDarkHex;
  }
}

export const THEME_SWATCHES: ThemeSwatchMeta[] = [
  new ThemeSwatchMeta(ThemePaletteId.CORAL, '暖月珊瑚', '莫兰迪暖白', '#D97C7E', '#6E9C87', '#FAF7F4', '#181514'),
  new ThemeSwatchMeta(ThemePaletteId.SAKURA, '樱花浅粉', '柔雾樱粉调', '#DE7A9B', '#65A194', '#FDF7F9', '#1A1417'),
  new ThemeSwatchMeta(ThemePaletteId.SAGE, '静谧鼠尾草', '森系青瓷绿', '#5B9279', '#D47E7A', '#F4F8F6', '#131917'),
  new ThemeSwatchMeta(ThemePaletteId.LAVENDER, '暮云薰衣草', '温柔紫罗兰', '#8F7AC4', '#D37C95', '#F8F6FC', '#16141D'),
  new ThemeSwatchMeta(ThemePaletteId.PEACH, '奶油蜜桃', '杏桃暖阳色', '#DE8862', '#6D9A7C', '#FDF9F3', '#1B1612')
];

/**
 * 动态多配色 + 浅深色双模式主题令牌（严格 ArkTS 类，支持 @StorageProp 实时响应刷新）
 */
export class ThemePalette {
  id: ThemePaletteId;
  name: string;
  isDark: boolean;

  bgCanvas: string;
  bgCard: string;
  bgSoft: string;
  bgElevated: string;
  borderLight: string;
  borderStrong: string;
  divider: string;

  inkPrimary: string;
  inkSecondary: string;
  inkMuted: string;
  inkDisabled: string;
  inkOnAccent: string;

  coral: string;
  coralDeep: string;
  coralSoft: string;
  coralTint: string;
  coralPredictBorder: string;

  sage: string;
  sageDeep: string;
  sageSoft: string;
  sageTint: string;

  amber: string;
  amberSoft: string;

  stone: string;
  stoneSoft: string;

  danger: string;
  dangerSoft: string;
  success: string;

  ringTrack: string;
  chartBarMuted: string;
  chartGrid: string;

  constructor(
    id: ThemePaletteId,
    name: string,
    isDark: boolean,
    bgCanvas: string,
    bgCard: string,
    bgSoft: string,
    bgElevated: string,
    borderLight: string,
    borderStrong: string,
    divider: string,
    inkPrimary: string,
    inkSecondary: string,
    inkMuted: string,
    inkDisabled: string,
    inkOnAccent: string,
    coral: string,
    coralDeep: string,
    coralSoft: string,
    coralTint: string,
    coralPredictBorder: string,
    sage: string,
    sageDeep: string,
    sageSoft: string,
    sageTint: string,
    amber: string,
    amberSoft: string,
    stone: string,
    stoneSoft: string,
    danger: string,
    dangerSoft: string,
    success: string,
    ringTrack: string,
    chartBarMuted: string,
    chartGrid: string
  ) {
    this.id = id;
    this.name = name;
    this.isDark = isDark;
    this.bgCanvas = bgCanvas;
    this.bgCard = bgCard;
    this.bgSoft = bgSoft;
    this.bgElevated = bgElevated;
    this.borderLight = borderLight;
    this.borderStrong = borderStrong;
    this.divider = divider;
    this.inkPrimary = inkPrimary;
    this.inkSecondary = inkSecondary;
    this.inkMuted = inkMuted;
    this.inkDisabled = inkDisabled;
    this.inkOnAccent = inkOnAccent;
    this.coral = coral;
    this.coralDeep = coralDeep;
    this.coralSoft = coralSoft;
    this.coralTint = coralTint;
    this.coralPredictBorder = coralPredictBorder;
    this.sage = sage;
    this.sageDeep = sageDeep;
    this.sageSoft = sageSoft;
    this.sageTint = sageTint;
    this.amber = amber;
    this.amberSoft = amberSoft;
    this.stone = stone;
    this.stoneSoft = stoneSoft;
    this.danger = danger;
    this.dangerSoft = dangerSoft;
    this.success = success;
    this.ringTrack = ringTrack;
    this.chartBarMuted = chartBarMuted;
    this.chartGrid = chartGrid;
  }
}

export class ThemeRegistry {
  static defaultLight(): ThemePalette {
    return ThemeRegistry.resolve(ThemePaletteId.CORAL, false);
  }

  static resolveEffectiveDark(schemeMode: ColorSchemeMode, systemIsDark: boolean): boolean {
    if (schemeMode === ColorSchemeMode.DARK) {
      return true;
    }
    if (schemeMode === ColorSchemeMode.LIGHT) {
      return false;
    }
    return systemIsDark;
  }

  static accentForPhase(phase: CyclePhase, theme: ThemePalette): string {
    if (phase === CyclePhase.PERIOD || phase === CyclePhase.DELAYED || phase === CyclePhase.EMPTY) {
      return theme.coral;
    }
    if (phase === CyclePhase.FERTILE || phase === CyclePhase.PREGNANCY) {
      return theme.sage;
    }
    if (phase === CyclePhase.OVULATION) {
      return theme.amber;
    }
    return theme.stone;
  }

  static softBgForPhase(phase: CyclePhase, theme: ThemePalette): string {
    if (phase === CyclePhase.PERIOD || phase === CyclePhase.DELAYED || phase === CyclePhase.EMPTY) {
      return theme.coralSoft;
    }
    if (phase === CyclePhase.FERTILE || phase === CyclePhase.PREGNANCY) {
      return theme.sageSoft;
    }
    if (phase === CyclePhase.OVULATION) {
      return theme.amberSoft;
    }
    return theme.stoneSoft;
  }

  static resolve(paletteId: ThemePaletteId, isDark: boolean): ThemePalette {
    if (paletteId === ThemePaletteId.SAKURA) {
      return isDark ? ThemeRegistry.sakuraDark() : ThemeRegistry.sakuraLight();
    }
    if (paletteId === ThemePaletteId.SAGE) {
      return isDark ? ThemeRegistry.sageDark() : ThemeRegistry.sageLight();
    }
    if (paletteId === ThemePaletteId.LAVENDER) {
      return isDark ? ThemeRegistry.lavenderDark() : ThemeRegistry.lavenderLight();
    }
    if (paletteId === ThemePaletteId.PEACH) {
      return isDark ? ThemeRegistry.peachDark() : ThemeRegistry.peachLight();
    }
    return isDark ? ThemeRegistry.coralDark() : ThemeRegistry.coralLight();
  }

  private static coralLight(): ThemePalette {
    return new ThemePalette(
      ThemePaletteId.CORAL, '暖月珊瑚', false,
      '#FAF7F4', '#FFFFFF', '#F3EDE7', '#FCF9F6', '#ECE3DA', '#D1C4B8', '#EFE8E1',
      '#2F2A28', '#736862', '#9D928B', '#CBC2BC', '#FFFFFF',
      '#D97C7E', '#B85B5E', '#FAEAE9', '#F2CECD', '#E09A9C',
      '#6E9C87', '#4B7A65', '#E8F3EE', '#CFE6DC',
      '#D69B53', '#FBF1E2',
      '#928680', '#F1ECE7',
      '#C95D5F', '#FBE8E8', '#5B8F77',
      '#EDE6DF', '#E8C2C3', '#EFE9E3'
    );
  }

  private static coralDark(): ThemePalette {
    return new ThemePalette(
      ThemePaletteId.CORAL, '暖月珊瑚', true,
      '#171413', '#231F1D', '#2E2826', '#292422', '#3A322F', '#5A4F4A', '#342D2A',
      '#F5EFEA', '#C3B7B0', '#968A83', '#615752', '#FFFFFF',
      '#E2888A', '#F5B0B2', '#3B2527', '#533235', '#D68082',
      '#7BB098', '#A5D4BF', '#1E3129', '#2A4539',
      '#E3AE6B', '#382D1F',
      '#A69B94', '#2C2725',
      '#E67A7C', '#3E2325', '#73B295',
      '#342D2A', '#6C4749', '#38302D'
    );
  }

  private static sakuraLight(): ThemePalette {
    return new ThemePalette(
      ThemePaletteId.SAKURA, '樱花浅粉', false,
      '#FDF7F9', '#FFFFFF', '#F7ECF0', '#FFF9FB', '#F0DFE6', '#D5BAC5', '#F2E5EB',
      '#31262B', '#77666E', '#A18E97', '#D1C0C8', '#FFFFFF',
      '#DE7A9B', '#B85478', '#FCEAF0', '#F5CEDC', '#E498B3',
      '#63A093', '#427E71', '#E6F4F1', '#CCE8E2',
      '#DC9E64', '#FDF2E6',
      '#94848C', '#F4EBF0',
      '#CC5B70', '#FCE8EC', '#569385',
      '#F0E3E8', '#EBC1D0', '#F1E6EB'
    );
  }

  private static sakuraDark(): ThemePalette {
    return new ThemePalette(
      ThemePaletteId.SAKURA, '樱花浅粉', true,
      '#1A1417', '#261E22', '#32282D', '#2C2327', '#3E3138', '#5E4B55', '#372B31',
      '#F7EEF2', '#C7B6BE', '#9A8891', '#64545C', '#FFFFFF',
      '#E88CA9', '#F8B6CB', '#3E242E', '#583140', '#DE83A1',
      '#78B6A8', '#A6D9CE', '#1D332F', '#294741',
      '#E6B178', '#3B2F21',
      '#AA9AA2', '#2E252A',
      '#EA7B90', '#41222A', '#6EB3A4',
      '#362B31', '#6D4555', '#3B2F35'
    );
  }

  private static sageLight(): ThemePalette {
    return new ThemePalette(
      ThemePaletteId.SAGE, '静谧鼠尾草', false,
      '#F4F8F6', '#FFFFFF', '#E9F1ED', '#F8FBF9', '#DCE7E1', '#B8C9C0', '#E3ECE7',
      '#24302B', '#607269', '#8B9D94', '#BFCBC5', '#FFFFFF',
      '#5B9279', '#3F745C', '#E5F2EC', '#C8E4D7', '#86B6A0',
      '#CF7E7A', '#AE5C58', '#FBECEB', '#F3D2D0',
      '#CE9852', '#FAF1E2',
      '#7E8F87', '#EBF2EE',
      '#C85D5D', '#FBE8E8', '#4F886D',
      '#E2ECE7', '#B9D6C9', '#E5EFEA'
    );
  }

  private static sageDark(): ThemePalette {
    return new ThemePalette(
      ThemePaletteId.SAGE, '静谧鼠尾草', true,
      '#131917', '#1D2522', '#26312D', '#212B27', '#303F39', '#4D6159', '#2A3832',
      '#ECF4F0', '#B5C7BE', '#879B91', '#53645C', '#FFFFFF',
      '#70AB90', '#A1D6BD', '#1D332A', '#29493C', '#69A489',
      '#DF8D89', '#F5B5B2', '#392524', '#523432',
      '#DFAD68', '#382E1F',
      '#94A89E', '#242F2B',
      '#E57C7C', '#3D2424', '#69AC8D',
      '#2A3832', '#446858', '#2E3D37'
    );
  }

  private static lavenderLight(): ThemePalette {
    return new ThemePalette(
      ThemePaletteId.LAVENDER, '暮云薰衣草', false,
      '#F8F6FC', '#FFFFFF', '#EFEBF7', '#FBF9FE', '#E5DEF2', '#C5B9DC', '#EAE4F5',
      '#2B2635', '#6D657C', '#978FA8', '#C6C0D2', '#FFFFFF',
      '#8F7AC4', '#6E58A6', '#EFEAFA', '#DDD3F3', '#AE9CD8',
      '#689D96', '#487B74', '#E6F3F1', '#CCE6E2',
      '#D69D5A', '#FBF2E4',
      '#8D859B', '#F0ECF7',
      '#C95F73', '#FCE9ED', '#5A928A',
      '#EAE4F4', '#CBC0E6', '#ECE7F5'
    );
  }

  private static lavenderDark(): ThemePalette {
    return new ThemePalette(
      ThemePaletteId.LAVENDER, '暮云薰衣草', true,
      '#16141D', '#211E2B', '#2B2738', '#262231', '#383249', '#574E70', '#312C40',
      '#F1EEF8', '#BFB8CE', '#9189A3', '#5D566D', '#FFFFFF',
      '#A490DB', '#C9BBF2', '#2D2542', '#40345D', '#9B86D4',
      '#7BB2AA', '#A8D8D1', '#1D3330', '#294743',
      '#E2AE6E', '#392F20',
      '#A198B2', '#292534',
      '#E77E92', '#3F232A', '#71AEA5',
      '#312C40', '#544774', '#353046'
    );
  }

  private static peachLight(): ThemePalette {
    return new ThemePalette(
      ThemePaletteId.PEACH, '奶油蜜桃', false,
      '#FDF9F3', '#FFFFFF', '#F6EDE2', '#FFFCF8', '#EFE2D3', '#D4C0AA', '#F2E7DA',
      '#322923', '#78695E', '#A49488', '#D0C3B8', '#FFFFFF',
      '#DE8862', '#BA6540', '#FCEEE6', '#F5D5C4', '#E4A383',
      '#6C9A7C', '#4A795B', '#E7F3EB', '#CFE6D7',
      '#D19A47', '#FBF2DF',
      '#95867B', '#F4ECE3',
      '#CA5E58', '#FBE8E6', '#5A8F6D',
      '#EFE5DA', '#ECC7B4', '#F1E8DE'
    );
  }

  private static peachDark(): ThemePalette {
    return new ThemePalette(
      ThemePaletteId.PEACH, '奶油蜜桃', true,
      '#1B1612', '#27201B', '#332A23', '#2D251F', '#41352C', '#625043', '#392E26',
      '#F7F0E9', '#C8B9AE', '#9C8D82', '#65584F', '#FFFFFF',
      '#E99A76', '#F8C0A5', '#3E291F', '#57392B', '#DE906C',
      '#80B191', '#AED7BC', '#1E3225', '#2A4634',
      '#E1AE5D', '#392F1C',
      '#AB9C90', '#2F2721',
      '#E77C76', '#402422', '#71AD87',
      '#372D25', '#6E4C3C', '#3C3129'
    );
  }
}
