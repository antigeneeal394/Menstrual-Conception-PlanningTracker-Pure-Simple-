import { ColorSchemeMode, CyclePhase, ThemePaletteId } from '../model/CycleModels';

export class AppMetrics {
  static readonly RADIUS_SM: number = 10;
  static readonly RADIUS_MD: number = 14;
  static readonly RADIUS_LG: number = 20;
  static readonly RADIUS_XL: number = 28;
  static readonly RADIUS_PILL: number = 999;

  static readonly PAGE_PADDING: number = 16;
  static readonly SECTION_GAP: number = 14;
}

export class ThemeSwatchMeta {
  id: ThemePaletteId;
  name: string;
  tagline: string;
  primaryHex: string;
  secondaryHex: string;

  constructor(
    id: ThemePaletteId,
    name: string,
    tagline: string,
    primaryHex: string,
    secondaryHex: string
  ) {
    this.id = id;
    this.name = name;
    this.tagline = tagline;
    this.primaryHex = primaryHex;
    this.secondaryHex = secondaryHex;
  }
}

export const THEME_SWATCHES: ThemeSwatchMeta[] = [
  new ThemeSwatchMeta(ThemePaletteId.CORAL, '暖月珊瑚', '莫兰迪暖白', '#D97C7E', '#6E9C87'),
  new ThemeSwatchMeta(ThemePaletteId.SAKURA, '樱花浅粉', '柔雾樱粉调', '#DE7A9B', '#65A194'),
  new ThemeSwatchMeta(ThemePaletteId.SAGE, '静谧鼠尾草', '森系青瓷绿', '#5B9279', '#D47E7A'),
  new ThemeSwatchMeta(ThemePaletteId.LAVENDER, '暮云薰衣草', '温柔紫罗兰', '#8F7AC4', '#D37C95'),
  new ThemeSwatchMeta(ThemePaletteId.PEACH, '奶油蜜桃', '杏桃暖阳色', '#DE8862', '#6D9A7C')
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

  static badgeInkForPhase(phase: CyclePhase, theme: ThemePalette): string {
    if (phase === CyclePhase.PERIOD || phase === CyclePhase.DELAYED || phase === CyclePhase.EMPTY) {
      return theme.coralDeep;
    }
    if (phase === CyclePhase.FERTILE || phase === CyclePhase.PREGNANCY) {
      return theme.sageDeep;
    }
    if (phase === CyclePhase.OVULATION) {
      return theme.amber;
    }
    return theme.inkSecondary;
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
      '#FAF7F4', '#FFFFFF', '#F3EDE7', '#ECE3DA', '#D1C4B8', '#EFE8E1',
      '#2F2A28', '#736862', '#8A807A', '#CBC2BC', '#FFFFFF',
      '#C47072', '#A45154', '#FAEAE9', '#F2CECD', '#E09A9C',
      '#66917D', '#487661', '#E8F3EE', '#CFE6DC',
      '#8E622E', '#FBF1E2',
      '#928680', '#F1ECE7',
      '#A74D4F', '#FBE8E8',
      '#EDE6DF', '#E8C2C3', '#EFE9E3'
    );
  }

  private static coralDark(): ThemePalette {
    return new ThemePalette(
      ThemePaletteId.CORAL, '暖月珊瑚', true,
      '#171413', '#231F1D', '#2E2826', '#3A322F', '#5A4F4A', '#342D2A',
      '#F5EFEA', '#C3B7B0', '#968A83', '#615752', '#1B1615',
      '#E2888A', '#F5B0B2', '#3B2527', '#533235', '#D68082',
      '#7BB098', '#A5D4BF', '#1E3129', '#2A4539',
      '#E3AE6B', '#382D1F',
      '#A69B94', '#2C2725',
      '#E67A7C', '#3E2325',
      '#342D2A', '#6C4749', '#38302D'
    );
  }

  private static sakuraLight(): ThemePalette {
    return new ThemePalette(
      ThemePaletteId.SAKURA, '樱花浅粉', false,
      '#FDF7F9', '#FFFFFF', '#F7ECF0', '#F0DFE6', '#D5BAC5', '#F2E5EB',
      '#31262B', '#77666E', '#907F87', '#D1C0C8', '#FFFFFF',
      '#C36B88', '#A94D6E', '#FCEAF0', '#F5CEDC', '#E498B3',
      '#599185', '#3E766A', '#E6F4F1', '#CCE8E2',
      '#8F6132', '#FDF2E6',
      '#94848C', '#F4EBF0',
      '#AA4C5D', '#FCE8EC',
      '#F0E3E8', '#EBC1D0', '#F1E6EB'
    );
  }

  private static sakuraDark(): ThemePalette {
    return new ThemePalette(
      ThemePaletteId.SAKURA, '樱花浅粉', true,
      '#1A1417', '#261E22', '#32282D', '#3E3138', '#5E4B55', '#372B31',
      '#F7EEF2', '#C7B6BE', '#9A8891', '#64545C', '#1B1615',
      '#E88CA9', '#F8B6CB', '#3E242E', '#583140', '#DE83A1',
      '#78B6A8', '#A6D9CE', '#1D332F', '#294741',
      '#E6B178', '#3B2F21',
      '#AA9AA2', '#2E252A',
      '#EA7B90', '#41222A',
      '#362B31', '#6D4555', '#3B2F35'
    );
  }

  private static sageLight(): ThemePalette {
    return new ThemePalette(
      ThemePaletteId.SAGE, '静谧鼠尾草', false,
      '#F4F8F6', '#FFFFFF', '#E9F1ED', '#DCE7E1', '#B8C9C0', '#E3ECE7',
      '#24302B', '#5E6F66', '#77867F', '#BFCBC5', '#FFFFFF',
      '#5B9279', '#3F745C', '#E5F2EC', '#C8E4D7', '#86B6A0',
      '#BE7370', '#A15552', '#FBECEB', '#F3D2D0',
      '#8C622C', '#FAF1E2',
      '#7E8F87', '#EBF2EE',
      '#A94E4E', '#FBE8E8',
      '#E2ECE7', '#B9D6C9', '#E5EFEA'
    );
  }

  private static sageDark(): ThemePalette {
    return new ThemePalette(
      ThemePaletteId.SAGE, '静谧鼠尾草', true,
      '#131917', '#1D2522', '#26312D', '#303F39', '#4D6159', '#2A3832',
      '#ECF4F0', '#B5C7BE', '#879B91', '#53645C', '#1B1615',
      '#70AB90', '#A1D6BD', '#1D332A', '#29493C', '#69A489',
      '#DF8D89', '#F5B5B2', '#392524', '#523432',
      '#DFAD68', '#382E1F',
      '#94A89E', '#242F2B',
      '#E57C7C', '#3D2424',
      '#2A3832', '#446858', '#2E3D37'
    );
  }

  private static lavenderLight(): ThemePalette {
    return new ThemePalette(
      ThemePaletteId.LAVENDER, '暮云薰衣草', false,
      '#F8F6FC', '#FFFFFF', '#EFEBF7', '#E5DEF2', '#C5B9DC', '#EAE4F5',
      '#2B2635', '#6D657C', '#857E94', '#C6C0D2', '#FFFFFF',
      '#8F7AC4', '#6E58A6', '#EFEAFA', '#DDD3F3', '#AE9CD8',
      '#5F9089', '#45756E', '#E6F3F1', '#CCE6E2',
      '#8E622F', '#FBF2E4',
      '#8D859B', '#F0ECF7',
      '#A74F60', '#FCE9ED',
      '#EAE4F4', '#CBC0E6', '#ECE7F5'
    );
  }

  private static lavenderDark(): ThemePalette {
    return new ThemePalette(
      ThemePaletteId.LAVENDER, '暮云薰衣草', true,
      '#16141D', '#211E2B', '#2B2738', '#383249', '#574E70', '#312C40',
      '#F1EEF8', '#BFB8CE', '#9189A3', '#5D566D', '#1B1615',
      '#A490DB', '#C9BBF2', '#2D2542', '#40345D', '#9B86D4',
      '#7BB2AA', '#A8D8D1', '#1D3330', '#294743',
      '#E2AE6E', '#392F20',
      '#A198B2', '#292534',
      '#E77E92', '#3F232A',
      '#312C40', '#544774', '#353046'
    );
  }

  private static peachLight(): ThemePalette {
    return new ThemePalette(
      ThemePaletteId.PEACH, '奶油蜜桃', false,
      '#FDF9F3', '#FFFFFF', '#F6EDE2', '#EFE2D3', '#D4C0AA', '#F2E7DA',
      '#322923', '#77685D', '#8E8076', '#D0C3B8', '#FFFFFF',
      '#BE7454', '#A45938', '#FCEEE6', '#F5D5C4', '#E4A383',
      '#669175', '#487659', '#E7F3EB', '#CFE6D7',
      '#8D6328', '#FBF2DF',
      '#95867B', '#F4ECE3',
      '#A84E49', '#FBE8E6',
      '#EFE5DA', '#ECC7B4', '#F1E8DE'
    );
  }

  private static peachDark(): ThemePalette {
    return new ThemePalette(
      ThemePaletteId.PEACH, '奶油蜜桃', true,
      '#1B1612', '#27201B', '#332A23', '#41352C', '#625043', '#392E26',
      '#F7F0E9', '#C8B9AE', '#9C8D82', '#65584F', '#1B1615',
      '#E99A76', '#F8C0A5', '#3E291F', '#57392B', '#DE906C',
      '#80B191', '#AED7BC', '#1E3225', '#2A4634',
      '#E1AE5D', '#392F1C',
      '#AB9C90', '#2F2721',
      '#E77C76', '#402422',
      '#372D25', '#6E4C3C', '#3C3129'
    );
  }
}
