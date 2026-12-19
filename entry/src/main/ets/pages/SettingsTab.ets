import { TrackingMode, UserSettings, WidgetSnapshot } from '../model/CycleModels';
import { DateUtil } from '../domain/DateUtil';
import { WidgetPreviewCard } from '../components/WidgetPreviewCard';
import { AppColors, AppMetrics } from '../theme/AppTheme';

@Component
struct ParamStepperRow {
  @Prop title: string = '';
  @Prop subtitle: string = '';
  @Prop valueText: string = '';
  onMinus: () => void = () => {};
  onPlus: () => void = () => {};

  build() {
    Row({ space: 12 }) {
      Column({ space: 2 }) {
        Text(this.title)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor(AppColors.INK_PRIMARY)
        Text(this.subtitle)
          .fontSize(11)
          .fontColor(AppColors.INK_MUTED)
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      Row({ space: 8 }) {
        Button('-')
          .width(30)
          .height(30)
          .fontSize(16)
          .fontColor(AppColors.INK_PRIMARY)
          .backgroundColor(AppColors.BG_SOFT)
          .borderRadius(15)
          .onClick(() => {
            this.onMinus();
          })

        Text(this.valueText)
          .fontSize(13)
          .minFontSize(11)
          .maxFontSize(13)
          .maxLines(1)
          .fontWeight(FontWeight.Bold)
          .fontColor(AppColors.INK_PRIMARY)
          .width(56)
          .textAlign(TextAlign.Center)

        Button('+')
          .width(30)
          .height(30)
          .fontSize(16)
          .fontColor(AppColors.INK_PRIMARY)
          .backgroundColor(AppColors.BG_SOFT)
          .borderRadius(15)
          .onClick(() => {
            this.onPlus();
          })
      }
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .padding({ top: 10, bottom: 10 })
  }
}

/**
 * 「我的」纯净设置、离线贴心提醒、隐私锁、桌面卡片预览与离线 JSON 备份页
 */
@Component
export struct SettingsTab {
  @Prop settings: UserSettings = new UserSettings();
  @Prop widgetSnapshot: WidgetSnapshot = new WidgetSnapshot(
    '准备就绪', '记录首次经期', '纯本地离线', '#D97C7E', '#FAEAE9',
    '经期守护', '本地离线', 0, '点击记录开启预测', false, ''
  );
  @Prop biometricAvailable: boolean = false;
  @Prop periodCount: number = 0;
  @Prop logCount: number = 0;

  onUpdateSettings: (next: UserSettings) => void = (_s: UserSettings) => {};
  onRequestEnablePin: () => void = () => {};
  onRequestDisablePin: () => void = () => {};
  onExportBackup: () => void = () => {};
  onImportBackup: () => void = () => {};
  onLoadDemo: () => void = () => {};
  onRequestClearAll: () => void = () => {};

  private updateCycleParam(field: string, delta: number): void {
    const next: UserSettings = this.settings.clone();
    if (field === 'cycle') {
      next.defaultCycleLength = Math.max(20, Math.min(45, next.defaultCycleLength + delta));
    } else if (field === 'period') {
      next.defaultPeriodLength = Math.max(2, Math.min(10, next.defaultPeriodLength + delta));
    } else if (field === 'luteal') {
      next.lutealPhaseLength = Math.max(11, Math.min(16, next.lutealPhaseLength + delta));
    } else if (field === 'remind') {
      next.periodReminderDays = Math.max(0, Math.min(5, next.periodReminderDays + delta));
    } else if (field === 'lmp') {
      const base: string = DateUtil.isValidDateString(next.pregnancyLmpDate)
        ? next.pregnancyLmpDate
        : DateUtil.addDays(DateUtil.todayString(), -42);
      next.pregnancyLmpDate = DateUtil.addDays(base, delta);
    }
    this.onUpdateSettings(next);
  }

  private displayLmpShort(): string {
    if (DateUtil.isValidDateString(this.settings.pregnancyLmpDate)) {
      return DateUtil.formatShortChinese(this.settings.pregnancyLmpDate);
    }
    return '自动';
  }

  build() {
    Scroll() {
      Column({ space: AppMetrics.SECTION_GAP }) {
        Text('我的与隐私')
          .fontSize(22)
          .fontWeight(FontWeight.Bold)
          .fontColor(AppColors.INK_PRIMARY)
          .width('100%')
          .padding({ top: 6 })

        // 纯净离线宣言卡
        Column({ space: 6 }) {
          Row({ space: 8 }) {
            Text('纯离线隐私守护')
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor(AppColors.SAGE_DEEP)
            Text('零网络权限')
              .fontSize(10)
              .fontColor(AppColors.INK_ON_ACCENT)
              .backgroundColor(AppColors.SAGE)
              .padding({ left: 7, right: 7, top: 2, bottom: 2 })
              .borderRadius(AppMetrics.RADIUS_PILL)
          }
          Text(`已安全保存 ${this.periodCount} 段经期与 ${this.logCount} 条每日记录。数据库采用鸿蒙 S2 级本地加密存储，不联网、不收集、无广告。`)
            .fontSize(12)
            .fontColor(AppColors.INK_SECONDARY)
            .lineHeight(18)
        }
        .width('100%')
        .padding(16)
        .backgroundColor(AppColors.SAGE_SOFT)
        .borderRadius(AppMetrics.RADIUS_LG)
        .alignItems(HorizontalAlign.Start)

        // 周期基准参数设置
        Column({ space: 4 }) {
          Text('周期基准参数')
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(AppColors.INK_PRIMARY)
            .width('100%')
            .margin({ bottom: 4 })

          ParamStepperRow({
            title: '默认周期长度',
            subtitle: '记录不足 2 次时的初始参考值',
            valueText: `${this.settings.defaultCycleLength} 天`,
            onMinus: () => { this.updateCycleParam('cycle', -1); },
            onPlus: () => { this.updateCycleParam('cycle', 1); }
          })

          Divider().color(AppColors.DIVIDER)

          ParamStepperRow({
            title: '默认经期长度',
            subtitle: '一键标记开始时的预计持续天数',
            valueText: `${this.settings.defaultPeriodLength} 天`,
            onMinus: () => { this.updateCycleParam('period', -1); },
            onPlus: () => { this.updateCycleParam('period', 1); }
          })

          Divider().color(AppColors.DIVIDER)

          ParamStepperRow({
            title: '黄体期长度',
            subtitle: '排卵后至下次经期天数（通常 14 天）',
            valueText: `${this.settings.lutealPhaseLength} 天`,
            onMinus: () => { this.updateCycleParam('luteal', -1); },
            onPlus: () => { this.updateCycleParam('luteal', 1); }
          })

          if (this.settings.mode === TrackingMode.PREGNANCY) {
            Divider().color(AppColors.DIVIDER)

            ParamStepperRow({
              title: '好孕末次经期（LMP）',
              subtitle: '按 280 天自动换算孕周与预产期',
              valueText: this.displayLmpShort(),
              onMinus: () => { this.updateCycleParam('lmp', -1); },
              onPlus: () => { this.updateCycleParam('lmp', 1); }
            })
          }

          Divider().color(AppColors.DIVIDER)

          Row({ space: 12 }) {
            Column({ space: 2 }) {
              Text('经期模式在日历显示易孕期')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(AppColors.INK_PRIMARY)
              Text('关闭后仅在备孕模式下展示易孕期与排卵日')
                .fontSize(11)
                .fontColor(AppColors.INK_MUTED)
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            Toggle({ type: ToggleType.Switch, isOn: this.settings.showFertileInPeriodMode })
              .selectedColor(AppColors.SAGE)
              .onChange((isOn: boolean) => {
                const next: UserSettings = this.settings.clone();
                next.showFertileInPeriodMode = isOn;
                this.onUpdateSettings(next);
              })
          }
          .width('100%')
          .padding({ top: 10, bottom: 4 })
        }
        .width('100%')
        .padding(16)
        .backgroundColor(AppColors.BG_CARD)
        .borderRadius(AppMetrics.RADIUS_LG)
        .border({ width: 1, color: AppColors.BORDER_LIGHT })

        // 美柚风格：离线贴心提醒偏好
        Column({ space: 4 }) {
          Text('离线贴心提醒')
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(AppColors.INK_PRIMARY)
            .width('100%')
            .margin({ bottom: 4 })

          ParamStepperRow({
            title: '经期提前提醒',
            subtitle: '在首页顶部柔和提示提前备好用品',
            valueText: this.settings.periodReminderDays > 0 ? `提前${this.settings.periodReminderDays}天` : '已关闭',
            onMinus: () => { this.updateCycleParam('remind', -1); },
            onPlus: () => { this.updateCycleParam('remind', 1); }
          })

          Divider().color(AppColors.DIVIDER)

          Row({ space: 12 }) {
            Column({ space: 2 }) {
              Text('排卵黄金窗节点提醒')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(AppColors.INK_PRIMARY)
              Text('临近排卵日时在首页提示监测试纸与体温')
                .fontSize(11)
                .fontColor(AppColors.INK_MUTED)
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            Toggle({ type: ToggleType.Switch, isOn: this.settings.ovulationReminderEnabled })
              .selectedColor(AppColors.SAGE)
              .onChange((isOn: boolean) => {
                const next: UserSettings = this.settings.clone();
                next.ovulationReminderEnabled = isOn;
                this.onUpdateSettings(next);
              })
          }
          .width('100%')
          .padding({ top: 8, bottom: 8 })

          Divider().color(AppColors.DIVIDER)

          Row({ space: 12 }) {
            Column({ space: 2 }) {
              Text('备孕/孕早期叶酸打卡提示')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(AppColors.INK_PRIMARY)
              Text('当日未打卡时在首页柔和提醒补充叶酸')
                .fontSize(11)
                .fontColor(AppColors.INK_MUTED)
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            Toggle({ type: ToggleType.Switch, isOn: this.settings.folicReminderEnabled })
              .selectedColor(AppColors.SAGE)
              .onChange((isOn: boolean) => {
                const next: UserSettings = this.settings.clone();
                next.folicReminderEnabled = isOn;
                this.onUpdateSettings(next);
              })
          }
          .width('100%')
          .padding({ top: 8, bottom: 4 })
        }
        .width('100%')
        .padding(16)
        .backgroundColor(AppColors.BG_CARD)
        .borderRadius(AppMetrics.RADIUS_LG)
        .border({ width: 1, color: AppColors.BORDER_LIGHT })

        // 隐私锁与生物识别
        Column({ space: 8 }) {
          Text('隐私与安全')
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(AppColors.INK_PRIMARY)
            .width('100%')

          Row({ space: 12 }) {
            Column({ space: 2 }) {
              Text('应用隐私锁（4 位 PIN）')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(AppColors.INK_PRIMARY)
              Text(this.settings.privacyLockEnabled ? '已开启：回到前台需验证密码' : '保护您的私密生理与备孕记录')
                .fontSize(11)
                .fontColor(AppColors.INK_MUTED)
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            Button(this.settings.privacyLockEnabled ? '关闭锁' : '去设置')
              .height(32)
              .fontSize(12)
              .fontColor(this.settings.privacyLockEnabled ? AppColors.CORAL_DEEP : AppColors.INK_ON_ACCENT)
              .backgroundColor(this.settings.privacyLockEnabled ? AppColors.CORAL_SOFT : AppColors.CORAL)
              .borderRadius(AppMetrics.RADIUS_PILL)
              .onClick(() => {
                if (this.settings.privacyLockEnabled) {
                  this.onRequestDisablePin();
                } else {
                  this.onRequestEnablePin();
                }
              })
          }
          .width('100%')
          .padding({ top: 4, bottom: 4 })

          if (this.settings.privacyLockEnabled) {
            Divider().color(AppColors.DIVIDER)

            Row({ space: 12 }) {
              Column({ space: 2 }) {
                Text('指纹 / 面容快捷解锁')
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(AppColors.INK_PRIMARY)
                Text(this.biometricAvailable ? '调用鸿蒙原生生物识别认证' : '当前设备未录入生物识别')
                  .fontSize(11)
                  .fontColor(AppColors.INK_MUTED)
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)

              Toggle({ type: ToggleType.Switch, isOn: this.settings.biometricEnabled })
                .selectedColor(AppColors.SAGE)
                .enabled(this.biometricAvailable)
                .onChange((isOn: boolean) => {
                  const next: UserSettings = this.settings.clone();
                  next.biometricEnabled = isOn;
                  this.onUpdateSettings(next);
                })
            }
            .width('100%')
            .padding({ top: 4, bottom: 4 })
          }

          Divider().color(AppColors.DIVIDER)

          Row({ space: 12 }) {
            Column({ space: 2 }) {
              Text('桌面卡片隐私脱敏')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(AppColors.INK_PRIMARY)
              Text('将「经期/排卵」替换为「暖休期/核心节点」等含蓄文案')
                .fontSize(11)
                .fontColor(AppColors.INK_MUTED)
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            Toggle({ type: ToggleType.Switch, isOn: this.settings.widgetPrivacyMask })
              .selectedColor(AppColors.CORAL)
              .onChange((isOn: boolean) => {
                const next: UserSettings = this.settings.clone();
                next.widgetPrivacyMask = isOn;
                this.onUpdateSettings(next);
              })
          }
          .width('100%')
          .padding({ top: 4, bottom: 2 })
        }
        .width('100%')
        .padding(16)
        .backgroundColor(AppColors.BG_CARD)
        .borderRadius(AppMetrics.RADIUS_LG)
        .border({ width: 1, color: AppColors.BORDER_LIGHT })

        // 鸿蒙桌面万能卡片预览
        Column({ space: 10 }) {
          Row() {
            Text('鸿蒙桌面服务卡片预览')
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor(AppColors.INK_PRIMARY)
            Blank()
            Text(this.settings.widgetPrivacyMask ? '脱敏模式' : '标准模式')
              .fontSize(11)
              .fontColor(AppColors.INK_MUTED)
          }
          .width('100%')

          WidgetPreviewCard({ snapshot: this.widgetSnapshot })
        }
        .width('100%')
        .padding(16)
        .backgroundColor(AppColors.BG_CARD)
        .borderRadius(AppMetrics.RADIUS_LG)
        .border({ width: 1, color: AppColors.BORDER_LIGHT })

        // 离线 JSON 备份与数据管理
        Column({ space: 10 }) {
          Text('离线备份与数据管理')
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(AppColors.INK_PRIMARY)
            .width('100%')

          Row({ space: 10 }) {
            Button('导出 JSON 备份')
              .layoutWeight(1)
              .height(42)
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(AppColors.INK_ON_ACCENT)
              .backgroundColor(AppColors.SAGE)
              .borderRadius(AppMetrics.RADIUS_MD)
              .onClick(() => {
                this.onExportBackup();
              })

            Button('导入 JSON 恢复')
              .layoutWeight(1)
              .height(42)
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(AppColors.INK_PRIMARY)
              .backgroundColor(AppColors.BG_SOFT)
              .borderRadius(AppMetrics.RADIUS_MD)
              .onClick(() => {
                this.onImportBackup();
              })
          }
          .width('100%')

          Row({ space: 10 }) {
            Button('载入示例数据')
              .layoutWeight(1)
              .height(38)
              .fontSize(12)
              .fontColor(AppColors.INK_SECONDARY)
              .backgroundColor(AppColors.BG_CARD)
              .border({ width: 1, color: AppColors.BORDER_LIGHT })
              .borderRadius(AppMetrics.RADIUS_MD)
              .onClick(() => {
                this.onLoadDemo();
              })

            Button('清空全部记录')
              .layoutWeight(1)
              .height(38)
              .fontSize(12)
              .fontColor(AppColors.DANGER)
              .backgroundColor(AppColors.DANGER_SOFT)
              .borderRadius(AppMetrics.RADIUS_MD)
              .onClick(() => {
                this.onRequestClearAll();
              })
          }
          .width('100%')
        }
        .width('100%')
        .padding(16)
        .backgroundColor(AppColors.BG_CARD)
        .borderRadius(AppMetrics.RADIUS_LG)
        .border({ width: 1, color: AppColors.BORDER_LIGHT })

        Text('素月 PureMoon v1.0.0 · 专为 HarmonyOS NEXT 设计')
          .fontSize(11)
          .fontColor(AppColors.INK_MUTED)
          .width('100%')
          .textAlign(TextAlign.Center)
          .padding({ top: 4, bottom: 20 })
      }
      .padding({ left: AppMetrics.PAGE_PADDING, right: AppMetrics.PAGE_PADDING, top: 8 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppColors.BG_CANVAS)
    .scrollBar(BarState.Off)
  }
}
