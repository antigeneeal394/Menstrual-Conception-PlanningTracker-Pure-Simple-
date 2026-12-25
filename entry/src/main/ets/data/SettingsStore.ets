import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import {
  CalendarViewStyle,
  ColorSchemeMode,
  EnumParsers,
  ThemePaletteId,
  TrackingMode,
  UserSettings,
  WidgetSnapshot
} from '../model/CycleModels';
import { DateUtil } from '../domain/DateUtil';
import { CURRENT_SETTINGS_SCHEMA_VERSION, PERMANENT_PREFS_NAME } from '../domain/SchemaMigrationPlan';

const KEY_SETTINGS_SCHEMA_VERSION: string = 'settings_schema_version';
const KEY_MODE: string = 'mode';
const KEY_CYCLE_LEN: string = 'default_cycle_len';
const KEY_PERIOD_LEN: string = 'default_period_len';
const KEY_LUTEAL_LEN: string = 'luteal_phase_len';
const KEY_LOCK_ENABLED: string = 'privacy_lock_enabled';
const KEY_PIN_HASH: string = 'pin_hash';
const KEY_PIN_SALT: string = 'pin_salt';
const KEY_BIOMETRIC: string = 'biometric_enabled';
const KEY_WIDGET_MASK: string = 'widget_privacy_mask';
const KEY_SHOW_FERTILE: string = 'show_fertile_in_period_mode';
const KEY_PERIOD_REMIND_DAYS: string = 'period_reminder_days';
const KEY_OVUL_REMIND: string = 'ovulation_reminder_enabled';
const KEY_FOLIC_REMIND: string = 'folic_reminder_enabled';
const KEY_PREG_LMP: string = 'pregnancy_lmp_date';
const KEY_THEME_PALETTE: string = 'theme_palette';
const KEY_COLOR_SCHEME_MODE: string = 'color_scheme_mode';
const KEY_CALENDAR_VIEW_STYLE: string = 'calendar_view_style';
const KEY_WIDGET_SNAPSHOT: string = 'widget_snapshot_json';

/**
 * 本地偏好存储（HarmonyOS Preferences）
 *
 * 版本升级防丢保障：
 * 1. 永久固定存储文件名 PERMANENT_PREFS_NAME（puremoon_settings_v1），严禁调用 clear() 或 deletePreferences()。
 * 2. 增量升级仅补齐新增键的默认值，绝不覆盖旧版用户的周期参数、主题配色与隐私锁凭据。
 * 3. 所有读取均带类型校验与合法范围钳制，兼容跨版本升级与降级打开。
 */
export class SettingsStore {
  private prefs: preferences.Preferences | null = null;
  private initPromise: Promise<void> | null = null;

  async init(context: common.Context): Promise<void> {
    if (this.prefs !== null) {
      return;
    }
    if (this.initPromise !== null) {
      await this.initPromise;
      return;
    }
    this.initPromise = this.openPreferences(context);
    try {
      await this.initPromise;
    } finally {
      this.initPromise = null;
    }
  }

  private async openPreferences(context: common.Context): Promise<void> {
    try {
      const p: preferences.Preferences = await preferences.getPreferences(context, PERMANENT_PREFS_NAME);
      this.prefs = p;
      await this.migratePreferencesIfNeeded(p);
    } catch (err) {
      throw new Error(`Failed to open preferences: ${JSON.stringify(err)}`);
    }
  }

  private async migratePreferencesIfNeeded(p: preferences.Preferences): Promise<void> {
    const currentVer: number = await this.readInt(p, KEY_SETTINGS_SCHEMA_VERSION, 0, 0, 9999);
    if (currentVer >= CURRENT_SETTINGS_SCHEMA_VERSION) {
      return;
    }
    // 非破坏性版本升级：仅在缺省键不存在时保留默认值语义，绝不清空既有键
    try {
      await p.put(KEY_SETTINGS_SCHEMA_VERSION, CURRENT_SETTINGS_SCHEMA_VERSION);
      await p.flush();
    } catch (_err) {
      // non-fatal metadata write; existing user preferences remain intact
    }
  }

  private requirePrefs(): preferences.Preferences {
    if (this.prefs === null) {
      throw new Error('SettingsStore is not initialized.');
    }
    return this.prefs;
  }

  private async readString(p: preferences.Preferences, key: string, fallback: string): Promise<string> {
    try {
      const val: preferences.ValueType = await p.get(key, fallback);
      return typeof val === 'string' ? val : fallback;
    } catch (_err) {
      return fallback;
    }
  }

  private async readInt(
    p: preferences.Preferences,
    key: string,
    fallback: number,
    minVal: number,
    maxVal: number
  ): Promise<number> {
    try {
      const val: preferences.ValueType = await p.get(key, fallback);
      if (typeof val !== 'number' || !Number.isFinite(val)) {
        return fallback;
      }
      const rounded: number = Math.round(val);
      if (rounded < minVal || rounded > maxVal) {
        return fallback;
      }
      return rounded;
    } catch (_err) {
      return fallback;
    }
  }

  private async readBool(p: preferences.Preferences, key: string, fallback: boolean): Promise<boolean> {
    try {
      const val: preferences.ValueType = await p.get(key, fallback);
      return typeof val === 'boolean' ? val : fallback;
    } catch (_err) {
      return fallback;
    }
  }

  async loadSettings(): Promise<UserSettings> {
    const p: preferences.Preferences = this.requirePrefs();
    const modeVal: string = await this.readString(p, KEY_MODE, TrackingMode.PERIOD);
    const defaultCycleLen: number = await this.readInt(p, KEY_CYCLE_LEN, 28, 20, 60);
    const defaultPeriodLen: number = await this.readInt(p, KEY_PERIOD_LEN, 5, 2, 10);
    const lutealLen: number = await this.readInt(p, KEY_LUTEAL_LEN, 14, 11, 16);
    const lockEnabled: boolean = await this.readBool(p, KEY_LOCK_ENABLED, false);
    const pinHash: string = await this.readString(p, KEY_PIN_HASH, '');
    const pinSalt: string = await this.readString(p, KEY_PIN_SALT, '');
    const biometric: boolean = await this.readBool(p, KEY_BIOMETRIC, false);
    const widgetMask: boolean = await this.readBool(p, KEY_WIDGET_MASK, false);
    const showFertile: boolean = await this.readBool(p, KEY_SHOW_FERTILE, true);
    const periodRemindDays: number = await this.readInt(p, KEY_PERIOD_REMIND_DAYS, 2, 0, 5);
    const ovulRemind: boolean = await this.readBool(p, KEY_OVUL_REMIND, true);
    const folicRemind: boolean = await this.readBool(p, KEY_FOLIC_REMIND, true);
    const pregLmpRaw: string = await this.readString(p, KEY_PREG_LMP, '');
    const pregLmp: string = (pregLmpRaw.length === 0 || DateUtil.isValidDateString(pregLmpRaw)) ? pregLmpRaw : '';
    const paletteRaw: string = await this.readString(p, KEY_THEME_PALETTE, ThemePaletteId.CORAL);
    const schemeRaw: string = await this.readString(p, KEY_COLOR_SCHEME_MODE, ColorSchemeMode.SYSTEM);
    const calStyleRaw: string = await this.readString(p, KEY_CALENDAR_VIEW_STYLE, CalendarViewStyle.CLASSIC);

    const validLock: boolean = lockEnabled && pinHash.length > 0 && pinSalt.length > 0;
    return new UserSettings(
      EnumParsers.parseTrackingMode(modeVal),
      defaultCycleLen,
      defaultPeriodLen,
      lutealLen,
      validLock,
      pinHash,
      pinSalt,
      validLock && biometric,
      widgetMask,
      showFertile,
      periodRemindDays,
      ovulRemind,
      folicRemind,
      pregLmp,
      EnumParsers.parseThemePalette(paletteRaw),
      EnumParsers.parseColorScheme(schemeRaw),
      EnumParsers.parseCalendarViewStyle(calStyleRaw)
    );
  }

  async saveSettings(settings: UserSettings): Promise<void> {
    const p: preferences.Preferences = this.requirePrefs();
    try {
      await p.put(KEY_SETTINGS_SCHEMA_VERSION, CURRENT_SETTINGS_SCHEMA_VERSION);
      await p.put(KEY_MODE, settings.mode);
      await p.put(KEY_CYCLE_LEN, settings.defaultCycleLength);
      await p.put(KEY_PERIOD_LEN, settings.defaultPeriodLength);
      await p.put(KEY_LUTEAL_LEN, settings.lutealPhaseLength);
      await p.put(KEY_LOCK_ENABLED, settings.privacyLockEnabled);
      await p.put(KEY_PIN_HASH, settings.pinHash);
      await p.put(KEY_PIN_SALT, settings.pinSalt);
      await p.put(KEY_BIOMETRIC, settings.biometricEnabled);
      await p.put(KEY_WIDGET_MASK, settings.widgetPrivacyMask);
      await p.put(KEY_SHOW_FERTILE, settings.showFertileInPeriodMode);
      await p.put(KEY_PERIOD_REMIND_DAYS, settings.periodReminderDays);
      await p.put(KEY_OVUL_REMIND, settings.ovulationReminderEnabled);
      await p.put(KEY_FOLIC_REMIND, settings.folicReminderEnabled);
      await p.put(KEY_PREG_LMP, settings.pregnancyLmpDate);
      await p.put(KEY_THEME_PALETTE, settings.themePalette);
      await p.put(KEY_COLOR_SCHEME_MODE, settings.colorSchemeMode);
      await p.put(KEY_CALENDAR_VIEW_STYLE, settings.calendarViewStyle);
      await p.flush();
    } catch (err) {
      throw new Error(`Failed to save settings: ${JSON.stringify(err)}`);
    }
  }

  async saveWidgetSnapshot(snapshot: WidgetSnapshot): Promise<void> {
    const p: preferences.Preferences = this.requirePrefs();
    try {
      await p.put(KEY_WIDGET_SNAPSHOT, JSON.stringify(snapshot));
      await p.flush();
    } catch (err) {
      throw new Error(`Failed to save widget snapshot: ${JSON.stringify(err)}`);
    }
  }

  async loadCachedWidgetSnapshot(): Promise<WidgetSnapshot | null> {
    const p: preferences.Preferences = this.requirePrefs();
    const raw: string = await this.readString(p, KEY_WIDGET_SNAPSHOT, '');
    if (raw.length === 0) {
      return null;
    }
    try {
      const parsed: WidgetSnapshot | null = JSON.parse(raw) as WidgetSnapshot | null;
      if (
        parsed === null ||
        typeof parsed !== 'object' ||
        typeof parsed.phaseTitle !== 'string' ||
        typeof parsed.mainCountText !== 'string'
      ) {
        return null;
      }
      return parsed;
    } catch (_err) {
      return null;
    }
  }
}
