import { userAuth } from '@kit.UserAuthenticationKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const LOG_DOMAIN: number = 0x1024;
const LOG_TAG: string = 'PureMoonAuth';

/**
 * 鸿蒙原生生物识别认证服务（人脸 / 指纹 / 系统锁屏密码）
 */
export class BiometricAuthService {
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

  static authenticate(title: string = '验证身份以解锁素月'): Promise<boolean> {
    return new Promise<boolean>((resolve: (value: boolean) => void) => {
      try {
        const challenge: Uint8Array = new Uint8Array([
          0x50, 0x75, 0x72, 0x65, 0x4d, 0x6f, 0x6f, 0x6e,
          (Date.now() & 0xff), ((Date.now() >> 8) & 0xff)
        ]);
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

        const authInstance: userAuth.UserAuthInstance = userAuth.getUserAuthInstance(authParam, widgetParam);
        authInstance.on('result', {
          onResult(result: userAuth.UserAuthResult): void {
            const ok: boolean = result.result === userAuth.UserAuthResultCode.SUCCESS;
            try {
              authInstance.off('result');
            } catch (_offErr) {
              // ignore cleanup errors
            }
            resolve(ok);
          }
        });
        authInstance.start();
      } catch (error) {
        const err: BusinessError = error as BusinessError;
        hilog.warn(LOG_DOMAIN, LOG_TAG, 'Biometric auth unavailable: %{public}d %{public}s', err.code, err.message);
        resolve(false);
      }
    });
  }
}
