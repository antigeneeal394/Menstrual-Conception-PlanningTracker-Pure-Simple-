import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { AppRepository } from '../data/AppRepository';

const LOG_DOMAIN: number = 0x1024;
const LOG_TAG: string = 'PureMoonAbility';

interface CardRouteParams {
  targetTab?: number;
}

/**
 * 素月主 UIAbility
 * 负责沉浸式状态栏适配、加密数据库初始化、后台返回自动触发隐私锁及桌面卡片路由跳转。
 */
export default class EntryAbility extends UIAbility {
  private hasEnteredBackground: boolean = false;

  onCreate(want: Want, _launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, 'EntryAbility onCreate');
    AppStorage.setOrCreate('appLocked', false);
    AppStorage.setOrCreate('pendingTab', -1);
    AppStorage.setOrCreate('topSafeAreaHeight', 36);
    AppStorage.setOrCreate('bottomSafeAreaHeight', 16);

    this.handleIncomingWant(want);

    const repo: AppRepository = AppRepository.getInstance();
    repo.init(this.context).then(() => {
      if (repo.getSettings().privacyLockEnabled) {
        AppStorage.setOrCreate('appLocked', true);
      }
      repo.syncWidgets();
    }).catch((err: Error) => {
      hilog.error(LOG_DOMAIN, LOG_TAG, 'Repository init failed: %{public}s', err.message);
    });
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

    win.setWindowSystemBarProperties({
      statusBarColor: '#00000000',
      statusBarContentColor: '#2F2A28',
      navigationBarColor: '#FAF7F4',
      navigationBarContentColor: '#2F2A28'
    }).catch(() => {
      // ignore system bar property error on unsupported devices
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

  onDestroy(): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, 'EntryAbility onDestroy');
  }
}
