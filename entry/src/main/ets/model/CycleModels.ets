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
    weightKg: number = 0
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
  }

  hasAnyContent(): boolean {
    return this.flowLevel > 0 ||
      this.painLevel > 0 ||
      this.symptoms.length > 0 ||
      this.mood.length > 0 ||
      this.intimacy !== IntimacyType.NONE ||
      this.bbtTemp > 0 ||
      this.lhResult !== LhTestResult.NONE ||
      this.mucus !== MucusType.NONE ||
      this.note.trim().length > 0 ||
      this.waterCups > 0 ||
      this.folicAcidTaken ||
      this.weightKg >= 30.0;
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
      this.weightKg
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
    pregnancyLmpDate: string = ''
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
      this.pregnancyLmpDate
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
  isPeriodStart: boolean;
  isPeriodEnd: boolean;
  hasLog: boolean;
  intimacy: IntimacyType;
  hasBbt: boolean;
  lhResult: LhTestResult;
  flowLevel: number;
  conceptionRate: number; // 当日估算受孕几率百分比 0 ~ 33
  folicAcidTaken: boolean;
  waterCups: number;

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
    this.isPeriodStart = false;
    this.isPeriodEnd = false;
    this.hasLog = false;
    this.intimacy = IntimacyType.NONE;
    this.hasBbt = false;
    this.lhResult = LhTestResult.NONE;
    this.flowLevel = 0;
    this.conceptionRate = 0;
    this.folicAcidTaken = false;
    this.waterCups = 0;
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
  currentPeriodDay: number;
  nextPeriodDate: string;
  nextOvulationDate: string;
  activePeriodId: string;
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
    this.currentPeriodDay = 0;
    this.nextPeriodDate = '';
    this.nextOvulationDate = '';
    this.activePeriodId = '';
    this.calibratedByLh = false;
    this.calibratedByBbt = false;
    this.ovulationCycleDay = 14;
    this.ringProgress = 0;
    this.accentHex = '#D97C7E';
    this.dailyTipTitle = '开启纯净周期记录';
    this.dailyTipBody = '点击「大姨妈来了」记录首次经期，素月将在本机为你推算排卵日、受孕率与专属贴士。';
    this.reminderBannerText = '';
    this.gestationWeeks = 0;
    this.gestationDaysRemainder = 0;
    this.dueDate = '';
    this.daysUntilDue = 0;
    this.babySizeText = '';
    this.trimesterLabel = '';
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

  constructor(code: string, label: string, count: number, ratioPercent: number) {
    this.code = code;
    this.label = label;
    this.count = count;
    this.ratioPercent = ratioPercent;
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
  symptomTop: SymptomFrequencyItem[];
  habits: HabitStatsSummary;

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
    this.symptomTop = [];
    this.habits = new HabitStatsSummary();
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
    updatedDate: string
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
