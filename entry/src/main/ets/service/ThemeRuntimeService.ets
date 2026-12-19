import { common, ConfigurationConstant } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { ColorSchemeMode, UserSettings } from '../model/CycleModels';
import { ThemePalette, ThemeRegistry } from '../theme/AppTheme';

/**
 * 运行时主题协调服务（连接 HarmonyOS 系统深浅色调、AppStorage 响应式主题与沉浸式状态栏/导航栏）
 */
export class ThemeRuntimeService {
  private static mainWindow: window.Window | null = null;
  private static lastSystemIsDark: boolean = false;

  static attachWindow(win: window.Window): void {
    ThemeRuntimeService.mainWindow = win;
    const current: ThemePalette | undefined = AppStorage.get<ThemePalette>('activeTheme');
    if (current !== undefined) {
      ThemeRuntimeService.applySystemBarTheme(current);
    }
  }

  static getSystemIsDark(): boolean {
    const stored: boolean | undefined = AppStorage.get<boolean>('systemIsDark');
    return stored !== undefined ? stored : ThemeRuntimeService.lastSystemIsDark;
  }

  static updateSystemColorMode(colorMode: ConfigurationConstant.ColorMode | undefined, settings: UserSettings): ThemePalette {
    if (settings.colorSchemeMode === ColorSchemeMode.SYSTEM) {
      if (colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK) {
        ThemeRuntimeService.lastSystemIsDark = true;
        AppStorage.setOrCreate('systemIsDark', true);
        AppStorage.set('systemIsDark', true);
      } else if (colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT) {
        ThemeRuntimeService.lastSystemIsDark = false;
        AppStorage.setOrCreate('systemIsDark', false);
        AppStorage.set('systemIsDark', false);
      }
    }
    return ThemeRuntimeService.publishTheme(settings);
  }

  static applySettings(
    context: common.Context,
    settings: UserSettings,
    currentColorMode?: ConfigurationConstant.ColorMode
  ): ThemePalette {
    try {
      const appCtx: common.ApplicationContext = context.getApplicationContext();
      if (settings.colorSchemeMode === ColorSchemeMode.DARK) {
        appCtx.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
      } else if (settings.colorSchemeMode === ColorSchemeMode.LIGHT) {
        appCtx.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT);
      } else {
        appCtx.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
        // 若此前手动锁深/浅色且系统色调恰好一致，onConfigurationUpdate 可能不会再次触发；
        // 先以当前 config.colorMode 同步一次，若实际系统色调不同则 1 帧后由 onConfigurationUpdate 自动校正。
        if (currentColorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK) {
          ThemeRuntimeService.lastSystemIsDark = true;
          AppStorage.setOrCreate('systemIsDark', true);
          AppStorage.set('systemIsDark', true);
        } else if (currentColorMode === ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT) {
          ThemeRuntimeService.lastSystemIsDark = false;
          AppStorage.setOrCreate('systemIsDark', false);
          AppStorage.set('systemIsDark', false);
        }
      }
    } catch (_err) {
      // ignore if applicationContext colorMode switch is unavailable in previewer
    }
    return ThemeRuntimeService.publishTheme(settings);
  }

  static publishTheme(settings: UserSettings): ThemePalette {
    const effectiveDark: boolean = ThemeRegistry.resolveEffectiveDark(
      settings.colorSchemeMode,
      ThemeRuntimeService.getSystemIsDark()
    );
    const palette: ThemePalette = ThemeRegistry.resolve(settings.themePalette, effectiveDark);
    AppStorage.setOrCreate('activeTheme', palette);
    AppStorage.set('activeTheme', palette);
    ThemeRuntimeService.applySystemBarTheme(palette);
    return palette;
  }

  static applySystemBarTheme(palette: ThemePalette): void {
    const win: window.Window | null = ThemeRuntimeService.mainWindow;
    if (win === null) {
      return;
    }
    const barInk: string = palette.isDark ? '#F5EFEA' : '#2F2A28';
    win.setWindowSystemBarProperties({
      statusBarColor: '#00000000',
      statusBarContentColor: barInk,
      navigationBarColor: palette.bgCard,
      navigationBarContentColor: barInk
    }).catch(() => {
      // ignore on devices that do not support system bar overrides
    });
  }
}
