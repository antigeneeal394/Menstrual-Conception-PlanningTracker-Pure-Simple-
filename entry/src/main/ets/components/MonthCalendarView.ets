import { BloodColor, BloodMetaHelper, DayCalendarInfo, IntimacyType, LhTestResult } from '../model/CycleModels';
import { DateUtil } from '../domain/DateUtil';
import { AppMetrics, ThemePalette, ThemeRegistry } from '../theme/AppTheme';

const WEEKDAY_HEADERS: string[] = ['一', '二', '三', '四', '五', '六', '日'];

@Component
struct CalendarLegendDot {
  @StorageProp('activeTheme') theme: ThemePalette = ThemeRegistry.defaultLight();
  @Prop colorHex: string = '';
  @Prop label: string = '';
  @Prop isDashed: boolean = false;

  build() {
    Row({ space: 4 }) {
      Row()
        .width(9)
        .height(9)
        .borderRadius(5)
        .backgroundColor(this.isDashed ? this.theme.coralSoft : this.colorHex)
        .border(this.isDashed
          ? { width: 1, color: this.theme.coralPredictBorder, style: BorderStyle.Dashed }
          : { width: 0 })
      Text(this.label)
        .fontSize(11)
        .fontColor(this.theme.inkSecondary)
    }
    .alignItems(VerticalAlign.Center)
    .margin({ right: 8, bottom: 4 })
  }
}

/**
 * 交互式经期与备孕月视图日历
 * 支持展示已记录经期、预测经期、易孕期、排卵日，以及经血色点/同房/基础体温/排卵试纸标记点。
 */
@Component
export struct MonthCalendarView {
  @StorageProp('activeTheme') theme: ThemePalette = ThemeRegistry.defaultLight();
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
      return this.theme.coral;
    }
    if (cell.isPredictedPeriod) {
      return this.theme.coralSoft;
    }
    if (cell.isOvulation) {
      return this.theme.sageTint;
    }
    if (cell.isFertile) {
      return this.theme.sageSoft;
    }
    return '#00000000';
  }

  private cellTextColor(cell: DayCalendarInfo): string {
    if (!cell.inCurrentMonth) {
      return this.theme.inkDisabled;
    }
    if (cell.isRecordedPeriod) {
      return this.theme.inkOnAccent;
    }
    if (cell.isPredictedPeriod) {
      return this.theme.coralDeep;
    }
    if (cell.isOvulation) {
      return this.theme.sageDeep;
    }
    if (cell.isFertile) {
      return this.theme.sageDeep;
    }
    return this.theme.inkPrimary;
  }

  private cellBorderColor(cell: DayCalendarInfo): string {
    if (cell.date === this.selectedDate) {
      return this.theme.inkPrimary;
    }
    if (cell.isOvulation) {
      return this.theme.amber;
    }
    if (cell.isPredictedPeriod) {
      return this.theme.coralPredictBorder;
    }
    if (cell.isToday) {
      return this.theme.coral;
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

  build() {
    Column({ space: 12 }) {
      // 月份导航栏（圆形符号按钮显式 padding(0) + 子 Text 居中 + 清晰描边，杜绝鸿蒙默认内边距裁切）
      Row() {
        Row({ space: 6 }) {
          Button({ type: ButtonType.Circle, stateEffect: true }) {
            Text('‹')
              .fontSize(22)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.theme.inkPrimary)
          }
          .width(36)
          .height(36)
          .padding(0)
          .backgroundColor(this.theme.bgSoft)
          .border({ width: 1.2, color: this.theme.borderStrong })
          .onClick(() => {
            this.onPrevMonth();
          })

          Text(DateUtil.formatMonthTitle(this.year, this.month))
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.theme.inkPrimary)
            .margin({ left: 6, right: 6 })

          Button({ type: ButtonType.Circle, stateEffect: true }) {
            Text('›')
              .fontSize(22)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.theme.inkPrimary)
          }
          .width(36)
          .height(36)
          .padding(0)
          .backgroundColor(this.theme.bgSoft)
          .border({ width: 1.2, color: this.theme.borderStrong })
          .onClick(() => {
            this.onNextMonth();
          })
        }
        .alignItems(VerticalAlign.Center)

        Blank()

        Text('回今天')
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.theme.coralDeep)
          .backgroundColor(this.theme.coralSoft)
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
            .fontColor(this.theme.inkMuted)
        }, (wk: string) => `${wk}_${this.theme.id}_${this.theme.isDark}`)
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
                    .fontColor(this.theme.amber)
                    .position({ x: 24, y: 1 })
                    .hitTestBehavior(HitTestMode.None)
                }
              }
              .width(36)
              .height(36)

              // 底部状态微点（经血色点 / 同房 / 体温 / 排卵试纸）
              Row({ space: 3 }) {
                if (cell.bloodColor !== BloodColor.NONE) {
                  Row()
                    .width(5)
                    .height(5)
                    .borderRadius(3)
                    .backgroundColor(BloodMetaHelper.colorSwatch(cell.bloodColor))
                }

                if (cell.intimacy === IntimacyType.UNPROTECTED) {
                  Row()
                    .width(4.5)
                    .height(4.5)
                    .borderRadius(3)
                    .backgroundColor(this.theme.coral)
                } else if (cell.intimacy === IntimacyType.PROTECTED) {
                  Row()
                    .width(4.5)
                    .height(4.5)
                    .borderRadius(3)
                    .border({ width: 1, color: this.theme.stone })
                }

                if (cell.hasBbt) {
                  Row()
                    .width(4.5)
                    .height(4.5)
                    .borderRadius(3)
                    .backgroundColor(this.theme.sage)
                }

                if (cell.lhResult === LhTestResult.POSITIVE || cell.lhResult === LhTestResult.PEAK) {
                  Row()
                    .width(4.5)
                    .height(4.5)
                    .borderRadius(3)
                    .backgroundColor(this.theme.amber)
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
          `${cell.date}_${cell.isRecordedPeriod}_${cell.isPredictedPeriod}_${cell.isFertile}_${cell.isOvulation}_${cell.intimacy}_${cell.hasBbt}_${cell.lhResult}_${cell.bloodColor}_${this.selectedDate === cell.date}_${this.theme.id}_${this.theme.isDark}`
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
        CalendarLegendDot({ colorHex: this.theme.coral, label: '经期' })
        CalendarLegendDot({ colorHex: this.theme.coralSoft, label: '预测经期', isDashed: true })
        CalendarLegendDot({ colorHex: this.theme.sage, label: '易孕期' })
        CalendarLegendDot({ colorHex: this.theme.amber, label: '排卵/强阳' })
        CalendarLegendDot({ colorHex: '#C93B3B', label: '血色/同房' })
      }
      .width('100%')
      .padding({ top: 8, left: 4, right: 4 })
      .border({ width: { top: 1 }, color: this.theme.divider })
    }
    .width('100%')
    .padding(16)
    .backgroundColor(this.theme.bgCard)
    .borderRadius(AppMetrics.RADIUS_LG)
    .border({ width: 1, color: this.theme.borderLight })
  }
}
