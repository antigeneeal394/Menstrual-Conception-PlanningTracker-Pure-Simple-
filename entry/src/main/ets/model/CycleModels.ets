/**
 * 素月 PureMoon 核心领域模型（严格 ArkTS 类型定义）
 */

export enum TrackingMode {
  PERIOD = 'period',
  CONCEPTION = 'conception',
  PREGNANCY = 'pregnancy'
}

export enum CyclePhase {
  EMPTY = 'empty',
  PERIOD = 'period',
  FOLLICULAR = 'follicular',
  FERTILE = 'fertile',
  OVULATION = 'ovulation',
  LUTEAL = 'luteal',
  DELAYED = 'delayed',
  PREGNANCY = 'pregnancy'
}

export enum IntimacyType {
  NONE = 'none',
  UNPROTECTED = 'unprotected',
  PROTECTED = 'protected'
}

export enum LhTestResult {
  NONE = 'none',
  NEGATIVE = 'negative',
  WEAK = 'weak',
  POSITIVE = 'positive',
  PEAK = 'peak'
}

export enum MucusType {
  NONE = 'none',
  DRY = 'dry',
  STICKY = 'sticky',
  CREAMY = 'creamy',
  EGGWHITE = 'eggwhite'
}

export enum BloodColor {
  NONE = 'none',
  BRIGHT_RED = 'bright_red',
  DARK_RED = 'dark_red',
  LIGHT_PINK = 'light_pink',
  BROWN = 'brown',
  DARK_BROWN = 'dark_brown'
}

export enum BloodTexture {
  NONE = 'none',
  WATERY = 'watery',
  NORMAL = 'normal',
  THICK = 'thick',
  SMALL_CLOTS = 'small_clots',
  LARGE_CLOTS = 'large_clots'
}

export enum ThemePaletteId {
  CORAL = 'coral',
  SAKURA = 'sakura',
  SAGE = 'sage',
  LAVENDER = 'lavender',
  PEACH = 'peach'
}

export enum ColorSchemeMode {
  SYSTEM = 'system',
  LIGHT = 'light',
  DARK = 'dark'
}

export enum CalendarViewStyle {
  CLASSIC = 'classic',
  MONTH_CARDS = 'month_cards',
  WEEK_CARDS = 'week_cards'
}

export class BloodColorOption {
  value: BloodColor;
  label: string;
  swatchHex: string;
  desc: string;

  constructor(value: BloodColor, label: string, swatchHex: string, desc: string) {
    this.value = value;
    this.label = label;
    this.swatchHex = swatchHex;
    this.desc = desc;
  }
}

export class BloodTextureOption {
  value: BloodTexture;
  label: string;
  shortLabel: string;
  desc: string;

  constructor(value: BloodTexture, label: string, shortLabel: string, desc: string) {
    this.value = value;
    this.label = label;
    this.shortLabel = shortLabel;
    this.desc = desc;
  }
}

export const BLOOD_COLOR_OPTIONS: BloodColorOption[] = [
  new BloodColorOption(BloodColor.BRIGHT_RED, '鲜红', '#C93B3B', '新鲜顺畅，常见于经期中段'),
  new BloodColorOption(BloodColor.DARK_RED, '暗红', '#8E242B', '排出稍缓或久坐氧化所致'),
  new BloodColorOption(BloodColor.LIGHT_PINK, '浅粉', '#E58C9A', '经量偏少或初期混有分泌物'),
  new BloodColorOption(BloodColor.BROWN, '褐棕', '#7D4F39', '少量经血氧化，多见于经期首尾'),
  new BloodColorOption(BloodColor.DARK_BROWN, '黑褐', '#4A2B26', '滞留偏久或受寒，注意腰腹保暖')
];

export const BLOOD_TEXTURE_OPTIONS: BloodTextureOption[] = [
  new BloodTextureOption(BloodTexture.WATERY, '偏稀薄', '稀薄', '流动性强、质地偏清稀'),
  new BloodTextureOption(BloodTexture.NORMAL, '正常顺滑', '顺滑', '质地均匀顺畅，无明显异块'),
  new BloodTextureOption(BloodTexture.THICK, '偏黏稠', '黏稠', '质地偏稠或伴少量宫颈黏液'),
  new BloodTextureOption(BloodTexture.SMALL_CLOTS, '少量血块', '小血块', '偶见细小血块，经量多时较常见'),
  new BloodTextureOption(BloodTexture.LARGE_CLOTS, '较多血块', '多血块', '血块偏大或频发，持续建议就医排查')
];

export class BloodMetaHelper {
  static colorOption(color: BloodColor): BloodColorOption | null {
    for (let i = 0; i < BLOOD_COLOR_OPTIONS.length; i++) {
      if (BLOOD_COLOR_OPTIONS[i].value === color) {
        return BLOOD_COLOR_OPTIONS[i];
      }
    }
    return null;
  }

  static textureOption(texture: BloodTexture): BloodTextureOption | null {
    for (let i = 0; i < BLOOD_TEXTURE_OPTIONS.length; i++) {
      if (BLOOD_TEXTURE_OPTIONS[i].value === texture) {
        return BLOOD_TEXTURE_OPTIONS[i];
      }
    }
    return null;
  }

  static colorLabel(color: BloodColor): string {
    const opt: BloodColorOption | null = BloodMetaHelper.colorOption(color);
    return opt !== null ? opt.label : '';
  }

  static colorSwatch(color: BloodColor): string {
    const opt: BloodColorOption | null = BloodMetaHelper.colorOption(color);
    return opt !== null ? opt.swatchHex : '';
  }

  static colorDesc(color: BloodColor): string {
    const opt: BloodColorOption | null = BloodMetaHelper.colorOption(color);
    return opt !== null ? opt.desc : '';
  }

  static textureLabel(texture: BloodTexture): string {
    const opt: BloodTextureOption | null = BloodMetaHelper.textureOption(texture);
    return opt !== null ? opt.label : '';
  }

  static textureDesc(texture: BloodTexture): string {
    const opt: BloodTextureOption | null = BloodMetaHelper.textureOption(texture);
    return opt !== null ? opt.desc : '';
  }

  static describe(color: BloodColor, texture: BloodTexture): string {
    const parts: string[] = [];
    const cLabel: string = BloodMetaHelper.colorLabel(color);
    const tLabel: string = BloodMetaHelper.textureLabel(texture);
    if (cLabel.length > 0) {
      parts.push(cLabel);
    }
    if (tLabel.length > 0) {
      parts.push(tLabel);
    }
    return parts.join(' · ');
  }
}

export class SymptomOption {
  code: string;
  label: string;

  constructor(code: string, label: string) {
    this.code = code;
    this.label = label;
  }
}

export const SYMPTOM_OPTIONS: SymptomOption[] = [
  new SymptomOption('cramps', '小腹隐痛'),
  new SymptomOption('backache', '腰酸背痛'),
  new SymptomOption('breast', '胸部胀痛'),
  new SymptomOption('fatigue', '容易疲倦'),
  new SymptomOption('headache', '轻微头痛'),
  new SymptomOption('bloating', '轻微水肿'),
  new SymptomOption('acne', '皮肤冒痘'),
  new SymptomOption('insomnia', '睡眠偏浅')
];

export const MOOD_OPTIONS: SymptomOption[] = [
  new SymptomOption('calm', '平静'),
  new SymptomOption('happy', '愉悦'),
  new SymptomOption('sensitive', '敏感'),
  new SymptomOption('anxious', '焦虑'),
  new SymptomOption('tired', '倦怠')
];

export class PeriodRecord {
  id: string;
  startDate: string;
  endDate: string;
  isConfirmedEnd: boolean;
  note: string;

  constructor(
    id: string,
    startDate: string,
    endDate: string,
    isConfirmedEnd: boolean = true,
    note: string = ''
  ) {
    this.id = id;
    this.startDate = startDate;
    this.endDate = endDate;
    this.isConfirmedEnd = isConfirmedEnd;
    this.note = note;
  }

  clone(): PeriodRecord {
    return new PeriodRecord(
      this.id,
      this.startDate,
      this.endDate,
      this.isConfirmedEnd,
      this.note
    );
  }
}

export class DailyLog {
  date: string;
  flowLevel: number; // 0:未选, 1:点滴, 2:偏少, 3:适中, 4:偏多
  painLevel: number; // 0:无痛, 1:轻微, 2:中度, 3:明显
  symptoms: string[];
  mood: string;
  intimacy: IntimacyType;
  bbtTemp: number; // 0 表示未记录，有效范围 35.0 ~ 40.0
  lhResult: LhTestResult;
  mucus: MucusType;
  note: string;
  updatedAt: number;
  waterCups: number; // 每日饮水杯数 0 ~ 12（目标 8 杯）
  folicAcidTaken: boolean; // 备孕/孕期每日叶酸打卡
  weightKg: number; // 0 表示未记录，有效范围 30.0 ~ 150.0
  bloodColor: BloodColor; // 经血颜色描述
  bloodTexture: BloodTexture; // 经血性状与血块描述

  constructor(
    date: string,
    flowLevel: number = 0,
    painLevel: number = 0,
    symptoms: string[] = [],
    mood: string = '',
    intimacy: IntimacyType = IntimacyType.NONE,
    bbtTemp: number = 0,
    lhResult: LhTestResult = LhTestResult.NONE,
    mucus: MucusType = MucusType.NONE,
    note: string = '',
    updatedAt: number = 0,
    waterCups: number = 0,
    folicAcidTaken: boolean = false,
    weightKg: number = 0,
    bloodColor: BloodColor = BloodColor.NONE,
    bloodTexture: BloodTexture = BloodTexture.NONE
  ) {
    this.date = date;
    this.flowLevel = flowLevel;
    this.painLevel = painLevel;
    this.symptoms = symptoms.slice();
    this.mood = mood;
    this.intimacy = intimacy;
    this.bbtTemp = bbtTemp;
    this.lhResult = lhResult;
    this.mucus = mucus;
    this.note = note;
    this.updatedAt = updatedAt;
    this.waterCups = waterCups;
    this.folicAcidTaken = folicAcidTaken;
    this.weightKg = weightKg;
    this.bloodColor = bloodColor;
    this.bloodTexture = bloodTexture;
  }

  hasAnyContent(): boolean {
    return this.flowLevel > 0 ||
      this.painLevel > 0 ||
      this.symptoms.length > 0 ||
      this.mood.length > 0 ||
      this.intimacy !== IntimacyType.NONE ||
      this.bbtTemp >= 35.0 ||
      this.lhResult !== LhTestResult.NONE ||
      this.mucus !== MucusType.NONE ||
      this.note.trim().length > 0 ||
      this.waterCups > 0 ||
      this.folicAcidTaken ||
      this.weightKg >= 30.0 ||
      this.bloodColor !== BloodColor.NONE ||
      this.bloodTexture !== BloodTexture.NONE;
  }

  clone(): DailyLog {
    return new DailyLog(
      this.date,
      this.flowLevel,
      this.painLevel,
      this.symptoms.slice(),
      this.mood,
      this.intimacy,
      this.bbtTemp,
      this.lhResult,
      this.mucus,
      this.note,
      this.updatedAt,
      this.waterCups,
      this.folicAcidTaken,
      this.weightKg,
      this.bloodColor,
      this.bloodTexture
    );
  }
}

export class UserSettings {
  mode: TrackingMode;
  defaultCycleLength: number;
  defaultPeriodLength: number;
  lutealPhaseLength: number;
  privacyLockEnabled: boolean;
  pinHash: string;
  pinSalt: string;
  biometricEnabled: boolean;
  widgetPrivacyMask: boolean;
  showFertileInPeriodMode: boolean;
  periodReminderDays: number; // 0 关闭，1~5 经期提前提醒天数
  ovulationReminderEnabled: boolean; // 易孕/排卵节点贴心提示
  folicReminderEnabled: boolean; // 备孕/孕期每日叶酸提醒横幅
  pregnancyLmpDate: string; // 好孕模式末次经期首日（YYYY-MM-DD）
  themePalette: ThemePaletteId; // 主题色板
  colorSchemeMode: ColorSchemeMode; // 浅色 / 深色 / 跟随系统
  calendarViewStyle: CalendarViewStyle; // 日历展示样式：圆点月历 / 卡片月历 / 周卡片

  constructor(
    mode: TrackingMode = TrackingMode.PERIOD,
    defaultCycleLength: number = 28,
    defaultPeriodLength: number = 5,
    lutealPhaseLength: number = 14,
    privacyLockEnabled: boolean = false,
    pinHash: string = '',
    pinSalt: string = '',
    biometricEnabled: boolean = false,
    widgetPrivacyMask: boolean = false,
    showFertileInPeriodMode: boolean = true,
    periodReminderDays: number = 2,
    ovulationReminderEnabled: boolean = true,
    folicReminderEnabled: boolean = true,
    pregnancyLmpDate: string = '',
    themePalette: ThemePaletteId = ThemePaletteId.CORAL,
    colorSchemeMode: ColorSchemeMode = ColorSchemeMode.SYSTEM,
    calendarViewStyle: CalendarViewStyle = CalendarViewStyle.CLASSIC
  ) {
    this.mode = mode;
    this.defaultCycleLength = defaultCycleLength;
    this.defaultPeriodLength = defaultPeriodLength;
    this.lutealPhaseLength = lutealPhaseLength;
    this.privacyLockEnabled = privacyLockEnabled;
    this.pinHash = pinHash;
    this.pinSalt = pinSalt;
    this.biometricEnabled = biometricEnabled;
    this.widgetPrivacyMask = widgetPrivacyMask;
    this.showFertileInPeriodMode = showFertileInPeriodMode;
    this.periodReminderDays = periodReminderDays;
    this.ovulationReminderEnabled = ovulationReminderEnabled;
    this.folicReminderEnabled = folicReminderEnabled;
    this.pregnancyLmpDate = pregnancyLmpDate;
    this.themePalette = themePalette;
    this.colorSchemeMode = colorSchemeMode;
    this.calendarViewStyle = calendarViewStyle;
  }

  clone(): UserSettings {
    return new UserSettings(
      this.mode,
      this.defaultCycleLength,
      this.defaultPeriodLength,
      this.lutealPhaseLength,
      this.privacyLockEnabled,
      this.pinHash,
      this.pinSalt,
      this.biometricEnabled,
      this.widgetPrivacyMask,
      this.showFertileInPeriodMode,
      this.periodReminderDays,
      this.ovulationReminderEnabled,
      this.folicReminderEnabled,
      this.pregnancyLmpDate,
      this.themePalette,
      this.colorSchemeMode,
      this.calendarViewStyle
    );
  }
}

export class PredictedCycle {
  cycleIndex: number;
  periodStart: string;
  periodEnd: string;
  ovulationDate: string;
  fertileStart: string;
  fertileEnd: string;
  peakStart: string;
  peakEnd: string;
  calibratedByLh: boolean;
  calibratedByBbt: boolean;

  constructor(
    cycleIndex: number,
    periodStart: string,
    periodEnd: string,
    ovulationDate: string,
    fertileStart: string,
    fertileEnd: string,
    peakStart: string,
    peakEnd: string,
    calibratedByLh: boolean = false,
    calibratedByBbt: boolean = false
  ) {
    this.cycleIndex = cycleIndex;
    this.periodStart = periodStart;
    this.periodEnd = periodEnd;
    this.ovulationDate = ovulationDate;
    this.fertileStart = fertileStart;
    this.fertileEnd = fertileEnd;
    this.peakStart = peakStart;
    this.peakEnd = peakEnd;
    this.calibratedByLh = calibratedByLh;
    this.calibratedByBbt = calibratedByBbt;
  }
}

export class DayCalendarInfo {
  date: string;
  dayOfMonth: number;
  inCurrentMonth: boolean;
  isToday: boolean;
  isRecordedPeriod: boolean;
  isPredictedPeriod: boolean;
  isFertile: boolean;
  isPeakFertile: boolean;
  isOvulation: boolean;
  intimacy: IntimacyType;
  hasBbt: boolean;
  lhResult: LhTestResult;
  flowLevel: number;
  conceptionRate: number; // 当日估算受孕几率百分比 0 ~ 33
  folicAcidTaken: boolean;
  waterCups: number;
  bloodColor: BloodColor;
  bloodTexture: BloodTexture;
  painLevel: number;

  constructor(
    date: string,
    dayOfMonth: number,
    inCurrentMonth: boolean,
    isToday: boolean
  ) {
    this.date = date;
    this.dayOfMonth = dayOfMonth;
    this.inCurrentMonth = inCurrentMonth;
    this.isToday = isToday;
    this.isRecordedPeriod = false;
    this.isPredictedPeriod = false;
    this.isFertile = false;
    this.isPeakFertile = false;
    this.isOvulation = false;
    this.intimacy = IntimacyType.NONE;
    this.hasBbt = false;
    this.lhResult = LhTestResult.NONE;
    this.flowLevel = 0;
    this.conceptionRate = 0;
    this.folicAcidTaken = false;
    this.waterCups = 0;
    this.bloodColor = BloodColor.NONE;
    this.bloodTexture = BloodTexture.NONE;
    this.painLevel = 0;
  }
}

export class CycleSummary {
  today: string;
  phase: CyclePhase;
  phaseLabel: string;
  maskedPhaseLabel: string;
  headline: string;
  subline: string;
  maskedHeadline: string;
  maskedSubline: string;
  cycleDay: number;
  cycleLength: number;
  periodLength: number;
  daysUntilNextPeriod: number;
  daysUntilOvulation: number;
  dpo: number; // 排卵后天数（<=0 表示未进入黄体期）
  conceptionChance: string;
  conceptionRatePercent: number; // 0 ~ 33
  isInPeriod: boolean;
  nextPeriodDate: string;
  nextOvulationDate: string;
  calibratedByLh: boolean;
  calibratedByBbt: boolean;
  ovulationCycleDay: number;
  ringProgress: number; // 0 ~ 1
  accentHex: string;
  dailyTipTitle: string;
  dailyTipBody: string;
  reminderBannerText: string;
  gestationWeeks: number;
  gestationDaysRemainder: number;
  dueDate: string;
  daysUntilDue: number;
  babySizeText: string;
  trimesterLabel: string;
  phaseSegments: CyclePhaseBarItem[];
  fertilityAdvice: string;
  predictionSpreadDays: number; // 0 表示历史周期不足 2 个，无法估算浮动范围；1~7 表示预计 ±X 天

  constructor(today: string) {
    this.today = today;
    this.phase = CyclePhase.EMPTY;
    this.phaseLabel = '准备就绪';
    this.maskedPhaseLabel = '静谧日';
    this.headline = '记录第一次经期';
    this.subline = '数据仅存于本机，零联网更安心';
    this.maskedHeadline = '尚未建立节律';
    this.maskedSubline = '点击开启本地纯享记录';
    this.cycleDay = 0;
    this.cycleLength = 28;
    this.periodLength = 5;
    this.daysUntilNextPeriod = 0;
    this.daysUntilOvulation = 0;
    this.dpo = 0;
    this.conceptionChance = '待建立周期';
    this.conceptionRatePercent = 0;
    this.isInPeriod = false;
    this.nextPeriodDate = '';
    this.nextOvulationDate = '';
    this.calibratedByLh = false;
    this.calibratedByBbt = false;
    this.ovulationCycleDay = 14;
    this.ringProgress = 0;
    this.accentHex = '#C47072';
    this.dailyTipTitle = '开启纯净周期记录';
    this.dailyTipBody = '点击「大姨妈来了」记录首次经期，素月将在本机为你推算排卵日、受孕率与专属贴士。';
    this.reminderBannerText = '';
    this.gestationWeeks = 0;
    this.gestationDaysRemainder = 0;
    this.dueDate = '';
    this.daysUntilDue = 0;
    this.babySizeText = '';
    this.trimesterLabel = '';
    this.phaseSegments = [];
    this.fertilityAdvice = '';
    this.predictionSpreadDays = 0;
  }
}

export class CyclePhaseBarItem {
  key: string;
  label: string;
  rangeText: string;
  weight: number;
  toneKey: string; // 'coral' | 'sage' | 'amber' | 'stone'
  energyHint: string;
  careAdvice: string;
  isCurrent: boolean;

  constructor(
    key: string,
    label: string,
    rangeText: string,
    weight: number,
    toneKey: string,
    energyHint: string,
    careAdvice: string,
    isCurrent: boolean
  ) {
    this.key = key;
    this.label = label;
    this.rangeText = rangeText;
    this.weight = weight;
    this.toneKey = toneKey;
    this.energyHint = energyHint;
    this.careAdvice = careAdvice;
    this.isCurrent = isCurrent;
  }
}

export class CycleHistoryItem {
  id: string;
  startDate: string;
  endDate: string;
  periodLength: number;
  cycleLength: number; // 0 表示当前进行中的最新周期

  constructor(
    id: string,
    startDate: string,
    endDate: string,
    periodLength: number,
    cycleLength: number
  ) {
    this.id = id;
    this.startDate = startDate;
    this.endDate = endDate;
    this.periodLength = periodLength;
    this.cycleLength = cycleLength;
  }
}

export class BbtPoint {
  date: string;
  temp: number;
  cycleDay: number;
  lhResult: LhTestResult;
  isOvulation: boolean;
  isFertile: boolean;
  intimacy: IntimacyType;

  constructor(
    date: string,
    temp: number,
    cycleDay: number,
    lhResult: LhTestResult = LhTestResult.NONE,
    isOvulation: boolean = false,
    isFertile: boolean = false,
    intimacy: IntimacyType = IntimacyType.NONE
  ) {
    this.date = date;
    this.temp = temp;
    this.cycleDay = cycleDay;
    this.lhResult = lhResult;
    this.isOvulation = isOvulation;
    this.isFertile = isFertile;
    this.intimacy = intimacy;
  }
}

export class BbtShiftResult {
  detected: boolean;
  coverline: number;
  shiftDate: string;

  constructor(detected: boolean = false, coverline: number = 0, shiftDate: string = '') {
    this.detected = detected;
    this.coverline = coverline;
    this.shiftDate = shiftDate;
  }
}

export enum HealthCheckStatus {
  NORMAL = 'normal',
  ATTENTION = 'attention',
  INSUFFICIENT = 'insufficient'
}

export class HealthCheckItem {
  title: string;
  valueText: string;
  status: HealthCheckStatus;
  advice: string;

  constructor(title: string, valueText: string, status: HealthCheckStatus, advice: string) {
    this.title = title;
    this.valueText = valueText;
    this.status = status;
    this.advice = advice;
  }
}

export class SymptomFrequencyItem {
  code: string;
  label: string;
  count: number;
  ratioPercent: number;
  dominantPhase: string;
  phaseRatioPercent: number;

  constructor(
    code: string,
    label: string,
    count: number,
    ratioPercent: number,
    dominantPhase: string = '',
    phaseRatioPercent: number = 0
  ) {
    this.code = code;
    this.label = label;
    this.count = count;
    this.ratioPercent = ratioPercent;
    this.dominantPhase = dominantPhase;
    this.phaseRatioPercent = phaseRatioPercent;
  }
}

export class CycleDeviationItem {
  code: string;
  title: string;
  severity: HealthCheckStatus;
  detail: string;
  periodHint: string;

  constructor(
    code: string,
    title: string,
    severity: HealthCheckStatus,
    detail: string,
    periodHint: string = ''
  ) {
    this.code = code;
    this.title = title;
    this.severity = severity;
    this.detail = detail;
    this.periodHint = periodHint;
  }
}

export class HabitStatsSummary {
  folicDaysLast14: number;
  avgWaterCups: number;
  latestWeightKg: number;
  waterDaysLogged: number;

  constructor(
    folicDaysLast14: number = 0,
    avgWaterCups: number = 0,
    latestWeightKg: number = 0,
    waterDaysLogged: number = 0
  ) {
    this.folicDaysLast14 = folicDaysLast14;
    this.avgWaterCups = avgWaterCups;
    this.latestWeightKg = latestWeightKg;
    this.waterDaysLogged = waterDaysLogged;
  }
}

export class CycleStats {
  completedCyclesCount: number;
  averageCycleLength: number;
  averagePeriodLength: number;
  shortestCycle: number;
  longestCycle: number;
  regularityLabel: string;
  regularityScore: number; // 0 ~ 100
  history: CycleHistoryItem[];
  bbtPoints: BbtPoint[];
  bbtCoverline: number;
  bbtShiftDate: string;
  healthChecks: HealthCheckItem[];
  deviations: CycleDeviationItem[];
  symptomTop: SymptomFrequencyItem[];
  habits: HabitStatsSummary;
  recentBloodSummary: string;
  bloodDaysLogged: number;
  bloodAttentionCount: number;
  spottingDaysLast90: number;
  painDaysLast90: number;
  earliestRecordDate: string;
  totalLoggedDays: number;

  constructor() {
    this.completedCyclesCount = 0;
    this.averageCycleLength = 28;
    this.averagePeriodLength = 5;
    this.shortestCycle = 0;
    this.longestCycle = 0;
    this.regularityLabel = '记录不足';
    this.regularityScore = 0;
    this.history = [];
    this.bbtPoints = [];
    this.bbtCoverline = 0;
    this.bbtShiftDate = '';
    this.healthChecks = [];
    this.deviations = [];
    this.symptomTop = [];
    this.habits = new HabitStatsSummary();
    this.recentBloodSummary = '';
    this.bloodDaysLogged = 0;
    this.bloodAttentionCount = 0;
    this.spottingDaysLast90 = 0;
    this.painDaysLast90 = 0;
    this.earliestRecordDate = '';
    this.totalLoggedDays = 0;
  }
}

export class WidgetSnapshot {
  phaseTitle: string;
  mainCountText: string;
  subText: string;
  accentHex: string;
  bgTintHex: string;
  modeTag: string;
  cycleDayText: string;
  progressPercent: number;
  nextMilestoneText: string;
  isMasked: boolean;
  updatedDate: string;
  cardBgHex: string;
  inkPrimaryHex: string;
  inkSecondaryHex: string;
  inkMutedHex: string;
  trackHex: string;

  constructor(
    phaseTitle: string,
    mainCountText: string,
    subText: string,
    accentHex: string,
    bgTintHex: string,
    modeTag: string,
    cycleDayText: string,
    progressPercent: number,
    nextMilestoneText: string,
    isMasked: boolean,
    updatedDate: string,
    cardBgHex: string = '#FAF7F4',
    inkPrimaryHex: string = '#2F2A28',
    inkSecondaryHex: string = '#736862',
    inkMutedHex: string = '#8A807A',
    trackHex: string = '#EDE6DF'
  ) {
    this.phaseTitle = phaseTitle;
    this.mainCountText = mainCountText;
    this.subText = subText;
    this.accentHex = accentHex;
    this.bgTintHex = bgTintHex;
    this.modeTag = modeTag;
    this.cycleDayText = cycleDayText;
    this.progressPercent = progressPercent;
    this.nextMilestoneText = nextMilestoneText;
    this.isMasked = isMasked;
    this.updatedDate = updatedDate;
    this.cardBgHex = cardBgHex;
    this.inkPrimaryHex = inkPrimaryHex;
    this.inkSecondaryHex = inkSecondaryHex;
    this.inkMutedHex = inkMutedHex;
    this.trackHex = trackHex;
  }
}

export class BackupPayload {
  schemaVersion: number;
  appName: string;
  exportedAt: string;
  settings: UserSettings;
  periods: PeriodRecord[];
  dailyLogs: DailyLog[];

  constructor(
    schemaVersion: number,
    appName: string,
    exportedAt: string,
    settings: UserSettings,
    periods: PeriodRecord[],
    dailyLogs: DailyLog[]
  ) {
    this.schemaVersion = schemaVersion;
    this.appName = appName;
    this.exportedAt = exportedAt;
    this.settings = settings;
    this.periods = periods;
    this.dailyLogs = dailyLogs;
  }
}

export class LevelChoiceOption {
  level: number;
  label: string;

  constructor(level: number, label: string) {
    this.level = level;
    this.label = label;
  }
}

export const FLOW_LEVEL_OPTIONS: LevelChoiceOption[] = [
  new LevelChoiceOption(1, '点滴'),
  new LevelChoiceOption(2, '偏少'),
  new LevelChoiceOption(3, '适中'),
  new LevelChoiceOption(4, '偏多')
];

export const PAIN_LEVEL_OPTIONS: LevelChoiceOption[] = [
  new LevelChoiceOption(0, '无痛'),
  new LevelChoiceOption(1, '轻微'),
  new LevelChoiceOption(2, '中度'),
  new LevelChoiceOption(3, '明显')
];

/**
 * 每日记录多页面共用文案映射工具（统一 TodayTab / CalendarTab / DailyRecordSheet 文案口径）
 */
export class LogLabelHelper {
  static flowLabel(level: number): string {
    for (let i = 0; i < FLOW_LEVEL_OPTIONS.length; i++) {
      if (FLOW_LEVEL_OPTIONS[i].level === level) {
        return FLOW_LEVEL_OPTIONS[i].label;
      }
    }
    return '';
  }

  static painLabel(level: number): string {
    switch (level) {
      case 1:
        return '轻微痛经';
      case 2:
        return '中度痛经';
      case 3:
        return '明显痛经';
      default:
        return '';
    }
  }

  static lhLabel(lh: LhTestResult, peakHighlight: boolean = false, emptyText: string = ''): string {
    switch (lh) {
      case LhTestResult.NEGATIVE:
        return '阴性';
      case LhTestResult.WEAK:
        return '弱阳';
      case LhTestResult.POSITIVE:
        return '阳性';
      case LhTestResult.PEAK:
        return peakHighlight ? '强阳 · 黄金窗' : '强阳';
      default:
        return emptyText;
    }
  }

  static mucusLabel(mucus: MucusType, emptyText: string = ''): string {
    switch (mucus) {
      case MucusType.DRY:
        return '干燥';
      case MucusType.STICKY:
        return '粘稠';
      case MucusType.CREAMY:
        return '乳状';
      case MucusType.EGGWHITE:
        return '蛋清拉丝';
      default:
        return emptyText;
    }
  }

  static intimacyLabel(intimacy: IntimacyType, emptyText: string = ''): string {
    if (intimacy === IntimacyType.UNPROTECTED) {
      return '无措施 · 备孕';
    }
    if (intimacy === IntimacyType.PROTECTED) {
      return '有防护';
    }
    return emptyText;
  }

  static symptomNames(codes: string[]): string {
    const names: string[] = [];
    for (let i = 0; i < codes.length; i++) {
      const code: string = codes[i];
      for (let j = 0; j < SYMPTOM_OPTIONS.length; j++) {
        if (SYMPTOM_OPTIONS[j].code === code) {
          names.push(SYMPTOM_OPTIONS[j].label);
          break;
        }
      }
    }
    return names.join('、');
  }

  static moodLabel(mood: string, emptyText: string = ''): string {
    for (let i = 0; i < MOOD_OPTIONS.length; i++) {
      if (MOOD_OPTIONS[i].code === mood) {
        return MOOD_OPTIONS[i].label;
      }
    }
    return emptyText;
  }
}

/**
 * 持久化与备份共用的严格枚举解析器（统一 CycleDatabase / SettingsStore / BackupCodec 解析规则）
 */
export class EnumParsers {
  static parseTrackingModeOrNull(raw: string | undefined): TrackingMode | null {
    if (raw === TrackingMode.PERIOD) {
      return TrackingMode.PERIOD;
    }
    if (raw === TrackingMode.CONCEPTION) {
      return TrackingMode.CONCEPTION;
    }
    if (raw === TrackingMode.PREGNANCY) {
      return TrackingMode.PREGNANCY;
    }
    return null;
  }

  static parseTrackingMode(raw: string | undefined): TrackingMode {
    const parsed: TrackingMode | null = EnumParsers.parseTrackingModeOrNull(raw);
    return parsed !== null ? parsed : TrackingMode.PERIOD;
  }

  static parseThemePaletteOrNull(raw: string | undefined): ThemePaletteId | null {
    switch (raw) {
      case ThemePaletteId.CORAL:
        return ThemePaletteId.CORAL;
      case ThemePaletteId.SAKURA:
        return ThemePaletteId.SAKURA;
      case ThemePaletteId.SAGE:
        return ThemePaletteId.SAGE;
      case ThemePaletteId.LAVENDER:
        return ThemePaletteId.LAVENDER;
      case ThemePaletteId.PEACH:
        return ThemePaletteId.PEACH;
      default:
        return null;
    }
  }

  static parseThemePalette(raw: string | undefined): ThemePaletteId {
    const parsed: ThemePaletteId | null = EnumParsers.parseThemePaletteOrNull(raw);
    return parsed !== null ? parsed : ThemePaletteId.CORAL;
  }

  static parseColorSchemeOrNull(raw: string | undefined): ColorSchemeMode | null {
    switch (raw) {
      case ColorSchemeMode.SYSTEM:
        return ColorSchemeMode.SYSTEM;
      case ColorSchemeMode.LIGHT:
        return ColorSchemeMode.LIGHT;
      case ColorSchemeMode.DARK:
        return ColorSchemeMode.DARK;
      default:
        return null;
    }
  }

  static parseColorScheme(raw: string | undefined): ColorSchemeMode {
    const parsed: ColorSchemeMode | null = EnumParsers.parseColorSchemeOrNull(raw);
    return parsed !== null ? parsed : ColorSchemeMode.SYSTEM;
  }

  static parseCalendarViewStyleOrNull(raw: string | undefined): CalendarViewStyle | null {
    switch (raw) {
      case CalendarViewStyle.CLASSIC:
        return CalendarViewStyle.CLASSIC;
      case CalendarViewStyle.MONTH_CARDS:
        return CalendarViewStyle.MONTH_CARDS;
      case CalendarViewStyle.WEEK_CARDS:
        return CalendarViewStyle.WEEK_CARDS;
      default:
        return null;
    }
  }

  static parseCalendarViewStyle(raw: string | undefined): CalendarViewStyle {
    const parsed: CalendarViewStyle | null = EnumParsers.parseCalendarViewStyleOrNull(raw);
    return parsed !== null ? parsed : CalendarViewStyle.CLASSIC;
  }

  static parseIntimacy(raw: string | undefined): IntimacyType {
    if (raw === IntimacyType.UNPROTECTED) {
      return IntimacyType.UNPROTECTED;
    }
    if (raw === IntimacyType.PROTECTED) {
      return IntimacyType.PROTECTED;
    }
    return IntimacyType.NONE;
  }

  static parseLh(raw: string | undefined): LhTestResult {
    switch (raw) {
      case LhTestResult.NEGATIVE:
        return LhTestResult.NEGATIVE;
      case LhTestResult.WEAK:
        return LhTestResult.WEAK;
      case LhTestResult.POSITIVE:
        return LhTestResult.POSITIVE;
      case LhTestResult.PEAK:
        return LhTestResult.PEAK;
      default:
        return LhTestResult.NONE;
    }
  }

  static parseMucus(raw: string | undefined): MucusType {
    switch (raw) {
      case MucusType.DRY:
        return MucusType.DRY;
      case MucusType.STICKY:
        return MucusType.STICKY;
      case MucusType.CREAMY:
        return MucusType.CREAMY;
      case MucusType.EGGWHITE:
        return MucusType.EGGWHITE;
      default:
        return MucusType.NONE;
    }
  }

  static parseBloodColor(raw: string | undefined): BloodColor {
    switch (raw) {
      case BloodColor.BRIGHT_RED:
        return BloodColor.BRIGHT_RED;
      case BloodColor.DARK_RED:
        return BloodColor.DARK_RED;
      case BloodColor.LIGHT_PINK:
        return BloodColor.LIGHT_PINK;
      case BloodColor.BROWN:
        return BloodColor.BROWN;
      case BloodColor.DARK_BROWN:
        return BloodColor.DARK_BROWN;
      default:
        return BloodColor.NONE;
    }
  }

  static parseBloodTexture(raw: string | undefined): BloodTexture {
    switch (raw) {
      case BloodTexture.WATERY:
        return BloodTexture.WATERY;
      case BloodTexture.NORMAL:
        return BloodTexture.NORMAL;
      case BloodTexture.THICK:
        return BloodTexture.THICK;
      case BloodTexture.SMALL_CLOTS:
        return BloodTexture.SMALL_CLOTS;
      case BloodTexture.LARGE_CLOTS:
        return BloodTexture.LARGE_CLOTS;
      default:
        return BloodTexture.NONE;
    }
  }
}
