import { BiometricAuthService } from '../service/BiometricAuthService';
import { ThemePalette, ThemeRegistry } from '../theme/AppTheme';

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
  @StorageProp('activeTheme') theme: ThemePalette = ThemeRegistry.defaultLight();
  @Prop mode: PinOverlayMode = PinOverlayMode.UNLOCK;
  @Prop biometricEnabled: boolean = false;

  onVerifyPin: (pin: string) => boolean = (_pin: string): boolean => false;
  onUnlocked: () => void = () => {};
  onPinConfigured: (pin: string) => void = (_pin: string) => {};
  onDisableConfirmed: () => void = () => {};
  onCancel: () => void = () => {};

  @StorageProp('topSafeAreaHeight') topSafeAreaHeight: number = 36;
  @StorageProp('bottomSafeAreaHeight') bottomSafeAreaHeight: number = 16;
  @StorageProp('leftSafeAreaWidth') leftSafeAreaWidth: number = 0;
  @StorageProp('rightSafeAreaWidth') rightSafeAreaWidth: number = 0;

  @State inputPin: string = '';
  @State firstPin: string = '';
  @State errorTip: string = '';
  @State keySize: number = 66;

  private keyGap(): number {
    return this.keySize < 60 ? 14 : 22;
  }

  private isActive: boolean = true;

  aboutToAppear(): void {
    this.isActive = true;
    if (this.mode === PinOverlayMode.UNLOCK && this.biometricEnabled) {
      this.triggerBiometric();
    }
  }

  aboutToDisappear(): void {
    this.isActive = false;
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
    if (this.mode === PinOverlayMode.DISABLE) {
      return '关闭后将不再需要密码保护';
    }
    return '请输入 4 位数字密码解锁';
  }

  private async triggerBiometric(): Promise<void> {
    const ok: boolean = await BiometricAuthService.authenticate('验证指纹或面容以解锁素月');
    if (ok && this.isActive) {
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
          this.inputPin = '';
          this.onPinConfigured(code);
        } else {
          this.errorTip = '两次输入的密码不一致，请重新设置';
          this.firstPin = '';
          this.inputPin = '';
        }
      } else if (this.mode === PinOverlayMode.DISABLE) {
        if (this.onVerifyPin(code)) {
          this.inputPin = '';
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
    this.errorTip = '';
    if (this.inputPin.length > 0) {
      this.inputPin = this.inputPin.substring(0, this.inputPin.length - 1);
    }
  }

  build() {
    Stack() {
      // 独立全屏拦截蒙层（与交互层同级，避免 HitTestMode.Block 误阻断子键盘按钮点击）
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor(this.theme.bgCanvas)
        .hitTestBehavior(HitTestMode.Block)
        .onClick(() => {
          // 吞没底层穿透点击，确保锁屏遮罩下不可误触任何底层控件
        })

      Scroll() {
        Column() {
          if (this.mode !== PinOverlayMode.UNLOCK) {
            Row() {
              Blank()
              Text('取消')
                .fontSize(15)
                .fontColor(this.theme.inkSecondary)
                .constraintSize({ minWidth: 48, minHeight: 40 })
                .textAlign(TextAlign.Center)
                .padding({ left: 16, right: 16, top: 8, bottom: 8 })
                .onClick(() => {
                  this.onCancel();
                })
            }
            .width('100%')
            .padding({ top: 8, right: 8 })
          } else {
            Blank().height(28)
          }

          Blank().layoutWeight(1)

          // 品牌私密徽标
          Column({ space: 10 }) {
            Column() {
              Text('☾')
                .fontSize(28)
                .fontColor(this.theme.coral)
                .accessibilityLevel('no')
            }
            .width(60)
            .height(60)
            .borderRadius(30)
            .backgroundColor(this.theme.coralSoft)
            .justifyContent(FlexAlign.Center)
            .alignItems(HorizontalAlign.Center)

            Text(this.getTitle())
              .fontSize(19)
              .minFontSize(15)
              .maxFontSize(19)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .fontWeight(FontWeight.Bold)
              .fontColor(this.theme.inkPrimary)
              .padding({ left: 16, right: 16 })

            Text(this.getSubtitle())
              .fontSize(13)
              .fontColor(this.errorTip.length > 0 ? this.theme.danger : this.theme.inkSecondary)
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
                .backgroundColor(slot < this.inputPin.length ? this.theme.coral : '#00000000')
                .border({
                  width: 1.5,
                  color: slot < this.inputPin.length ? this.theme.coral : this.theme.inkMuted
                })
            }, (slot: number) => `pin_slot_${slot}_${this.inputPin.length}_${this.theme.id}_${this.theme.isDark}`)
          }
          .margin({ top: 24, bottom: 28 })

          // 数字键盘（66vp 圆键，极窄分屏自动缩至 50~66vp + 显式 padding(0) 防止默认内边距挤压符号）
          Column({ space: this.keySize < 60 ? 10 : 14 }) {
            ForEach(KEY_ROWS, (row: string[], rIdx: number) => {
              Row({ space: this.keyGap() }) {
                ForEach(row, (digit: string) => {
                  Button({ type: ButtonType.Circle, stateEffect: true }) {
                    Text(digit)
                      .fontSize(23)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.theme.inkPrimary)
                  }
                  .width(this.keySize)
                  .height(this.keySize)
                  .padding(0)
                  .backgroundColor(this.theme.bgCard)
                  .border({ width: 1.2, color: this.theme.borderStrong })
                  .onClick(() => {
                    this.onDigitTap(digit);
                  })
                }, (digit: string) => `${digit}_${this.keySize}_${this.theme.id}_${this.theme.isDark}`)
              }
            }, (_row: string[], rIdx: number) => `row_${rIdx}_${this.keySize}_${this.theme.id}_${this.theme.isDark}`)

            Row({ space: this.keyGap() }) {
              if (this.mode === PinOverlayMode.UNLOCK && this.biometricEnabled) {
                Button({ type: ButtonType.Circle, stateEffect: true }) {
                  Text('面容\n指纹')
                    .fontSize(11)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.theme.sageDeep)
                    .textAlign(TextAlign.Center)
                    .lineHeight(14)
                }
                .width(this.keySize)
                .height(this.keySize)
                .padding(0)
                .backgroundColor(this.theme.sageSoft)
                .border({ width: 1, color: this.theme.sageTint })
                .accessibilityText('使用指纹或面容解锁')
                .onClick(() => {
                  this.triggerBiometric();
                })
              } else {
                Blank().width(this.keySize).height(this.keySize)
              }

              Button({ type: ButtonType.Circle, stateEffect: true }) {
                Text('0')
                  .fontSize(23)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.theme.inkPrimary)
              }
              .width(this.keySize)
              .height(this.keySize)
              .padding(0)
              .backgroundColor(this.theme.bgCard)
              .border({ width: 1.2, color: this.theme.borderStrong })
              .onClick(() => {
                this.onDigitTap('0');
              })

              Button({ type: ButtonType.Circle, stateEffect: true }) {
                Text('⌫')
                  .fontSize(22)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.theme.inkPrimary)
              }
              .width(this.keySize)
              .height(this.keySize)
              .padding(0)
              .backgroundColor(this.theme.bgSoft)
              .border({ width: 1.2, color: this.theme.borderStrong })
              .accessibilityText('删除一位密码')
              .onClick(() => {
                this.onBackspace();
              })
            }
          }
          .alignItems(HorizontalAlign.Center)

          Blank().layoutWeight(1)
        }
        .width('100%')
        .constraintSize({ minHeight: '100%' })
        .padding({
          top: this.topSafeAreaHeight,
          bottom: Math.max(16, this.bottomSafeAreaHeight),
          left: this.leftSafeAreaWidth,
          right: this.rightSafeAreaWidth
        })
        .alignItems(HorizontalAlign.Center)
        .onAreaChange((_oldVal: Area, newVal: Area) => {
          const w: number = Number(newVal.width);
          if (w > 0) {
            const availW: number = Math.max(180, w - this.leftSafeAreaWidth - this.rightSafeAreaWidth);
            const target: number = Math.round(Math.max(50, Math.min(66, Math.floor((availW - 60) / 3))));
            if (Math.abs(target - this.keySize) >= 2) {
              this.keySize = target;
            }
          }
        })
      }
      .width('100%')
      .height('100%')
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .zIndex(100)
  }
}
