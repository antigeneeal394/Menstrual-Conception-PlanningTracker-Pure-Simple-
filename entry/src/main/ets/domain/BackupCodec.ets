import {
  BackupPayload,
  BloodColor,
  BloodTexture,
  CalendarViewStyle,
  ColorSchemeMode,
  DailyLog,
  EnumParsers,
  IntimacyType,
  LhTestResult,
  MucusType,
  PeriodRecord,
  ThemePaletteId,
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
  themePalette?: string;
  colorSchemeMode?: string;
  calendarViewStyle?: string;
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
  bloodColor?: string;
  bloodTexture?: string;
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
    const cleaned: string = jsonText.startsWith('\uFEFF') ? jsonText.substring(1) : jsonText;
    const trimmed: string = cleaned.trim();
    if (trimmed.length === 0) {
      return new BackupDecodeResult(false, '备份文件内容为空', null);
    }

    let raw: RawBackupShape;
    try {
      raw = JSON.parse(trimmed) as RawBackupShape;
    } catch (_err) {
      return new BackupDecodeResult(false, 'JSON 格式无效，无法解析备份文件', null);
    }

    if (raw === null || raw === undefined || typeof raw !== 'object' || Array.isArray(raw)) {
      return new BackupDecodeResult(false, '备份数据结构异常', null);
    }

    if (raw.appName !== 'PureMoon') {
      return new BackupDecodeResult(false, '不是素月（PureMoon）的备份文件', null);
    }

    const version: number = (typeof raw.schemaVersion === 'number' && Number.isFinite(raw.schemaVersion))
      ? raw.schemaVersion
      : 0;
    if (version < 1 || version > BACKUP_SCHEMA_VERSION) {
      return new BackupDecodeResult(false, `不支持的备份版本：v${version}`, null);
    }

    // 历史版本备份向上兼容迁移钩子（确保 v1.0.0 导出的备份在未来任意新版均可无损恢复）
    const normalizedRaw: RawBackupShape = BackupCodec.migrateRawShapeToLatest(raw, version);

    // 保留本机隐私锁状态，仅恢复业务偏好
    const restoredSettings: UserSettings = currentSettings.clone();
    if (normalizedRaw.settings !== undefined && normalizedRaw.settings !== null) {
      const rs: RawSettingsShape = normalizedRaw.settings;
      if (typeof rs.mode === 'string') {
        const parsedMode: TrackingMode | null = EnumParsers.parseTrackingModeOrNull(rs.mode);
        if (parsedMode !== null) {
          restoredSettings.mode = parsedMode;
        }
      }
      if (typeof rs.defaultCycleLength === 'number' && Number.isFinite(rs.defaultCycleLength) && rs.defaultCycleLength >= 20 && rs.defaultCycleLength <= 60) {
        restoredSettings.defaultCycleLength = Math.round(rs.defaultCycleLength);
      }
      if (typeof rs.defaultPeriodLength === 'number' && Number.isFinite(rs.defaultPeriodLength) && rs.defaultPeriodLength >= 2 && rs.defaultPeriodLength <= 10) {
        restoredSettings.defaultPeriodLength = Math.round(rs.defaultPeriodLength);
      }
      if (typeof rs.lutealPhaseLength === 'number' && Number.isFinite(rs.lutealPhaseLength) && rs.lutealPhaseLength >= 11 && rs.lutealPhaseLength <= 16) {
        restoredSettings.lutealPhaseLength = Math.round(rs.lutealPhaseLength);
      }
      if (typeof rs.widgetPrivacyMask === 'boolean') {
        restoredSettings.widgetPrivacyMask = rs.widgetPrivacyMask;
      }
      if (typeof rs.showFertileInPeriodMode === 'boolean') {
        restoredSettings.showFertileInPeriodMode = rs.showFertileInPeriodMode;
      }
      if (typeof rs.periodReminderDays === 'number' && Number.isFinite(rs.periodReminderDays) && rs.periodReminderDays >= 0 && rs.periodReminderDays <= 5) {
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
      if (typeof rs.themePalette === 'string') {
        const parsedPalette: ThemePaletteId | null = EnumParsers.parseThemePaletteOrNull(rs.themePalette);
        if (parsedPalette !== null) {
          restoredSettings.themePalette = parsedPalette;
        }
      }
      if (typeof rs.colorSchemeMode === 'string') {
        const parsedScheme: ColorSchemeMode | null = EnumParsers.parseColorSchemeOrNull(rs.colorSchemeMode);
        if (parsedScheme !== null) {
          restoredSettings.colorSchemeMode = parsedScheme;
        }
      }
      if (typeof rs.calendarViewStyle === 'string') {
        const parsedCalStyle: CalendarViewStyle | null = EnumParsers.parseCalendarViewStyleOrNull(rs.calendarViewStyle);
        if (parsedCalStyle !== null) {
          restoredSettings.calendarViewStyle = parsedCalStyle;
        }
      }
    }

    const periods: PeriodRecord[] = [];
    if (Array.isArray(normalizedRaw.periods)) {
      for (let i = 0; i < normalizedRaw.periods.length; i++) {
        const rp: RawPeriodShape = normalizedRaw.periods[i];
        if (rp === null || rp === undefined || typeof rp !== 'object' || Array.isArray(rp)) {
          continue;
        }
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
    if (Array.isArray(normalizedRaw.dailyLogs)) {
      for (let i = 0; i < normalizedRaw.dailyLogs.length; i++) {
        const rl: RawDailyLogShape = normalizedRaw.dailyLogs[i];
        if (rl === null || rl === undefined || typeof rl !== 'object' || Array.isArray(rl)) {
          continue;
        }
        if (typeof rl.date !== 'string' || !DateUtil.isValidDateString(rl.date) || seenLogDates.has(rl.date)) {
          continue;
        }
        seenLogDates.add(rl.date);

        const flow: number = (typeof rl.flowLevel === 'number' && Number.isFinite(rl.flowLevel) && rl.flowLevel >= 0 && rl.flowLevel <= 4)
          ? Math.round(rl.flowLevel)
          : 0;
        const pain: number = (typeof rl.painLevel === 'number' && Number.isFinite(rl.painLevel) && rl.painLevel >= 0 && rl.painLevel <= 3)
          ? Math.round(rl.painLevel)
          : 0;
        const symptoms: string[] = [];
        const seenSyms: Set<string> = new Set<string>();
        if (Array.isArray(rl.symptoms)) {
          for (let j = 0; j < rl.symptoms.length && symptoms.length < 32; j++) {
            if (typeof rl.symptoms[j] === 'string') {
              const code: string = rl.symptoms[j].trim().substring(0, 32);
              if (code.length > 0 && !seenSyms.has(code)) {
                seenSyms.add(code);
                symptoms.push(code);
              }
            }
          }
        }
        const mood: string = typeof rl.mood === 'string' ? rl.mood.substring(0, 32) : '';
        const intimacy: IntimacyType = EnumParsers.parseIntimacy(rl.intimacy);
        let bbt: number = 0;
        if (typeof rl.bbtTemp === 'number' && Number.isFinite(rl.bbtTemp) && rl.bbtTemp >= 35.0 && rl.bbtTemp <= 40.0) {
          bbt = Math.round(rl.bbtTemp * 100) / 100;
        }
        const lh: LhTestResult = EnumParsers.parseLh(rl.lhResult);
        const mucus: MucusType = EnumParsers.parseMucus(rl.mucus);
        const note: string = typeof rl.note === 'string' ? rl.note.substring(0, 500) : '';
        const updatedAt: number = (typeof rl.updatedAt === 'number' && Number.isFinite(rl.updatedAt) && rl.updatedAt >= 0)
          ? rl.updatedAt
          : Date.now();
        const waterCups: number = (typeof rl.waterCups === 'number' && Number.isFinite(rl.waterCups) && rl.waterCups >= 0 && rl.waterCups <= 12)
          ? Math.round(rl.waterCups)
          : 0;
        const folicAcid: boolean = typeof rl.folicAcidTaken === 'boolean' ? rl.folicAcidTaken : false;
        let weightKg: number = 0;
        if (typeof rl.weightKg === 'number' && Number.isFinite(rl.weightKg) && rl.weightKg >= 30.0 && rl.weightKg <= 150.0) {
          weightKg = Math.round(rl.weightKg * 10) / 10;
        }
        const bloodColor: BloodColor = EnumParsers.parseBloodColor(rl.bloodColor);
        const bloodTexture: BloodTexture = EnumParsers.parseBloodTexture(rl.bloodTexture);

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
          weightKg,
          bloodColor,
          bloodTexture
        ));
      }
    }

    const exportedAt: string = (typeof normalizedRaw.exportedAt === 'string' && DateUtil.isValidDateString(normalizedRaw.exportedAt))
      ? normalizedRaw.exportedAt
      : DateUtil.todayString();
    const payload: BackupPayload = new BackupPayload(
      BACKUP_SCHEMA_VERSION,
      'PureMoon',
      exportedAt,
      restoredSettings,
      CycleEngine.normalizePeriods(periods),
      logs
    );
    return new BackupDecodeResult(true, '', payload);
  }

  private static migrateRawShapeToLatest(raw: RawBackupShape, _sourceVersion: number): RawBackupShape {
    // 当前 v1 字段已全面向前兼容（缺失字段自动填充安全默认值，未知高版本字段自动忽略）；
    // 未来新增 BACKUP_SCHEMA_VERSION >= 2 时可在此按版本号顺序做字段重命名或无损升级映射。
    return raw;
  }
}
