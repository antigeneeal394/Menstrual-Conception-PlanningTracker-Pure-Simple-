import { common } from '@kit.AbilityKit';
import { fileIo } from '@kit.CoreFileKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BackupCodec, BackupDecodeResult } from '../domain/BackupCodec';
import { DateUtil } from '../domain/DateUtil';
import { BackupPayload, DailyLog, PeriodRecord, UserSettings } from '../model/CycleModels';
import { LocalFileUtil } from './LocalFileUtil';

const LOG_DOMAIN: number = 0x1024;
const LOG_TAG: string = 'PureMoonGuard';
const GUARD_DIR_NAME: string = 'puremoon_upgrade_guard';
const LATEST_SNAPSHOT_FILE: string = 'latest_safety_snapshot.json';
const PRE_OVERWRITE_SNAPSHOT_FILE: string = 'pre_overwrite_snapshot.json';

/**
 * 本地升级安全快照守卫（纯应用 EL2 私有沙箱内原子落盘，零联网）
 *
 * 作用：
 * 1. 版本覆盖升级或批量覆盖写入前自动保留一份可移植 JSON 兜底快照（自动剥离 PIN 哈希/盐值）。
 * 2. 若极端场景下数据库异常损坏或意外置空，启动链路可自动从本机兜底快照无损自愈用户记录。
 * 3. 当用户主动点击「清空全部本地记录」时同步清除全部兜底快照，充分尊重用户隐私删除意愿。
 */
export class UpgradeSafetyService {
  static saveLatestSnapshot(
    context: common.Context,
    settings: UserSettings,
    periods: PeriodRecord[],
    logs: DailyLog[]
  ): void {
    if (periods.length === 0 && logs.length === 0) {
      return;
    }
    UpgradeSafetyService.writeSnapshotFile(context, LATEST_SNAPSHOT_FILE, settings, periods, logs);
  }

  static savePreOverwriteSnapshot(
    context: common.Context,
    settings: UserSettings,
    periods: PeriodRecord[],
    logs: DailyLog[]
  ): void {
    if (periods.length === 0 && logs.length === 0) {
      return;
    }
    UpgradeSafetyService.writeSnapshotFile(context, PRE_OVERWRITE_SNAPSHOT_FILE, settings, periods, logs);
  }

  static loadLatestSnapshot(context: common.Context, currentSettings: UserSettings): BackupPayload | null {
    const candidates: string[] = [LATEST_SNAPSHOT_FILE, PRE_OVERWRITE_SNAPSHOT_FILE];
    const dir: string = UpgradeSafetyService.resolveGuardDir(context);
    for (let i = 0; i < candidates.length; i++) {
      const fullPath: string = `${dir}/${candidates[i]}`;
      try {
        if (!fileIo.accessSync(fullPath)) {
          continue;
        }
        const jsonText: string = LocalFileUtil.readUtf8File(fullPath);
        if (jsonText.length === 0) {
          continue;
        }
        const decoded: BackupDecodeResult = BackupCodec.decode(jsonText, currentSettings);
        if (decoded.ok && decoded.payload !== null) {
          if (decoded.payload.periods.length > 0 || decoded.payload.dailyLogs.length > 0) {
            return decoded.payload;
          }
        }
      } catch (_err) {
        // ignore corrupted snapshot candidate and try next
      }
    }
    return null;
  }

  static clearSnapshots(context: common.Context): void {
    const dir: string = UpgradeSafetyService.resolveGuardDir(context);
    const files: string[] = [
      `${dir}/${LATEST_SNAPSHOT_FILE}`,
      `${dir}/${LATEST_SNAPSHOT_FILE}.tmp`,
      `${dir}/${PRE_OVERWRITE_SNAPSHOT_FILE}`,
      `${dir}/${PRE_OVERWRITE_SNAPSHOT_FILE}.tmp`
    ];
    for (let i = 0; i < files.length; i++) {
      LocalFileUtil.unlinkIfExists(files[i]);
    }
  }

  private static writeSnapshotFile(
    context: common.Context,
    fileName: string,
    settings: UserSettings,
    periods: PeriodRecord[],
    logs: DailyLog[]
  ): void {
    try {
      const dir: string = UpgradeSafetyService.resolveGuardDir(context);
      LocalFileUtil.ensureDir(dir);
      const jsonText: string = BackupCodec.encode(settings, periods, logs, DateUtil.todayString());
      LocalFileUtil.writeUtf8Atomically(`${dir}/${fileName}.tmp`, `${dir}/${fileName}`, jsonText);
    } catch (err) {
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'Save upgrade safety snapshot skipped: %{public}s', JSON.stringify(err));
    }
  }

  private static resolveGuardDir(context: common.Context): string {
    return `${LocalFileUtil.trimTrailingSlash(context.filesDir)}/${GUARD_DIR_NAME}`;
  }
}
