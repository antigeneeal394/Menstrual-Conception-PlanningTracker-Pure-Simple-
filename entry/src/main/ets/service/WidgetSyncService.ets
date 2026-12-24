import { formBindingData, formProvider } from '@kit.FormKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { WidgetSnapshot } from '../model/CycleModels';

const LOG_DOMAIN: number = 0x1024;
const LOG_TAG: string = 'PureMoonWidgetSync';

/**
 * 桌面万能卡片数据同步服务
 * 每当用户在主应用内更新经期、日志、模式或隐私脱敏开关时，即时刷新全部已添加的桌面卡片。
 */
export class WidgetSyncService {
  static createBindingData(snapshot: WidgetSnapshot): formBindingData.FormBindingData {
    const formData: Record<string, Object> = {
      'phaseTitle': snapshot.phaseTitle,
      'mainCountText': snapshot.mainCountText,
      'subText': snapshot.subText,
      'accentHex': snapshot.accentHex,
      'bgTintHex': snapshot.bgTintHex,
      'modeTag': snapshot.modeTag,
      'cycleDayText': snapshot.cycleDayText,
      'progressPercent': snapshot.progressPercent,
      'nextMilestoneText': snapshot.nextMilestoneText,
      'isMasked': snapshot.isMasked,
      'updatedDate': snapshot.updatedDate,
      'cardBgHex': snapshot.cardBgHex,
      'inkPrimaryHex': snapshot.inkPrimaryHex,
      'inkSecondaryHex': snapshot.inkSecondaryHex,
      'inkMutedHex': snapshot.inkMutedHex,
      'trackHex': snapshot.trackHex
    };
    return formBindingData.createFormBindingData(formData);
  }

  static async pushToForms(formIds: string[], snapshot: WidgetSnapshot): Promise<void> {
    if (formIds.length === 0) {
      return;
    }
    let binding: formBindingData.FormBindingData;
    try {
      binding = WidgetSyncService.createBindingData(snapshot);
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      const msg: string = err.message !== undefined ? err.message : 'unknown';
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'Failed to create form binding: %{public}d %{public}s',
        err.code ?? -1, msg);
      return;
    }
    for (let i = 0; i < formIds.length; i++) {
      const formId: string = formIds[i];
      try {
        await formProvider.updateForm(formId, binding);
      } catch (error) {
        const err: BusinessError = error as BusinessError;
        const msg: string = err.message !== undefined ? err.message : 'unknown';
        hilog.warn(LOG_DOMAIN, LOG_TAG, 'Failed to update form %{public}s: %{public}d %{public}s',
          formId, err.code ?? -1, msg);
      }
    }
  }
}
