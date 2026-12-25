import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { userAuth } from '@kit.UserAuthenticationKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const LOG_DOMAIN: number = 0x1024;
const LOG_TAG: string = 'PureMoonAuth';

/**
 * 鸿蒙原生生物识别认证服务（人脸 / 指纹 / 系统锁屏密码）
 */
export class BiometricAuthService {
  private static authInFlight: boolean = false;

  static isBiometricAvailable(): boolean {
    const types: userAuth.UserAuthType[] = [
      userAuth.UserAuthType.FACE,
      userAuth.UserAuthType.FINGERPRINT
    ];
    for (let i = 0; i < types.length; i++) {
      try {
        userAuth.getAvailableStatus(types[i], userAuth.AuthTrustLevel.ATL2);
        return true;
      } catch (_err) {
        // 继续检测下一种生物识别方式
      }
    }
    return false;
  }

  private static createChallenge(): Uint8Array {
    try {
      const rand: cryptoFramework.Random = cryptoFramework.createRandom();
      const blob: cryptoFramework.DataBlob = rand.generateRandomSync(16);
      if (blob.data.length === 16) {
        return blob.data;
      }
    } catch (_err) {
      // 预览器等异常环境回退至时间戳 + 随机混合字节
    }
    const buf: Uint8Array = new Uint8Array(16);
    const now: number = Date.now();
    for (let i = 0; i < 8; i++) {
      buf[i] = Math.floor(now / Math.pow(256, i)) & 0xff;
    }
    for (let i = 8; i < 16; i++) {
      buf[i] = Math.floor(Math.random() * 256) & 0xff;
    }
    return buf;
  }

  static authenticate(title: string = '验证身份以解锁素月'): Promise<boolean> {
    if (BiometricAuthService.authInFlight) {
      return Promise.resolve(false);
    }
    BiometricAuthService.authInFlight = true;
    return new Promise<boolean>((resolve: (value: boolean) => void) => {
      let authInstance: userAuth.UserAuthInstance | null = null;
      try {
        const challenge: Uint8Array = BiometricAuthService.createChallenge();
        const authParam: userAuth.AuthParam = {
          challenge: challenge,
          authType: [
            userAuth.UserAuthType.FACE,
            userAuth.UserAuthType.FINGERPRINT,
            userAuth.UserAuthType.PIN
          ],
          authTrustLevel: userAuth.AuthTrustLevel.ATL2
        };
        const widgetParam: userAuth.WidgetParam = {
          title: title
        };

        authInstance = userAuth.getUserAuthInstance(authParam, widgetParam);
        const instance: userAuth.UserAuthInstance = authInstance;
        instance.on('result', {
          onResult(result: userAuth.UserAuthResult): void {
            const ok: boolean = result.result === userAuth.UserAuthResultCode.SUCCESS;
            try {
              instance.off('result');
            } catch (_offErr) {
              // ignore cleanup errors
            }
            BiometricAuthService.authInFlight = false;
            resolve(ok);
          }
        });
        instance.start();
      } catch (error) {
        if (authInstance !== null) {
          try {
            authInstance.off('result');
          } catch (_offErr) {
            // ignore cleanup errors
          }
        }
        const err: BusinessError = error as BusinessError;
        const msg: string = err.message !== undefined ? err.message : 'unavailable';
        hilog.warn(LOG_DOMAIN, LOG_TAG, 'Biometric auth unavailable: %{public}d %{public}s', err.code ?? -1, msg);
        BiometricAuthService.authInFlight = false;
        resolve(false);
      }
    });
  }
}
