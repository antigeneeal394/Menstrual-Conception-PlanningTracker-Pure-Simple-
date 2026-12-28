import { AbilityConstant, Configuration, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { UIContext, window } from '@kit.ArkUI';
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
  private isWindowDestroyed: boolean = false;
  private mainWindow: window.Window | null = null;
  private avoidAreaListener: ((data: window.AvoidAreaOptions) => void) | null = null;

  onCreate(want: Want, _launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, 'EntryAbility onCreate');
    AppStorage.setOrCreate('appLocked', false);
    AppStorage.setOrCreate('pendingTab', -1);
    AppStorage.setOrCreate('topSafeAreaHeight', 36);
    AppStorage.setOrCreate('bottomSafeAreaHeight', 16);
    AppStorage.setOrCreate('leftSafeAreaWidth', 0);
    AppStorage.setOrCreate('rightSafeAreaWidth', 0);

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
      repo.syncWidgets(activePalette).catch(() => {
        hilog.warn(LOG_DOMAIN, LOG_TAG, 'Initial widget sync failed');
      });
    }).catch((err: Error) => {
      const msg: string = err.message !== undefined ? err.message : 'unknown';
      hilog.error(LOG_DOMAIN, LOG_TAG, 'Repository init failed: %{public}s', msg);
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
        repo.syncWidgets(palette).catch(() => {
          hilog.warn(LOG_DOMAIN, LOG_TAG, 'Config-update widget sync failed');
        });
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
        const parsed: CardRouteParams | null = JSON.parse(rawParams) as CardRouteParams | null;
        if (
          parsed !== null &&
          typeof parsed === 'object' &&
          !Array.isArray(parsed) &&
          typeof parsed.targetTab === 'number' &&
          parsed.targetTab >= 0 &&
          parsed.targetTab <= 3
        ) {
          AppStorage.setOrCreate('pendingTab', Math.round(parsed.targetTab));
        }
      } catch (_err) {
        // ignore malformed card route params
      }
    }
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, 'EntryAbility onWindowStageCreate');
    this.isWindowDestroyed = false;
    try {
      windowStage.loadContent('pages/Index', (err) => {
        if (err && err.code) {
          hilog.error(LOG_DOMAIN, LOG_TAG, 'Failed to load Index: %{public}s', JSON.stringify(err));
          return;
        }
        if (this.isWindowDestroyed) {
          return;
        }
        hilog.info(LOG_DOMAIN, LOG_TAG, 'Succeeded in loading Index page.');
        try {
          windowStage.getMainWindow().then((win: window.Window) => {
            if (this.isWindowDestroyed) {
              return;
            }
            this.setupImmersiveWindow(win);
          }).catch((winErr: Error) => {
            const msg: string = winErr.message !== undefined ? winErr.message : 'unknown';
            hilog.warn(LOG_DOMAIN, LOG_TAG, 'getMainWindow error: %{public}s', msg);
          });
        } catch (_winSyncErr) {
          hilog.warn(LOG_DOMAIN, LOG_TAG, 'getMainWindow threw synchronously');
        }
      });
    } catch (_loadErr) {
      hilog.error(LOG_DOMAIN, LOG_TAG, 'loadContent threw synchronously');
    }
  }

  private syncAvoidAreas(win: window.Window): void {
    try {
      const uiCtx: UIContext = win.getUIContext();
      const sysArea: window.AvoidArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
      const navArea: window.AvoidArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
      const cutoutArea: window.AvoidArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_CUTOUT);
      const topVp: number = Math.max(0, uiCtx.px2vp(Math.max(sysArea.topRect.height, cutoutArea.topRect.height)));
      const bottomVp: number = Math.max(0, uiCtx.px2vp(Math.max(navArea.bottomRect.height, cutoutArea.bottomRect.height)));
      const leftVp: number = Math.max(0, uiCtx.px2vp(Math.max(sysArea.leftRect.width, cutoutArea.leftRect.width)));
      const rightVp: number = Math.max(0, uiCtx.px2vp(Math.max(sysArea.rightRect.width, cutoutArea.rightRect.width)));
      AppStorage.setOrCreate('topSafeAreaHeight', topVp);
      AppStorage.setOrCreate('bottomSafeAreaHeight', bottomVp);
      AppStorage.setOrCreate('leftSafeAreaWidth', leftVp);
      AppStorage.setOrCreate('rightSafeAreaWidth', rightVp);
    } catch (_err) {
      // fallback to existing safe area heights
    }
  }

  private setupImmersiveWindow(win: window.Window): void {
    this.releaseWindowListeners();
    this.mainWindow = win;
    ThemeRuntimeService.attachWindow(win);

    try {
      win.setWindowLayoutFullScreen(true).then(() => {
        if (this.isWindowDestroyed || this.mainWindow !== win) {
          return;
        }
        this.syncAvoidAreas(win);
        try {
          const listener = (data: window.AvoidAreaOptions): void => {
            if (
              data.type === window.AvoidAreaType.TYPE_SYSTEM ||
              data.type === window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR ||
              data.type === window.AvoidAreaType.TYPE_CUTOUT
            ) {
              this.syncAvoidAreas(win);
            }
          };
          this.avoidAreaListener = listener;
          win.on('avoidAreaChange', listener);
        } catch (_listenErr) {
          // ignore if avoidAreaChange listener is unavailable
        }
      }).catch(() => {
        // fallback to default safe area heights
      });
    } catch (_fullErr) {
      // fallback to default safe area heights
    }
  }

  private releaseWindowListeners(): void {
    if (this.mainWindow !== null && this.avoidAreaListener !== null) {
      try {
        this.mainWindow.off('avoidAreaChange', this.avoidAreaListener);
      } catch (_err) {
        // ignore cleanup error if window already destroyed
      }
    }
    this.avoidAreaListener = null;
    this.mainWindow = null;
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
    // 进入后台时立即冲刷防抖队列中的本地安全快照与卡片同步，确保零丢失
    const repo: AppRepository = AppRepository.getInstance();
    if (repo.isInitialized()) {
      repo.flushPendingWork();
      if (repo.getSettings().privacyLockEnabled) {
        AppStorage.setOrCreate('appLocked', true);
      }
    }
  }

  onWindowStageDestroy(): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, 'EntryAbility onWindowStageDestroy');
    this.isWindowDestroyed = true;
    this.releaseWindowListeners();
    ThemeRuntimeService.detachWindow();
  }

  onDestroy(): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, 'EntryAbility onDestroy');
    const repo: AppRepository = AppRepository.getInstance();
    if (repo.isInitialized()) {
      repo.flushPendingWork();
    }
    this.isWindowDestroyed = true;
    this.releaseWindowListeners();
    ThemeRuntimeService.detachWindow();
  }
}
