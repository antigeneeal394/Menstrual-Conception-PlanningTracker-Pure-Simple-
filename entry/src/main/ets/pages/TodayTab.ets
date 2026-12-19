import {
  CyclePhase,
  CycleSummary,
  DailyLog,
  IntimacyType,
  LhTestResult,
  TrackingMode,
  UserSettings
} from '../model/CycleModels';
import { DateUtil } from '../domain/DateUtil';
import { CycleRingCard } from '../components/CycleRingCard';
import { AppColors, AppMetrics } from '../theme/AppTheme';

interface QuickChoiceItem {
  level: number;
  label: string;
}

const INLINE_FLOW_ITEMS: QuickChoiceItem[] = [
  { level: 1, label: '点滴' },
  { level: 2, label: '偏少' },
  { level: 3, label: '适中' },
  { level: 4, label: '偏多' }
];

const INLINE_PAIN_ITEMS: QuickChoiceItem[] = [
  { level: 0, label: '无痛' },
  { level: 1, label: '轻微' },
  { level: 2, label: '中度' },
  { level: 3, label: '明显' }
];

const WATER_SLOTS: number[] = [1, 2, 3, 4, 5, 6, 7, 8];

@Component
struct QuickMetricCard {
  @Prop title: string = '';
  @Prop value: string = '';
  @Prop accentHex: string = AppColors.STONE;
  @Prop hasValue: boolean = false;
  onCardTap: () => void = () => {};

  build() {
    Column({ space: 6 }) {
      Row() {
        Row()
          .width(8)
          .height(8)
          .borderRadius(4)
          .backgroundColor(this.accentHex)
        Text(this.title)
          .fontSize(12)
          .fontColor(AppColors.INK_SECONDARY)
          .margin({ left: 6 })
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .alignItems(VerticalAlign.Center)

      Text(this.value)
        .fontSize(15)
        .fontWeight(this.hasValue ? FontWeight.Bold : FontWeight.Medium)
        .fontColor(this.hasValue ? AppColors.INK_PRIMARY : AppColors.INK_MUTED)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .layoutWeight(1)
    .padding(14)
    .backgroundColor(AppColors.BG_CARD)
    .borderRadius(AppMetrics.RADIUS_MD)
    .border({ width: 1, color: this.hasValue ? this.accentHex : AppColors.BORDER_LIGHT })
    .alignItems(HorizontalAlign.Start)
    .onClick(() => {
      this.onCardTap();
    })
  }
}

/**
 * 首页「今日」标签页
 */
@Component
export struct TodayTab {
  @Prop summary: CycleSummary = new CycleSummary('');
  @Prop todayLog: DailyLog = new DailyLog('');
  @Prop settings: UserSettings = new UserSettings();

  onSwitchMode: (mode: TrackingMode) => void = (_mode: TrackingMode) => {};
  onPeriodAction: () => void = () => {};
  onOpenTodaySheet: () => void = () => {};
  onLoadDemo: () => void = () => {};
  onAdjustWater: (delta: number) => void = (_delta: number) => {};
  onToggleFolic: () => void = () => {};
  onQuickFlowPain: (flowLevel: number, painLevel: number) => void = (_f: number, _p: number) => {};

  private lhLabel(lh: LhTestResult): string {
    switch (lh) {
      case LhTestResult.NEGATIVE:
        return '阴性';
      case LhTestResult.WEAK:
        return '弱阳';
      case LhTestResult.POSITIVE:
        return '阳性';
      case LhTestResult.PEAK:
        return '强阳 · 黄金窗';
      default:
        return '点击记录';
    }
  }

  private intimacyLabel(intimacy: IntimacyType): string {
    if (intimacy === IntimacyType.UNPROTECTED) {
      return '无措施 · 备孕';
    }
    if (intimacy === IntimacyType.PROTECTED) {
      return '有防护';
    }
    return '点击记录';
  }

  private bodyStatusLabel(): string {
    const parts: string[] = [];
    if (this.todayLog.flowLevel > 0) {
      const flows: string[] = ['', '点滴', '偏少', '适中', '偏多'];
      parts.push(`经量${flows[this.todayLog.flowLevel]}`);
    }
    if (this.todayLog.symptoms.length > 0) {
      parts.push(`${this.todayLog.symptoms.length}项体感`);
    }
    if (this.todayLog.note.length > 0) {
      parts.push('有备注');
    }
    return parts.length > 0 ? parts.join(' · ') : '流量 / 症状 / 备注';
  }

  build() {
    Scroll() {
      Column({ space: AppMetrics.SECTION_GAP }) {
        // 顶部日期 + 经期 / 备孕 / 好孕三态切换胶囊
        Row({ space: 8 }) {
          Column({ space: 2 }) {
            Text('素月')
              .fontSize(22)
              .fontWeight(FontWeight.Bold)
              .fontColor(AppColors.INK_PRIMARY)
            Text(DateUtil.formatShortChinese(this.summary.today) + ' · ' + DateUtil.weekdayLabel(this.summary.today))
              .fontSize(12)
              .fontColor(AppColors.INK_SECONDARY)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          Row({ space: 2 }) {
            Text('经期')
              .fontSize(12)
              .fontWeight(this.settings.mode === TrackingMode.PERIOD ? FontWeight.Bold : FontWeight.Normal)
              .fontColor(this.settings.mode === TrackingMode.PERIOD ? AppColors.INK_ON_ACCENT : AppColors.INK_SECONDARY)
              .backgroundColor(this.settings.mode === TrackingMode.PERIOD ? AppColors.CORAL : '#00000000')
              .padding({ left: 10, right: 10, top: 6, bottom: 6 })
              .borderRadius(AppMetrics.RADIUS_PILL)
              .onClick(() => {
                this.onSwitchMode(TrackingMode.PERIOD);
              })

            Text('备孕')
              .fontSize(12)
              .fontWeight(this.settings.mode === TrackingMode.CONCEPTION ? FontWeight.Bold : FontWeight.Normal)
              .fontColor(this.settings.mode === TrackingMode.CONCEPTION ? AppColors.INK_ON_ACCENT : AppColors.INK_SECONDARY)
              .backgroundColor(this.settings.mode === TrackingMode.CONCEPTION ? AppColors.SAGE : '#00000000')
              .padding({ left: 10, right: 10, top: 6, bottom: 6 })
              .borderRadius(AppMetrics.RADIUS_PILL)
              .onClick(() => {
                this.onSwitchMode(TrackingMode.CONCEPTION);
              })

            Text('好孕')
              .fontSize(12)
              .fontWeight(this.settings.mode === TrackingMode.PREGNANCY ? FontWeight.Bold : FontWeight.Normal)
              .fontColor(this.settings.mode === TrackingMode.PREGNANCY ? AppColors.INK_ON_ACCENT : AppColors.INK_SECONDARY)
              .backgroundColor(this.settings.mode === TrackingMode.PREGNANCY ? AppColors.AMBER : '#00000000')
              .padding({ left: 10, right: 10, top: 6, bottom: 6 })
              .borderRadius(AppMetrics.RADIUS_PILL)
              .onClick(() => {
                this.onSwitchMode(TrackingMode.PREGNANCY);
              })
          }
          .padding(3)
          .backgroundColor(AppColors.BG_SOFT)
          .borderRadius(AppMetrics.RADIUS_PILL)
        }
        .width('100%')
        .padding({ top: 6 })

        // 离线贴心提醒横幅（经期提前提醒 / 排卵黄金窗 / 叶酸打卡 / 产检节点）
        if (this.summary.reminderBannerText.length > 0) {
          Row({ space: 8 }) {
            Text('提醒')
              .fontSize(10)
              .fontWeight(FontWeight.Bold)
              .fontColor(AppColors.INK_ON_ACCENT)
              .backgroundColor(this.summary.accentHex)
              .padding({ left: 7, right: 7, top: 2, bottom: 2 })
              .borderRadius(AppMetrics.RADIUS_PILL)
            Text(this.summary.reminderBannerText)
              .fontSize(12)
              .fontColor(AppColors.INK_PRIMARY)
              .layoutWeight(1)
              .lineHeight(17)
          }
          .width('100%')
          .padding({ left: 12, right: 12, top: 10, bottom: 10 })
          .backgroundColor(AppColors.AMBER_SOFT)
          .borderRadius(AppMetrics.RADIUS_MD)
          .alignItems(VerticalAlign.Center)
        }

        // 主圆环卡片
        CycleRingCard({
          summary: this.summary,
          mode: this.settings.mode,
          lutealLength: this.settings.lutealPhaseLength,
          onPeriodAction: this.onPeriodAction,
          onQuickLog: this.onOpenTodaySheet,
          onLoadDemo: this.onLoadDemo
        })

        // 经期中一键快捷经量/痛经记录条（免弹窗直达）
        if (this.summary.isInPeriod && this.settings.mode !== TrackingMode.PREGNANCY) {
          Column({ space: 10 }) {
            Row() {
              Text('经期快捷记录')
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontColor(AppColors.CORAL_DEEP)
              Blank()
              Text('轻点即存')
                .fontSize(11)
                .fontColor(AppColors.INK_MUTED)
            }
            .width('100%')

            Row({ space: 6 }) {
              Text('经量')
                .fontSize(12)
                .fontColor(AppColors.INK_SECONDARY)
                .width(34)
              ForEach(INLINE_FLOW_ITEMS, (item: QuickChoiceItem) => {
                Text(item.label)
                  .layoutWeight(1)
                  .height(32)
                  .textAlign(TextAlign.Center)
                  .fontSize(12)
                  .fontWeight(this.todayLog.flowLevel === item.level ? FontWeight.Bold : FontWeight.Normal)
                  .fontColor(this.todayLog.flowLevel === item.level ? AppColors.INK_ON_ACCENT : AppColors.INK_PRIMARY)
                  .backgroundColor(this.todayLog.flowLevel === item.level ? AppColors.CORAL : AppColors.BG_CARD)
                  .borderRadius(AppMetrics.RADIUS_PILL)
                  .border({ width: 1, color: this.todayLog.flowLevel === item.level ? AppColors.CORAL : AppColors.CORAL_TINT })
                  .onClick(() => {
                    this.onQuickFlowPain(item.level, this.todayLog.painLevel);
                  })
              }, (item: QuickChoiceItem) => `inline_flow_${item.level}`)
            }
            .width('100%')

            Row({ space: 6 }) {
              Text('痛经')
                .fontSize(12)
                .fontColor(AppColors.INK_SECONDARY)
                .width(34)
              ForEach(INLINE_PAIN_ITEMS, (item: QuickChoiceItem) => {
                Text(item.label)
                  .layoutWeight(1)
                  .height(32)
                  .textAlign(TextAlign.Center)
                  .fontSize(12)
                  .fontWeight(this.todayLog.painLevel === item.level ? FontWeight.Bold : FontWeight.Normal)
                  .fontColor(this.todayLog.painLevel === item.level ? AppColors.INK_ON_ACCENT : AppColors.INK_PRIMARY)
                  .backgroundColor(this.todayLog.painLevel === item.level ? AppColors.CORAL : AppColors.BG_CARD)
                  .borderRadius(AppMetrics.RADIUS_PILL)
                  .border({ width: 1, color: this.todayLog.painLevel === item.level ? AppColors.CORAL : AppColors.CORAL_TINT })
                  .onClick(() => {
                    this.onQuickFlowPain(this.todayLog.flowLevel, item.level);
                  })
              }, (item: QuickChoiceItem) => `inline_pain_${item.level}`)
            }
            .width('100%')
          }
          .width('100%')
          .padding(14)
          .backgroundColor(AppColors.CORAL_SOFT)
          .borderRadius(AppMetrics.RADIUS_LG)
        }

        // 预测关键节点双栏（孕期模式展示预产期 + 胎宝大小）
        if (this.summary.phase === CyclePhase.PREGNANCY && this.summary.dueDate.length > 0) {
          Row({ space: 12 }) {
            Column({ space: 4 }) {
              Text('预计预产期')
                .fontSize(12)
                .fontColor(AppColors.INK_SECONDARY)
              Text(DateUtil.formatShortChinese(this.summary.dueDate))
                .fontSize(17)
                .fontWeight(FontWeight.Bold)
                .fontColor(AppColors.SAGE_DEEP)
                .maxLines(1)
              Text(this.summary.daysUntilDue > 0 ? `距离还有 ${this.summary.daysUntilDue} 天` : '已临近预产期')
                .fontSize(11)
                .fontColor(AppColors.INK_MUTED)
                .maxLines(1)
            }
            .layoutWeight(1)
            .padding(14)
            .backgroundColor(AppColors.SAGE_SOFT)
            .borderRadius(AppMetrics.RADIUS_MD)
            .alignItems(HorizontalAlign.Start)

            Column({ space: 4 }) {
              Text(this.summary.trimesterLabel)
                .fontSize(12)
                .fontColor(AppColors.INK_SECONDARY)
              Text(this.summary.babySizeText)
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontColor(AppColors.CORAL_DEEP)
                .maxLines(2)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .layoutWeight(1)
            .padding(14)
            .backgroundColor(AppColors.CORAL_SOFT)
            .borderRadius(AppMetrics.RADIUS_MD)
            .alignItems(HorizontalAlign.Start)
          }
          .width('100%')
        } else if (this.summary.nextPeriodDate.length > 0) {
          Row({ space: 12 }) {
            Column({ space: 4 }) {
              Text('预计下次经期')
                .fontSize(12)
                .fontColor(AppColors.INK_SECONDARY)
              Text(DateUtil.formatShortChinese(this.summary.nextPeriodDate))
                .fontSize(17)
                .fontWeight(FontWeight.Bold)
                .fontColor(AppColors.CORAL_DEEP)
              Text(`参考周期 ${this.summary.cycleLength} 天`)
                .fontSize(11)
                .fontColor(AppColors.INK_MUTED)
            }
            .layoutWeight(1)
            .padding(14)
            .backgroundColor(AppColors.CORAL_SOFT)
            .borderRadius(AppMetrics.RADIUS_MD)
            .alignItems(HorizontalAlign.Start)

            Column({ space: 4 }) {
              Text(this.summary.calibratedByLh
                ? '排卵日 · 试纸校准'
                : (this.summary.calibratedByBbt ? '排卵日 · 体温校准' : '预计排卵日'))
                .fontSize(12)
                .fontColor(AppColors.INK_SECONDARY)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Text(DateUtil.formatShortChinese(this.summary.nextOvulationDate))
                .fontSize(17)
                .fontWeight(FontWeight.Bold)
                .fontColor(AppColors.SAGE_DEEP)
              Text(this.summary.dpo > 0
                ? `当前排卵后 DPO ${this.summary.dpo}`
                : (this.summary.daysUntilOvulation >= 0 ? `距离还有 ${this.summary.daysUntilOvulation} 天` : '本周期已过排卵'))
                .fontSize(11)
                .fontColor(AppColors.INK_MUTED)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .layoutWeight(1)
            .padding(14)
            .backgroundColor(AppColors.SAGE_SOFT)
            .borderRadius(AppMetrics.RADIUS_MD)
            .alignItems(HorizontalAlign.Start)
          }
          .width('100%')
        }

        // 本地暖心健康贴士卡
        Column({ space: 6 }) {
          Row({ space: 8 }) {
            Text(this.summary.dailyTipTitle)
              .fontSize(14)
              .fontWeight(FontWeight.Bold)
              .fontColor(AppColors.INK_PRIMARY)
              .layoutWeight(1)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            Text('纯离线贴士')
              .fontSize(10)
              .fontColor(AppColors.SAGE_DEEP)
              .backgroundColor(AppColors.SAGE_SOFT)
              .padding({ left: 8, right: 8, top: 2, bottom: 2 })
              .borderRadius(AppMetrics.RADIUS_PILL)
          }
          .width('100%')

          Text(this.summary.dailyTipBody)
            .fontSize(12)
            .fontColor(AppColors.INK_SECONDARY)
            .lineHeight(18)
            .width('100%')
        }
        .width('100%')
        .padding(14)
        .backgroundColor(AppColors.BG_CARD)
        .borderRadius(AppMetrics.RADIUS_LG)
        .border({ width: 1, color: AppColors.BORDER_LIGHT })

        // 美柚风格轻量每日健康打卡（饮水 / 叶酸 / 体重）
        Column({ space: 10 }) {
          Row({ space: 8 }) {
            Column({ space: 2 }) {
              Text('每日健康打卡')
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontColor(AppColors.INK_PRIMARY)
              Text(`今日饮水 ${this.todayLog.waterCups} / 8 杯`)
                .fontSize(11)
                .fontColor(AppColors.SAGE_DEEP)
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            Button('-')
              .width(32)
              .height(32)
              .fontSize(15)
              .fontColor(AppColors.INK_PRIMARY)
              .backgroundColor(AppColors.BG_SOFT)
              .borderRadius(16)
              .onClick(() => {
                this.onAdjustWater(-1);
              })

            Button('+1 杯')
              .height(32)
              .padding({ left: 12, right: 12 })
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor(AppColors.INK_ON_ACCENT)
              .backgroundColor(AppColors.SAGE)
              .borderRadius(AppMetrics.RADIUS_PILL)
              .onClick(() => {
                this.onAdjustWater(1);
              })
          }
          .width('100%')

          // 8 段温水进度条
          Row({ space: 4 }) {
            ForEach(WATER_SLOTS, (slot: number) => {
              Row()
                .layoutWeight(1)
                .height(6)
                .borderRadius(3)
                .backgroundColor(this.todayLog.waterCups >= slot ? AppColors.SAGE : AppColors.BG_SOFT)
            }, (slot: number) => `water_slot_${slot}`)
          }
          .width('100%')

          Row({ space: 10 }) {
            Row({ space: 6 }) {
              Text(this.todayLog.folicAcidTaken ? '✓ 今日已服叶酸' : '+ 每日叶酸打卡')
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.todayLog.folicAcidTaken ? AppColors.INK_ON_ACCENT : AppColors.SAGE_DEEP)
                .maxLines(1)
                .minFontSize(10)
                .maxFontSize(12)
            }
            .layoutWeight(1)
            .height(38)
            .justifyContent(FlexAlign.Center)
            .backgroundColor(this.todayLog.folicAcidTaken ? AppColors.SAGE : AppColors.SAGE_SOFT)
            .borderRadius(AppMetrics.RADIUS_MD)
            .onClick(() => {
              this.onToggleFolic();
            })

            Row({ space: 6 }) {
              Text(this.todayLog.weightKg >= 30.0
                ? `体重 ${this.todayLog.weightKg.toFixed(1)} kg`
                : '记录今日体重 ›')
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.todayLog.weightKg >= 30.0 ? AppColors.INK_PRIMARY : AppColors.INK_SECONDARY)
                .maxLines(1)
                .minFontSize(10)
                .maxFontSize(12)
            }
            .layoutWeight(1)
            .height(38)
            .justifyContent(FlexAlign.Center)
            .backgroundColor(AppColors.BG_SOFT)
            .borderRadius(AppMetrics.RADIUS_MD)
            .onClick(() => {
              this.onOpenTodaySheet();
            })
          }
          .width('100%')
        }
        .width('100%')
        .padding(14)
        .backgroundColor(AppColors.BG_CARD)
        .borderRadius(AppMetrics.RADIUS_LG)
        .border({ width: 1, color: AppColors.BORDER_LIGHT })

        // 今日快捷记录网格
        Row() {
          Text('今日记录')
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(AppColors.INK_PRIMARY)
          Blank()
          Text('点击任意项补记 ›')
            .fontSize(12)
            .fontColor(AppColors.INK_MUTED)
            .padding({ left: 10, top: 6, bottom: 6 })
            .onClick(() => {
              this.onOpenTodaySheet();
            })
        }
        .width('100%')
        .padding({ top: 2 })

        Row({ space: 10 }) {
          QuickMetricCard({
            title: '基础体温 BBT',
            value: this.todayLog.bbtTemp >= 35.0 ? `${this.todayLog.bbtTemp.toFixed(2)} ℃` : '点击记录',
            accentHex: AppColors.SAGE,
            hasValue: this.todayLog.bbtTemp >= 35.0,
            onCardTap: this.onOpenTodaySheet
          })
          QuickMetricCard({
            title: '排卵试纸 LH',
            value: this.lhLabel(this.todayLog.lhResult),
            accentHex: AppColors.AMBER,
            hasValue: this.todayLog.lhResult !== LhTestResult.NONE,
            onCardTap: this.onOpenTodaySheet
          })
        }
        .width('100%')

        Row({ space: 10 }) {
          QuickMetricCard({
            title: '同房记录',
            value: this.intimacyLabel(this.todayLog.intimacy),
            accentHex: AppColors.CORAL,
            hasValue: this.todayLog.intimacy !== IntimacyType.NONE,
            onCardTap: this.onOpenTodaySheet
          })
          QuickMetricCard({
            title: '经量与体感',
            value: this.bodyStatusLabel(),
            accentHex: AppColors.STONE,
            hasValue: this.todayLog.flowLevel > 0 || this.todayLog.symptoms.length > 0 || this.todayLog.note.length > 0,
            onCardTap: this.onOpenTodaySheet
          })
        }
        .width('100%')

        // 纯净离线底注
        Row({ space: 6 }) {
          Text('●')
            .fontSize(8)
            .fontColor(AppColors.SAGE)
          Text('纯离线本地加密存储 · 无账号 · 无广告 · 零网络权限')
            .fontSize(11)
            .fontColor(AppColors.INK_MUTED)
            .flexShrink(1)
            .textAlign(TextAlign.Center)
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
        .padding({ top: 8, bottom: 18 })
      }
      .padding({ left: AppMetrics.PAGE_PADDING, right: AppMetrics.PAGE_PADDING, top: 8 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppColors.BG_CANVAS)
    .scrollBar(BarState.Off)
  }
}
