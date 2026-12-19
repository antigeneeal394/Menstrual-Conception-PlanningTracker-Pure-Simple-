import {
  BackupPayload,
  DailyLog,
  IntimacyType,
  LhTestResult,
  MucusType,
  PeriodRecord,
  TrackingMode,
  UserSettings
} from '../model/CycleModels';
import { CycleEngine } from './CycleEngine';
import { DateUtil } from './DateUtil';

export const BACKUP_SCHEMA_VERSION: number = 1;

export class BackupDecodeResult {
  ok: boolean;
  errorMessage: string;
  payload: BackupPayload | null;

  constructor(ok: boolean, errorMessage: string, payload: BackupPayload | null) {
    this.ok = ok;
    this.errorMessage = errorMessage;
    this.payload = payload;
  }
}

interface RawSettingsShape {
  mode?: string;
  defaultCycleLength?: number;
  defaultPeriodLength?: number;
  lutealPhaseLength?: number;
  widgetPrivacyMask?: boolean;
  showFertileInPeriodMode?: boolean;
  periodReminderDays?: number;
  ovulationReminderEnabled?: boolean;
  folicReminderEnabled?: boolean;
  pregnancyLmpDate?: string;
}

interface RawPeriodShape {
  id?: string;
  startDate?: string;
  endDate?: string;
  isConfirmedEnd?: boolean;
  note?: string;
}

interface RawDailyLogShape {
  date?: string;
  flowLevel?: number;
  painLevel?: number;
  symptoms?: string[];
  mood?: string;
  intimacy?: string;
  bbtTemp?: number;
  lhResult?: string;
  mucus?: string;
  note?: string;
  updatedAt?: number;
  waterCups?: number;
  folicAcidTaken?: boolean;
  weightKg?: number;
}

interface RawBackupShape {
  schemaVersion?: number;
  appName?: string;
  exportedAt?: string;
  settings?: RawSettingsShape;
  periods?: RawPeriodShape[];
  dailyLogs?: RawDailyLogShape[];
}

/**
 * 纯离线 JSON 备份编解码与严格数据校验器
 * 导出时自动剥离隐私锁 PIN 哈希与盐值，确保备份文件在不同设备导入时安全可靠。
 */
export class BackupCodec {
  static encode(
    settings: UserSettings,
    periods: PeriodRecord[],
    dailyLogs: DailyLog[],
    exportedAt: string
  ): string {
    const safeSettings: UserSettings = settings.clone();
    safeSettings.privacyLockEnabled = false;
    safeSettings.pinHash = '';
    safeSettings.pinSalt = '';
    safeSettings.biometricEnabled = false;

    const payload: BackupPayload = new BackupPayload(
      BACKUP_SCHEMA_VERSION,
      'PureMoon',
      exportedAt,
      safeSettings,
      CycleEngine.normalizePeriods(periods),
      dailyLogs
    );
    return JSON.stringify(payload, null, 2);
  }

  static decode(jsonText: string, currentSettings: UserSettings): BackupDecodeResult {
    const trimmed: string = jsonText.trim();
    if (trimmed.length === 0) {
      return new BackupDecodeResult(false, '备份文件内容为空', null);
    }

    let raw: RawBackupShape;
    try {
      raw = JSON.parse(trimmed) as RawBackupShape;
    } catch (_err) {
      return new BackupDecodeResult(false, 'JSON 格式无效，无法解析备份文件', null);
    }

    if (raw === null || raw === undefined || typeof raw !== 'object') {
      return new BackupDecodeResult(false, '备份数据结构异常', null);
    }

    if (raw.appName !== 'PureMoon') {
      return new BackupDecodeResult(false, '不是素月（PureMoon）的备份文件', null);
    }

    const version: number = typeof raw.schemaVersion === 'number' ? raw.schemaVersion : 0;
    if (version < 1 || version > BACKUP_SCHEMA_VERSION) {
      return new BackupDecodeResult(false, `不支持的备份版本：v${version}`, null);
    }

    // 保留本机隐私锁状态，仅恢复业务偏好
    const restoredSettings: UserSettings = currentSettings.clone();
    if (raw.settings !== undefined && raw.settings !== null) {
      const rs: RawSettingsShape = raw.settings;
      if (
        rs.mode === TrackingMode.CONCEPTION ||
        rs.mode === TrackingMode.PERIOD ||
        rs.mode === TrackingMode.PREGNANCY
      ) {
        restoredSettings.mode = rs.mode as TrackingMode;
      }
      if (typeof rs.defaultCycleLength === 'number' && rs.defaultCycleLength >= 20 && rs.defaultCycleLength <= 60) {
        restoredSettings.defaultCycleLength = Math.round(rs.defaultCycleLength);
      }
      if (typeof rs.defaultPeriodLength === 'number' && rs.defaultPeriodLength >= 2 && rs.defaultPeriodLength <= 10) {
        restoredSettings.defaultPeriodLength = Math.round(rs.defaultPeriodLength);
      }
      if (typeof rs.lutealPhaseLength === 'number' && rs.lutealPhaseLength >= 11 && rs.lutealPhaseLength <= 16) {
        restoredSettings.lutealPhaseLength = Math.round(rs.lutealPhaseLength);
      }
      if (typeof rs.widgetPrivacyMask === 'boolean') {
        restoredSettings.widgetPrivacyMask = rs.widgetPrivacyMask;
      }
      if (typeof rs.showFertileInPeriodMode === 'boolean') {
        restoredSettings.showFertileInPeriodMode = rs.showFertileInPeriodMode;
      }
      if (typeof rs.periodReminderDays === 'number' && rs.periodReminderDays >= 0 && rs.periodReminderDays <= 5) {
        restoredSettings.periodReminderDays = Math.round(rs.periodReminderDays);
      }
      if (typeof rs.ovulationReminderEnabled === 'boolean') {
        restoredSettings.ovulationReminderEnabled = rs.ovulationReminderEnabled;
      }
      if (typeof rs.folicReminderEnabled === 'boolean') {
        restoredSettings.folicReminderEnabled = rs.folicReminderEnabled;
      }
      if (typeof rs.pregnancyLmpDate === 'string' && (rs.pregnancyLmpDate.length === 0 || DateUtil.isValidDateString(rs.pregnancyLmpDate))) {
        restoredSettings.pregnancyLmpDate = rs.pregnancyLmpDate;
      }
    }

    const periods: PeriodRecord[] = [];
    if (Array.isArray(raw.periods)) {
      for (let i = 0; i < raw.periods.length; i++) {
        const rp: RawPeriodShape = raw.periods[i];
        if (typeof rp.startDate === 'string' && DateUtil.isValidDateString(rp.startDate)) {
          const endDate: string = (typeof rp.endDate === 'string' && DateUtil.isValidDateString(rp.endDate))
            ? rp.endDate
            : rp.startDate;
          const id: string = (typeof rp.id === 'string' && rp.id.length > 0)
            ? rp.id
            : `imp_${rp.startDate}_${i}`;
          const confirmed: boolean = typeof rp.isConfirmedEnd === 'boolean' ? rp.isConfirmedEnd : true;
          const note: string = typeof rp.note === 'string' ? rp.note.substring(0, 200) : '';
          periods.push(new PeriodRecord(id, rp.startDate, endDate, confirmed, note));
        }
      }
    }

    const logs: DailyLog[] = [];
    const seenLogDates: Set<string> = new Set<string>();
    if (Array.isArray(raw.dailyLogs)) {
      for (let i = 0; i < raw.dailyLogs.length; i++) {
        const rl: RawDailyLogShape = raw.dailyLogs[i];
        if (typeof rl.date !== 'string' || !DateUtil.isValidDateString(rl.date) || seenLogDates.has(rl.date)) {
          continue;
        }
        seenLogDates.add(rl.date);

        const flow: number = (typeof rl.flowLevel === 'number' && rl.flowLevel >= 0 && rl.flowLevel <= 4)
          ? Math.round(rl.flowLevel)
          : 0;
        const pain: number = (typeof rl.painLevel === 'number' && rl.painLevel >= 0 && rl.painLevel <= 3)
          ? Math.round(rl.painLevel)
          : 0;
        const symptoms: string[] = [];
        if (Array.isArray(rl.symptoms)) {
          for (let j = 0; j < rl.symptoms.length; j++) {
            if (typeof rl.symptoms[j] === 'string' && rl.symptoms[j].length > 0) {
              symptoms.push(rl.symptoms[j].substring(0, 32));
            }
          }
        }
        const mood: string = typeof rl.mood === 'string' ? rl.mood.substring(0, 32) : '';
        const intimacy: IntimacyType = BackupCodec.parseIntimacy(rl.intimacy);
        let bbt: number = 0;
        if (typeof rl.bbtTemp === 'number' && rl.bbtTemp >= 35.0 && rl.bbtTemp <= 40.0) {
          bbt = Math.round(rl.bbtTemp * 100) / 100;
        }
        const lh: LhTestResult = BackupCodec.parseLh(rl.lhResult);
        const mucus: MucusType = BackupCodec.parseMucus(rl.mucus);
        const note: string = typeof rl.note === 'string' ? rl.note.substring(0, 500) : '';
        const updatedAt: number = typeof rl.updatedAt === 'number' ? rl.updatedAt : Date.now();
        const waterCups: number = (typeof rl.waterCups === 'number' && rl.waterCups >= 0 && rl.waterCups <= 12)
          ? Math.round(rl.waterCups)
          : 0;
        const folicAcid: boolean = typeof rl.folicAcidTaken === 'boolean' ? rl.folicAcidTaken : false;
        let weightKg: number = 0;
        if (typeof rl.weightKg === 'number' && rl.weightKg >= 30.0 && rl.weightKg <= 150.0) {
          weightKg = Math.round(rl.weightKg * 10) / 10;
        }

        logs.push(new DailyLog(
          rl.date,
          flow,
          pain,
          symptoms,
          mood,
          intimacy,
          bbt,
          lh,
          mucus,
          note,
          updatedAt,
          waterCups,
          folicAcid,
          weightKg
        ));
      }
    }

    const payload: BackupPayload = new BackupPayload(
      version,
      'PureMoon',
      typeof raw.exportedAt === 'string' ? raw.exportedAt : DateUtil.todayString(),
      restoredSettings,
      CycleEngine.normalizePeriods(periods),
      logs
    );
    return new BackupDecodeResult(true, '', payload);
  }

  private static parseIntimacy(val: string | undefined): IntimacyType {
    if (val === IntimacyType.UNPROTECTED) {
      return IntimacyType.UNPROTECTED;
    }
    if (val === IntimacyType.PROTECTED) {
      return IntimacyType.PROTECTED;
    }
    return IntimacyType.NONE;
  }

  private static parseLh(val: string | undefined): LhTestResult {
    switch (val) {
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

  private static parseMucus(val: string | undefined): MucusType {
    switch (val) {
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
}
