import { BiometricAuthService } from '../service/BiometricAuthService';
import { AppColors, AppMetrics } from '../theme/AppTheme';

export enum PinOverlayMode {
  UNLOCK = 'unlock',
  SETUP = 'setup',
  DISABLE = 'disable'
}

const PIN_SLOTS: number[] = [0, 1, 2, 3];
const KEY_ROWS: string[][] = [
  ['1', '2', '3'],
  ['4', '5', '6'],
  ['7', '8', '9']
];

/**
 * 全屏隐私锁遮罩（4位 PIN 密码 + 鸿蒙原生指纹/面容解锁）
 */
@Component
export struct PrivacyLockOverlay {
  @Prop mode: PinOverlayMode = PinOverlayMode.UNLOCK;
  @Prop biometricEnabled: boolean = false;

  onVerifyPin: (pin: string) => boolean = (_pin: string): boolean => false;
  onUnlocked: () => void = () => {};
  onPinConfigured: (pin: string) => void = (_pin: string) => {};
  onDisableConfirmed: () => void = () => {};
  onCancel: () => void = () => {};

  @StorageProp('topSafeAreaHeight') topSafeAreaHeight: number = 36;
  @StorageProp('bottomSafeAreaHeight') bottomSafeAreaHeight: number = 16;

  @State inputPin: string = '';
  @State firstPin: string = '';
  @State errorTip: string = '';

  aboutToAppear(): void {
    if (this.mode === PinOverlayMode.UNLOCK && this.biometricEnabled) {
      this.triggerBiometric();
    }
  }

  private getTitle(): string {
    if (this.mode === PinOverlayMode.SETUP) {
      return this.firstPin.length === 0 ? '设置 4 位隐私锁密码' : '请再次确认密码';
    }
    if (this.mode === PinOverlayMode.DISABLE) {
      return '输入当前密码以关闭隐私锁';
    }
    return '素月已受隐私锁保护';
  }

  private getSubtitle(): string {
    if (this.errorTip.length > 0) {
      return this.errorTip;
    }
    if (this.mode === PinOverlayMode.SETUP) {
      return '密码仅加盐哈希保存在本机，不会上传云端';
    }
    return '请输入 4 位数字密码解锁';
  }

  private async triggerBiometric(): Promise<void> {
    const ok: boolean = await BiometricAuthService.authenticate('验证指纹或面容以解锁素月');
    if (ok) {
      this.onUnlocked();
    }
  }

  private onDigitTap(digit: string): void {
    if (this.inputPin.length >= 4) {
      return;
    }
    this.errorTip = '';
    this.inputPin = this.inputPin + digit;

    if (this.inputPin.length === 4) {
      const code: string = this.inputPin;
      if (this.mode === PinOverlayMode.SETUP) {
        if (this.firstPin.length === 0) {
          this.firstPin = code;
          this.inputPin = '';
        } else if (this.firstPin === code) {
          this.onPinConfigured(code);
        } else {
          this.errorTip = '两次输入的密码不一致，请重新设置';
          this.firstPin = '';
          this.inputPin = '';
        }
      } else if (this.mode === PinOverlayMode.DISABLE) {
        if (this.onVerifyPin(code)) {
          this.onDisableConfirmed();
        } else {
          this.errorTip = '密码不正确，请重试';
          this.inputPin = '';
        }
      } else {
        if (this.onVerifyPin(code)) {
          this.onUnlocked();
        } else {
          this.errorTip = '密码错误，请重新输入';
          this.inputPin = '';
        }
      }
    }
  }

  private onBackspace(): void {
    if (this.inputPin.length > 0) {
      this.inputPin = this.inputPin.substring(0, this.inputPin.length - 1);
    }
  }

  build() {
    Column() {
      if (this.mode !== PinOverlayMode.UNLOCK) {
        Row() {
          Blank()
          Text('取消')
            .fontSize(15)
            .fontColor(AppColors.INK_SECONDARY)
            .padding({ left: 16, right: 16, top: 10, bottom: 10 })
            .onClick(() => {
              this.onCancel();
            })
        }
        .width('100%')
        .padding({ top: 8, right: 8 })
      } else {
        Blank().height(28)
      }

      Blank()

      // 品牌私密徽标
      Column({ space: 10 }) {
        Column() {
          Text('☾')
            .fontSize(28)
            .fontColor(AppColors.CORAL)
        }
        .width(60)
        .height(60)
        .borderRadius(30)
        .backgroundColor(AppColors.CORAL_SOFT)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)

        Text(this.getTitle())
          .fontSize(19)
          .fontWeight(FontWeight.Bold)
          .fontColor(AppColors.INK_PRIMARY)

        Text(this.getSubtitle())
          .fontSize(13)
          .fontColor(this.errorTip.length > 0 ? AppColors.DANGER : AppColors.INK_SECONDARY)
          .textAlign(TextAlign.Center)
          .padding({ left: 24, right: 24 })
      }
      .alignItems(HorizontalAlign.Center)

      // 4 位密码圆点
      Row({ space: 18 }) {
        ForEach(PIN_SLOTS, (slot: number) => {
          Row()
            .width(14)
            .height(14)
            .borderRadius(7)
            .backgroundColor(slot < this.inputPin.length ? AppColors.CORAL : '#00000000')
            .border({
              width: 1.5,
              color: slot < this.inputPin.length ? AppColors.CORAL : AppColors.INK_MUTED
            })
        }, (slot: number) => `pin_slot_${slot}_${this.inputPin.length}`)
      }
      .margin({ top: 24, bottom: 28 })

      // 数字键盘（66vp 圆键适配小屏与常规屏，防底部溢出）
      Column({ space: 14 }) {
        ForEach(KEY_ROWS, (row: string[], rIdx: number) => {
          Row({ space: 22 }) {
            ForEach(row, (digit: string) => {
              Button(digit)
                .width(66)
                .height(66)
                .borderRadius(33)
                .fontSize(23)
                .fontWeight(FontWeight.Medium)
                .fontColor(AppColors.INK_PRIMARY)
                .backgroundColor(AppColors.BG_CARD)
                .border({ width: 1, color: AppColors.BORDER_LIGHT })
                .onClick(() => {
                  this.onDigitTap(digit);
                })
            }, (digit: string) => digit)
          }
        }, (_row: string[], rIdx: number) => `row_${rIdx}`)

        Row({ space: 22 }) {
          if (this.mode === PinOverlayMode.UNLOCK && this.biometricEnabled) {
            Button('面容/指纹')
              .width(66)
              .height(66)
              .borderRadius(33)
              .fontSize(11)
              .fontColor(AppColors.SAGE_DEEP)
              .backgroundColor(AppColors.SAGE_SOFT)
              .onClick(() => {
                this.triggerBiometric();
              })
          } else {
            Blank().width(66).height(66)
          }

          Button('0')
            .width(66)
            .height(66)
            .borderRadius(33)
            .fontSize(23)
            .fontWeight(FontWeight.Medium)
            .fontColor(AppColors.INK_PRIMARY)
            .backgroundColor(AppColors.BG_CARD)
            .border({ width: 1, color: AppColors.BORDER_LIGHT })
            .onClick(() => {
              this.onDigitTap('0');
            })

          Button('⌫')
            .width(66)
            .height(66)
            .borderRadius(33)
            .fontSize(20)
            .fontColor(AppColors.INK_SECONDARY)
            .backgroundColor(AppColors.BG_SOFT)
            .onClick(() => {
              this.onBackspace();
            })
        }
      }
      .alignItems(HorizontalAlign.Center)

      Blank()
    }
    .width('100%')
    .height('100%')
    .padding({ top: this.topSafeAreaHeight, bottom: this.bottomSafeAreaHeight })
    .backgroundColor(AppColors.BG_CANVAS)
    .alignItems(HorizontalAlign.Center)
    .zIndex(100)
    .hitTestBehavior(HitTestMode.Block)
    .onClick(() => {
      // 吞没底层穿透点击事件，确保锁屏遮罩下不可误触任何按钮
    })
  }
}
