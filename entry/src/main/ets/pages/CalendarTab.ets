import {
  BloodColor,
  BloodMetaHelper,
  BloodTexture,
  CalendarViewStyle,
  DailyLog,
  DayCalendarInfo,
  IntimacyType,
  LhTestResult,
  LogLabelHelper,
  MucusType,
  PredictedCycle,
  TrackingMode
} from '../model/CycleModels';
import { DateUtil } from '../domain/DateUtil';
import { LunarUtil } from '../domain/LunarUtil';
import { MonthCalendarView } from '../components/MonthCalendarView';
import { AppMetrics, ThemePalette, ThemeRegistry } from '../theme/AppTheme';

interface CalendarStyleOption {
  value: CalendarViewStyle;
  label: string;
}

const CALENDAR_STYLE_OPTIONS: CalendarStyleOption[] = [
  { value: CalendarViewStyle.CLASSIC, label: '圆点月历' },
  { value: CalendarViewStyle.MONTH_CARDS, label: '卡片月历' },
  { value: CalendarViewStyle.WEEK_CARDS, label: '周卡片' }
];

@Component
struct DayDetailRow {
  @StorageProp('activeTheme') theme: ThemePalette = ThemeRegistry.defaultLight();
  @Prop label: string = '';
  @Prop value: string = '';
  @Prop accent: string = '#2F2A28';
  @Prop swatchHex: string = '';

  build() {
    Row({ space: 10 }) {
      Text(this.label)
        .fontSize(13)
        .fontColor(this.theme.inkSecondary)
        .maxLines(1)
        .flexShrink(0)
      Row({ space: 6 }) {
        if (this.swatchHex.length > 0) {
          Row()
            .width(9)
            .height(9)
            .borderRadius(5)
            .backgroundColor(this.swatchHex)
        }
        Text(this.value)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.accent)
          .textAlign(TextAlign.End)
          .flexShrink(1)
      }
      .layoutWeight(1)
      .justifyContent(FlexAlign.End)
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ top: 6, bottom: 6 })
  }
}

/**
 * 「日历」标签页
 * 支持在页面内直接切换「圆点月历 / 卡片月历 / 周卡片」三种展示形式，并提供单日详情与快捷标记。
 */
@Component
export struct CalendarTab {
  @StorageProp('activeTheme') theme: ThemePalette = ThemeRegistry.defaultLight();
  @Prop year: number = 2026;
  @Prop month: number = 12;
  @Prop @Watch('recomputeDerived') selectedDate: string = '';
  @Prop @Watch('recomputeDerived') cells: DayCalendarInfo[] = [];
  @Prop selectedLog: DailyLog = new DailyLog('');
  @Prop mode: TrackingMode = TrackingMode.PERIOD;
  @Prop showFertile: boolean = true;
  @Prop calendarViewStyle: CalendarViewStyle = CalendarViewStyle.CLASSIC;
  @Prop upcomingPredictions: PredictedCycle[] = [];
  @Prop predictionSpreadDays: number = 0;

  @State cachedPeriodDays: number = 0;
  @State cachedIntimacyCount: number = 0;
  @State cachedLhPositiveCount: number = 0;
  @State cachedPainDays: number = 0;
  @State cachedSelectedCell: DayCalendarInfo | null = null;

  onPrevMonth: () => void = () => {};
  onNextMonth: () => void = () => {};
  onPrevWeek: () => void = () => {};
  onNextWeek: () => void = () => {};
  onJumpToday: () => void = () => {};
  onSelectDate: (date: string) => void = (_d: string) => {};
  onChangeCalendarStyle: (style: CalendarViewStyle) => void = (_s: CalendarViewStyle) => {};
  onTogglePeriodOnSelected: () => void = () => {};
  onStartPeriodOnSelected: () => void = () => {};
  onEndPeriodOnSelected: () => void = () => {};
  onOpenSheetForSelected: () => void = () => {};
  onCopyUpcomingSchedule: () => void = () => {};

  aboutToAppear(): void {
    this.recomputeDerived();
  }

  recomputeDerived(): void {
    let periodCnt: number = 0;
    let intimacyCnt: number = 0;
    let lhCnt: number = 0;
    let painCnt: number = 0;
    let matched: DayCalendarInfo | null = null;
    for (let i = 0; i < this.cells.length; i++) {
      const cell: DayCalendarInfo = this.cells[i];
      if (cell.date === this.selectedDate) {
        matched = cell;
      }
      if (!cell.inCurrentMonth) {
        continue;
      }
      if (cell.isRecordedPeriod) {
        periodCnt++;
      }
      if (cell.intimacy !== IntimacyType.NONE) {
        intimacyCnt++;
      }
      if (cell.lhResult === LhTestResult.POSITIVE || cell.lhResult === LhTestResult.PEAK) {
        lhCnt++;
      }
      if (cell.painLevel > 0) {
        painCnt++;
      }
    }
    this.cachedPeriodDays = periodCnt;
    this.cachedIntimacyCount = intimacyCnt;
    this.cachedLhPositiveCount = lhCnt;
    this.cachedPainDays = painCnt;
    this.cachedSelectedCell = matched;
  }

  private selectedDateSubtitle(): string {
    const lunar: string = LunarUtil.formatShort(this.selectedDate);
    return lunar.length > 0 ? `${this.selectedDate} · ${lunar}` : this.selectedDate;
  }

  private modeBadgeLabel(): string {
    if (this.mode === TrackingMode.PREGNANCY) {
      return '好孕视图';
    }
    return this.mode === TrackingMode.CONCEPTION ? '备孕视图' : '经期视图';
  }

  private phaseTagText(cell: DayCalendarInfo | null): string {
    if (cell === null) {
      return '日常记录';
    }
    if (cell.isRecordedPeriod) {
      return '已记录经期';
    }
    if (cell.isPredictedPeriod) {
      return '预计经期';
    }
    if (cell.isOvulation) {
      return '预计排卵日';
    }
    if (cell.isPeakFertile) {
      return '易孕高峰期';
    }
    if (cell.isFertile) {
      return '易孕期';
    }
    return '平稳日';
  }

  private phaseTagColor(cell: DayCalendarInfo | null): string {
    if (cell === null) {
      return this.theme.stone;
    }
    if (cell.isRecordedPeriod || cell.isPredictedPeriod) {
      return this.theme.coral;
    }
    if (cell.isOvulation) {
      return this.theme.amber;
    }
    if (cell.isFertile) {
      return this.theme.sage;
    }
    return this.theme.stone;
  }

  private flowPainText(): string {
    const parts: string[] = [];
    const flowText: string = LogLabelHelper.flowLabel(this.selectedLog.flowLevel);
    if (flowText.length > 0) {
      parts.push(`经量${flowText}`);
    }
    const painText: string = LogLabelHelper.painLabel(this.selectedLog.painLevel);
    if (painText.length > 0) {
      parts.push(painText);
    }
    return parts.join(' · ');
  }

  private monthSummaryVisible(): boolean {
    return this.cachedPeriodDays > 0 ||
      this.cachedIntimacyCount > 0 ||
      this.cachedLhPositiveCount > 0 ||
      this.cachedPainDays > 0;
  }

  build() {
    Scroll() {
      Column({ space: AppMetrics.SECTION_GAP }) {
        // 顶部标题
        Row() {
          Text('周期日历')
            .fontSize(22)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.theme.inkPrimary)
          Blank()
          Text(this.modeBadgeLabel())
            .fontSize(12)
            .fontColor(this.mode === TrackingMode.CONCEPTION ? this.theme.sageDeep
              : (this.mode === TrackingMode.PREGNANCY ? this.theme.amber : this.theme.coralDeep))
            .backgroundColor(this.mode === TrackingMode.CONCEPTION ? this.theme.sageSoft
              : (this.mode === TrackingMode.PREGNANCY ? this.theme.amberSoft : this.theme.coralSoft))
            .padding({ left: 10, right: 10, top: 4, bottom: 4 })
            .borderRadius(AppMetrics.RADIUS_PILL)
        }
        .width('100%')
        .padding({ top: 6 })

        // 页内就地选择日历展示形式（圆点月历 / 卡片月历 / 周卡片）
        Row({ space: 4 }) {
          ForEach(CALENDAR_STYLE_OPTIONS, (opt: CalendarStyleOption) => {
            Text(opt.label)
              .layoutWeight(1)
              .height(40)
              .textAlign(TextAlign.Center)
              .fontSize(12)
              .minFontSize(11)
              .maxFontSize(12)
              .maxLines(1)
              .fontWeight(this.calendarViewStyle === opt.value ? FontWeight.Bold : FontWeight.Medium)
              .fontColor(this.calendarViewStyle === opt.value ? this.theme.inkOnAccent : this.theme.inkSecondary)
              .backgroundColor(this.calendarViewStyle === opt.value ? this.theme.coral : '#00000000')
              .borderRadius(AppMetrics.RADIUS_PILL)
              .accessibilitySelected(this.calendarViewStyle === opt.value)
              .onClick(() => {
                this.onChangeCalendarStyle(opt.value);
              })
          }, (opt: CalendarStyleOption) => `cal_style_${opt.value}_${this.calendarViewStyle === opt.value}_${this.theme.id}_${this.theme.isDark}`)
        }
        .width('100%')
        .padding(3)
        .backgroundColor(this.theme.bgCard)
        .borderRadius(AppMetrics.RADIUS_PILL)
        .border({ width: 1, color: this.theme.borderLight })

        // 日历主体（支持圆点月历 / 卡片月历 / 周卡片三种样式）
        if (this.monthSummaryVisible()) {
          Row({ space: 6 }) {
            Column({ space: 1 }) {
              Text(`${this.cachedPeriodDays}`)
                .fontSize(14)
                .minFontSize(11)
                .maxFontSize(14)
                .maxLines(1)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.theme.coralDeep)
              Text('经期/天')
                .fontSize(10)
                .minFontSize(9)
                .maxFontSize(10)
                .maxLines(1)
                .fontColor(this.theme.inkMuted)
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Center)

            Column({ space: 1 }) {
              Text(`${this.cachedIntimacyCount}`)
                .fontSize(14)
                .minFontSize(11)
                .maxFontSize(14)
                .maxLines(1)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.theme.inkPrimary)
              Text('同房/次')
                .fontSize(10)
                .minFontSize(9)
                .maxFontSize(10)
                .maxLines(1)
                .fontColor(this.theme.inkMuted)
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Center)

            Column({ space: 1 }) {
              Text(`${this.cachedLhPositiveCount}`)
                .fontSize(14)
                .minFontSize(11)
                .maxFontSize(14)
                .maxLines(1)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.theme.amber)
              Text('LH阳/天')
                .fontSize(10)
                .minFontSize(9)
                .maxFontSize(10)
                .maxLines(1)
                .fontColor(this.theme.inkMuted)
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Center)

            Column({ space: 1 }) {
              Text(`${this.cachedPainDays}`)
                .fontSize(14)
                .minFontSize(11)
                .maxFontSize(14)
                .maxLines(1)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.theme.sageDeep)
              Text('痛经/天')
                .fontSize(10)
                .minFontSize(9)
                .maxFontSize(10)
                .maxLines(1)
                .fontColor(this.theme.inkMuted)
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Center)
          }
          .width('100%')
          .padding({ left: 8, right: 8, top: 8, bottom: 8 })
          .backgroundColor(this.theme.bgCard)
          .borderRadius(AppMetrics.RADIUS_MD)
          .border({ width: 1, color: this.theme.borderLight })
        }

        MonthCalendarView({
          year: this.year,
          month: this.month,
          selectedDate: this.selectedDate,
          cells: this.cells,
          viewStyle: this.calendarViewStyle,
          onPrevMonth: this.onPrevMonth,
          onNextMonth: this.onNextMonth,
          onPrevWeek: this.onPrevWeek,
          onNextWeek: this.onNextWeek,
          onJumpToday: this.onJumpToday,
          onSelectDate: this.onSelectDate
        })

        // 选中日期详情卡
        Column({ space: 10 }) {
          Row({ space: 10 }) {
            Column({ space: 4 }) {
              Row({ space: 8 }) {
                Text(DateUtil.isValidDateString(this.selectedDate)
                  ? DateUtil.formatShortChinese(this.selectedDate) + ' ' + DateUtil.weekdayLabel(this.selectedDate)
                  : '--')
                  .fontSize(16)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.theme.inkPrimary)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .flexShrink(1)

                Text(this.phaseTagText(this.cachedSelectedCell))
                  .fontSize(11)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.theme.inkOnAccent)
                  .backgroundColor(this.phaseTagColor(this.cachedSelectedCell))
                  .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                  .borderRadius(AppMetrics.RADIUS_PILL)
                  .maxLines(1)
              }
              .width('100%')
              Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center }) {
                Text(this.selectedDateSubtitle())
                  .fontSize(11)
                  .fontColor(this.theme.inkMuted)
                  .maxLines(1)
                  .margin({ right: 8 })
                if (this.showFertile && this.mode !== TrackingMode.PREGNANCY && (this.cachedSelectedCell?.conceptionRate ?? 0) > 0) {
                  Text(`估算受孕率 ${this.cachedSelectedCell?.conceptionRate ?? 0}%`)
                    .fontSize(11)
                    .fontWeight(FontWeight.Medium)
                    .fontColor((this.cachedSelectedCell?.conceptionRate ?? 0) >= 15 ? this.theme.sageDeep : this.theme.inkSecondary)
                    .maxLines(1)
                }
              }
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            Button('编辑记录')
              .height(40)
              .padding({ left: 14, right: 14 })
              .fontSize(12)
              .minFontSize(10)
              .maxFontSize(12)
              .maxLines(1)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.theme.inkOnAccent)
              .backgroundColor(this.theme.coral)
              .borderRadius(AppMetrics.RADIUS_PILL)
              .onClick(() => {
                this.onOpenSheetForSelected();
              })
          }
          .width('100%')

          if (this.mode !== TrackingMode.PREGNANCY) {
            // 一键切换经期标记（整行热区响应，避免窄文本难以点中）
            Row({ space: 8 }) {
              Text(this.cachedSelectedCell?.isRecordedPeriod ? '当日已标记为经期' : '未标记经期')
                .fontSize(13)
                .minFontSize(11)
                .maxFontSize(13)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .fontColor(this.theme.inkSecondary)
                .layoutWeight(1)
              Text(this.cachedSelectedCell?.isRecordedPeriod ? '取消当日经期' : '+ 标记当日经期')
                .fontSize(13)
                .minFontSize(10)
                .maxFontSize(13)
                .maxLines(1)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.theme.coralDeep)
                .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                .backgroundColor(this.theme.coralSoft)
                .borderRadius(AppMetrics.RADIUS_PILL)
            }
            .width('100%')
            .constraintSize({ minHeight: 44 })
            .padding({ left: 12, right: 10, top: 6, bottom: 6 })
            .backgroundColor(this.theme.bgSoft)
            .borderRadius(AppMetrics.RADIUS_MD)
            .onClick(() => {
              this.onTogglePeriodOnSelected();
            })

            // 美柚经典精确起止快捷按钮：设为这天大姨妈来了 / 这天大姨妈走了
            Row({ space: 8 }) {
              Button('这天大姨妈来了')
                .layoutWeight(1)
                .height(40)
                .padding({ left: 8, right: 8 })
                .fontSize(12)
                .minFontSize(10)
                .maxFontSize(12)
                .maxLines(1)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.theme.coralDeep)
                .backgroundColor(this.theme.coralSoft)
                .borderRadius(AppMetrics.RADIUS_MD)
                .onClick(() => {
                  this.onStartPeriodOnSelected();
                })

              Button('这天大姨妈走了')
                .layoutWeight(1)
                .height(40)
                .padding({ left: 8, right: 8 })
                .fontSize(12)
                .minFontSize(10)
                .maxFontSize(12)
                .maxLines(1)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.theme.sageDeep)
                .backgroundColor(this.theme.sageSoft)
                .borderRadius(AppMetrics.RADIUS_MD)
                .onClick(() => {
                  this.onEndPeriodOnSelected();
                })
            }
            .width('100%')
          }

          if (this.selectedLog.hasAnyContent()) {
            Column() {
              if (this.flowPainText().length > 0) {
                DayDetailRow({
                  label: '经量与痛经',
                  value: this.flowPainText(),
                  accent: this.theme.coralDeep
                })
              }
              if (this.selectedLog.bloodColor !== BloodColor.NONE || this.selectedLog.bloodTexture !== BloodTexture.NONE) {
                DayDetailRow({
                  label: '经血描述',
                  value: BloodMetaHelper.describe(this.selectedLog.bloodColor, this.selectedLog.bloodTexture),
                  accent: this.theme.coralDeep,
                  swatchHex: BloodMetaHelper.colorSwatch(this.selectedLog.bloodColor)
                })
              }
              if (this.selectedLog.bbtTemp >= 35.0) {
                DayDetailRow({
                  label: '基础体温 BBT',
                  value: `${this.selectedLog.bbtTemp.toFixed(2)} ℃`,
                  accent: this.theme.sageDeep
                })
              }
              if (this.selectedLog.lhResult !== LhTestResult.NONE) {
                DayDetailRow({
                  label: '排卵试纸 LH',
                  value: LogLabelHelper.lhLabel(this.selectedLog.lhResult),
                  accent: this.theme.amber
                })
              }
              if (this.selectedLog.intimacy !== IntimacyType.NONE) {
                DayDetailRow({
                  label: '同房记录',
                  value: LogLabelHelper.intimacyLabel(this.selectedLog.intimacy),
                  accent: this.theme.coralDeep
                })
              }
              if (this.selectedLog.mucus !== MucusType.NONE) {
                DayDetailRow({
                  label: '宫颈黏液',
                  value: LogLabelHelper.mucusLabel(this.selectedLog.mucus),
                  accent: this.theme.sageDeep
                })
              }
              if (this.selectedLog.waterCups > 0) {
                DayDetailRow({
                  label: '饮水打卡',
                  value: `${this.selectedLog.waterCups} 杯`,
                  accent: this.theme.sageDeep
                })
              }
              if (this.selectedLog.folicAcidTaken) {
                DayDetailRow({
                  label: '每日叶酸',
                  value: '已打卡',
                  accent: this.theme.sageDeep
                })
              }
              if (this.selectedLog.weightKg >= 30.0) {
                DayDetailRow({
                  label: '体重记录',
                  value: `${this.selectedLog.weightKg.toFixed(1)} kg`,
                  accent: this.theme.inkPrimary
                })
              }
              if (LogLabelHelper.symptomNames(this.selectedLog.symptoms).length > 0) {
                DayDetailRow({
                  label: '身体体感',
                  value: LogLabelHelper.symptomNames(this.selectedLog.symptoms),
                  accent: this.theme.inkPrimary
                })
              }
              if (LogLabelHelper.moodLabel(this.selectedLog.mood).length > 0) {
                DayDetailRow({
                  label: '今日情绪',
                  value: LogLabelHelper.moodLabel(this.selectedLog.mood),
                  accent: this.theme.sageDeep
                })
              }
              if (this.selectedLog.note.trim().length > 0) {
                Text(`备注：${this.selectedLog.note}`)
                  .fontSize(12)
                  .fontColor(this.theme.inkSecondary)
                  .lineHeight(18)
                  .width('100%')
                  .padding({ top: 6 })
              }
            }
            .width('100%')
            .padding({ top: 4 })
          } else {
            Text('当日暂无经血、体温、试纸或体感记录，点击右上角「编辑记录」补记。')
              .fontSize(12)
              .fontColor(this.theme.inkMuted)
              .width('100%')
              .padding({ top: 4, bottom: 2 })
          }
        }
        .width('100%')
        .padding(16)
        .backgroundColor(this.theme.bgCard)
        .borderRadius(AppMetrics.RADIUS_LG)
        .border({ width: 1, color: this.theme.borderLight })

        // 未来 3 个周期预测时间表（行程规划/备孕参考，点击直达对应月份）
        if (this.mode !== TrackingMode.PREGNANCY && this.upcomingPredictions.length > 0) {
          Column({ space: 10 }) {
            Row({ space: 6 }) {
              Text('未来预测')
                .fontSize(15)
                .minFontSize(13)
                .maxFontSize(15)
                .maxLines(1)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.theme.inkPrimary)
              if (this.predictionSpreadDays > 0) {
                Text(`约±${this.predictionSpreadDays}天`)
                  .fontSize(10)
                  .minFontSize(9)
                  .maxFontSize(10)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.theme.coralDeep)
                  .backgroundColor(this.theme.coralSoft)
                  .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                  .borderRadius(AppMetrics.RADIUS_PILL)
                  .maxLines(1)
                  .flexShrink(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              Blank()
              Text('复制日程')
                .fontSize(11)
                .minFontSize(10)
                .maxFontSize(11)
                .maxLines(1)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.theme.sageDeep)
                .backgroundColor(this.theme.sageSoft)
                .constraintSize({ minHeight: 40, minWidth: 48 })
                .textAlign(TextAlign.Center)
                .padding({ left: 12, right: 12, top: 6, bottom: 6 })
                .borderRadius(AppMetrics.RADIUS_PILL)
                .accessibilityText('复制未来周期日程提醒')
                .onClick(() => {
                  this.onCopyUpcomingSchedule();
                })
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)

            ForEach(this.upcomingPredictions, (pred: PredictedCycle) => {
              Row({ space: 8 }) {
                Column({ space: 3 }) {
                  Text(`预计经期 ${DateUtil.formatShortChinese(pred.periodStart)} — ${DateUtil.formatShortChinese(pred.periodEnd)}`)
                    .fontSize(13)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.theme.inkPrimary)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(this.showFertile
                    ? `易孕窗 ${DateUtil.formatShortChinese(pred.fertileStart)}–${DateUtil.formatShortChinese(pred.fertileEnd)} · 排卵 ${DateUtil.formatShortChinese(pred.ovulationDate)}`
                    : `预计持续 ${DateUtil.diffDays(pred.periodStart, pred.periodEnd) + 1} 天`)
                    .fontSize(11)
                    .fontColor(this.theme.inkSecondary)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)

                Text('查看 ›')
                  .fontSize(11)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.theme.coralDeep)
                  .maxLines(1)
              }
              .width('100%')
              .constraintSize({ minHeight: 44 })
              .padding({ left: 12, right: 12, top: 8, bottom: 8 })
              .backgroundColor(this.theme.bgSoft)
              .borderRadius(AppMetrics.RADIUS_MD)
              .alignItems(VerticalAlign.Center)
              .accessibilityGroup(true)
              .accessibilityText(`跳转到预计经期 ${DateUtil.formatShortChinese(pred.periodStart)}`)
              .onClick(() => {
                this.onSelectDate(pred.periodStart);
              })
            }, (pred: PredictedCycle) => `pred_${pred.cycleIndex}_${pred.periodStart}_${pred.ovulationDate}_${this.showFertile}_${this.theme.id}_${this.theme.isDark}`)
          }
          .width('100%')
          .padding(16)
          .backgroundColor(this.theme.bgCard)
          .borderRadius(AppMetrics.RADIUS_LG)
          .border({ width: 1, color: this.theme.borderLight })
        }

        Blank().height(16)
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
