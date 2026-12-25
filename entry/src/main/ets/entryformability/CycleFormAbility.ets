import { formBindingData, FormExtensionAbility, formInfo, formProvider } from '@kit.FormKit';
import { Configuration, ConfigurationConstant, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppRepository } from '../data/AppRepository';
import { SettingsStore } from '../data/SettingsStore';
import { DateUtil } from '../domain/DateUtil';
import { UserSettings, WidgetSnapshot } from '../model/CycleModels';
import { WidgetSyncService } from '../service/WidgetSyncService';
import { ThemePalette, ThemeRegistry } from '../theme/AppTheme';

const LOG_DOMAIN: number = 0x1024;
const LOG_TAG: string = 'PureMoonForm';

/**
 * 鸿蒙桌面万能卡片 FormExtensionAbility
 * 支持 2×2 / 2×4 动态卡片生命周期管理、系统深浅色切换同步、每日凌晨定时刷新及缓存快照异常兜底。
 */
export default class CycleFormAbility extends FormExtensionAbility {
  onAddForm(want: Want): formBindingData.FormBindingData {
    let formId: string = '';
    let dimension: string = '2*2';

    if (want.parameters !== undefined) {
      const idVal: Object | undefined = want.parameters[formInfo.FormParam.IDENTITY_KEY];
      if (typeof idVal === 'string') {
        formId = idVal;
      }
      const dimVal: Object | undefined = want.parameters[formInfo.FormParam.DIMENSION_KEY];
      if (typeof dimVal === 'number') {
        dimension = dimVal === 3 ? '2*4' : '2*2';
      }
    }

    hilog.info(LOG_DOMAIN, LOG_TAG, 'onAddForm formId=%{public}s dim=%{public}s', formId, dimension);

    // 异步读取本地加密库并推送最新真实周期快照至刚添加的卡片
    if (formId.length > 0) {
      this.refreshSingleForm(formId, dimension, true);
    }

    const sysDark: boolean = this.context.config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    const defPalette: ThemePalette = ThemeRegistry.resolve(new UserSettings().themePalette, sysDark);
    const placeholder: WidgetSnapshot = new WidgetSnapshot(
      '素月节律',
      '同步中...',
      '点击打开记录',
      defPalette.coral,
      defPalette.coralSoft,
      '本地离线',
      'PureMoon',
      0,
      '零联网 · 纯净守护',
      false,
      DateUtil.todayString(),
      defPalette.bgCanvas,
      defPalette.inkPrimary,
      defPalette.inkSecondary,
      defPalette.inkMuted,
      defPalette.ringTrack
    );
    return WidgetSyncService.createBindingData(placeholder);
  }

  onCastToNormalForm(formId: string): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, 'onCastToNormalForm formId=%{public}s', formId);
    this.refreshSingleForm(formId, '', true);
  }

  onUpdateForm(formId: string): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, 'onUpdateForm formId=%{public}s', formId);
    this.refreshSingleForm(formId, '2*2', false);
  }

  onFormEvent(formId: string, message: string): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, 'onFormEvent formId=%{public}s msg=%{public}s', formId, message);
    this.refreshSingleForm(formId, '2*2', false);
  }

  onConfigurationUpdate(newConfig: Configuration): void {
    if (newConfig.colorMode === undefined) {
      return;
    }
    const sysDark: boolean = newConfig.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    const repo: AppRepository = AppRepository.getInstance();
    repo.init(this.context).then(async () => {
      await repo.safeReloadFromStorage();
      const saved: UserSettings = repo.getSettings();
      const isDark: boolean = ThemeRegistry.resolveEffectiveDark(saved.colorSchemeMode, sysDark);
      const palette: ThemePalette = ThemeRegistry.resolve(saved.themePalette, isDark);
      await repo.syncWidgets(palette);
    }).catch((err: Error) => {
      const msg: string = err.message !== undefined ? err.message : 'unknown';
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'onConfigurationUpdate widget sync failed: %{public}s', msg);
    });
  }

  onRemoveForm(formId: string): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, 'onRemoveForm formId=%{public}s', formId);
    const repo: AppRepository = AppRepository.getInstance();
    repo.init(this.context).then(async () => {
      await repo.unregisterWidgetForm(formId);
    }).catch((err: Error) => {
      const msg: string = err.message !== undefined ? err.message : 'unknown';
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'Failed to remove formId: %{public}s', msg);
    });
  }

  onAcquireFormState(_want: Want): formInfo.FormState {
    return formInfo.FormState.READY;
  }

  private resolvePalette(saved: UserSettings): ThemePalette {
    const sysDark: boolean = this.context.config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    const isDark: boolean = ThemeRegistry.resolveEffectiveDark(saved.colorSchemeMode, sysDark);
    return ThemeRegistry.resolve(saved.themePalette, isDark);
  }

  private refreshSingleForm(formId: string, dimension: string, shouldRegister: boolean): void {
    const repo: AppRepository = AppRepository.getInstance();
    repo.init(this.context).then(async () => {
      await repo.safeReloadFromStorage();
      const palette: ThemePalette = this.resolvePalette(repo.getSettings());
      if (shouldRegister) {
        // 单次携带正确深浅主题注册并同步全部卡片，避免双推与暗色首帧闪白
        await repo.registerWidgetForm(formId, dimension, palette);
        return;
      }
      const snapshot: WidgetSnapshot = repo.getWidgetSnapshot(DateUtil.todayString(), palette);
      const binding: formBindingData.FormBindingData = WidgetSyncService.createBindingData(snapshot);
      await formProvider.updateForm(formId, binding);
    }).catch(async (err: Error) => {
      const msg: string = err.message !== undefined ? err.message : 'unknown';
      hilog.error(LOG_DOMAIN, LOG_TAG, 'refreshSingleForm failed, trying cached snapshot: %{public}s', msg);
      try {
        const store: SettingsStore = new SettingsStore();
        await store.init(this.context);
        const cached: WidgetSnapshot | null = await store.loadCachedWidgetSnapshot();
        if (cached !== null) {
          await formProvider.updateForm(formId, WidgetSyncService.createBindingData(cached));
        }
      } catch (_fallbackErr) {
        // ignore fallback failure
      }
    });
  }
}
