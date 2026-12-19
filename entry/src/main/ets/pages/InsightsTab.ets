import { CycleHistoryItem, CycleStats, TrackingMode } from '../model/CycleModels';
import { DateUtil } from '../domain/DateUtil';
import { BbtCurveChart } from '../components/BbtCurveChart';
import { CycleTrendChart } from '../components/CycleTrendChart';
import { AppColors, AppMetrics } from '../theme/AppTheme';

@Component
struct StatMetricBox {
  @Prop label: string = '';
  @Prop value: string = '';
  @Prop sub: string = '';
  @Prop accent: string = AppColors.INK_PRIMARY;

  build() {
    Column({ space: 4 }) {
      Text(this.label)
        .fontSize(11)
        .fontColor(AppColors.INK_SECONDARY)
      Text(this.value)
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.accent)
      Text(this.sub)
        .fontSize(10)
        .fontColor(AppColors.INK_MUTED)
    }
    .layoutWeight(1)
    .padding({ top: 14, bottom: 14, left: 8, right: 8 })
    .backgroundColor(AppColors.BG_CARD)
    .borderRadius(AppMetrics.RADIUS_MD)
    .border({ width: 1, color: AppColors.BORDER_LIGHT })
    .alignItems(HorizontalAlign.Center)
  }
}

/**
 * 「趋势」统计与备孕曲线分析标签页
 */
@Component
export struct InsightsTab {
  @Prop stats: CycleStats = new CycleStats();
  @Prop mode: TrackingMode = TrackingMode.PERIOD;

  onDeletePeriod: (periodId: string) => void = (_id: string) => {};

  build() {
    Scroll() {
      Column({ space: AppMetrics.SECTION_GAP }) {
        Row() {
          Text('统计与趋势')
            .fontSize(22)
            .fontWeight(FontWeight.Bold)
            .fontColor(AppColors.INK_PRIMARY)
          Blank()
          Text(`共 ${this.stats.history.length} 段记录`)
            .fontSize(12)
            .fontColor(AppColors.INK_MUTED)
        }
        .width('100%')
        .padding({ top: 6 })

        // 三联核心指标
        Row({ space: 10 }) {
          StatMetricBox({
            label: '平均周期',
            value: `${this.stats.averageCycleLength} 天`,
            sub: this.stats.shortestCycle > 0 ? `${this.stats.shortestCycle}~${this.stats.longestCycle}天` : '参考默认',
            accent: AppColors.CORAL_DEEP
          })
          StatMetricBox({
            label: '平均经期',
            value: `${this.stats.averagePeriodLength} 天`,
            sub: '健康参考 3~7天',
            accent: AppColors.INK_PRIMARY
          })
          StatMetricBox({
            label: '周期规律',
            value: this.stats.regularityLabel,
            sub: this.stats.regularityScore > 0 ? `节律分 ${this.stats.regularityScore}` : '需≥2个周期',
            accent: AppColors.SAGE_DEEP
          })
        }
        .width('100%')

        // 备孕模式优先展示 BBT + LH 曲线；经期模式优先展示周期长度趋势
        if (this.mode === TrackingMode.CONCEPTION) {
          BbtCurveChart({
            points: this.stats.bbtPoints,
            coverline: this.stats.bbtCoverline,
            shiftDate: this.stats.bbtShiftDate
          })
          CycleTrendChart({
            history: this.stats.history,
            averageCycleLength: this.stats.averageCycleLength
          })
        } else {
          CycleTrendChart({
            history: this.stats.history,
            averageCycleLength: this.stats.averageCycleLength
          })
          BbtCurveChart({
            points: this.stats.bbtPoints,
            coverline: this.stats.bbtCoverline,
            shiftDate: this.stats.bbtShiftDate
          })
        }

        // 历史经期明细列表
        Column({ space: 10 }) {
          Row() {
            Text('历史经期明细')
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor(AppColors.INK_PRIMARY)
            Blank()
            Text('按时间倒序')
              .fontSize(11)
              .fontColor(AppColors.INK_MUTED)
          }
          .width('100%')

          if (this.stats.history.length === 0) {
            Text('暂无历史经期记录，在「今日」或「日历」添加后将自动汇总于此。')
              .fontSize(12)
              .fontColor(AppColors.INK_MUTED)
              .padding({ top: 12, bottom: 12 })
          } else {
            ForEach(this.stats.history, (item: CycleHistoryItem) => {
              Row({ space: 10 }) {
                Column({ space: 3 }) {
                  Text(`${DateUtil.formatFullChinese(item.startDate)} — ${DateUtil.formatShortChinese(item.endDate)}`)
                    .fontSize(13)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(AppColors.INK_PRIMARY)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Row({ space: 8 }) {
                    Text(`经期 ${item.periodLength} 天`)
                      .fontSize(11)
                      .fontColor(AppColors.CORAL_DEEP)
                      .backgroundColor(AppColors.CORAL_SOFT)
                      .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                      .borderRadius(AppMetrics.RADIUS_PILL)

                    Text(item.cycleLength > 0 ? `本轮周期 ${item.cycleLength} 天` : '当前周期进行中')
                      .fontSize(11)
                      .fontColor(AppColors.INK_SECONDARY)
                      .maxLines(1)
                  }
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)

                Text('删除')
                  .fontSize(12)
                  .fontColor(AppColors.INK_MUTED)
                  .padding({ left: 10, right: 6, top: 8, bottom: 8 })
                  .onClick(() => {
                    this.onDeletePeriod(item.id);
                  })
              }
              .width('100%')
              .padding({ top: 10, bottom: 10 })
              .border({ width: { top: 1 }, color: AppColors.DIVIDER })
            }, (item: CycleHistoryItem) => `${item.id}_${item.startDate}_${item.endDate}_${item.cycleLength}`)
          }
        }
        .width('100%')
        .padding(16)
        .backgroundColor(AppColors.BG_CARD)
        .borderRadius(AppMetrics.RADIUS_LG)
        .border({ width: 1, color: AppColors.BORDER_LIGHT })

        Blank().height(18)
      }
      .padding({ left: AppMetrics.PAGE_PADDING, right: AppMetrics.PAGE_PADDING, top: 8 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppColors.BG_CANVAS)
    .scrollBar(BarState.Off)
  }
}
