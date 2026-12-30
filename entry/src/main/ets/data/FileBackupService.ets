import { common } from '@kit.AbilityKit';
import { fileIo, picker } from '@kit.CoreFileKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { LocalFileUtil } from './LocalFileUtil';

const LOG_DOMAIN: number = 0x1024;
const LOG_TAG: string = 'PureMoonBackup';

export class BackupExportResult {
  success: boolean;
  cancelled: boolean;
  message: string;
  uri: string;

  constructor(success: boolean, cancelled: boolean, message: string, uri: string = '') {
    this.success = success;
    this.cancelled = cancelled;
    this.message = message;
    this.uri = uri;
  }
}

export class BackupImportReadResult {
  success: boolean;
  cancelled: boolean;
  message: string;
  content: string;

  constructor(success: boolean, cancelled: boolean, message: string, content: string = '') {
    this.success = success;
    this.cancelled = cancelled;
    this.message = message;
    this.content = content;
  }
}

/**
 * 纯离线文件备份服务（基于 HarmonyOS CoreFileKit DocumentViewPicker）
 * 无需申请存储权限，直接拉起系统文件管理器导出/导入 JSON 备份。
 */
export class FileBackupService {
  static async exportTextFile(
    context: common.UIAbilityContext,
    textContent: string,
    fileName: string,
    fileSuffixChoices: string[],
    successMessage: string
  ): Promise<BackupExportResult> {
    try {
      const saveOptions: picker.DocumentSaveOptions = new picker.DocumentSaveOptions();
      saveOptions.newFileNames = [fileName];
      saveOptions.fileSuffixChoices = fileSuffixChoices;

      const documentPicker: picker.DocumentViewPicker = new picker.DocumentViewPicker(context);
      const uris: string[] = await documentPicker.save(saveOptions);
      if (uris.length === 0) {
        return new BackupExportResult(false, true, '已取消导出');
      }

      const targetUri: string = uris[0];
      const file: fileIo.File = fileIo.openSync(
        targetUri,
        fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC
      );
      try {
        fileIo.writeSync(file.fd, textContent);
        try {
          fileIo.fsyncSync(file.fd);
        } catch (_fsyncErr) {
          // 某些虚拟文档提供方可能不支持 fsync，写入成功后忽略同步异常
        }
      } finally {
        LocalFileUtil.safeClose(file);
      }

      return new BackupExportResult(true, false, successMessage, targetUri);
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      const msg: string = err.message !== undefined ? err.message : '请稍后重试';
      hilog.error(LOG_DOMAIN, LOG_TAG, 'Export failed: %{public}d %{public}s', err.code ?? -1, msg);
      return new BackupExportResult(false, false, `导出失败：${msg}`);
    }
  }

  static async exportJsonFile(
    context: common.UIAbilityContext,
    jsonContent: string,
    dateTag: string
  ): Promise<BackupExportResult> {
    return FileBackupService.exportTextFile(
      context,
      jsonContent,
      `PureMoon_Backup_${dateTag}.json`,
      ['JSON|.json'],
      '备份已安全导出到本地文件'
    );
  }

  static async pickAndReadJsonFile(
    context: common.UIAbilityContext
  ): Promise<BackupImportReadResult> {
    try {
      const selectOptions: picker.DocumentSelectOptions = new picker.DocumentSelectOptions();
      selectOptions.maxSelectNumber = 1;
      selectOptions.fileSuffixFilters = ['JSON|.json'];

      const documentPicker: picker.DocumentViewPicker = new picker.DocumentViewPicker(context);
      const uris: string[] = await documentPicker.select(selectOptions);
      if (uris.length === 0) {
        return new BackupImportReadResult(false, true, '已取消选择文件');
      }

      const sourceUri: string = uris[0];
      const file: fileIo.File = fileIo.openSync(sourceUri, fileIo.OpenMode.READ_ONLY);
      let text: string = '';
      try {
        text = LocalFileUtil.readUtf8FromFd(file.fd);
      } finally {
        LocalFileUtil.safeClose(file);
      }

      if (text.length === 0) {
        return new BackupImportReadResult(false, false, '文件大小异常，请检查所选备份文件');
      }
      return new BackupImportReadResult(true, false, '读取成功', text);
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      const msg: string = err.message !== undefined ? err.message : '请稍后重试';
      hilog.error(LOG_DOMAIN, LOG_TAG, 'Import read failed: %{public}d %{public}s', err.code ?? -1, msg);
      return new BackupImportReadResult(false, false, `读取备份失败：${msg}`);
    }
  }
}
