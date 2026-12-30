import {
  CycleDeviationItem,
  CycleHistoryItem,
  CycleStats,
  HealthCheckItem,
  HealthCheckStatus,
  SymptomFrequencyItem,
  TrackingMode
} from '../model/CycleModels';
import { DateUtil } from '../domain/DateUtil';
import { BbtCurveChart } from '../components/BbtCurveChart';
import { CycleTrendChart } from '../components/CycleTrendChart';
import { AppMetrics, ThemePalette, ThemeRegistry } from '../theme/AppTheme';

@Component
struct StatMetricBox {
  @StorageProp('activeTheme') theme: ThemePalette = ThemeRegistry.defaultLight();
  @Prop label: string = '';
  @Prop value: string = '';
  @Prop sub: string = '';
  @Prop accent: string = '#2F2A28';

  build() {
    Column({ space: 4 }) {
      Text(this.label)
        .fontSize(11)
        .fontColor(this.theme.inkSecondary)
      Text(this.value)
        .fontSize(20)
        .minFontSize(12)
        .maxFontSize(20)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .fontWeight(FontWeight.Bold)
        .fontColor(this.accent)
      Text(this.sub)
        .fontSize(10)
        .minFontSize(9)
        .maxFontSize(10)
        .fontColor(this.theme.inkMuted)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .layoutWeight(1)
    .padding({ top: 14, bottom: 14, left: 8, right: 8 })
    .backgroundColor(this.theme.bgCard)
    .borderRadius(AppMetrics.RADIUS_MD)
    .border({ width: 1, color: this.theme.borderLight })
    .alignItems(HorizontalAlign.Center)
  }
}

/**
 * 「趋势」统计、健康体检报告与备孕曲线分析标签页
 */
@Component
export struct InsightsTab {
  @StorageProp('activeTheme') theme: ThemePalette = ThemeRegistry.defaultLight();
  @Prop stats: CycleStats = new CycleStats();
  @Prop mode: TrackingMode = TrackingMode.PERIOD;

  onDeletePeriod: (periodId: string) => void = (_id: string) => {};
  onEditPeriod: (periodId: string) => void = (_id: string) => {};
  onAddPeriod: () => void = () => {};
  onOpenDoctorReport: () => void = () => {};

  private checkBadgeText(status: HealthCheckStatus): string {
    if (status === HealthCheckStatus.NORMAL) {
      return '正常';
    }
    if (status === HealthCheckStatus.ATTENTION) {
      return '需关注';
    }
    return '待累计';
  }

  private checkBadgeColor(status: HealthCheckStatus): string {
    if (status === HealthCheckStatus.NORMAL) {
      return this.theme.sageDeep;
    }
    if (status === HealthCheckStatus.ATTENTION) {
      return this.theme.coralDeep;
    }
    return this.theme.inkMuted;
  }

  private checkBadgeBg(status: HealthCheckStatus): string {
    if (status === HealthCheckStatus.NORMAL) {
      return this.theme.sageSoft;
    }
    if (status === HealthCheckStatus.ATTENTION) {
      return this.theme.coralSoft;
    }
    return this.theme.bgSoft;
  }

  build() {
    Scroll() {
      Column({ space: AppMetrics.SECTION_GAP }) {
        Row({ space: 8 }) {
          Column({ space: 2 }) {
            Text('统计与趋势')
              .fontSize(22)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.theme.inkPrimary)
            Text(`共 ${this.stats.history.length} 段经期 · ${this.stats.totalLoggedDays} 天日志`)
              .fontSize(11)
              .fontColor(this.theme.inkMuted)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          Button('就诊报告 ›')
            .height(40)
            .padding({ left: 12, right: 12 })
            .fontSize(12)
            .minFontSize(10)
            .maxFontSize(12)
            .maxLines(1)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.theme.coralDeep)
            .backgroundColor(this.theme.coralSoft)
            .border({ width: 1, color: this.theme.coral })
            .borderRadius(AppMetrics.RADIUS_PILL)
            .accessibilityText('打开就诊摘要报告与导出')
            .onClick(() => {
              this.onOpenDoctorReport();
            })
        }
        .width('100%')
        .padding({ top: 6 })

        // 三联核心指标
        Row({ space: 10 }) {
          StatMetricBox({
            label: '平均周期',
            value: `${this.stats.averageCycleLength} 天`,
            sub: this.stats.shortestCycle > 0 ? `${this.stats.shortestCycle}~${this.stats.longestCycle}天` : '参考默认',
            accent: this.theme.coralDeep
          })
          StatMetricBox({
            label: '平均经期',
            value: `${this.stats.averagePeriodLength} 天`,
            sub: '健康参考 3~7天',
            accent: this.theme.inkPrimary
          })
          StatMetricBox({
            label: '周期规律',
            value: this.stats.regularityLabel,
            sub: this.stats.regularityScore > 0 ? `节律分 ${this.stats.regularityScore}` : '需≥2个周期',
            accent: this.theme.sageDeep
          })
        }
        .width('100%')

        // 美柚经典：4 维周期健康自检报告 + 近期经血观察摘要
        if (this.stats.healthChecks.length > 0) {
          Column({ space: 10 }) {
            Row({ space: 8 }) {
              Text('周期健康自检报告')
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.theme.inkPrimary)
                .layoutWeight(1)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              if (this.stats.habits.latestWeightKg >= 30.0) {
                Text(`最新体重 ${this.stats.habits.latestWeightKg.toFixed(1)}kg`)
                  .fontSize(11)
                  .fontColor(this.theme.sageDeep)
                  .backgroundColor(this.theme.sageSoft)
                  .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                  .borderRadius(AppMetrics.RADIUS_PILL)
                  .maxLines(1)
                  .flexShrink(0)
              }
            }
            .width('100%')

            ForEach(this.stats.healthChecks, (item: HealthCheckItem) => {
              Column({ space: 4 }) {
                Row({ space: 8 }) {
                  Text(item.title)
                    .fontSize(13)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.theme.inkPrimary)
                    .maxLines(1)
                    .flexShrink(0)
                  Text(item.valueText)
                    .fontSize(12)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(this.checkBadgeColor(item.status))
                    .layoutWeight(1)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(this.checkBadgeText(item.status))
                    .fontSize(10)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.checkBadgeColor(item.status))
                    .backgroundColor(this.checkBadgeBg(item.status))
                    .padding({ left: 8, right: 8, top: 2, bottom: 2 })
                    .borderRadius(AppMetrics.RADIUS_PILL)
                    .maxLines(1)
                    .flexShrink(0)
                }
                .width('100%')

                Text(item.advice)
                  .fontSize(11)
                  .fontColor(this.theme.inkSecondary)
                  .width('100%')
              }
              .width('100%')
              .padding({ top: 8, bottom: 8 })
              .border({ width: { top: 1 }, color: this.theme.divider })
            }, (item: HealthCheckItem) => `${item.title}_${item.valueText}_${item.status}_${item.advice.length}_${this.theme.id}_${this.theme.isDark}`)

            if (this.stats.bloodDaysLogged > 0 && this.stats.recentBloodSummary.length > 0) {
              Column({ space: 4 }) {
                Row({ space: 8 }) {
                  Text('经血观察记录')
                    .fontSize(13)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.theme.inkPrimary)
                  Text(`近 90 天 ${this.stats.bloodDaysLogged} 天`)
                    .fontSize(12)
                    .minFontSize(10)
                    .maxFontSize(12)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .fontWeight(FontWeight.Bold)
                    .fontColor(this.stats.bloodAttentionCount > 0 ? this.theme.coralDeep : this.theme.sageDeep)
                    .layoutWeight(1)
                  Text(this.stats.bloodAttentionCount > 0 ? '注意保暖' : '表现平稳')
                    .fontSize(10)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.stats.bloodAttentionCount > 0 ? this.theme.coralDeep : this.theme.sageDeep)
                    .backgroundColor(this.stats.bloodAttentionCount > 0 ? this.theme.coralSoft : this.theme.sageSoft)
                    .padding({ left: 8, right: 8, top: 2, bottom: 2 })
                    .borderRadius(AppMetrics.RADIUS_PILL)
                }
                .width('100%')

                Text(this.stats.recentBloodSummary)
                  .fontSize(11)
                  .fontColor(this.theme.inkSecondary)
                  .width('100%')
              }
              .width('100%')
              .padding({ top: 8, bottom: 8 })
              .border({ width: { top: 1 }, color: this.theme.divider })
            }

            Text('以上自检基于本机记录与一般生理常识，仅供参考，不替代专业医疗诊断。')
              .fontSize(10)
              .fontColor(this.theme.inkMuted)
              .width('100%')
              .padding({ top: 2 })
          }
          .width('100%')
          .padding(16)
          .backgroundColor(this.theme.bgCard)
          .borderRadius(AppMetrics.RADIUS_LG)
          .border({ width: 1, color: this.theme.borderLight })
        }

        // Apple 健康灵感：节律偏移筛查（非诊断参考，孕期模式不提示）
        if (this.mode !== TrackingMode.PREGNANCY && this.stats.history.length > 0) {
          Column({ space: 8 }) {
            Row({ space: 8 }) {
              Text('节律偏移筛查')
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.theme.inkPrimary)
                .layoutWeight(1)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Text(this.stats.deviations.length === 0 ? '未见明显偏移' : `${this.stats.deviations.length} 项提醒`)
                .fontSize(10)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.stats.deviations.length === 0 ? this.theme.sageDeep : this.theme.amber)
                .backgroundColor(this.stats.deviations.length === 0 ? this.theme.sageSoft : this.theme.amberSoft)
                .padding({ left: 8, right: 8, top: 2, bottom: 2 })
                .borderRadius(AppMetrics.RADIUS_PILL)
                .maxLines(1)
                .flexShrink(0)
            }
            .width('100%')

            if (this.stats.deviations.length === 0) {
              Text('近 6 段记录中未检测到经期过长（>7天）、周期过短/过长（<21或>35天）、剧烈波动或非经期出血。')
                .fontSize(12)
                .fontColor(this.theme.inkSecondary)
                .lineHeight(18)
                .width('100%')
            } else {
              ForEach(this.stats.deviations, (dev: CycleDeviationItem) => {
                Column({ space: 3 }) {
                  Row({ space: 6 }) {
                    Text(dev.title)
                      .fontSize(13)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(this.theme.amber)
                      .layoutWeight(1)
                    if (dev.periodHint.length > 0) {
                      Text(dev.periodHint)
                        .fontSize(10)
                        .fontColor(this.theme.inkSecondary)
                    }
                  }
                  .width('100%')
                  Text(dev.detail)
                    .fontSize(11)
                    .fontColor(this.theme.inkPrimary)
                    .lineHeight(17)
                    .width('100%')
                }
                .width('100%')
                .padding(10)
                .backgroundColor(this.theme.amberSoft)
                .borderRadius(AppMetrics.RADIUS_MD)
              }, (dev: CycleDeviationItem) => `dev_${dev.code}_${dev.detail.length}_${this.theme.id}_${this.theme.isDark}`)
            }
          }
          .width('100%')
          .padding(16)
          .backgroundColor(this.theme.bgCard)
          .borderRadius(AppMetrics.RADIUS_LG)
          .border({ width: 1, color: this.theme.borderLight })
        }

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

        // 美柚/Clue 经典：常见体感 Top 5 频率排行（含周期阶段聚集分析）
        Column({ space: 10 }) {
          Row({ space: 8 }) {
            Text('常见体感频率排行')
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.theme.inkPrimary)
              .layoutWeight(1)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            Text('Top 5 · 阶段关联')
              .fontSize(11)
              .fontColor(this.theme.inkMuted)
              .maxLines(1)
              .flexShrink(0)
          }
          .width('100%')

          if (this.stats.symptomTop.length === 0) {
            Text('记录身体体感后，这里会自动统计最常出现的症状规律与高发周期阶段。')
              .fontSize(12)
              .fontColor(this.theme.inkMuted)
              .width('100%')
              .padding({ top: 6, bottom: 6 })
          } else {
            ForEach(this.stats.symptomTop, (sym: SymptomFrequencyItem) => {
              Column({ space: 5 }) {
                Row({ space: 6 }) {
                  Text(sym.label)
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.theme.inkPrimary)
                    .maxLines(1)
                  if (sym.dominantPhase.length > 0) {
                    Text(`多见于${sym.dominantPhase} ${sym.phaseRatioPercent}%`)
                      .fontSize(10)
                      .fontColor(this.theme.sageDeep)
                      .backgroundColor(this.theme.sageSoft)
                      .padding({ left: 6, right: 6, top: 1, bottom: 1 })
                      .borderRadius(AppMetrics.RADIUS_PILL)
                      .maxLines(1)
                      .flexShrink(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                  }
                  Blank()
                  Text(`${sym.count} 次`)
                    .fontSize(12)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(this.theme.coralDeep)
                    .maxLines(1)
                }
                .width('100%')

                Progress({ value: sym.ratioPercent, total: 100, type: ProgressType.Linear })
                  .width('100%')
                  .height(6)
                  .color(this.theme.coral)
                  .backgroundColor(this.theme.bgSoft)
              }
              .width('100%')
            }, (sym: SymptomFrequencyItem) => `${sym.code}_${sym.count}_${sym.ratioPercent}_${sym.dominantPhase}_${this.theme.id}_${this.theme.isDark}`)
          }
        }
        .width('100%')
        .padding(16)
        .backgroundColor(this.theme.bgCard)
        .borderRadius(AppMetrics.RADIUS_LG)
        .border({ width: 1, color: this.theme.borderLight })

        // 历史经期明细列表
        Column({ space: 10 }) {
          Row({ space: 8 }) {
            Text('历史经期明细')
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.theme.inkPrimary)
              .layoutWeight(1)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })

            Text('+ 补记')
              .fontSize(12)
              .minFontSize(10)
              .maxFontSize(12)
              .maxLines(1)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.theme.coralDeep)
              .backgroundColor(this.theme.coralSoft)
              .constraintSize({ minHeight: 40 })
              .textAlign(TextAlign.Center)
              .padding({ left: 12, right: 12, top: 8, bottom: 8 })
              .borderRadius(AppMetrics.RADIUS_PILL)
              .accessibilityText('补记一段历史经期')
              .onClick(() => {
                this.onAddPeriod();
              })
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)

          if (this.stats.history.length === 0) {
            Text('暂无历史经期记录，可点击右上角「+ 补记」或在「今日」「日历」添加。')
              .fontSize(12)
              .fontColor(this.theme.inkMuted)
              .padding({ top: 12, bottom: 12 })
          } else {
            ForEach(this.stats.history, (item: CycleHistoryItem) => {
              Row({ space: 8 }) {
                Column({ space: 3 }) {
                  Text(`${DateUtil.formatFullChinese(item.startDate)} — ${DateUtil.formatShortChinese(item.endDate)}`)
                    .fontSize(13)
                    .minFontSize(11)
                    .maxFontSize(13)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.theme.inkPrimary)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center }) {
                    Text(`经期 ${item.periodLength} 天`)
                      .fontSize(11)
                      .fontColor(this.theme.coralDeep)
                      .backgroundColor(this.theme.coralSoft)
                      .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                      .borderRadius(AppMetrics.RADIUS_PILL)
                      .margin({ right: 6, top: 2 })

                    Text(item.cycleLength > 0 ? `本轮周期 ${item.cycleLength} 天` : '当前周期进行中')
                      .fontSize(11)
                      .fontColor(this.theme.inkSecondary)
                      .maxLines(1)
                      .margin({ top: 2 })
                  }
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)

                Text('编辑')
                  .fontSize(12)
                  .minFontSize(10)
                  .maxFontSize(12)
                  .maxLines(1)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.theme.coralDeep)
                  .backgroundColor(this.theme.coralSoft)
                  .constraintSize({ minWidth: 44, minHeight: 40 })
                  .textAlign(TextAlign.Center)
                  .padding({ left: 10, right: 10, top: 8, bottom: 8 })
                  .borderRadius(AppMetrics.RADIUS_PILL)
                  .accessibilityText(`编辑 ${DateUtil.formatShortChinese(item.startDate)} 经期区间`)
                  .onClick(() => {
                    this.onEditPeriod(item.id);
                  })

                Text('删除')
                  .fontSize(12)
                  .minFontSize(10)
                  .maxFontSize(12)
                  .maxLines(1)
                  .fontColor(this.theme.inkSecondary)
                  .constraintSize({ minWidth: 42, minHeight: 40 })
                  .textAlign(TextAlign.Center)
                  .padding({ left: 8, right: 8, top: 8, bottom: 8 })
                  .accessibilityText(`删除 ${DateUtil.formatShortChinese(item.startDate)} 经期记录`)
                  .onClick(() => {
                    this.onDeletePeriod(item.id);
                  })
              }
              .width('100%')
              .padding({ top: 10, bottom: 10 })
              .border({ width: { top: 1 }, color: this.theme.divider })
              .alignItems(VerticalAlign.Center)
            }, (item: CycleHistoryItem) => `${item.id}_${item.startDate}_${item.endDate}_${item.cycleLength}_${this.theme.id}_${this.theme.isDark}`)
          }
        }
        .width('100%')
        .padding(16)
        .backgroundColor(this.theme.bgCard)
        .borderRadius(AppMetrics.RADIUS_LG)
        .border({ width: 1, color: this.theme.borderLight })

        Blank().height(18)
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
