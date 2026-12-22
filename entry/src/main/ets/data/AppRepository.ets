import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  BackupPayload,
  BloodColor,
  BloodTexture,
  CycleStats,
  CycleSummary,
  DailyLog,
  DayCalendarInfo,
  IntimacyType,
  LhTestResult,
  MucusType,
  PeriodRecord,
  TrackingMode,
  UserSettings,
  WidgetSnapshot
} from '../model/CycleModels';
import { BackupCodec, BackupDecodeResult } from '../domain/BackupCodec';
import { CycleEngine } from '../domain/CycleEngine';
import { DateUtil } from '../domain/DateUtil';
import { PrivacyHash } from '../domain/PrivacyHash';
import { ThemePalette, ThemeRegistry } from '../theme/AppTheme';
import { CycleDatabase } from './CycleDatabase';
import { BackupExportResult, BackupImportReadResult, FileBackupService } from './FileBackupService';
import { SettingsStore } from './SettingsStore';
import { UpgradeSafetyService } from './UpgradeSafetyService';
import { WidgetSyncService } from '../service/WidgetSyncService';

const LOG_DOMAIN: number = 0x1024;
const LOG_TAG: string = 'PureMoonRepo';

export class ImportOutcome {
  ok: boolean;
  cancelled: boolean;
  message: string;

  constructor(ok: boolean, cancelled: boolean, message: string) {
    this.ok = ok;
    this.cancelled = cancelled;
    this.message = message;
  }
}

/**
 * 素月全局离线数据仓库
 * 协调加密 RDB 数据库、Preferences 偏好设置、版本升级安全快照守卫、周期引擎计算与鸿蒙桌面卡片实时刷新。
 */
export class AppRepository {
  private static instance: AppRepository | null = null;

  private db: CycleDatabase = new CycleDatabase();
  private settingsStore: SettingsStore = new SettingsStore();
  private appContext: common.Context | null = null;
  private initialized: boolean = false;
  private initPromise: Promise<void> | null = null;

  private periods: PeriodRecord[] = [];
  private logs: DailyLog[] = [];
  private logMap: Map<string, DailyLog> = new Map<string, DailyLog>();
  private settings: UserSettings = new UserSettings();

  static getInstance(): AppRepository {
    if (AppRepository.instance === null) {
      AppRepository.instance = new AppRepository();
    }
    return AppRepository.instance;
  }

  async init(context: common.Context): Promise<void> {
    if (this.initialized) {
      return;
    }
    if (this.initPromise !== null) {
      await this.initPromise;
      return;
    }
    this.initPromise = this.performInit(context);
    try {
      await this.initPromise;
    } finally {
      this.initPromise = null;
    }
  }

  private async performInit(context: common.Context): Promise<void> {
    this.appContext = context.getApplicationContext();
    await this.db.init(context);
    await this.settingsStore.init(context);
    await this.reloadFromStorage();

    // 异常兜底自愈：若数据库意外为空但本机私有沙箱存在升级安全快照（非用户主动清空），自动无损恢复
    if (this.periods.length === 0 && this.logs.length === 0) {
      const guardPayload: BackupPayload | null = UpgradeSafetyService.loadLatestSnapshot(this.appContext, this.settings);
      if (guardPayload !== null) {
        hilog.warn(
          LOG_DOMAIN,
          LOG_TAG,
          'Unexpected empty DB detected; self-healing %{public}d periods and %{public}d logs from safety snapshot.',
          guardPayload.periods.length,
          guardPayload.dailyLogs.length
        );
        await this.db.replaceAllDataAtomically(guardPayload.periods, guardPayload.dailyLogs);
        await this.settingsStore.saveSettings(guardPayload.settings);
        await this.reloadFromStorage();
      }
    } else {
      // 有真实数据时刷新最新升级安全快照，确保任意时刻版本覆盖升级均有兜底
      UpgradeSafetyService.saveLatestSnapshot(this.appContext, this.settings, this.periods, this.logs);
    }

    this.initialized = true;
  }

  async reloadFromStorage(): Promise<void> {
    this.periods = CycleEngine.normalizePeriods(await this.db.loadAllPeriods());
    this.logs = await this.db.loadAllDailyLogs();
    this.rebuildLogMap();
    this.settings = await this.settingsStore.loadSettings();
  }

  isInitialized(): boolean {
    return this.initialized;
  }

  getDbSchemaVersion(): number {
    return this.db.getSchemaVersion();
  }

  getPeriods(): PeriodRecord[] {
    return this.periods.slice();
  }

  getDailyLogs(): DailyLog[] {
    return this.logs.slice();
  }

  getLogForDate(date: string): DailyLog {
    const existing: DailyLog | undefined = this.logMap.get(date);
    if (existing !== undefined) {
      return existing.clone();
    }
    return new DailyLog(date);
  }

  isRecordedPeriodDate(date: string): boolean {
    for (let i = 0; i < this.periods.length; i++) {
      const p: PeriodRecord = this.periods[i];
      if (DateUtil.compareDates(date, p.startDate) >= 0 && DateUtil.compareDates(date, p.endDate) <= 0) {
        return true;
      }
    }
    return false;
  }

  getSettings(): UserSettings {
    return this.settings.clone();
  }

  getTodaySummary(today: string = DateUtil.todayString()): CycleSummary {
    return CycleEngine.computeTodaySummary(this.periods, this.logs, this.settings, today);
  }

  getMonthCalendar(year: number, month: number, today: string = DateUtil.todayString()): DayCalendarInfo[] {
    return CycleEngine.buildMonthCalendar(year, month, this.periods, this.logs, this.settings, today);
  }

  getStats(today: string = DateUtil.todayString()): CycleStats {
    return CycleEngine.computeStats(this.periods, this.logs, this.settings, today);
  }

  private resolveCurrentPalette(explicitPalette?: ThemePalette): ThemePalette {
    if (explicitPalette !== undefined) {
      return explicitPalette;
    }
    const stored: ThemePalette | undefined = AppStorage.get<ThemePalette>('activeTheme');
    if (stored !== undefined) {
      return stored;
    }
    const sysDark: boolean = AppStorage.get<boolean>('systemIsDark') ?? false;
    const isDark: boolean = ThemeRegistry.resolveEffectiveDark(this.settings.colorSchemeMode, sysDark);
    return ThemeRegistry.resolve(this.settings.themePalette, isDark);
  }

  getWidgetSnapshot(today: string = DateUtil.todayString(), palette?: ThemePalette): WidgetSnapshot {
    const summary: CycleSummary = this.getTodaySummary(today);
    return CycleEngine.buildWidgetSnapshot(summary, this.settings, this.resolveCurrentPalette(palette));
  }

  async startPeriod(date: string): Promise<void> {
    const nextPeriods: PeriodRecord[] = CycleEngine.startPeriodOnDate(
      this.periods,
      date,
      this.settings.defaultPeriodLength
    );
    await this.db.replaceAllPeriods(nextPeriods);
    this.periods = nextPeriods;
    this.persistSafetySnapshot();
    await this.syncWidgets();
  }

  async endPeriod(date: string): Promise<void> {
    const nextPeriods: PeriodRecord[] = CycleEngine.endPeriodOnDate(this.periods, date);
    await this.db.replaceAllPeriods(nextPeriods);
    this.periods = nextPeriods;
    this.persistSafetySnapshot();
    await this.syncWidgets();
  }

  async togglePeriodDay(date: string): Promise<void> {
    const nextPeriods: PeriodRecord[] = CycleEngine.togglePeriodDay(
      this.periods,
      date,
      this.settings.defaultPeriodLength
    );
    await this.db.replaceAllPeriods(nextPeriods);
    this.periods = nextPeriods;
    this.persistSafetySnapshot();
    await this.syncWidgets();
  }

  async deletePeriodById(periodId: string): Promise<void> {
    const remaining: PeriodRecord[] = [];
    for (let i = 0; i < this.periods.length; i++) {
      if (this.periods[i].id !== periodId) {
        remaining.push(this.periods[i]);
      }
    }
    const nextPeriods: PeriodRecord[] = CycleEngine.normalizePeriods(remaining);
    await this.db.replaceAllPeriods(nextPeriods);
    this.periods = nextPeriods;
    this.persistSafetySnapshot();
    await this.syncWidgets();
  }

  async saveDailyLog(log: DailyLog): Promise<void> {
    const copy: DailyLog = log.clone();
    copy.updatedAt = Date.now();
    await this.db.upsertDailyLog(copy);

    if (copy.hasAnyContent()) {
      this.logMap.set(copy.date, copy);
    } else {
      this.logMap.delete(copy.date);
    }
    this.rebuildLogsArrayFromMap();
    this.persistSafetySnapshot();
    await this.syncWidgets();
  }

  async adjustWaterCups(date: string, delta: number): Promise<DailyLog> {
    const log: DailyLog = this.getLogForDate(date);
    const nextVal: number = Math.max(0, Math.min(12, log.waterCups + delta));
    log.waterCups = nextVal;
    await this.saveDailyLog(log);
    return log;
  }

  async toggleFolicAcid(date: string): Promise<DailyLog> {
    const log: DailyLog = this.getLogForDate(date);
    log.folicAcidTaken = !log.folicAcidTaken;
    await this.saveDailyLog(log);
    return log;
  }

  async quickUpdateFlowPain(date: string, flowLevel: number, painLevel: number): Promise<DailyLog> {
    const log: DailyLog = this.getLogForDate(date);
    if (flowLevel >= 0 && flowLevel <= 4) {
      log.flowLevel = flowLevel;
    }
    if (painLevel >= 0 && painLevel <= 3) {
      log.painLevel = painLevel;
    }
    await this.saveDailyLog(log);
    return log;
  }

  async quickUpdateBlood(date: string, bloodColor: BloodColor, bloodTexture: BloodTexture): Promise<DailyLog> {
    const log: DailyLog = this.getLogForDate(date);
    log.bloodColor = bloodColor;
    log.bloodTexture = bloodTexture;
    await this.saveDailyLog(log);
    return log;
  }

  async updateSettings(next: UserSettings): Promise<void> {
    const copy: UserSettings = next.clone();
    await this.settingsStore.saveSettings(copy);
    this.settings = copy;
    this.persistSafetySnapshot();
    await this.syncWidgets();
  }

  async enablePinLock(pin: string): Promise<void> {
    const salt: string = PrivacyHash.generateSalt();
    const hash: string = PrivacyHash.hashPin(pin, salt);
    const next: UserSettings = this.settings.clone();
    next.privacyLockEnabled = true;
    next.pinSalt = salt;
    next.pinHash = hash;
    await this.updateSettings(next);
  }

  async disablePinLock(): Promise<void> {
    const next: UserSettings = this.settings.clone();
    next.privacyLockEnabled = false;
    next.pinHash = '';
    next.pinSalt = '';
    next.biometricEnabled = false;
    await this.updateSettings(next);
  }

  verifyPin(pin: string): boolean {
    return PrivacyHash.verifyPin(pin, this.settings.pinSalt, this.settings.pinHash);
  }

  async exportBackup(context: common.UIAbilityContext): Promise<BackupExportResult> {
    const today: string = DateUtil.todayString();
    const jsonText: string = BackupCodec.encode(this.settings, this.periods, this.logs, today);
    return await FileBackupService.exportJsonFile(context, jsonText, today);
  }

  async importBackup(context: common.UIAbilityContext): Promise<ImportOutcome> {
    const readRes: BackupImportReadResult = await FileBackupService.pickAndReadJsonFile(context);
    if (!readRes.success) {
      return new ImportOutcome(false, readRes.cancelled, readRes.message);
    }
    const decoded: BackupDecodeResult = BackupCodec.decode(readRes.content, this.settings);
    if (!decoded.ok || decoded.payload === null) {
      return new ImportOutcome(false, false, decoded.errorMessage);
    }

    // 覆盖前自动保留旧数据保护快照，且使用单事务原子写入两张表，落盘成功后再更新内存态
    if (this.appContext !== null) {
      UpgradeSafetyService.savePreOverwriteSnapshot(this.appContext, this.settings, this.periods, this.logs);
    }
    await this.db.replaceAllDataAtomically(decoded.payload.periods, decoded.payload.dailyLogs);
    await this.settingsStore.saveSettings(decoded.payload.settings);

    this.periods = decoded.payload.periods;
    this.logs = decoded.payload.dailyLogs;
    this.rebuildLogMap();
    this.settings = decoded.payload.settings;
    this.persistSafetySnapshot();
    await this.syncWidgets();

    return new ImportOutcome(
      true,
      false,
      `已恢复 ${this.periods.length} 段经期与 ${this.logs.length} 条每日记录`
    );
  }

  async clearAllData(): Promise<void> {
    await this.db.clearAllRecords();
    if (this.appContext !== null) {
      // 用户显式清空数据时同步清除本地兜底快照，确保私密记录彻底抹除
      UpgradeSafetyService.clearSnapshots(this.appContext);
    }
    this.periods = [];
    this.logs = [];
    this.logMap.clear();
    await this.syncWidgets();
  }

  /**
   * 写入本地示例数据，方便首次体验日历、经血记录、备孕体温曲线、健康自检报告与打卡（可随时一键清空）
   */
  async loadDemoData(today: string = DateUtil.todayString()): Promise<void> {
    // 构造最近 4 个真实感较强的经期周期（假设当前处于第 13 天易孕期窗口）
    const p4Start: string = DateUtil.addDays(today, -12);
    const p3Start: string = DateUtil.addDays(p4Start, -29);
    const p2Start: string = DateUtil.addDays(p3Start, -28);
    const p1Start: string = DateUtil.addDays(p2Start, -30);

    const demoPeriods: PeriodRecord[] = [
      new PeriodRecord('demo_1', p1Start, DateUtil.addDays(p1Start, 4), true, '周期规律'),
      new PeriodRecord('demo_2', p2Start, DateUtil.addDays(p2Start, 4), true, ''),
      new PeriodRecord('demo_3', p3Start, DateUtil.addDays(p3Start, 5), true, '第一天微痛'),
      new PeriodRecord('demo_4', p4Start, DateUtil.addDays(p4Start, 4), true, '')
    ];

    const demoLogs: DailyLog[] = [];
    // 上一周期补两条典型体感与经血日志，让高频症状与经血观察更有层次
    demoLogs.push(new DailyLog(
      p3Start, 3, 2, ['cramps', 'backache'], 'tired', IntimacyType.NONE, 0,
      LhTestResult.NONE, MucusType.NONE, '', Date.now(), 6, true, 52.8,
      BloodColor.DARK_RED, BloodTexture.SMALL_CLOTS
    ));
    demoLogs.push(new DailyLog(
      DateUtil.addDays(p3Start, 1), 3, 1, ['cramps', 'fatigue'], 'calm', IntimacyType.NONE, 0,
      LhTestResult.NONE, MucusType.NONE, '', Date.now(), 7, true, 52.6,
      BloodColor.BRIGHT_RED, BloodTexture.NORMAL
    ));

    // 为当前周期写入前 13 天基础体温 + 经血描述 + 排卵试纸 + 同房 + 饮水/叶酸/体重打卡
    const temps: number[] = [
      36.38, 36.35, 36.32, 36.36, 36.31,
      36.28, 36.33, 36.29, 36.26, 36.30,
      36.24, 36.21, 36.27
    ];
    const demoBloodColors: BloodColor[] = [
      BloodColor.LIGHT_PINK,
      BloodColor.BRIGHT_RED,
      BloodColor.BRIGHT_RED,
      BloodColor.DARK_RED,
      BloodColor.BROWN
    ];
    const demoBloodTextures: BloodTexture[] = [
      BloodTexture.WATERY,
      BloodTexture.NORMAL,
      BloodTexture.SMALL_CLOTS,
      BloodTexture.NORMAL,
      BloodTexture.WATERY
    ];

    for (let i = 0; i < temps.length; i++) {
      const d: string = DateUtil.addDays(p4Start, i);
      const flow: number = i < 5 ? (i === 1 || i === 2 ? 3 : (i === 0 ? 2 : 1)) : 0;
      const pain: number = i === 0 || i === 1 ? 1 : 0;
      let symptoms: string[] = [];
      if (i === 0) {
        symptoms = ['cramps', 'fatigue'];
      } else if (i === 1) {
        symptoms = ['backache', 'cramps'];
      } else if (i === 11) {
        symptoms = ['breast'];
      }
      const mood: string = i === 0 ? 'tired' : (i >= 10 ? 'happy' : 'calm');
      let lh: LhTestResult = LhTestResult.NONE;
      if (i === 9 || i === 10) {
        lh = LhTestResult.WEAK;
      } else if (i === 11) {
        lh = LhTestResult.POSITIVE;
      } else if (i === 12) {
        lh = LhTestResult.PEAK;
      }
      const intimacy: IntimacyType = (i === 10 || i === 12) ? IntimacyType.UNPROTECTED : IntimacyType.NONE;
      const mucus: MucusType = i >= 10 ? MucusType.EGGWHITE : (i >= 6 ? MucusType.CREAMY : MucusType.NONE);
      const note: string = i === 12 ? '排卵试纸测到强阳，晚间安排备孕' : '';
      const waterCups: number = i === 12 ? 5 : (6 + (i % 3));
      const folicTaken: boolean = true;
      const weightKg: number = i === 12 ? 52.3 : (i % 4 === 0 ? Math.round((52.6 - i * 0.02) * 10) / 10 : 0);
      const bColor: BloodColor = i < 5 ? demoBloodColors[i] : BloodColor.NONE;
      const bTexture: BloodTexture = i < 5 ? demoBloodTextures[i] : BloodTexture.NONE;

      demoLogs.push(new DailyLog(
        d, flow, pain, symptoms, mood, intimacy, temps[i], lh, mucus, note, Date.now(),
        waterCups, folicTaken, weightKg, bColor, bTexture
      ));
    }

    const normalizedDemo: PeriodRecord[] = CycleEngine.normalizePeriods(demoPeriods);
    if (this.appContext !== null) {
      UpgradeSafetyService.savePreOverwriteSnapshot(this.appContext, this.settings, this.periods, this.logs);
    }
    await this.db.replaceAllDataAtomically(normalizedDemo, demoLogs);

    this.periods = normalizedDemo;
    this.logs = demoLogs;
    this.rebuildLogMap();

    const nextSettings: UserSettings = this.settings.clone();
    nextSettings.mode = TrackingMode.CONCEPTION;
    nextSettings.pregnancyLmpDate = p2Start;
    await this.updateSettings(nextSettings);
  }

  async registerWidgetForm(formId: string, dimension: string): Promise<void> {
    await this.db.saveFormId(formId, dimension);
    await this.syncWidgets();
  }

  async unregisterWidgetForm(formId: string): Promise<void> {
    await this.db.removeFormId(formId);
  }

  async syncWidgets(palette?: ThemePalette): Promise<void> {
    const snapshot: WidgetSnapshot = this.getWidgetSnapshot(DateUtil.todayString(), palette);
    await this.settingsStore.saveWidgetSnapshot(snapshot);
    const formIds: string[] = await this.db.loadAllFormIds();
    await WidgetSyncService.pushToForms(formIds, snapshot);
  }

  private persistSafetySnapshot(): void {
    if (this.appContext === null) {
      return;
    }
    if (this.periods.length === 0 && this.logs.length === 0) {
      UpgradeSafetyService.clearSnapshots(this.appContext);
      return;
    }
    UpgradeSafetyService.saveLatestSnapshot(this.appContext, this.settings, this.periods, this.logs);
  }

  private rebuildLogMap(): void {
    this.logMap.clear();
    for (let i = 0; i < this.logs.length; i++) {
      this.logMap.set(this.logs[i].date, this.logs[i]);
    }
  }

  private rebuildLogsArrayFromMap(): void {
    const list: DailyLog[] = [];
    this.logMap.forEach((value: DailyLog) => {
      list.push(value);
    });
    list.sort((a: DailyLog, b: DailyLog): number => DateUtil.compareDates(a.date, b.date));
    this.logs = list;
  }
}
