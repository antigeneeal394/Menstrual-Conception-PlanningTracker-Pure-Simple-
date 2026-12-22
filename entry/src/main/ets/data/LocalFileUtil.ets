import { fileIo } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';

/**
 * 本地文件读写与原子落盘公共工具
 * 仅依赖 @kit.CoreFileKit 与 @kit.ArkTS（零受限模块），可安全复用于主应用及 BackupExtensionAbility。
 */
export class LocalFileUtil {
  static readonly DEFAULT_MAX_FILE_BYTES: number = 10 * 1024 * 1024;
  private static readonly READ_CHUNK_BYTES: number = 65536;

  static trimTrailingSlash(rawPath: string): string {
    let end: number = rawPath.length;
    while (end > 1 && rawPath.charAt(end - 1) === '/') {
      end--;
    }
    return rawPath.substring(0, end);
  }

  static ensureDir(dirPath: string): void {
    if (!fileIo.accessSync(dirPath)) {
      fileIo.mkdirSync(dirPath, true);
    }
  }

  static readUtf8FromFd(fd: number, maxBytes: number = LocalFileUtil.DEFAULT_MAX_FILE_BYTES): string {
    const stat: fileIo.Stat = fileIo.statSync(fd);
    if (stat.size <= 0 || stat.size > maxBytes) {
      return '';
    }
    const totalSize: number = stat.size;
    const fullBytes: Uint8Array = new Uint8Array(totalSize);
    let offset: number = 0;
    const chunkBuf: ArrayBuffer = new ArrayBuffer(Math.min(totalSize, LocalFileUtil.READ_CHUNK_BYTES));
    while (offset < totalSize) {
      const remain: number = totalSize - offset;
      const readLen: number = fileIo.readSync(fd, chunkBuf, {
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
  }

  static readUtf8File(filePath: string, maxBytes: number = LocalFileUtil.DEFAULT_MAX_FILE_BYTES): string {
    const file: fileIo.File = fileIo.openSync(filePath, fileIo.OpenMode.READ_ONLY);
    try {
      return LocalFileUtil.readUtf8FromFd(file.fd, maxBytes);
    } finally {
      fileIo.closeSync(file);
    }
  }

  static writeUtf8Atomically(tmpFilePath: string, targetFilePath: string, content: string): void {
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

  static unlinkIfExists(filePath: string): void {
    try {
      if (fileIo.accessSync(filePath)) {
        fileIo.unlinkSync(filePath);
      }
    } catch (_err) {
      // best-effort cleanup
    }
  }
}
