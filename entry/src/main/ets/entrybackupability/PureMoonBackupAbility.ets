import { BackupExtensionAbility, BundleVersion, fileIo } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { CycleDatabase } from '../data/CycleDatabase';
import { SettingsStore } from '../data/SettingsStore';
import { BackupCodec, BackupDecodeResult } from '../domain/BackupCodec';
import { CycleEngine } from '../domain/CycleEngine';
import { DateUtil } from '../domain/DateUtil';
import {
  ColorSchemeMode,
  CycleSummary,
  DailyLog,
  PeriodRecord,
  UserSettings,
  WidgetSnapshot
} from '../model/CycleModels';
import { ThemePalette, ThemeRegistry } from '../theme/AppTheme';

const LOG_DOMAIN: number = 0x1024;
const LOG_TAG: string = 'PureMoonSysBackup';
const BACKUP_DIR_NAME: string = 'puremoon_sys_backup';
const BACKUP_TMP_DIR_NAME: string = 'tmp';
const SNAPSHOT_FILE_NAME: string = 'puremoon_snapshot.json';
const MAX_SNAPSHOT_BYTES: number = 10 * 1024 * 1024;

interface BackupErrorInfo {
  type: string;
  errorCode: number;
  errorInfo: string;
}

/**
 * 素月鸿蒙原生系统备份恢复扩展能力（支持「手机克隆」与「系统整机云备份」）
 *
 * 关键架构设计：
 * 1. 应用主库采用 HarmonyOS S2 级硬件绑定加密（encrypt: true），若直接搬运原始 .db 文件到新机，
 *    目标设备的 HUKS 硬件密钥将无法解密旧机数据库。
 * 2. 本扩展在 onBackupEx 阶段于源机解密读取经期、每日记录（含经血描述/习惯/备孕指标）与外观设置，
 *    通过 BackupCodec 生成自动剥离隐私锁 PIN 哈希与盐值的跨设备可移植快照，由系统备份框架安全迁移。
 * 3. 在目标机 onRestoreEx 阶段从 fullBackupOnly 隔离恢复区读取并严格校验快照，重新写入目标机
 *    全新的 S2 硬件加密库、Preferences 及最新桌面卡片缓存快照，随后清理临时快照文件。
 * 4. 全程零网络权限（应用不申请 INTERNET），严格遵循 BackupExtensionAbility 模块导入约束。
 */
export default class PureMoonBackupAbility extends BackupExtensionAbility {
  async onBackupEx(backupInfo: string): Promise<string> {
    hilog.info(LOG_DOMAIN, LOG_TAG, 'onBackupEx start, infoLen=%{public}d', backupInfo.length);
    try {
      const db: CycleDatabase = new CycleDatabase();
      const settingsStore: SettingsStore = new SettingsStore();
      await db.init(this.context);
      await settingsStore.init(this.context);

      const periods: PeriodRecord[] = await db.loadAllPeriods();
      const dailyLogs: DailyLog[] = await db.loadAllDailyLogs();
      const settings: UserSettings = await settingsStore.loadSettings();

      const jsonText: string = BackupCodec.encode(
        settings,
        periods,
        dailyLogs,
        DateUtil.todayString()
      );

      const filesRoot: string = this.trimTrailingSlash(this.context.filesDir);
      const backupDir: string = `${filesRoot}/${BACKUP_DIR_NAME}`;
      const tmpDir: string = `${backupDir}/${BACKUP_TMP_DIR_NAME}`;
      this.ensureDir(backupDir);
      this.ensureDir(tmpDir);

      const tmpFilePath: string = `${tmpDir}/${SNAPSHOT_FILE_NAME}.tmp`;
      const targetFilePath: string = `${backupDir}/${SNAPSHOT_FILE_NAME}`;
      this.writeUtf8Atomically(tmpFilePath, targetFilePath, jsonText);

      hilog.info(
        LOG_DOMAIN,
        LOG_TAG,
        'onBackupEx succeeded: periods=%{public}d, logs=%{public}d, bytes=%{public}d',
        periods.length,
        dailyLogs.length,
        jsonText.length
      );
      return this.buildResult(0, '');
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      const msg: string = err.message !== undefined ? err.message : 'Unknown backup error';
      hilog.error(LOG_DOMAIN, LOG_TAG, 'onBackupEx failed: %{public}s', msg);
      return this.buildResult(13900001, `PureMoon backup failed: ${msg}`);
    }
  }

  async onRestoreEx(bundleVersion: BundleVersion, restoreInfo: string): Promise<string> {
    const versionName: string = bundleVersion.name !== undefined ? bundleVersion.name : '';
    const versionCode: number = bundleVersion.code !== undefined ? bundleVersion.code : 0;
    hilog.info(
      LOG_DOMAIN,
      LOG_TAG,
      'onRestoreEx start, sourceVersion=%{public}s(%{public}d), infoLen=%{public}d',
      versionName,
      versionCode,
      restoreInfo.length
    );
    try {
      const snapshotPath: string = this.findRestoredSnapshotPath();
      if (snapshotPath.length === 0) {
        hilog.warn(LOG_DOMAIN, LOG_TAG, 'No PureMoon portable snapshot found in restore directory.');
        return this.buildResult(0, 'No snapshot found; skipped.');
      }

      const jsonText: string = this.readUtf8File(snapshotPath);
      if (jsonText.length === 0) {
        hilog.warn(LOG_DOMAIN, LOG_TAG, 'Restored snapshot is empty or unreadable.');
        return this.buildResult(13900002, 'Restored snapshot file is empty or exceeds size limit');
      }

      const settingsStore: SettingsStore = new SettingsStore();
      await settingsStore.init(this.context);
      const currentSettings: UserSettings = await settingsStore.loadSettings();

      const decoded: BackupDecodeResult = BackupCodec.decode(jsonText, currentSettings);
      if (!decoded.ok || decoded.payload === null) {
        hilog.error(LOG_DOMAIN, LOG_TAG, 'Snapshot decode rejected: %{public}s', decoded.errorMessage);
        return this.buildResult(13900003, decoded.errorMessage);
      }

      const db: CycleDatabase = new CycleDatabase();
      await db.init(this.context);
      await db.replaceAllPeriods(decoded.payload.periods);
      await db.replaceAllDailyLogs(decoded.payload.dailyLogs);
      await settingsStore.saveSettings(decoded.payload.settings);

      // 使用纯 ArkTS 引擎预热新机桌面卡片缓存快照（零 FormKit/ArkUI 依赖）
      const today: string = DateUtil.todayString();
      const restoredSettings: UserSettings = decoded.payload.settings;
      const summary: CycleSummary = CycleEngine.computeTodaySummary(
        decoded.payload.periods,
        decoded.payload.dailyLogs,
        restoredSettings,
        today
      );
      const isDark: boolean = restoredSettings.colorSchemeMode === ColorSchemeMode.DARK;
      const palette: ThemePalette = ThemeRegistry.resolve(restoredSettings.themePalette, isDark);
      const widgetSnapshot: WidgetSnapshot = CycleEngine.buildWidgetSnapshot(summary, restoredSettings, palette);
      await settingsStore.saveWidgetSnapshot(widgetSnapshot);

      this.cleanupSnapshotFiles(snapshotPath);

      hilog.info(
        LOG_DOMAIN,
        LOG_TAG,
        'onRestoreEx succeeded: periods=%{public}d, logs=%{public}d',
        decoded.payload.periods.length,
        decoded.payload.dailyLogs.length
      );
      return this.buildResult(0, '');
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      const msg: string = err.message !== undefined ? err.message : 'Unknown restore error';
      hilog.error(LOG_DOMAIN, LOG_TAG, 'onRestoreEx failed: %{public}s', msg);
      return this.buildResult(13900004, `PureMoon restore failed: ${msg}`);
    }
  }

  private trimTrailingSlash(path: string): string {
    let end: number = path.length;
    while (end > 1 && path.charAt(end - 1) === '/') {
      end--;
    }
    return path.substring(0, end);
  }

  private buildResult(errorCode: number, errorInfo: string): string {
    const info: BackupErrorInfo = {
      type: 'ErrorInfo',
      errorCode: errorCode,
      errorInfo: errorInfo
    };
    return JSON.stringify(info);
  }

  private ensureDir(dirPath: string): void {
    if (!fileIo.accessSync(dirPath)) {
      fileIo.mkdirSync(dirPath, true);
    }
  }

  private writeUtf8Atomically(tmpFilePath: string, targetFilePath: string, content: string): void {
    const file: fileIo.File = fileIo.openSync(
      tmpFilePath,
      fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC
    );
    try {
      fileIo.writeSync(file.fd, content);
      fileIo.fsyncSync(file.fd);
    } finally {
      fileIo.closeSync(file);
    }
    fileIo.renameSync(tmpFilePath, targetFilePath);
  }

  private findRestoredSnapshotPath(): string {
    const backupRoot: string = this.trimTrailingSlash(this.context.backupDir);
    const filesRoot: string = this.trimTrailingSlash(this.context.filesDir);
    const candidates: string[] = [
      `${backupRoot}/restore/data/storage/el2/base/haps/entry/files/${BACKUP_DIR_NAME}/${SNAPSHOT_FILE_NAME}`,
      `${backupRoot}/restore/data/storage/el2/base/files/${BACKUP_DIR_NAME}/${SNAPSHOT_FILE_NAME}`,
      `${backupRoot}/restore/${BACKUP_DIR_NAME}/${SNAPSHOT_FILE_NAME}`,
      `${filesRoot}/${BACKUP_DIR_NAME}/${SNAPSHOT_FILE_NAME}`
    ];
    for (let i = 0; i < candidates.length; i++) {
      try {
        if (fileIo.accessSync(candidates[i])) {
          return candidates[i];
        }
      } catch (_err) {
        // ignore inaccessible candidate path
      }
    }
    return '';
  }

  private readUtf8File(filePath: string): string {
    const file: fileIo.File = fileIo.openSync(filePath, fileIo.OpenMode.READ_ONLY);
    try {
      const stat: fileIo.Stat = fileIo.statSync(file.fd);
      if (stat.size <= 0 || stat.size > MAX_SNAPSHOT_BYTES) {
        return '';
      }
      const totalSize: number = stat.size;
      const fullBytes: Uint8Array = new Uint8Array(totalSize);
      let offset: number = 0;
      const chunkBuf: ArrayBuffer = new ArrayBuffer(Math.min(totalSize, 65536));
      while (offset < totalSize) {
        const remain: number = totalSize - offset;
        const readLen: number = fileIo.readSync(file.fd, chunkBuf, {
          offset: offset,
          length: Math.min(chunkBuf.byteLength, remain)
        });
        if (readLen <= 0) {
          break;
        }
        const chunkView: Uint8Array = new Uint8Array(chunkBuf, 0, readLen);
        fullBytes.set(chunkView, offset);
        offset += readLen;
      }
      const decoder: util.TextDecoder = util.TextDecoder.create('utf-8');
      return decoder.decodeToString(fullBytes.subarray(0, offset));
    } finally {
      fileIo.closeSync(file);
    }
  }

  private cleanupSnapshotFiles(restoredPath: string): void {
    const filesRoot: string = this.trimTrailingSlash(this.context.filesDir);
    const pathsToRemove: string[] = [
      restoredPath,
      `${filesRoot}/${BACKUP_DIR_NAME}/${SNAPSHOT_FILE_NAME}`
    ];
    for (let i = 0; i < pathsToRemove.length; i++) {
      try {
        if (fileIo.accessSync(pathsToRemove[i])) {
          fileIo.unlinkSync(pathsToRemove[i]);
        }
      } catch (_err) {
        // best-effort cleanup
      }
    }
  }
}
