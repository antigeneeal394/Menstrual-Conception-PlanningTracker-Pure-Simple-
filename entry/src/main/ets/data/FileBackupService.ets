import { common } from '@kit.AbilityKit';
import { fileIo, picker } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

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
  static async exportJsonFile(
    context: common.UIAbilityContext,
    jsonContent: string,
    dateTag: string
  ): Promise<BackupExportResult> {
    try {
      const saveOptions: picker.DocumentSaveOptions = new picker.DocumentSaveOptions();
      saveOptions.newFileNames = [`PureMoon_Backup_${dateTag}.json`];
      saveOptions.fileSuffixChoices = ['JSON|.json'];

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
        fileIo.writeSync(file.fd, jsonContent);
      } finally {
        fileIo.closeSync(file);
      }

      return new BackupExportResult(true, false, '备份已安全导出到本地文件', targetUri);
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      hilog.error(LOG_DOMAIN, LOG_TAG, 'Export failed: %{public}d %{public}s', err.code, err.message);
      return new BackupExportResult(false, false, `导出失败：${err.message}`);
    }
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
        const stat: fileIo.Stat = fileIo.statSync(file.fd);
        const maxSize: number = 10 * 1024 * 1024; // 10MB 防护上限
        if (stat.size <= 0 || stat.size > maxSize) {
          return new BackupImportReadResult(false, false, '文件大小异常，请检查所选备份文件');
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
        text = decoder.decodeToString(fullBytes.subarray(0, offset));
      } finally {
        fileIo.closeSync(file);
      }

      return new BackupImportReadResult(true, false, '读取成功', text);
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      hilog.error(LOG_DOMAIN, LOG_TAG, 'Import read failed: %{public}d %{public}s', err.code, err.message);
      return new BackupImportReadResult(false, false, `读取备份失败：${err.message}`);
    }
  }
}
