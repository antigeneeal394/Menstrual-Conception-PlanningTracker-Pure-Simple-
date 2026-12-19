import { DayCalendarInfo, IntimacyType, LhTestResult } from '../model/CycleModels';
import { DateUtil } from '../domain/DateUtil';
import { AppColors, AppMetrics } from '../theme/AppTheme';

const WEEKDAY_HEADERS: string[] = ['一', '二', '三', '四', '五', '六', '日'];

/**
 * 交互式经期与备孕月视图日历
 * 支持展示已记录经期、预测经期、易孕期、排卵日，以及同房/基础体温/排卵试纸标记点。
 */
@Component
export struct MonthCalendarView {
  @Prop year: number = 2026;
  @Prop month: number = 12;
  @Prop selectedDate: string = '';
  @Prop cells: DayCalendarInfo[] = [];

  onPrevMonth: () => void = () => {};
  onNextMonth: () => void = () => {};
  onJumpToday: () => void = () => {};
  onSelectDate: (date: string) => void = (_date: string) => {};

  private cellBgColor(cell: DayCalendarInfo): string {
    if (cell.isRecordedPeriod) {
      return AppColors.CORAL;
    }
    if (cell.isPredictedPeriod) {
      return AppColors.CORAL_SOFT;
    }
    if (cell.isOvulation) {
      return AppColors.SAGE_TINT;
    }
    if (cell.isFertile) {
      return AppColors.SAGE_SOFT;
    }
    return '#00000000';
  }

  private cellTextColor(cell: DayCalendarInfo): string {
    if (!cell.inCurrentMonth) {
      return '#CFC7C1';
    }
    if (cell.isRecordedPeriod) {
      return AppColors.INK_ON_ACCENT;
    }
    if (cell.isPredictedPeriod) {
      return AppColors.CORAL_DEEP;
    }
    if (cell.isOvulation) {
      return AppColors.SAGE_DEEP;
    }
    if (cell.isFertile) {
      return AppColors.SAGE_DEEP;
    }
    return AppColors.INK_PRIMARY;
  }

  private cellBorderColor(cell: DayCalendarInfo): string {
    if (cell.date === this.selectedDate) {
      return AppColors.INK_PRIMARY;
    }
    if (cell.isOvulation) {
      return AppColors.AMBER;
    }
    if (cell.isPredictedPeriod) {
      return AppColors.CORAL_PREDICT_BORDER;
    }
    if (cell.isToday) {
      return AppColors.CORAL;
    }
    return '#00000000';
  }

  private cellBorderWidth(cell: DayCalendarInfo): number {
    if (cell.date === this.selectedDate) {
      return 1.8;
    }
    if (cell.isOvulation || cell.isPredictedPeriod || cell.isToday) {
      return 1.2;
    }
    return 0;
  }

  private cellBorderStyle(cell: DayCalendarInfo): BorderStyle {
    if (cell.isPredictedPeriod && cell.date !== this.selectedDate) {
      return BorderStyle.Dashed;
    }
    return BorderStyle.Solid;
  }

  @Builder
  private LegendDot(colorHex: string, label: string, isDashed: boolean = false) {
    Row({ space: 4 }) {
      Row()
        .width(9)
        .height(9)
        .borderRadius(5)
        .backgroundColor(isDashed ? AppColors.CORAL_SOFT : colorHex)
        .border(isDashed ? { width: 1, color: AppColors.CORAL_PREDICT_BORDER, style: BorderStyle.Dashed } : { width: 0 })
      Text(label)
        .fontSize(11)
        .fontColor(AppColors.INK_SECONDARY)
    }
    .alignItems(VerticalAlign.Center)
    .margin({ right: 8, bottom: 4 })
  }

  build() {
    Column({ space: 12 }) {
      // 月份导航栏
      Row() {
        Row({ space: 6 }) {
          Button('‹')
            .width(34)
            .height(34)
            .fontSize(20)
            .fontColor(AppColors.INK_PRIMARY)
            .backgroundColor(AppColors.BG_SOFT)
            .borderRadius(17)
            .onClick(() => {
              this.onPrevMonth();
            })

          Text(DateUtil.formatMonthTitle(this.year, this.month))
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor(AppColors.INK_PRIMARY)
            .margin({ left: 6, right: 6 })

          Button('›')
            .width(34)
            .height(34)
            .fontSize(20)
            .fontColor(AppColors.INK_PRIMARY)
            .backgroundColor(AppColors.BG_SOFT)
            .borderRadius(17)
            .onClick(() => {
              this.onNextMonth();
            })
        }
        .alignItems(VerticalAlign.Center)

        Blank()

        Text('回今天')
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor(AppColors.CORAL_DEEP)
          .backgroundColor(AppColors.CORAL_SOFT)
          .padding({ left: 11, right: 11, top: 6, bottom: 6 })
          .borderRadius(AppMetrics.RADIUS_PILL)
          .onClick(() => {
            this.onJumpToday();
          })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      // 星期表头
      Row() {
        ForEach(WEEKDAY_HEADERS, (wk: string) => {
          Text(wk)
            .layoutWeight(1)
            .textAlign(TextAlign.Center)
            .fontSize(12)
            .fontColor(AppColors.INK_MUTED)
        }, (wk: string) => wk)
      }
      .width('100%')

      // 6x7 日期网格（关闭内部滚动避免与外层 Scroll 手势冲突）
      Grid() {
        ForEach(this.cells, (cell: DayCalendarInfo) => {
          GridItem() {
            Column({ space: 2 }) {
              Stack({ alignContent: Alignment.Center }) {
                Column()
                  .width(36)
                  .height(36)
                  .borderRadius(18)
                  .backgroundColor(this.cellBgColor(cell))
                  .border({
                    width: this.cellBorderWidth(cell),
                    color: this.cellBorderColor(cell),
                    style: this.cellBorderStyle(cell)
                  })

                Text(`${cell.dayOfMonth}`)
                  .fontSize(14)
                  .fontWeight(cell.isToday || cell.date === this.selectedDate || cell.isRecordedPeriod
                    ? FontWeight.Bold
                    : FontWeight.Medium)
                  .fontColor(this.cellTextColor(cell))

                if (cell.isOvulation && cell.inCurrentMonth) {
                  Text('✦')
                    .fontSize(8)
                    .fontColor(AppColors.AMBER)
                    .position({ x: 24, y: 1 })
                    .hitTestBehavior(HitTestMode.None)
                }
              }
              .width(36)
              .height(36)

              // 底部状态微点（同房 / 体温 / 排卵试纸）
              Row({ space: 3 }) {
                if (cell.intimacy === IntimacyType.UNPROTECTED) {
                  Row()
                    .width(4.5)
                    .height(4.5)
                    .borderRadius(3)
                    .backgroundColor(AppColors.CORAL)
                } else if (cell.intimacy === IntimacyType.PROTECTED) {
                  Row()
                    .width(4.5)
                    .height(4.5)
                    .borderRadius(3)
                    .border({ width: 1, color: AppColors.STONE })
                }

                if (cell.hasBbt) {
                  Row()
                    .width(4.5)
                    .height(4.5)
                    .borderRadius(3)
                    .backgroundColor(AppColors.SAGE)
                }

                if (cell.lhResult === LhTestResult.POSITIVE || cell.lhResult === LhTestResult.PEAK) {
                  Row()
                    .width(4.5)
                    .height(4.5)
                    .borderRadius(3)
                    .backgroundColor(AppColors.AMBER)
                }
              }
              .height(6)
              .justifyContent(FlexAlign.Center)
            }
            .width('100%')
            .height(48)
            .justifyContent(FlexAlign.Center)
            .alignItems(HorizontalAlign.Center)
            .onClick(() => {
              this.onSelectDate(cell.date);
            })
          }
        }, (cell: DayCalendarInfo) =>
          `${cell.date}_${cell.isRecordedPeriod}_${cell.isPredictedPeriod}_${cell.isFertile}_${cell.isOvulation}_${cell.intimacy}_${cell.hasBbt}_${cell.lhResult}_${this.selectedDate === cell.date}`
        )
      }
      .columnsTemplate('1fr 1fr 1fr 1fr 1fr 1fr 1fr')
      .rowsGap(4)
      .scrollBar(BarState.Off)
      .enableScrollInteraction(false)
      .width('100%')
      .height(320)

      // 图例行
      Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
        this.LegendDot(AppColors.CORAL, '经期')
        this.LegendDot(AppColors.CORAL_SOFT, '预测经期', true)
        this.LegendDot(AppColors.SAGE, '易孕期')
        this.LegendDot(AppColors.AMBER, '排卵/强阳')
        this.LegendDot(AppColors.CORAL_DEEP, '同房点')
      }
      .width('100%')
      .padding({ top: 8, left: 4, right: 4 })
      .border({ width: { top: 1 }, color: AppColors.DIVIDER })
    }
    .width('100%')
    .padding(16)
    .backgroundColor(AppColors.BG_CARD)
    .borderRadius(AppMetrics.RADIUS_LG)
    .border({ width: 1, color: AppColors.BORDER_LIGHT })
  }
}
