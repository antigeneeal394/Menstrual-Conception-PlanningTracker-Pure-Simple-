import { common } from '@kit.AbilityKit';
import {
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
import { CycleDatabase } from './CycleDatabase';
import { BackupExportResult, BackupImportReadResult, FileBackupService } from './FileBackupService';
import { SettingsStore } from './SettingsStore';
import { WidgetSyncService } from '../service/WidgetSyncService';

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
 * 协调加密 RDB 数据库、Preferences 偏好设置、周期引擎计算与鸿蒙桌面卡片实时刷新。
 */
export class AppRepository {
  private static instance: AppRepository | null = null;

  private db: CycleDatabase = new CycleDatabase();
  private settingsStore: SettingsStore = new SettingsStore();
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
    await this.db.init(context);
    await this.settingsStore.init(context);
    await this.reloadFromStorage();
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

  getWidgetSnapshot(today: string = DateUtil.todayString()): WidgetSnapshot {
    const summary: CycleSummary = this.getTodaySummary(today);
    return CycleEngine.buildWidgetSnapshot(summary, this.settings);
  }

  async startPeriod(date: string): Promise<void> {
    this.periods = CycleEngine.startPeriodOnDate(this.periods, date, this.settings.defaultPeriodLength);
    await this.db.replaceAllPeriods(this.periods);
    await this.syncWidgets();
  }

  async endPeriod(date: string): Promise<void> {
    this.periods = CycleEngine.endPeriodOnDate(this.periods, date);
    await this.db.replaceAllPeriods(this.periods);
    await this.syncWidgets();
  }

  async togglePeriodDay(date: string): Promise<void> {
    this.periods = CycleEngine.togglePeriodDay(this.periods, date, this.settings.defaultPeriodLength);
    await this.db.replaceAllPeriods(this.periods);
    await this.syncWidgets();
  }

  async deletePeriodById(periodId: string): Promise<void> {
    const remaining: PeriodRecord[] = [];
    for (let i = 0; i < this.periods.length; i++) {
      if (this.periods[i].id !== periodId) {
        remaining.push(this.periods[i]);
      }
    }
    this.periods = CycleEngine.normalizePeriods(remaining);
    await this.db.replaceAllPeriods(this.periods);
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
    await this.syncWidgets();
  }

  async updateSettings(next: UserSettings): Promise<void> {
    this.settings = next.clone();
    await this.settingsStore.saveSettings(this.settings);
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

    this.periods = decoded.payload.periods;
    this.logs = decoded.payload.dailyLogs;
    this.rebuildLogMap();
    this.settings = decoded.payload.settings;

    await this.db.replaceAllPeriods(this.periods);
    await this.db.replaceAllDailyLogs(this.logs);
    await this.settingsStore.saveSettings(this.settings);
    await this.syncWidgets();

    return new ImportOutcome(
      true,
      false,
      `已恢复 ${this.periods.length} 段经期与 ${this.logs.length} 条每日记录`
    );
  }

  async clearAllData(): Promise<void> {
    this.periods = [];
    this.logs = [];
    this.logMap.clear();
    await this.db.clearAllRecords();
    await this.syncWidgets();
  }

  /**
   * 写入本地示例数据，方便首次体验日历、备孕体温曲线与趋势图（可随时一键清空）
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
    // 为当前周期写入前 12 天基础体温 + 排卵试纸 + 同房记录，展现完整备孕视图
    const temps: number[] = [
      36.38, 36.35, 36.32, 36.36, 36.31,
      36.28, 36.33, 36.29, 36.26, 36.30,
      36.24, 36.21, 36.27
    ];
    for (let i = 0; i < temps.length; i++) {
      const d: string = DateUtil.addDays(p4Start, i);
      const flow: number = i < 5 ? (i === 1 || i === 2 ? 3 : (i === 0 ? 2 : 1)) : 0;
      const pain: number = i === 0 || i === 1 ? 1 : 0;
      const symptoms: string[] = i === 0 ? ['cramps', 'fatigue'] : (i === 1 ? ['backache'] : []);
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

      demoLogs.push(new DailyLog(d, flow, pain, symptoms, mood, intimacy, temps[i], lh, mucus, note, Date.now()));
    }

    this.periods = CycleEngine.normalizePeriods(demoPeriods);
    this.logs = demoLogs;
    this.rebuildLogMap();

    await this.db.replaceAllPeriods(this.periods);
    await this.db.replaceAllDailyLogs(this.logs);

    const nextSettings: UserSettings = this.settings.clone();
    nextSettings.mode = TrackingMode.CONCEPTION;
    await this.updateSettings(nextSettings);
  }

  async registerWidgetForm(formId: string, dimension: string): Promise<void> {
    await this.db.saveFormId(formId, dimension);
    await this.syncWidgets();
  }

  async unregisterWidgetForm(formId: string): Promise<void> {
    await this.db.removeFormId(formId);
  }

  async syncWidgets(): Promise<void> {
    const snapshot: WidgetSnapshot = this.getWidgetSnapshot(DateUtil.todayString());
    await this.settingsStore.saveWidgetSnapshot(snapshot);
    const formIds: string[] = await this.db.loadAllFormIds();
    await WidgetSyncService.pushToForms(formIds, snapshot);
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
