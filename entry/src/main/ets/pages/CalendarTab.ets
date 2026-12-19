import {
  DailyLog,
  DayCalendarInfo,
  IntimacyType,
  LhTestResult,
  MucusType,
  SYMPTOM_OPTIONS,
  TrackingMode
} from '../model/CycleModels';
import { DateUtil } from '../domain/DateUtil';
import { MonthCalendarView } from '../components/MonthCalendarView';
import { AppColors, AppMetrics } from '../theme/AppTheme';

@Component
struct DayDetailRow {
  @Prop label: string = '';
  @Prop value: string = '';
  @Prop accent: string = AppColors.INK_PRIMARY;

  build() {
    Row() {
      Text(this.label)
        .fontSize(13)
        .fontColor(AppColors.INK_SECONDARY)
      Blank()
      Text(this.value)
        .fontSize(13)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.accent)
    }
    .width('100%')
    .padding({ top: 6, bottom: 6 })
  }
}

/**
 * 「日历」标签页
 * 完整月视图预测与单日详情卡片，支持快速开关某日经期或编辑完整记录。
 */
@Component
export struct CalendarTab {
  @Prop year: number = 2026;
  @Prop month: number = 12;
  @Prop selectedDate: string = '';
  @Prop cells: DayCalendarInfo[] = [];
  @Prop selectedLog: DailyLog = new DailyLog('');
  @Prop mode: TrackingMode = TrackingMode.PERIOD;

  onPrevMonth: () => void = () => {};
  onNextMonth: () => void = () => {};
  onJumpToday: () => void = () => {};
  onSelectDate: (date: string) => void = (_d: string) => {};
  onTogglePeriodOnSelected: () => void = () => {};
  onOpenSheetForSelected: () => void = () => {};

  private findSelectedCell(): DayCalendarInfo | null {
    for (let i = 0; i < this.cells.length; i++) {
      if (this.cells[i].date === this.selectedDate) {
        return this.cells[i];
      }
    }
    return null;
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
      return AppColors.STONE;
    }
    if (cell.isRecordedPeriod || cell.isPredictedPeriod) {
      return AppColors.CORAL;
    }
    if (cell.isOvulation) {
      return AppColors.AMBER;
    }
    if (cell.isFertile) {
      return AppColors.SAGE;
    }
    return AppColors.STONE;
  }

  private symptomNames(): string {
    const names: string[] = [];
    for (let i = 0; i < this.selectedLog.symptoms.length; i++) {
      const code: string = this.selectedLog.symptoms[i];
      for (let j = 0; j < SYMPTOM_OPTIONS.length; j++) {
        if (SYMPTOM_OPTIONS[j].code === code) {
          names.push(SYMPTOM_OPTIONS[j].label);
          break;
        }
      }
    }
    return names.join('、');
  }

  private lhText(): string {
    switch (this.selectedLog.lhResult) {
      case LhTestResult.NEGATIVE:
        return '阴性';
      case LhTestResult.WEAK:
        return '弱阳';
      case LhTestResult.POSITIVE:
        return '阳性';
      case LhTestResult.PEAK:
        return '强阳';
      default:
        return '';
    }
  }

  private mucusText(): string {
    switch (this.selectedLog.mucus) {
      case MucusType.DRY:
        return '干燥';
      case MucusType.STICKY:
        return '粘稠';
      case MucusType.CREAMY:
        return '乳状';
      case MucusType.EGGWHITE:
        return '蛋清拉丝';
      default:
        return '';
    }
  }

  build() {
    Scroll() {
      Column({ space: AppMetrics.SECTION_GAP }) {
        // 顶部标题
        Row() {
          Text('周期日历')
            .fontSize(22)
            .fontWeight(FontWeight.Bold)
            .fontColor(AppColors.INK_PRIMARY)
          Blank()
          Text(this.mode === TrackingMode.CONCEPTION ? '备孕视图' : '经期视图')
            .fontSize(12)
            .fontColor(this.mode === TrackingMode.CONCEPTION ? AppColors.SAGE_DEEP : AppColors.CORAL_DEEP)
            .backgroundColor(this.mode === TrackingMode.CONCEPTION ? AppColors.SAGE_SOFT : AppColors.CORAL_SOFT)
            .padding({ left: 10, right: 10, top: 4, bottom: 4 })
            .borderRadius(AppMetrics.RADIUS_PILL)
        }
        .width('100%')
        .padding({ top: 6 })

        // 月视图网格
        MonthCalendarView({
          year: this.year,
          month: this.month,
          selectedDate: this.selectedDate,
          cells: this.cells,
          onPrevMonth: this.onPrevMonth,
          onNextMonth: this.onNextMonth,
          onJumpToday: this.onJumpToday,
          onSelectDate: this.onSelectDate
        })

        // 选中日期详情卡
        Column({ space: 10 }) {
          Row({ space: 10 }) {
            Column({ space: 4 }) {
              Row({ space: 8 }) {
                Text(DateUtil.formatShortChinese(this.selectedDate) + ' ' + DateUtil.weekdayLabel(this.selectedDate))
                  .fontSize(16)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(AppColors.INK_PRIMARY)
                  .maxLines(1)

                Text(this.phaseTagText(this.findSelectedCell()))
                  .fontSize(11)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(AppColors.INK_ON_ACCENT)
                  .backgroundColor(this.phaseTagColor(this.findSelectedCell()))
                  .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                  .borderRadius(AppMetrics.RADIUS_PILL)
                  .maxLines(1)
              }
              Text(this.selectedDate)
                .fontSize(11)
                .fontColor(AppColors.INK_MUTED)
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            Button('编辑记录')
              .height(34)
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor(AppColors.INK_ON_ACCENT)
              .backgroundColor(AppColors.CORAL)
              .borderRadius(AppMetrics.RADIUS_PILL)
              .onClick(() => {
                this.onOpenSheetForSelected();
              })
          }
          .width('100%')

          // 一键切换经期标记（整行热区响应，避免窄文本难以点中）
          Row({ space: 8 }) {
            Text(this.findSelectedCell()?.isRecordedPeriod ? '当日已标记为经期' : '未标记经期')
              .fontSize(13)
              .fontColor(AppColors.INK_SECONDARY)
              .layoutWeight(1)
            Text(this.findSelectedCell()?.isRecordedPeriod ? '取消当日经期' : '+ 标记当日经期')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(AppColors.CORAL_DEEP)
              .padding({ left: 10, right: 10, top: 6, bottom: 6 })
              .backgroundColor(AppColors.CORAL_SOFT)
              .borderRadius(AppMetrics.RADIUS_PILL)
          }
          .width('100%')
          .constraintSize({ minHeight: 44 })
          .padding({ left: 12, right: 10, top: 6, bottom: 6 })
          .backgroundColor(AppColors.BG_SOFT)
          .borderRadius(AppMetrics.RADIUS_MD)
          .onClick(() => {
            this.onTogglePeriodOnSelected();
          })

          if (this.selectedLog.hasAnyContent()) {
            Column() {
              if (this.selectedLog.bbtTemp >= 35.0) {
                DayDetailRow({
                  label: '基础体温 BBT',
                  value: `${this.selectedLog.bbtTemp.toFixed(2)} ℃`,
                  accent: AppColors.SAGE_DEEP
                })
              }
              if (this.selectedLog.lhResult !== LhTestResult.NONE) {
                DayDetailRow({
                  label: '排卵试纸 LH',
                  value: this.lhText(),
                  accent: AppColors.AMBER
                })
              }
              if (this.selectedLog.intimacy !== IntimacyType.NONE) {
                DayDetailRow({
                  label: '同房记录',
                  value: this.selectedLog.intimacy === IntimacyType.UNPROTECTED ? '无措施 · 备孕' : '有防护',
                  accent: AppColors.CORAL_DEEP
                })
              }
              if (this.selectedLog.mucus !== MucusType.NONE) {
                DayDetailRow({
                  label: '宫颈黏液',
                  value: this.mucusText(),
                  accent: AppColors.SAGE_DEEP
                })
              }
              if (this.selectedLog.symptoms.length > 0) {
                DayDetailRow({
                  label: '身体体感',
                  value: this.symptomNames(),
                  accent: AppColors.INK_PRIMARY
                })
              }
              if (this.selectedLog.note.length > 0) {
                Text(`备注：${this.selectedLog.note}`)
                  .fontSize(12)
                  .fontColor(AppColors.INK_SECONDARY)
                  .width('100%')
                  .padding({ top: 6 })
              }
            }
            .width('100%')
            .padding({ top: 4 })
          } else {
            Text('当日暂无体温、试纸或体感记录，点击右上角「编辑记录」补记。')
              .fontSize(12)
              .fontColor(AppColors.INK_MUTED)
              .width('100%')
              .padding({ top: 4, bottom: 2 })
          }
        }
        .width('100%')
        .padding(16)
        .backgroundColor(AppColors.BG_CARD)
        .borderRadius(AppMetrics.RADIUS_LG)
        .border({ width: 1, color: AppColors.BORDER_LIGHT })

        Blank().height(16)
      }
      .padding({ left: AppMetrics.PAGE_PADDING, right: AppMetrics.PAGE_PADDING, top: 8 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppColors.BG_CANVAS)
    .scrollBar(BarState.Off)
  }
}
