import { common } from '@kit.AbilityKit';
import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  BackupPayload,
  BloodColor,
  BloodTexture,
  CycleStats,
  CycleSummary,
  DailyLog,
  DayCalendarInfo,
  PeriodRecord,
  PredictedCycle,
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
  private mutationQueue: Promise<void> = Promise.resolve();

  private enqueueMutation<T>(task: () => Promise<T>): Promise<T> {
    const result: Promise<T> = this.mutationQueue.then(task, task);
    this.mutationQueue = result.then((): void => {}, (): void => {});
    return result;
  }

  private periods: PeriodRecord[] = [];
  private logs: DailyLog[] = [];
  private logMap: Map<string, DailyLog> = new Map<string, DailyLog>();
  private settings: UserSettings = new UserSettings();
  private safetySnapshotTimer: number = -1;
  private safetySnapshotDirty: boolean = false;
  private widgetSyncTimer: number = -1;
  private pendingWidgetPalette: ThemePalette | undefined = undefined;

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

  async safeReloadFromStorage(): Promise<void> {
    return this.enqueueMutation<void>(async (): Promise<void> => {
      await this.reloadFromStorage();
    });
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

  getPeriodCount(): number {
    return this.periods.length;
  }

  getDailyLogCount(): number {
    return this.logs.length;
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

  getUpcomingPredictions(today: string = DateUtil.todayString(), count: number = 3): PredictedCycle[] {
    const safeCount: number = Math.max(1, Math.min(6, count));
    const all: PredictedCycle[] = CycleEngine.generatePredictions(this.periods, this.logs, this.settings, today, safeCount);
    if (all.length <= 1) {
      return [];
    }
    return all.slice(1, 1 + safeCount);
  }

  getPredictionSpreadDays(today: string = DateUtil.todayString()): number {
    return CycleEngine.computePredictionSpreadDays(this.periods, today);
  }

  getPeriodById(periodId: string): PeriodRecord | null {
    for (let i = 0; i < this.periods.length; i++) {
      if (this.periods[i].id === periodId) {
        return this.periods[i].clone();
      }
    }
    return null;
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

  private async saveDailyLogInternal(log: DailyLog): Promise<void> {
    const copy: DailyLog = log.clone();
    copy.updatedAt = Date.now();
    await this.db.upsertDailyLog(copy);

    if (copy.hasAnyContent()) {
      this.logMap.set(copy.date, copy);
    } else {
      this.logMap.delete(copy.date);
    }
    this.rebuildLogsArrayFromMap();
    this.scheduleSafetySnapshot();
    this.scheduleWidgetSync();
  }

  async startPeriod(date: string): Promise<void> {
    return this.enqueueMutation<void>(async (): Promise<void> => {
      const nextPeriods: PeriodRecord[] = CycleEngine.startPeriodOnDate(
        this.periods,
        date,
        this.settings.defaultPeriodLength
      );
      await this.db.replaceAllPeriods(nextPeriods);
      this.periods = nextPeriods;
      this.scheduleSafetySnapshot();
      this.scheduleWidgetSync();
    });
  }

  async endPeriod(date: string): Promise<void> {
    return this.enqueueMutation<void>(async (): Promise<void> => {
      const nextPeriods: PeriodRecord[] = CycleEngine.endPeriodOnDate(this.periods, date);
      await this.db.replaceAllPeriods(nextPeriods);
      this.periods = nextPeriods;
      this.scheduleSafetySnapshot();
      this.scheduleWidgetSync();
    });
  }

  async togglePeriodDay(date: string): Promise<void> {
    return this.enqueueMutation<void>(async (): Promise<void> => {
      const nextPeriods: PeriodRecord[] = CycleEngine.togglePeriodDay(
        this.periods,
        date,
        this.settings.defaultPeriodLength
      );
      await this.db.replaceAllPeriods(nextPeriods);
      this.periods = nextPeriods;
      this.scheduleSafetySnapshot();
      this.scheduleWidgetSync();
    });
  }

  async deletePeriodById(periodId: string): Promise<void> {
    return this.enqueueMutation<void>(async (): Promise<void> => {
      const remaining: PeriodRecord[] = [];
      for (let i = 0; i < this.periods.length; i++) {
        if (this.periods[i].id !== periodId) {
          remaining.push(this.periods[i]);
        }
      }
      const nextPeriods: PeriodRecord[] = CycleEngine.normalizePeriods(remaining);
      await this.db.replaceAllPeriods(nextPeriods);
      this.periods = nextPeriods;
      this.scheduleSafetySnapshot();
      this.scheduleWidgetSync();
    });
  }

  async upsertPeriodRange(existingId: string, startDate: string, endDate: string, note: string): Promise<void> {
    if (!DateUtil.isValidDateString(startDate) || !DateUtil.isValidDateString(endDate)) {
      throw new Error('Invalid period date range');
    }
    const safeStart: string = DateUtil.compareDates(startDate, endDate) <= 0 ? startDate : endDate;
    const safeEnd: string = DateUtil.compareDates(startDate, endDate) <= 0 ? endDate : startDate;
    if (DateUtil.diffDays(safeStart, safeEnd) > 29) {
      throw new Error('Period duration exceeds limit');
    }
    const cleanNote: string = note.trim().substring(0, 80);
    return this.enqueueMutation<void>(async (): Promise<void> => {
      const nextInput: PeriodRecord[] = [];
      for (let i = 0; i < this.periods.length; i++) {
        if (existingId.length === 0 || this.periods[i].id !== existingId) {
          nextInput.push(this.periods[i].clone());
        }
      }
      const targetId: string = existingId.length > 0
        ? existingId
        : `p_${DateUtil.toUtcDayNumber(safeStart)}_${Date.now()}`;
      nextInput.push(new PeriodRecord(targetId, safeStart, safeEnd, true, cleanNote));
      const nextPeriods: PeriodRecord[] = CycleEngine.normalizePeriods(nextInput);
      await this.db.replaceAllPeriods(nextPeriods);
      this.periods = nextPeriods;
      this.scheduleSafetySnapshot();
      this.scheduleWidgetSync();
    });
  }

  async saveDailyLog(log: DailyLog): Promise<void> {
    return this.enqueueMutation<void>(async (): Promise<void> => {
      await this.saveDailyLogInternal(log);
    });
  }

  async adjustWaterCups(date: string, delta: number): Promise<DailyLog> {
    return this.enqueueMutation<DailyLog>(async (): Promise<DailyLog> => {
      const log: DailyLog = this.getLogForDate(date);
      const nextVal: number = Math.max(0, Math.min(12, log.waterCups + delta));
      log.waterCups = nextVal;
      await this.saveDailyLogInternal(log);
      return log;
    });
  }

  async toggleFolicAcid(date: string): Promise<DailyLog> {
    return this.enqueueMutation<DailyLog>(async (): Promise<DailyLog> => {
      const log: DailyLog = this.getLogForDate(date);
      log.folicAcidTaken = !log.folicAcidTaken;
      await this.saveDailyLogInternal(log);
      return log;
    });
  }

  async quickUpdateFlowPain(date: string, flowLevel: number, painLevel: number): Promise<DailyLog> {
    return this.enqueueMutation<DailyLog>(async (): Promise<DailyLog> => {
      const log: DailyLog = this.getLogForDate(date);
      if (flowLevel >= 0 && flowLevel <= 4) {
        log.flowLevel = flowLevel;
      }
      if (painLevel >= 0 && painLevel <= 3) {
        log.painLevel = painLevel;
      }
      await this.saveDailyLogInternal(log);
      return log;
    });
  }

  async quickUpdateBlood(date: string, bloodColor: BloodColor, bloodTexture: BloodTexture): Promise<DailyLog> {
    return this.enqueueMutation<DailyLog>(async (): Promise<DailyLog> => {
      const log: DailyLog = this.getLogForDate(date);
      log.bloodColor = bloodColor;
      log.bloodTexture = bloodTexture;
      await this.saveDailyLogInternal(log);
      return log;
    });
  }

  private async updateSettingsInternal(next: UserSettings): Promise<void> {
    const copy: UserSettings = next.clone();
    await this.settingsStore.saveSettings(copy);
    this.settings = copy;
    this.scheduleSafetySnapshot();
    this.scheduleWidgetSync();
  }

  async updateSettings(next: UserSettings): Promise<void> {
    return this.enqueueMutation<void>(async (): Promise<void> => {
      await this.updateSettingsInternal(next);
    });
  }

  private generateSecurePinSalt(): string {
    try {
      const rand: cryptoFramework.Random = cryptoFramework.createRandom();
      const blob: cryptoFramework.DataBlob = rand.generateRandomSync(16);
      if (blob.data.length === 16) {
        let hex: string = '';
        for (let i = 0; i < blob.data.length; i++) {
          const byteHex: string = (blob.data[i] & 0xff).toString(16);
          hex += byteHex.length === 1 ? `0${byteHex}` : byteHex;
        }
        return hex;
      }
    } catch (_err) {
      // 预览器等异常环境回退至纯 ArkTS 盐值生成
    }
    return PrivacyHash.generateSalt();
  }

  async enablePinLock(pin: string): Promise<void> {
    return this.enqueueMutation<void>(async (): Promise<void> => {
      const salt: string = this.generateSecurePinSalt();
      const hash: string = PrivacyHash.hashPin(pin, salt);
      const next: UserSettings = this.settings.clone();
      next.privacyLockEnabled = true;
      next.pinSalt = salt;
      next.pinHash = hash;
      await this.updateSettingsInternal(next);
    });
  }

  async disablePinLock(): Promise<void> {
    return this.enqueueMutation<void>(async (): Promise<void> => {
      const next: UserSettings = this.settings.clone();
      next.privacyLockEnabled = false;
      next.pinHash = '';
      next.pinSalt = '';
      next.biometricEnabled = false;
      await this.updateSettingsInternal(next);
    });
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

    return this.enqueueMutation<ImportOutcome>(async (): Promise<ImportOutcome> => {
      if (decoded.payload === null) {
        return new ImportOutcome(false, false, '备份数据结构异常');
      }
      // 在串行队列内重新锁定本机最新隐私锁凭据，防止文件选择器挂起期间并发变更被旧快照覆盖
      const restoredSettings: UserSettings = decoded.payload.settings.clone();
      restoredSettings.privacyLockEnabled = this.settings.privacyLockEnabled;
      restoredSettings.pinHash = this.settings.pinHash;
      restoredSettings.pinSalt = this.settings.pinSalt;
      restoredSettings.biometricEnabled = this.settings.biometricEnabled;

      // 覆盖前自动保留旧数据保护快照，且使用单事务原子写入两张表，落盘成功后再更新内存态
      if (this.appContext !== null) {
        UpgradeSafetyService.savePreOverwriteSnapshot(this.appContext, this.settings, this.periods, this.logs);
      }
      await this.db.replaceAllDataAtomically(decoded.payload.periods, decoded.payload.dailyLogs);
      try {
        await this.settingsStore.saveSettings(restoredSettings);
      } catch (err) {
        // 若设置落盘失败，从存储重载确保内存态与数据库严格一致
        hilog.error(LOG_DOMAIN, LOG_TAG, 'importBackup failed saving settings: %{public}s', JSON.stringify(err));
        await this.reloadFromStorage();
        throw new Error('Failed to save restored settings');
      }

      this.periods = decoded.payload.periods;
      this.logs = decoded.payload.dailyLogs;
      this.rebuildLogMap();
      this.settings = restoredSettings;
      this.cancelPendingTimers();
      this.persistSafetySnapshot();
      await this.syncWidgets();

      return new ImportOutcome(
        true,
        false,
        `已恢复 ${this.periods.length} 段经期与 ${this.logs.length} 条每日记录`
      );
    });
  }

  async clearAllData(): Promise<void> {
    return this.enqueueMutation<void>(async (): Promise<void> => {
      this.cancelPendingTimers();
      await this.db.clearAllRecords();
      if (this.appContext !== null) {
        // 用户显式清空数据时同步清除本地兜底快照，确保私密记录彻底抹除
        UpgradeSafetyService.clearSnapshots(this.appContext);
      }
      this.periods = [];
      this.logs = [];
      this.logMap.clear();
      await this.syncWidgets();
    });
  }

  async registerWidgetForm(formId: string, dimension: string, palette?: ThemePalette): Promise<void> {
    await this.db.saveFormId(formId, dimension);
    await this.syncWidgets(palette);
  }

  getMedicalSummaryReport(today: string): string {
    return CycleEngine.buildMedicalSummaryReport(this.periods, this.logs, this.settings, today);
  }

  getCsvExport(): string {
    return CycleEngine.buildCsvExport(this.periods, this.logs);
  }

  async unregisterWidgetForm(formId: string): Promise<void> {
    await this.db.removeFormId(formId);
  }

  async syncWidgets(palette?: ThemePalette): Promise<void> {
    try {
      const snapshot: WidgetSnapshot = this.getWidgetSnapshot(DateUtil.todayString(), palette);
      await this.settingsStore.saveWidgetSnapshot(snapshot);
      const formIds: string[] = await this.db.loadAllFormIds();
      await WidgetSyncService.pushToForms(formIds, snapshot);
    } catch (err) {
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'Widget sync skipped after storage commit: %{public}s', JSON.stringify(err));
    }
  }

  flushPendingWork(): void {
    if (this.safetySnapshotTimer !== -1) {
      clearTimeout(this.safetySnapshotTimer);
      this.safetySnapshotTimer = -1;
    }
    if (this.safetySnapshotDirty) {
      this.safetySnapshotDirty = false;
      this.persistSafetySnapshot();
    }
    if (this.widgetSyncTimer !== -1) {
      clearTimeout(this.widgetSyncTimer);
      this.widgetSyncTimer = -1;
      const pal: ThemePalette | undefined = this.pendingWidgetPalette;
      this.pendingWidgetPalette = undefined;
      this.syncWidgets(pal).catch(() => {});
    }
  }

  private cancelPendingTimers(): void {
    if (this.safetySnapshotTimer !== -1) {
      clearTimeout(this.safetySnapshotTimer);
      this.safetySnapshotTimer = -1;
    }
    this.safetySnapshotDirty = false;
    if (this.widgetSyncTimer !== -1) {
      clearTimeout(this.widgetSyncTimer);
      this.widgetSyncTimer = -1;
    }
    this.pendingWidgetPalette = undefined;
  }

  private scheduleSafetySnapshot(): void {
    this.safetySnapshotDirty = true;
    if (this.safetySnapshotTimer !== -1) {
      clearTimeout(this.safetySnapshotTimer);
    }
    this.safetySnapshotTimer = setTimeout((): void => {
      this.safetySnapshotTimer = -1;
      if (this.safetySnapshotDirty) {
        this.safetySnapshotDirty = false;
        this.persistSafetySnapshot();
      }
    }, 220);
  }

  private scheduleWidgetSync(palette?: ThemePalette): void {
    if (palette !== undefined) {
      this.pendingWidgetPalette = palette;
    }
    if (this.widgetSyncTimer !== -1) {
      clearTimeout(this.widgetSyncTimer);
    }
    this.widgetSyncTimer = setTimeout((): void => {
      this.widgetSyncTimer = -1;
      const pal: ThemePalette | undefined = this.pendingWidgetPalette;
      this.pendingWidgetPalette = undefined;
      this.syncWidgets(pal).catch(() => {});
    }, 150);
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
