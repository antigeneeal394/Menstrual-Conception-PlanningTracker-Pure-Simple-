import {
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
        // 顶部日期 + 模式切换胶囊
        Row({ space: 10 }) {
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

          // 经期守护 / 科学备孕 一键切换
          Row({ space: 2 }) {
            Text('经期守护')
              .fontSize(12)
              .fontWeight(this.settings.mode === TrackingMode.PERIOD ? FontWeight.Bold : FontWeight.Normal)
              .fontColor(this.settings.mode === TrackingMode.PERIOD ? AppColors.INK_ON_ACCENT : AppColors.INK_SECONDARY)
              .backgroundColor(this.settings.mode === TrackingMode.PERIOD ? AppColors.CORAL : '#00000000')
              .padding({ left: 11, right: 11, top: 6, bottom: 6 })
              .borderRadius(AppMetrics.RADIUS_PILL)
              .onClick(() => {
                this.onSwitchMode(TrackingMode.PERIOD);
              })

            Text('科学备孕')
              .fontSize(12)
              .fontWeight(this.settings.mode === TrackingMode.CONCEPTION ? FontWeight.Bold : FontWeight.Normal)
              .fontColor(this.settings.mode === TrackingMode.CONCEPTION ? AppColors.INK_ON_ACCENT : AppColors.INK_SECONDARY)
              .backgroundColor(this.settings.mode === TrackingMode.CONCEPTION ? AppColors.SAGE : '#00000000')
              .padding({ left: 11, right: 11, top: 6, bottom: 6 })
              .borderRadius(AppMetrics.RADIUS_PILL)
              .onClick(() => {
                this.onSwitchMode(TrackingMode.CONCEPTION);
              })
          }
          .padding(3)
          .backgroundColor(AppColors.BG_SOFT)
          .borderRadius(AppMetrics.RADIUS_PILL)
        }
        .width('100%')
        .padding({ top: 6 })

        // 主圆环卡片
        CycleRingCard({
          summary: this.summary,
          mode: this.settings.mode,
          lutealLength: this.settings.lutealPhaseLength,
          onPeriodAction: this.onPeriodAction,
          onQuickLog: this.onOpenTodaySheet,
          onLoadDemo: this.onLoadDemo
        })

        // 预测关键节点双栏
        if (this.summary.nextPeriodDate.length > 0) {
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
