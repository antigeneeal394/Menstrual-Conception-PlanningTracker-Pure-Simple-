import { AbilityConstant, Configuration, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { AppRepository } from '../data/AppRepository';
import { UserSettings } from '../model/CycleModels';
import { ThemeRuntimeService } from '../service/ThemeRuntimeService';
import { ThemePalette } from '../theme/AppTheme';

const LOG_DOMAIN: number = 0x1024;
const LOG_TAG: string = 'PureMoonAbility';

interface CardRouteParams {
  targetTab?: number;
}

/**
 * 素月主 UIAbility
 * 负责沉浸式状态栏适配、系统深浅色调自动切换、加密数据库初始化、后台返回自动触发隐私锁及桌面卡片路由跳转。
 */
export default class EntryAbility extends UIAbility {
  private hasEnteredBackground: boolean = false;

  onCreate(want: Want, _launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, 'EntryAbility onCreate');
    AppStorage.setOrCreate('appLocked', false);
    AppStorage.setOrCreate('pendingTab', -1);
    AppStorage.setOrCreate('topSafeAreaHeight', 36);
    AppStorage.setOrCreate('bottomSafeAreaHeight', 16);

    // 首发读取系统深浅色调并发布默认主题，避免冷启动闪烁
    ThemeRuntimeService.updateSystemColorMode(this.context.config.colorMode, new UserSettings());

    this.handleIncomingWant(want);

    const repo: AppRepository = AppRepository.getInstance();
    repo.init(this.context).then(() => {
      const savedSettings: UserSettings = repo.getSettings();
      const activePalette: ThemePalette = ThemeRuntimeService.applySettings(
        this.context,
        savedSettings,
        this.context.config.colorMode
      );
      if (savedSettings.privacyLockEnabled) {
        AppStorage.setOrCreate('appLocked', true);
      }
      repo.syncWidgets(activePalette);
    }).catch((err: Error) => {
      hilog.error(LOG_DOMAIN, LOG_TAG, 'Repository init failed: %{public}s', err.message);
    });
  }

  onConfigurationUpdate(newConfig: Configuration): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, 'EntryAbility onConfigurationUpdate colorMode=%{public}d',
      newConfig.colorMode !== undefined ? Number(newConfig.colorMode) : -1);
    if (newConfig.colorMode !== undefined) {
      const repo: AppRepository = AppRepository.getInstance();
      const currentSettings: UserSettings = repo.isInitialized() ? repo.getSettings() : new UserSettings();
      const palette: ThemePalette = ThemeRuntimeService.updateSystemColorMode(newConfig.colorMode, currentSettings);
      if (repo.isInitialized()) {
        repo.syncWidgets(palette);
      }
    }
  }

  onNewWant(want: Want, _launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, 'EntryAbility onNewWant');
    this.handleIncomingWant(want);
  }

  private handleIncomingWant(want: Want): void {
    if (want.parameters === undefined) {
      return;
    }
    const rawParams: Object | undefined = want.parameters['params'];
    if (typeof rawParams === 'string' && rawParams.length > 0) {
      try {
        const parsed: CardRouteParams = JSON.parse(rawParams) as CardRouteParams;
        if (typeof parsed.targetTab === 'number' && parsed.targetTab >= 0 && parsed.targetTab <= 3) {
          AppStorage.setOrCreate('pendingTab', parsed.targetTab);
        }
      } catch (_err) {
        // ignore malformed card route params
      }
    }
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, 'EntryAbility onWindowStageCreate');
    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(LOG_DOMAIN, LOG_TAG, 'Failed to load Index: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(LOG_DOMAIN, LOG_TAG, 'Succeeded in loading Index page.');
      windowStage.getMainWindow().then((win: window.Window) => {
        this.setupImmersiveWindow(win);
      }).catch((winErr: Error) => {
        hilog.warn(LOG_DOMAIN, LOG_TAG, 'getMainWindow error: %{public}s', winErr.message);
      });
    });
  }

  private setupImmersiveWindow(win: window.Window): void {
    ThemeRuntimeService.attachWindow(win);
    win.setWindowLayoutFullScreen(true).then(() => {
      const sysArea: window.AvoidArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
      const navArea: window.AvoidArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
      const topVp: number = Math.max(0, win.getUIContext().px2vp(sysArea.topRect.height));
      const bottomVp: number = Math.max(0, win.getUIContext().px2vp(navArea.bottomRect.height));
      AppStorage.setOrCreate('topSafeAreaHeight', topVp);
      AppStorage.setOrCreate('bottomSafeAreaHeight', bottomVp);
    }).catch(() => {
      // fallback to default safe area heights
    });
  }

  onForeground(): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, 'EntryAbility onForeground');
    if (this.hasEnteredBackground) {
      this.hasEnteredBackground = false;
      const repo: AppRepository = AppRepository.getInstance();
      if (repo.isInitialized() && repo.getSettings().privacyLockEnabled) {
        AppStorage.setOrCreate('appLocked', true);
      }
    }
  }

  onBackground(): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, 'EntryAbility onBackground');
    this.hasEnteredBackground = true;
  }

  onWindowStageDestroy(): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, 'EntryAbility onWindowStageDestroy');
    ThemeRuntimeService.detachWindow();
  }

  onDestroy(): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, 'EntryAbility onDestroy');
    ThemeRuntimeService.detachWindow();
  }
}
