import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import {
  CalendarViewStyle,
  ColorSchemeMode,
  ThemePaletteId,
  TrackingMode,
  UserSettings,
  WidgetSnapshot
} from '../model/CycleModels';

const PREFS_NAME: string = 'puremoon_settings_v1';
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
 * 同时缓存桌面卡片最新快照，供 FormExtensionAbility 冷启动时秒级渲染。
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
    this.initPromise = preferences.getPreferences(context, PREFS_NAME).then((p: preferences.Preferences) => {
      this.prefs = p;
    });
    try {
      await this.initPromise;
    } finally {
      this.initPromise = null;
    }
  }

  private requirePrefs(): preferences.Preferences {
    if (this.prefs === null) {
      throw new Error('SettingsStore is not initialized.');
    }
    return this.prefs;
  }

  private parsePalette(raw: string): ThemePaletteId {
    switch (raw) {
      case ThemePaletteId.SAKURA:
        return ThemePaletteId.SAKURA;
      case ThemePaletteId.SAGE:
        return ThemePaletteId.SAGE;
      case ThemePaletteId.LAVENDER:
        return ThemePaletteId.LAVENDER;
      case ThemePaletteId.PEACH:
        return ThemePaletteId.PEACH;
      default:
        return ThemePaletteId.CORAL;
    }
  }

  private parseColorScheme(raw: string): ColorSchemeMode {
    if (raw === ColorSchemeMode.LIGHT) {
      return ColorSchemeMode.LIGHT;
    }
    if (raw === ColorSchemeMode.DARK) {
      return ColorSchemeMode.DARK;
    }
    return ColorSchemeMode.SYSTEM;
  }

  private parseCalendarViewStyle(raw: string): CalendarViewStyle {
    if (raw === CalendarViewStyle.MONTH_CARDS) {
      return CalendarViewStyle.MONTH_CARDS;
    }
    if (raw === CalendarViewStyle.WEEK_CARDS) {
      return CalendarViewStyle.WEEK_CARDS;
    }
    return CalendarViewStyle.CLASSIC;
  }

  async loadSettings(): Promise<UserSettings> {
    const p: preferences.Preferences = this.requirePrefs();
    const modeVal: string = (await p.get(KEY_MODE, TrackingMode.PERIOD)) as string;
    let mode: TrackingMode = TrackingMode.PERIOD;
    if (modeVal === TrackingMode.CONCEPTION) {
      mode = TrackingMode.CONCEPTION;
    } else if (modeVal === TrackingMode.PREGNANCY) {
      mode = TrackingMode.PREGNANCY;
    }
    const defaultCycleLen: number = (await p.get(KEY_CYCLE_LEN, 28)) as number;
    const defaultPeriodLen: number = (await p.get(KEY_PERIOD_LEN, 5)) as number;
    const lutealLen: number = (await p.get(KEY_LUTEAL_LEN, 14)) as number;
    const lockEnabled: boolean = (await p.get(KEY_LOCK_ENABLED, false)) as boolean;
    const pinHash: string = (await p.get(KEY_PIN_HASH, '')) as string;
    const pinSalt: string = (await p.get(KEY_PIN_SALT, '')) as string;
    const biometric: boolean = (await p.get(KEY_BIOMETRIC, false)) as boolean;
    const widgetMask: boolean = (await p.get(KEY_WIDGET_MASK, false)) as boolean;
    const showFertile: boolean = (await p.get(KEY_SHOW_FERTILE, true)) as boolean;
    const periodRemindDays: number = (await p.get(KEY_PERIOD_REMIND_DAYS, 2)) as number;
    const ovulRemind: boolean = (await p.get(KEY_OVUL_REMIND, true)) as boolean;
    const folicRemind: boolean = (await p.get(KEY_FOLIC_REMIND, true)) as boolean;
    const pregLmp: string = (await p.get(KEY_PREG_LMP, '')) as string;
    const paletteRaw: string = (await p.get(KEY_THEME_PALETTE, ThemePaletteId.CORAL)) as string;
    const schemeRaw: string = (await p.get(KEY_COLOR_SCHEME_MODE, ColorSchemeMode.SYSTEM)) as string;
    const calStyleRaw: string = (await p.get(KEY_CALENDAR_VIEW_STYLE, CalendarViewStyle.CLASSIC)) as string;

    return new UserSettings(
      mode,
      defaultCycleLen,
      defaultPeriodLen,
      lutealLen,
      lockEnabled,
      pinHash,
      pinSalt,
      biometric,
      widgetMask,
      showFertile,
      periodRemindDays,
      ovulRemind,
      folicRemind,
      pregLmp,
      this.parsePalette(paletteRaw),
      this.parseColorScheme(schemeRaw),
      this.parseCalendarViewStyle(calStyleRaw)
    );
  }

  async saveSettings(settings: UserSettings): Promise<void> {
    const p: preferences.Preferences = this.requirePrefs();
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
  }

  async saveWidgetSnapshot(snapshot: WidgetSnapshot): Promise<void> {
    const p: preferences.Preferences = this.requirePrefs();
    await p.put(KEY_WIDGET_SNAPSHOT, JSON.stringify(snapshot));
    await p.flush();
  }

  async loadCachedWidgetSnapshot(): Promise<WidgetSnapshot | null> {
    const p: preferences.Preferences = this.requirePrefs();
    const raw: string = (await p.get(KEY_WIDGET_SNAPSHOT, '')) as string;
    if (raw.length === 0) {
      return null;
    }
    try {
      return JSON.parse(raw) as WidgetSnapshot;
    } catch (_err) {
      return null;
    }
  }
}
