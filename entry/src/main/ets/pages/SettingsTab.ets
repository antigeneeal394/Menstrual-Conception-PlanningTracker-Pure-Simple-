import {
  ColorSchemeMode,
  ThemePaletteId,
  TrackingMode,
  UserSettings,
  WidgetSnapshot
} from '../model/CycleModels';
import { DateUtil } from '../domain/DateUtil';
import { CURRENT_DB_SCHEMA_VERSION } from '../domain/SchemaMigrationPlan';
import { WidgetPreviewCard } from '../components/WidgetPreviewCard';
import {
  AppMetrics,
  THEME_SWATCHES,
  ThemePalette,
  ThemeRegistry,
  ThemeSwatchMeta
} from '../theme/AppTheme';

interface ColorSchemeOption {
  value: ColorSchemeMode;
  label: string;
}

const COLOR_SCHEME_OPTIONS: ColorSchemeOption[] = [
  { value: ColorSchemeMode.SYSTEM, label: '跟随系统' },
  { value: ColorSchemeMode.LIGHT, label: '浅色' },
  { value: ColorSchemeMode.DARK, label: '深色' }
];

@Component
struct ParamStepperRow {
  @StorageProp('activeTheme') theme: ThemePalette = ThemeRegistry.defaultLight();
  @Prop title: string = '';
  @Prop subtitle: string = '';
  @Prop valueText: string = '';
  onMinus: () => void = () => {};
  onPlus: () => void = () => {};

  build() {
    Row({ space: 8 }) {
      Column({ space: 2 }) {
        Text(this.title)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.theme.inkPrimary)
        Text(this.subtitle)
          .fontSize(11)
          .fontColor(this.theme.inkMuted)
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      // 显式 padding(0) + 子 Text 居中 + 高对比描边，彻底避免鸿蒙 Button 默认内边距裁切符号
      Row({ space: 6 }) {
        Button({ type: ButtonType.Circle, stateEffect: true }) {
          Text('−')
            .fontSize(19)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.theme.inkPrimary)
        }
        .width(40)
        .height(40)
        .padding(0)
        .backgroundColor(this.theme.bgSoft)
        .border({ width: 1.2, color: this.theme.borderStrong })
        .accessibilityText(`减少${this.title}`)
        .onClick(() => {
          this.onMinus();
        })

        Text(this.valueText)
          .fontSize(13)
          .minFontSize(10)
          .maxFontSize(13)
          .maxLines(1)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.theme.inkPrimary)
          .constraintSize({ minWidth: 50, maxWidth: 64 })
          .padding({ left: 2, right: 2 })
          .textAlign(TextAlign.Center)

        Button({ type: ButtonType.Circle, stateEffect: true }) {
          Text('+')
            .fontSize(19)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.theme.inkPrimary)
        }
        .width(40)
        .height(40)
        .padding(0)
        .backgroundColor(this.theme.bgSoft)
        .border({ width: 1.2, color: this.theme.borderStrong })
        .accessibilityText(`增加${this.title}`)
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
 * 「我的」外观配色与深浅模式、纯净设置、离线贴心提醒、隐私锁、桌面卡片预览与离线 JSON 备份页
 */
@Component
export struct SettingsTab {
  @StorageProp('activeTheme') theme: ThemePalette = ThemeRegistry.defaultLight();
  @Prop settings: UserSettings = new UserSettings();
  @Prop widgetSnapshot: WidgetSnapshot = new WidgetSnapshot(
    '准备就绪', '记录首次经期', '纯本地离线', '#C47072', '#FAEAE9',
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
  onRequestClearAll: () => void = () => {};
  onOpenPrivacyStatement: () => void = () => {};
  onOpenDoctorReport: () => void = () => {};

  private updateCycleParam(field: string, delta: number): void {
    const next: UserSettings = this.settings.clone();
    if (field === 'cycle') {
      next.defaultCycleLength = Math.max(20, Math.min(60, next.defaultCycleLength + delta));
    } else if (field === 'period') {
      next.defaultPeriodLength = Math.max(2, Math.min(10, next.defaultPeriodLength + delta));
    } else if (field === 'luteal') {
      next.lutealPhaseLength = Math.max(11, Math.min(16, next.lutealPhaseLength + delta));
    } else if (field === 'remind') {
      next.periodReminderDays = Math.max(0, Math.min(5, next.periodReminderDays + delta));
    } else if (field === 'lmp') {
      const today: string = DateUtil.todayString();
      const minLmp: string = DateUtil.addDays(today, -294);
      const base: string = DateUtil.isValidDateString(next.pregnancyLmpDate)
        ? next.pregnancyLmpDate
        : DateUtil.addDays(today, -42);
      let candidate: string = DateUtil.addDays(base, delta);
      if (DateUtil.compareDates(candidate, today) > 0) {
        candidate = today;
      } else if (DateUtil.compareDates(candidate, minLmp) < 0) {
        candidate = minLmp;
      }
      next.pregnancyLmpDate = candidate;
    }
    this.onUpdateSettings(next);
  }

  private selectPalette(id: ThemePaletteId): void {
    if (this.settings.themePalette === id) {
      return;
    }
    const next: UserSettings = this.settings.clone();
    next.themePalette = id;
    this.onUpdateSettings(next);
  }

  private selectColorScheme(mode: ColorSchemeMode): void {
    if (this.settings.colorSchemeMode === mode) {
      return;
    }
    const next: UserSettings = this.settings.clone();
    next.colorSchemeMode = mode;
    this.onUpdateSettings(next);
  }

  private displayLmpShort(): string {
    if (DateUtil.isValidDateString(this.settings.pregnancyLmpDate)) {
      return DateUtil.formatShortChinese(this.settings.pregnancyLmpDate);
    }
    return '自动';
  }

  private appearanceModeDesc(): string {
    if (this.settings.colorSchemeMode === ColorSchemeMode.SYSTEM) {
      return this.theme.isDark
        ? '已跟随鸿蒙系统色调 · 当前为深色外观'
        : '已跟随鸿蒙系统色调 · 当前为浅色外观';
    }
    return this.settings.colorSchemeMode === ColorSchemeMode.DARK
      ? '已固定为护眼深色外观'
      : '已固定为柔和浅色外观';
  }

  build() {
    Scroll() {
      Column({ space: AppMetrics.SECTION_GAP }) {
        Text('我的与隐私')
          .fontSize(22)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.theme.inkPrimary)
          .width('100%')
          .padding({ top: 6 })

        // 纯净离线宣言卡
        Column({ space: 6 }) {
          Row({ space: 8 }) {
            Text('纯离线隐私守护')
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.theme.sageDeep)
              .maxLines(1)
              .flexShrink(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            Text('零网络权限')
              .fontSize(10)
              .fontColor(this.theme.inkOnAccent)
              .backgroundColor(this.theme.sage)
              .padding({ left: 7, right: 7, top: 2, bottom: 2 })
              .borderRadius(AppMetrics.RADIUS_PILL)
              .flexShrink(0)
          }
          .width('100%')
          Text(`已安全保存 ${this.periodCount} 段经期与 ${this.logCount} 条每日记录。数据库采用鸿蒙 S2 级本地加密存储，不联网、不收集、无广告。`)
            .fontSize(12)
            .fontColor(this.theme.inkSecondary)
            .lineHeight(18)
        }
        .width('100%')
        .padding(16)
        .backgroundColor(this.theme.sageSoft)
        .borderRadius(AppMetrics.RADIUS_LG)
        .alignItems(HorizontalAlign.Start)

        // 外观与主题配色卡（跟随鸿蒙系统深浅色调 + 5 套莫兰迪色板）
        Column({ space: 12 }) {
          Row({ space: 8 }) {
            Column({ space: 2 }) {
              Text('外观与主题配色')
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.theme.inkPrimary)
              Text(this.appearanceModeDesc())
                .fontSize(11)
                .fontColor(this.theme.inkMuted)
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            Text(this.theme.name)
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.theme.coralDeep)
              .backgroundColor(this.theme.coralSoft)
              .padding({ left: 8, right: 8, top: 3, bottom: 3 })
              .borderRadius(AppMetrics.RADIUS_PILL)
          }
          .width('100%')

          // 深浅色切换分段条
          Row({ space: 4 }) {
            ForEach(COLOR_SCHEME_OPTIONS, (opt: ColorSchemeOption) => {
              Text(opt.label)
                .layoutWeight(1)
                .height(40)
                .textAlign(TextAlign.Center)
                .fontSize(12)
                .minFontSize(10)
                .maxFontSize(12)
                .maxLines(1)
                .fontWeight(this.settings.colorSchemeMode === opt.value ? FontWeight.Bold : FontWeight.Normal)
                .fontColor(this.settings.colorSchemeMode === opt.value ? this.theme.inkOnAccent : this.theme.inkSecondary)
                .backgroundColor(this.settings.colorSchemeMode === opt.value ? this.theme.coral : '#00000000')
                .borderRadius(AppMetrics.RADIUS_PILL)
                .onClick(() => {
                  this.selectColorScheme(opt.value);
                })
            }, (opt: ColorSchemeOption) => `scheme_${opt.value}_${this.settings.colorSchemeMode === opt.value}_${this.theme.id}_${this.theme.isDark}`)
          }
          .width('100%')
          .padding(3)
          .backgroundColor(this.theme.bgSoft)
          .borderRadius(AppMetrics.RADIUS_PILL)

          // 5 套精选配色选择（对称 2 列紧凑卡片：上行双色点+完整名称、下行完整副标题，360vp 窄屏零截断）
          Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
            ForEach(THEME_SWATCHES, (swatch: ThemeSwatchMeta) => {
              Column({ space: 4 }) {
                Row({ space: 6 }) {
                  Row({ space: 3 }) {
                    Row()
                      .width(10)
                      .height(10)
                      .borderRadius(5)
                      .backgroundColor(swatch.primaryHex)
                    Row()
                      .width(8)
                      .height(8)
                      .borderRadius(4)
                      .backgroundColor(swatch.secondaryHex)
                  }

                  Text(swatch.name)
                    .layoutWeight(1)
                    .fontSize(12)
                    .minFontSize(10)
                    .maxFontSize(12)
                    .fontWeight(this.settings.themePalette === swatch.id ? FontWeight.Bold : FontWeight.Medium)
                    .fontColor(this.settings.themePalette === swatch.id ? this.theme.coralDeep : this.theme.inkPrimary)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                .width('100%')

                Text(swatch.tagline)
                  .width('100%')
                  .fontSize(10)
                  .fontColor(this.theme.inkSecondary)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .width('48.5%')
              .alignItems(HorizontalAlign.Start)
              .padding({ left: 10, right: 10, top: 9, bottom: 9 })
              .margin({ bottom: 8 })
              .backgroundColor(this.settings.themePalette === swatch.id ? this.theme.coralSoft : this.theme.bgSoft)
              .borderRadius(AppMetrics.RADIUS_MD)
              .border({
                width: this.settings.themePalette === swatch.id ? 1.5 : 1,
                color: this.settings.themePalette === swatch.id ? this.theme.coral : this.theme.borderLight
              })
              .onClick(() => {
                this.selectPalette(swatch.id);
              })
            }, (swatch: ThemeSwatchMeta) => `swatch_${swatch.id}_${this.settings.themePalette === swatch.id}_${this.theme.id}_${this.theme.isDark}`)
          }
          .width('100%')
        }
        .width('100%')
        .padding(16)
        .backgroundColor(this.theme.bgCard)
        .borderRadius(AppMetrics.RADIUS_LG)
        .border({ width: 1, color: this.theme.borderLight })

        // 周期基准参数设置
        Column({ space: 4 }) {
          Text('周期基准参数')
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.theme.inkPrimary)
            .width('100%')
            .margin({ bottom: 4 })

          ParamStepperRow({
            title: '默认周期长度',
            subtitle: '记录不足 2 次时的初始参考值',
            valueText: `${this.settings.defaultCycleLength} 天`,
            onMinus: () => { this.updateCycleParam('cycle', -1); },
            onPlus: () => { this.updateCycleParam('cycle', 1); }
          })

          Divider().color(this.theme.divider)

          ParamStepperRow({
            title: '默认经期长度',
            subtitle: '一键标记开始时的预计持续天数',
            valueText: `${this.settings.defaultPeriodLength} 天`,
            onMinus: () => { this.updateCycleParam('period', -1); },
            onPlus: () => { this.updateCycleParam('period', 1); }
          })

          Divider().color(this.theme.divider)

          ParamStepperRow({
            title: '黄体期长度',
            subtitle: '排卵后至下次经期天数（通常 14 天）',
            valueText: `${this.settings.lutealPhaseLength} 天`,
            onMinus: () => { this.updateCycleParam('luteal', -1); },
            onPlus: () => { this.updateCycleParam('luteal', 1); }
          })

          if (this.settings.mode === TrackingMode.PREGNANCY) {
            Divider().color(this.theme.divider)

            ParamStepperRow({
              title: '好孕末次经期（LMP）',
              subtitle: '按 280 天自动换算孕周与预产期',
              valueText: this.displayLmpShort(),
              onMinus: () => { this.updateCycleParam('lmp', -1); },
              onPlus: () => { this.updateCycleParam('lmp', 1); }
            })
          }

          Divider().color(this.theme.divider)

          Row({ space: 12 }) {
            Column({ space: 2 }) {
              Text('经期模式在日历显示易孕期')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.theme.inkPrimary)
              Text('关闭后仅在备孕模式下展示易孕期与排卵日')
                .fontSize(11)
                .fontColor(this.theme.inkMuted)
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            Toggle({ type: ToggleType.Switch, isOn: this.settings.showFertileInPeriodMode })
              .selectedColor(this.theme.sage)
              .onChange((isOn: boolean) => {
                if (isOn === this.settings.showFertileInPeriodMode) {
                  return;
                }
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
        .backgroundColor(this.theme.bgCard)
        .borderRadius(AppMetrics.RADIUS_LG)
        .border({ width: 1, color: this.theme.borderLight })

        // 美柚风格：离线贴心提醒偏好
        Column({ space: 4 }) {
          Text('离线贴心提醒')
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.theme.inkPrimary)
            .width('100%')
            .margin({ bottom: 4 })

          ParamStepperRow({
            title: '经期提前提醒',
            subtitle: '在首页顶部柔和提示提前备好用品',
            valueText: this.settings.periodReminderDays > 0 ? `提前${this.settings.periodReminderDays}天` : '已关闭',
            onMinus: () => { this.updateCycleParam('remind', -1); },
            onPlus: () => { this.updateCycleParam('remind', 1); }
          })

          Divider().color(this.theme.divider)

          Row({ space: 12 }) {
            Column({ space: 2 }) {
              Text('排卵黄金窗节点提醒')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.theme.inkPrimary)
              Text('临近排卵日时在首页提示监测试纸与体温')
                .fontSize(11)
                .fontColor(this.theme.inkMuted)
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            Toggle({ type: ToggleType.Switch, isOn: this.settings.ovulationReminderEnabled })
              .selectedColor(this.theme.sage)
              .onChange((isOn: boolean) => {
                if (isOn === this.settings.ovulationReminderEnabled) {
                  return;
                }
                const next: UserSettings = this.settings.clone();
                next.ovulationReminderEnabled = isOn;
                this.onUpdateSettings(next);
              })
          }
          .width('100%')
          .padding({ top: 8, bottom: 8 })

          Divider().color(this.theme.divider)

          Row({ space: 12 }) {
            Column({ space: 2 }) {
              Text('备孕/孕早期叶酸打卡提示')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.theme.inkPrimary)
              Text('当日未打卡时在首页柔和提醒补充叶酸')
                .fontSize(11)
                .fontColor(this.theme.inkMuted)
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            Toggle({ type: ToggleType.Switch, isOn: this.settings.folicReminderEnabled })
              .selectedColor(this.theme.sage)
              .onChange((isOn: boolean) => {
                if (isOn === this.settings.folicReminderEnabled) {
                  return;
                }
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
        .backgroundColor(this.theme.bgCard)
        .borderRadius(AppMetrics.RADIUS_LG)
        .border({ width: 1, color: this.theme.borderLight })

        // 隐私锁与生物识别
        Column({ space: 8 }) {
          Text('隐私与安全')
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.theme.inkPrimary)
            .width('100%')

          Row({ space: 12 }) {
            Column({ space: 2 }) {
              Text('应用隐私锁（4 位 PIN）')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.theme.inkPrimary)
              Text(this.settings.privacyLockEnabled ? '已开启：回到前台需验证密码' : '保护您的私密生理与备孕记录')
                .fontSize(11)
                .fontColor(this.theme.inkMuted)
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            Button(this.settings.privacyLockEnabled ? '关闭锁' : '去设置')
              .height(40)
              .padding({ left: 14, right: 14 })
              .fontSize(12)
              .minFontSize(10)
              .maxFontSize(12)
              .maxLines(1)
              .fontColor(this.settings.privacyLockEnabled ? this.theme.coralDeep : this.theme.inkOnAccent)
              .backgroundColor(this.settings.privacyLockEnabled ? this.theme.coralSoft : this.theme.coral)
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
            Divider().color(this.theme.divider)

            Row({ space: 12 }) {
              Column({ space: 2 }) {
                Text('指纹 / 面容快捷解锁')
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.theme.inkPrimary)
                Text(this.biometricAvailable ? '调用鸿蒙原生生物识别认证' : '当前设备未录入生物识别')
                  .fontSize(11)
                  .fontColor(this.theme.inkMuted)
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)

              Toggle({ type: ToggleType.Switch, isOn: this.settings.biometricEnabled })
                .selectedColor(this.theme.sage)
                .enabled(this.biometricAvailable || this.settings.biometricEnabled)
                .onChange((isOn: boolean) => {
                  if (isOn === this.settings.biometricEnabled) {
                    return;
                  }
                  const next: UserSettings = this.settings.clone();
                  next.biometricEnabled = isOn;
                  this.onUpdateSettings(next);
                })
            }
            .width('100%')
            .padding({ top: 4, bottom: 4 })
          }

          Divider().color(this.theme.divider)

          Row({ space: 12 }) {
            Column({ space: 2 }) {
              Text('桌面卡片隐私脱敏')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.theme.inkPrimary)
              Text('将「经期/排卵」替换为「暖休期/核心节点」等含蓄文案')
                .fontSize(11)
                .fontColor(this.theme.inkMuted)
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            Toggle({ type: ToggleType.Switch, isOn: this.settings.widgetPrivacyMask })
              .selectedColor(this.theme.coral)
              .onChange((isOn: boolean) => {
                if (isOn === this.settings.widgetPrivacyMask) {
                  return;
                }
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
        .backgroundColor(this.theme.bgCard)
        .borderRadius(AppMetrics.RADIUS_LG)
        .border({ width: 1, color: this.theme.borderLight })

        // 鸿蒙桌面万能卡片预览
        Column({ space: 10 }) {
          Row({ space: 8 }) {
            Text('鸿蒙桌面服务卡片预览')
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.theme.inkPrimary)
              .layoutWeight(1)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            Text(this.settings.widgetPrivacyMask ? '脱敏模式' : '标准模式')
              .fontSize(11)
              .fontColor(this.theme.inkMuted)
              .maxLines(1)
          }
          .width('100%')

          WidgetPreviewCard({ snapshot: this.widgetSnapshot })
        }
        .width('100%')
        .padding(16)
        .backgroundColor(this.theme.bgCard)
        .borderRadius(AppMetrics.RADIUS_LG)
        .border({ width: 1, color: this.theme.borderLight })

        // 离线 JSON 备份、系统整机云备份与手机克隆
        Column({ space: 10 }) {
          Row({ space: 8 }) {
            Text('备份与换机迁移')
              .fontSize(15)
              .minFontSize(12)
              .maxFontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.theme.inkPrimary)
              .layoutWeight(1)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })

            Text('手机克隆 · 系统云备份')
              .fontSize(10)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.theme.sageDeep)
              .backgroundColor(this.theme.sageSoft)
              .padding({ left: 8, right: 8, top: 3, bottom: 3 })
              .borderRadius(AppMetrics.RADIUS_PILL)
              .maxLines(1)
          }
          .width('100%')

          Column({ space: 4 }) {
            Row({ space: 6 }) {
              Text('●')
                .fontSize(9)
                .fontColor(this.theme.sage)
                .padding({ top: 3 })
              Text('已接入鸿蒙原生 BackupExtensionAbility')
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.theme.inkPrimary)
                .layoutWeight(1)
            }
            .width('100%')
            .alignItems(VerticalAlign.Top)
            Text('使用华为「手机克隆」或「系统整机云备份」换机时，会自动将 S2 硬件加密库安全转为可移植快照并在新机重新加密恢复（自动剥离旧机 PIN 锁，应用仍零网络权限）。')
              .fontSize(11)
              .fontColor(this.theme.inkSecondary)
              .lineHeight(17)
            Text(`版本覆盖更新保护：固定 S2 库名与版本号事务增量迁移（Schema v${CURRENT_DB_SCHEMA_VERSION}），升级前自动快照并支持异常自愈，更新不丢记录。`)
              .fontSize(11)
              .fontColor(this.theme.sageDeep)
              .lineHeight(17)
              .padding({ top: 2 })
          }
          .width('100%')
          .padding(12)
          .backgroundColor(this.theme.bgSoft)
          .borderRadius(AppMetrics.RADIUS_MD)
          .border({ width: 1, color: this.theme.borderLight })
          .alignItems(HorizontalAlign.Start)

          Row({ space: 10 }) {
            Button('导出 JSON 备份')
              .layoutWeight(1)
              .height(42)
              .padding({ left: 8, right: 8 })
              .fontSize(13)
              .minFontSize(11)
              .maxFontSize(13)
              .maxLines(1)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.theme.inkOnAccent)
              .backgroundColor(this.theme.sage)
              .borderRadius(AppMetrics.RADIUS_MD)
              .onClick(() => {
                this.onExportBackup();
              })

            Button('导入 JSON 恢复')
              .layoutWeight(1)
              .height(42)
              .padding({ left: 8, right: 8 })
              .fontSize(13)
              .minFontSize(11)
              .maxFontSize(13)
              .maxLines(1)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.theme.inkPrimary)
              .backgroundColor(this.theme.bgSoft)
              .border({ width: 1, color: this.theme.borderLight })
              .borderRadius(AppMetrics.RADIUS_MD)
              .onClick(() => {
                this.onImportBackup();
              })
          }
          .width('100%')

          Button('就诊摘要报告 / 导出 CSV 表格')
            .width('100%')
            .height(40)
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.theme.coralDeep)
            .backgroundColor(this.theme.coralSoft)
            .border({ width: 1, color: this.theme.coral })
            .borderRadius(AppMetrics.RADIUS_MD)
            .onClick(() => {
              this.onOpenDoctorReport();
            })

          Button('清空全部记录')
            .width('100%')
            .height(40)
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.theme.danger)
            .backgroundColor(this.theme.dangerSoft)
            .borderRadius(AppMetrics.RADIUS_MD)
            .onClick(() => {
              this.onRequestClearAll();
            })
        }
        .width('100%')
        .padding(16)
        .backgroundColor(this.theme.bgCard)
        .borderRadius(AppMetrics.RADIUS_LG)
        .border({ width: 1, color: this.theme.borderLight })

        // 隐私合规声明与权限说明入口（华为应用市场合规透明展示）
        Row({ space: 10 }) {
          Column({ space: 2 }) {
            Text('隐私声明与权限说明')
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.theme.inkPrimary)
            Text('查看纯离线加密存储承诺、权限用途与健康参考须知')
              .fontSize(11)
              .fontColor(this.theme.inkMuted)
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          Text('查看 ›')
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.theme.sageDeep)
            .padding({ left: 8, right: 2, top: 6, bottom: 6 })
        }
        .width('100%')
        .constraintSize({ minHeight: 52 })
        .padding({ left: 16, right: 16, top: 12, bottom: 12 })
        .backgroundColor(this.theme.bgCard)
        .borderRadius(AppMetrics.RADIUS_LG)
        .border({ width: 1, color: this.theme.borderLight })
        .alignItems(VerticalAlign.Center)
        .onClick(() => {
          this.onOpenPrivacyStatement();
        })

        Column({ space: 4 }) {
          Text('周期预测与受孕几率估算基于本机记录，仅供参考，不作为避孕或医疗诊断依据')
            .fontSize(11)
            .fontColor(this.theme.inkMuted)
            .textAlign(TextAlign.Center)
            .lineHeight(16)
          Text('素月 PureMoon v1.0.0 · 专为 HarmonyOS NEXT 设计')
            .fontSize(11)
            .minFontSize(9)
            .maxFontSize(11)
            .maxLines(1)
            .fontColor(this.theme.inkMuted)
            .textAlign(TextAlign.Center)
        }
        .width('100%')
        .padding({ left: 8, right: 8, top: 4, bottom: 20 })
        .alignItems(HorizontalAlign.Center)
      }
      .width('100%')
      .constraintSize({ maxWidth: 600 })
      .padding({ left: AppMetrics.PAGE_PADDING, right: AppMetrics.PAGE_PADDING, top: 8 })
    }
    .width('100%')
    .height('100%')
    .align(Alignment.Top)
    .backgroundColor(this.theme.bgCanvas)
    .scrollBar(BarState.Off)
  }
}
