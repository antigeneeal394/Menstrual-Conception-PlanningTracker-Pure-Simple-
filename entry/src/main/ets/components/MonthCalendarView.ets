import {
  BloodColor,
  BloodMetaHelper,
  CalendarViewStyle,
  DayCalendarInfo,
  IntimacyType,
  LhTestResult
} from '../model/CycleModels';
import { DateParts, DateUtil } from '../domain/DateUtil';
import { AppMetrics, ThemePalette, ThemeRegistry } from '../theme/AppTheme';

const WEEKDAY_HEADERS: string[] = ['一', '二', '三', '四', '五', '六', '日'];
const WEEKDAY_FULL_LABELS: string[] = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];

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

@Component
struct DayStatusDots {
  @StorageProp('activeTheme') theme: ThemePalette = ThemeRegistry.defaultLight();
  @Prop bloodColor: BloodColor = BloodColor.NONE;
  @Prop intimacy: IntimacyType = IntimacyType.NONE;
  @Prop hasBbt: boolean = false;
  @Prop lhResult: LhTestResult = LhTestResult.NONE;
  @Prop onPeriodSurface: boolean = false;
  @Prop dotSize: number = 4.5;
  @Prop dotSpace: number = 3;

  build() {
    Row({ space: this.dotSpace }) {
      if (this.bloodColor !== BloodColor.NONE) {
        Row()
          .width(this.dotSize + 0.5)
          .height(this.dotSize + 0.5)
          .borderRadius(3)
          .backgroundColor(BloodMetaHelper.colorSwatch(this.bloodColor))
          .border(this.onPeriodSurface ? { width: 0.8, color: '#CCFFFFFF' } : { width: 0 })
      }
      if (this.intimacy === IntimacyType.UNPROTECTED) {
        Row()
          .width(this.dotSize)
          .height(this.dotSize)
          .borderRadius(3)
          .backgroundColor(this.onPeriodSurface ? this.theme.inkOnAccent : this.theme.coral)
      } else if (this.intimacy === IntimacyType.PROTECTED) {
        Row()
          .width(this.dotSize)
          .height(this.dotSize)
          .borderRadius(3)
          .border({ width: 1, color: this.onPeriodSurface ? this.theme.inkOnAccent : this.theme.stone })
      }
      if (this.hasBbt) {
        Row()
          .width(this.dotSize)
          .height(this.dotSize)
          .borderRadius(3)
          .backgroundColor(this.onPeriodSurface ? '#E2F5E9' : this.theme.sage)
      }
      if (this.lhResult === LhTestResult.POSITIVE || this.lhResult === LhTestResult.PEAK) {
        Row()
          .width(this.dotSize)
          .height(this.dotSize)
          .borderRadius(3)
          .backgroundColor(this.theme.amber)
      }
    }
    .height(6)
    .justifyContent(FlexAlign.Center)
  }
}

/**
 * 交互式经期与备孕日历组件
 * 支持三种展示样式就地切换：
 * 1. CLASSIC（圆点月历）：经典紧凑 6×7 圆形月视图
 * 2. MONTH_CARDS（卡片月历）：每格为独立圆角日历卡，直接展示阶段微标签与状态微点
 * 3. WEEK_CARDS（周卡片）：大尺寸横向滑动单日卡片，一眼纵览本周详情并与下方详情卡同屏展示
 */
@Component
export struct MonthCalendarView {
  @StorageProp('activeTheme') theme: ThemePalette = ThemeRegistry.defaultLight();
  @Prop year: number = 2026;
  @Prop month: number = 12;
  @Prop @Watch('onSelectedDateOrStyleChanged') selectedDate: string = '';
  @Prop cells: DayCalendarInfo[] = [];
  @Prop @Watch('onSelectedDateOrStyleChanged') viewStyle: CalendarViewStyle = CalendarViewStyle.CLASSIC;

  onPrevMonth: () => void = () => {};
  onNextMonth: () => void = () => {};
  onPrevWeek: () => void = () => {};
  onNextWeek: () => void = () => {};
  onJumpToday: () => void = () => {};
  onSelectDate: (date: string) => void = (_date: string) => {};

  private weekScroller: Scroller = new Scroller();
  @State calendarWidth: number = 328;

  private innerGridWidth(): number {
    const padX: number = this.viewStyle === CalendarViewStyle.MONTH_CARDS ? 24 : 32;
    return Math.max(196, this.calendarWidth - padX);
  }

  private classicCircleSize(): number {
    const perCell: number = Math.floor(this.innerGridWidth() / 7);
    return Math.max(28, Math.min(36, perCell - 4));
  }

  private cardGridGap(): number {
    return this.innerGridWidth() < 252 ? 2 : 4;
  }

  private gridRowCount(): number {
    return Math.max(1, Math.ceil(this.cells.length / 7));
  }

  private cardGridHeight(): number {
    const rows: number = this.gridRowCount();
    return rows * 62 + (rows - 1) * 5 + 8;
  }

  private classicGridHeight(): number {
    const rows: number = this.gridRowCount();
    return rows * 50 + (rows - 1) * 4 + 8;
  }

  onSelectedDateOrStyleChanged(): void {
    if (this.viewStyle === CalendarViewStyle.WEEK_CARDS) {
      this.scrollSelectedWeekCardIntoView();
    }
  }

  private scrollSelectedWeekCardIntoView(): void {
    const weekCells: DayCalendarInfo[] = this.getActiveWeekCells();
    let idx: number = 0;
    for (let i = 0; i < weekCells.length; i++) {
      if (weekCells[i].date === this.selectedDate) {
        idx = i;
        break;
      }
    }
    const targetOffset: number = Math.max(0, (idx - 1) * 86);
    try {
      this.weekScroller.scrollTo({ xOffset: targetOffset, yOffset: 0, animation: true });
    } catch (_err) {
      // ignore if scroller is not yet attached
    }
  }

  private getActiveWeekCells(): DayCalendarInfo[] {
    if (this.cells.length < 7) {
      return this.cells;
    }
    let anchorIdx: number = -1;
    for (let i = 0; i < this.cells.length; i++) {
      if (this.cells[i].date === this.selectedDate) {
        anchorIdx = i;
        break;
      }
    }
    if (anchorIdx < 0) {
      for (let i = 0; i < this.cells.length; i++) {
        if (this.cells[i].isToday) {
          anchorIdx = i;
          break;
        }
      }
    }
    if (anchorIdx < 0) {
      for (let i = 0; i < this.cells.length; i++) {
        if (this.cells[i].inCurrentMonth && this.cells[i].dayOfMonth === 1) {
          anchorIdx = i;
          break;
        }
      }
    }
    if (anchorIdx < 0) {
      anchorIdx = 0;
    }
    const rowStart: number = Math.floor(anchorIdx / 7) * 7;
    return this.cells.slice(rowStart, Math.min(rowStart + 7, this.cells.length));
  }

  private weekRangeTitle(): string {
    const weekCells: DayCalendarInfo[] = this.getActiveWeekCells();
    if (weekCells.length === 0) {
      return DateUtil.formatMonthTitle(this.year, this.month);
    }
    const firstParts: DateParts = DateUtil.parseDateParts(weekCells[0].date);
    const lastParts: DateParts = DateUtil.parseDateParts(weekCells[weekCells.length - 1].date);
    if (firstParts.month === lastParts.month) {
      return `${firstParts.month}/${firstParts.day}–${lastParts.day}`;
    }
    return `${firstParts.month}/${firstParts.day}–${lastParts.month}/${lastParts.day}`;
  }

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

  private cardTileBgColor(cell: DayCalendarInfo, isWeekCard: boolean): string {
    if (!isWeekCard && !cell.inCurrentMonth) {
      return '#00000000';
    }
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
    return this.theme.bgSoft;
  }

  private cellTextColor(cell: DayCalendarInfo, ignoreOutOfMonth: boolean = false): string {
    if (!ignoreOutOfMonth && !cell.inCurrentMonth) {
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

  private cellBorderColor(cell: DayCalendarInfo, isCardSurface: boolean = false): string {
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
    if (isCardSurface && cell.inCurrentMonth && !cell.isRecordedPeriod) {
      return this.theme.borderLight;
    }
    return '#00000000';
  }

  private cellBorderWidth(cell: DayCalendarInfo, isCardSurface: boolean = false): number {
    if (cell.date === this.selectedDate) {
      return 1.8;
    }
    if (cell.isOvulation || cell.isPredictedPeriod || cell.isToday) {
      return 1.2;
    }
    if (isCardSurface && cell.inCurrentMonth && !cell.isRecordedPeriod) {
      return 0.8;
    }
    return 0;
  }

  private cellBorderStyle(cell: DayCalendarInfo): BorderStyle {
    if (cell.isPredictedPeriod && cell.date !== this.selectedDate) {
      return BorderStyle.Dashed;
    }
    return BorderStyle.Solid;
  }

  private cardMicroLabel(cell: DayCalendarInfo): string {
    if (!cell.inCurrentMonth) {
      return '';
    }
    if (cell.isRecordedPeriod) {
      return '经期';
    }
    if (cell.isPredictedPeriod) {
      return '预测';
    }
    if (cell.isOvulation) {
      return '排卵';
    }
    if (cell.isPeakFertile) {
      return '高峰';
    }
    if (cell.isFertile) {
      return '易孕';
    }
    if (cell.isToday) {
      return '今天';
    }
    return '';
  }

  private cardMicroLabelColor(cell: DayCalendarInfo): string {
    if (cell.isRecordedPeriod) {
      return this.theme.inkOnAccent;
    }
    if (cell.isPredictedPeriod || cell.isToday) {
      return this.theme.coralDeep;
    }
    if (cell.isOvulation) {
      return this.theme.inkPrimary;
    }
    if (cell.isFertile) {
      return this.theme.sageDeep;
    }
    return this.theme.inkMuted;
  }

  private weekCardPhaseText(cell: DayCalendarInfo): string {
    if (cell.isRecordedPeriod) {
      return '经期';
    }
    if (cell.isPredictedPeriod) {
      return '预测经期';
    }
    if (cell.isOvulation) {
      return '排卵日';
    }
    if (cell.isPeakFertile) {
      return '易孕高峰';
    }
    if (cell.isFertile) {
      return '易孕期';
    }
    return '平稳日';
  }

  private weekCardPhaseBg(cell: DayCalendarInfo): string {
    if (cell.isRecordedPeriod) {
      return this.theme.bgCard;
    }
    if (cell.isPredictedPeriod) {
      return this.theme.bgCard;
    }
    if (cell.isOvulation) {
      return this.theme.amberSoft;
    }
    if (cell.isFertile) {
      return this.theme.bgCard;
    }
    return this.theme.bgCard;
  }

  private weekCardPhaseColor(cell: DayCalendarInfo): string {
    if (cell.isRecordedPeriod) {
      return this.theme.coralDeep;
    }
    if (cell.isPredictedPeriod) {
      return this.theme.coralDeep;
    }
    if (cell.isOvulation) {
      return this.theme.amber;
    }
    if (cell.isFertile) {
      return this.theme.sageDeep;
    }
    return this.theme.inkSecondary;
  }

  private weekCardBorderColor(cell: DayCalendarInfo): string {
    if (cell.date === this.selectedDate) {
      return this.theme.inkPrimary;
    }
    if (cell.isOvulation) {
      return this.theme.amber;
    }
    if (cell.isPredictedPeriod) {
      return this.theme.coralPredictBorder;
    }
    if (cell.isToday || cell.isRecordedPeriod) {
      return this.theme.coral;
    }
    return this.theme.borderLight;
  }

  private weekCardBorderWidth(cell: DayCalendarInfo): number {
    if (cell.date === this.selectedDate) {
      return 2;
    }
    if (cell.isOvulation || cell.isPredictedPeriod || cell.isToday) {
      return 1.2;
    }
    return 1;
  }

  private weekCardSubHint(cell: DayCalendarInfo): string {
    if (cell.bloodColor !== BloodColor.NONE) {
      return BloodMetaHelper.colorLabel(cell.bloodColor);
    }
    if (cell.lhResult === LhTestResult.PEAK) {
      return 'LH强阳';
    }
    if (cell.lhResult === LhTestResult.POSITIVE) {
      return 'LH阳性';
    }
    if (cell.conceptionRate > 0) {
      return `率${cell.conceptionRate}%`;
    }
    if (cell.hasBbt) {
      return '已测温';
    }
    return '轻点记录';
  }

  build() {
    Column({ space: 12 }) {
      // 导航栏（月视图按月切换，周卡片按周切换；圆形符号按钮显式 padding(0) + borderStrong 清晰描边）
      Row({ space: 6 }) {
        Row({ space: 6 }) {
          Button({ type: ButtonType.Circle, stateEffect: true }) {
            Text('‹')
              .fontSize(22)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.theme.inkPrimary)
          }
          .width(40)
          .height(40)
          .padding(0)
          .backgroundColor(this.theme.bgSoft)
          .border({ width: 1.2, color: this.theme.borderStrong })
          .accessibilityText(this.viewStyle === CalendarViewStyle.WEEK_CARDS ? '上一周' : '上个月')
          .onClick(() => {
            if (this.viewStyle === CalendarViewStyle.WEEK_CARDS) {
              this.onPrevWeek();
            } else {
              this.onPrevMonth();
            }
          })

          Text(this.viewStyle === CalendarViewStyle.WEEK_CARDS
            ? this.weekRangeTitle()
            : DateUtil.formatMonthTitle(this.year, this.month))
            .fontSize(this.viewStyle === CalendarViewStyle.WEEK_CARDS ? 14 : 17)
            .minFontSize(11)
            .maxFontSize(this.viewStyle === CalendarViewStyle.WEEK_CARDS ? 14 : 17)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .flexShrink(1)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.theme.inkPrimary)
            .margin({ left: 4, right: 4 })

          Button({ type: ButtonType.Circle, stateEffect: true }) {
            Text('›')
              .fontSize(22)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.theme.inkPrimary)
          }
          .width(40)
          .height(40)
          .padding(0)
          .backgroundColor(this.theme.bgSoft)
          .border({ width: 1.2, color: this.theme.borderStrong })
          .accessibilityText(this.viewStyle === CalendarViewStyle.WEEK_CARDS ? '下一周' : '下个月')
          .onClick(() => {
            if (this.viewStyle === CalendarViewStyle.WEEK_CARDS) {
              this.onNextWeek();
            } else {
              this.onNextMonth();
            }
          })
        }
        .layoutWeight(1)
        .alignItems(VerticalAlign.Center)

        Text('回今天')
          .fontSize(12)
          .minFontSize(10)
          .maxFontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.theme.coralDeep)
          .backgroundColor(this.theme.coralSoft)
          .constraintSize({ minHeight: 40 })
          .textAlign(TextAlign.Center)
          .padding({ left: 12, right: 12, top: 8, bottom: 8 })
          .borderRadius(AppMetrics.RADIUS_PILL)
          .maxLines(1)
          .onClick(() => {
            this.onJumpToday();
          })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      if (this.viewStyle === CalendarViewStyle.WEEK_CARDS) {
        // 样式 3：周卡片（横向滑动大卡片，与下方详情卡一屏呈现）
        Scroll(this.weekScroller) {
          Row({ space: 8 }) {
            ForEach(this.getActiveWeekCells(), (cell: DayCalendarInfo, idx: number) => {
              Column({ space: 5 }) {
                Row({ space: 4 }) {
                  Text(WEEKDAY_FULL_LABELS[idx % 7])
                    .fontSize(11)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(cell.isRecordedPeriod ? this.theme.inkOnAccent : this.theme.inkSecondary)
                  if (cell.isToday) {
                    Text('今')
                      .fontSize(9)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(cell.isRecordedPeriod ? this.theme.coralDeep : this.theme.inkOnAccent)
                      .backgroundColor(cell.isRecordedPeriod ? this.theme.inkOnAccent : this.theme.coral)
                      .padding({ left: 4, right: 4, top: 1, bottom: 1 })
                      .borderRadius(6)
                  }
                }
                .justifyContent(FlexAlign.Center)

                Row({ space: 2 }) {
                  Text(`${cell.dayOfMonth}`)
                    .fontSize(22)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(this.cellTextColor(cell, true))
                  if (cell.isOvulation) {
                    Text('✦')
                      .fontSize(10)
                      .fontColor(this.theme.amber)
                      .accessibilityLevel('no')
                  }
                }
                .alignItems(VerticalAlign.Top)

                Text(this.weekCardPhaseText(cell))
                  .fontSize(10)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.weekCardPhaseColor(cell))
                  .backgroundColor(this.weekCardPhaseBg(cell))
                  .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                  .borderRadius(AppMetrics.RADIUS_PILL)
                  .maxLines(1)
                  .minFontSize(9)
                  .maxFontSize(10)

                Text(this.weekCardSubHint(cell))
                  .fontSize(10)
                  .fontColor(cell.isRecordedPeriod ? this.theme.inkOnAccent : this.theme.inkPrimary)
                  .maxLines(1)
                  .minFontSize(9)
                  .maxFontSize(10)

                DayStatusDots({
                  bloodColor: cell.bloodColor,
                  intimacy: cell.intimacy,
                  hasBbt: cell.hasBbt,
                  lhResult: cell.lhResult,
                  onPeriodSurface: cell.isRecordedPeriod,
                  dotSize: 5,
                  dotSpace: 3
                })
              }
              .width(78)
              .constraintSize({ minHeight: 118 })
              .padding({ left: 6, right: 6, top: 9, bottom: 8 })
              .justifyContent(FlexAlign.SpaceBetween)
              .alignItems(HorizontalAlign.Center)
              .backgroundColor(this.cardTileBgColor(cell, true))
              .borderRadius(AppMetrics.RADIUS_MD)
              .border({
                width: this.weekCardBorderWidth(cell),
                color: this.weekCardBorderColor(cell),
                style: this.cellBorderStyle(cell)
              })
              .onClick(() => {
                this.onSelectDate(cell.date);
              })
            }, (cell: DayCalendarInfo) =>
              `wkcard_${cell.date}_${cell.isToday}_${cell.isRecordedPeriod}_${cell.isPredictedPeriod}_${cell.isFertile}_${cell.isPeakFertile}_${cell.isOvulation}_${cell.conceptionRate}_${cell.intimacy}_${cell.hasBbt}_${cell.lhResult}_${cell.bloodColor}_${this.selectedDate === cell.date}_${this.theme.id}_${this.theme.isDark}`
            )
          }
          .padding({ left: 2, right: 2, top: 2, bottom: 4 })
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .nestedScroll({
          scrollForward: NestedScrollMode.SELF_FIRST,
          scrollBackward: NestedScrollMode.SELF_FIRST
        })
        .width('100%')
        .onAppear(() => {
          this.scrollSelectedWeekCardIntoView();
        })
      } else {
        // 星期表头（圆点月历 & 卡片月历共用）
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

        if (this.viewStyle === CalendarViewStyle.MONTH_CARDS) {
          // 样式 2：卡片月历（每格独立圆角卡片，直接展示阶段微标签 + 状态微点）
          Grid() {
            ForEach(this.cells, (cell: DayCalendarInfo) => {
              GridItem() {
                Column({ space: 2 }) {
                  Row({ space: 1 }) {
                    Text(`${cell.dayOfMonth}`)
                      .fontSize(13)
                      .minFontSize(10)
                      .maxFontSize(13)
                      .fontWeight(cell.isToday || cell.date === this.selectedDate || cell.isRecordedPeriod
                        ? FontWeight.Bold
                        : FontWeight.Medium)
                      .fontColor(this.cellTextColor(cell))
                      .maxLines(1)
                    if (cell.isOvulation && cell.inCurrentMonth) {
                      Text('✦')
                        .fontSize(9)
                        .fontColor(this.theme.amber)
                        .hitTestBehavior(HitTestMode.None)
                        .accessibilityLevel('no')
                    }
                  }
                  .justifyContent(FlexAlign.Center)

                  Text(this.cardMicroLabel(cell))
                    .fontSize(9)
                    .minFontSize(9)
                    .maxFontSize(9)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.cardMicroLabelColor(cell))
                    .constraintSize({ minHeight: 13 })

                  DayStatusDots({
                    bloodColor: cell.bloodColor,
                    intimacy: cell.intimacy,
                    hasBbt: cell.hasBbt,
                    lhResult: cell.lhResult,
                    onPeriodSurface: cell.isRecordedPeriod,
                    dotSize: 4.5,
                    dotSpace: 2.5
                  })
                }
                .width('100%')
                .height(62)
                .padding({ top: 5, bottom: 5, left: 1, right: 1 })
                .justifyContent(FlexAlign.SpaceBetween)
                .alignItems(HorizontalAlign.Center)
                .backgroundColor(this.cardTileBgColor(cell, false))
                .borderRadius(10)
                .border({
                  width: this.cellBorderWidth(cell, true),
                  color: this.cellBorderColor(cell, true),
                  style: this.cellBorderStyle(cell)
                })
                .onClick(() => {
                  this.onSelectDate(cell.date);
                })
              }
            }, (cell: DayCalendarInfo) =>
              `mcard_${cell.date}_${cell.inCurrentMonth}_${cell.isToday}_${cell.isRecordedPeriod}_${cell.isPredictedPeriod}_${cell.isFertile}_${cell.isPeakFertile}_${cell.isOvulation}_${cell.intimacy}_${cell.hasBbt}_${cell.lhResult}_${cell.bloodColor}_${this.selectedDate === cell.date}_${this.theme.id}_${this.theme.isDark}`
            )
          }
          .columnsTemplate('1fr 1fr 1fr 1fr 1fr 1fr 1fr')
          .columnsGap(this.cardGridGap())
          .rowsGap(5)
          .scrollBar(BarState.Off)
          .enableScrollInteraction(false)
          .width('100%')
          .height(this.cardGridHeight())
        } else {
          // 样式 1：经典圆点 6×7 日期网格（圆圈按容器宽度自适应，兼容 280-460vp 全部手机屏宽）
          Grid() {
            ForEach(this.cells, (cell: DayCalendarInfo) => {
              GridItem() {
                Column({ space: 2 }) {
                  Stack({ alignContent: Alignment.Center }) {
                    Column()
                      .width(this.classicCircleSize())
                      .height(this.classicCircleSize())
                      .borderRadius(this.classicCircleSize() / 2)
                      .backgroundColor(this.cellBgColor(cell))
                      .border({
                        width: this.cellBorderWidth(cell, false),
                        color: this.cellBorderColor(cell, false),
                        style: this.cellBorderStyle(cell)
                      })

                    Text(`${cell.dayOfMonth}`)
                      .fontSize(this.classicCircleSize() < 32 ? 12 : 14)
                      .minFontSize(10)
                      .maxFontSize(14)
                      .maxLines(1)
                      .fontWeight(cell.isToday || cell.date === this.selectedDate || cell.isRecordedPeriod
                        ? FontWeight.Bold
                        : FontWeight.Medium)
                      .fontColor(this.cellTextColor(cell))

                    if (cell.isOvulation && cell.inCurrentMonth) {
                      Text('✦')
                        .fontSize(9)
                        .fontColor(this.theme.amber)
                        .position({ x: this.classicCircleSize() - 11, y: 0 })
                        .hitTestBehavior(HitTestMode.None)
                        .accessibilityLevel('no')
                    }
                  }
                  .width(this.classicCircleSize())
                  .height(this.classicCircleSize())

                  // 底部状态微点（经血色点 / 同房 / 体温 / 排卵试纸）
                  DayStatusDots({
                    bloodColor: cell.bloodColor,
                    intimacy: cell.intimacy,
                    hasBbt: cell.hasBbt,
                    lhResult: cell.lhResult,
                    onPeriodSurface: false,
                    dotSize: 4.5,
                    dotSpace: 3
                  })
                }
                .width('100%')
                .height(50)
                .justifyContent(FlexAlign.Center)
                .alignItems(HorizontalAlign.Center)
                .onClick(() => {
                  this.onSelectDate(cell.date);
                })
              }
            }, (cell: DayCalendarInfo) =>
              `classic_${cell.date}_${cell.inCurrentMonth}_${cell.isToday}_${cell.isRecordedPeriod}_${cell.isPredictedPeriod}_${cell.isFertile}_${cell.isPeakFertile}_${cell.isOvulation}_${cell.intimacy}_${cell.hasBbt}_${cell.lhResult}_${cell.bloodColor}_${this.selectedDate === cell.date}_${this.classicCircleSize()}_${this.theme.id}_${this.theme.isDark}`
            )
          }
          .columnsTemplate('1fr 1fr 1fr 1fr 1fr 1fr 1fr')
          .rowsGap(4)
          .scrollBar(BarState.Off)
          .enableScrollInteraction(false)
          .width('100%')
          .height(this.classicGridHeight())
        }
      }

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
    .padding(this.viewStyle === CalendarViewStyle.MONTH_CARDS ? 12 : 16)
    .backgroundColor(this.theme.bgCard)
    .borderRadius(AppMetrics.RADIUS_LG)
    .border({ width: 1, color: this.theme.borderLight })
    .onAreaChange((_oldVal: Area, newVal: Area) => {
      const nw: number = Number(newVal.width);
      if (nw > 0 && Math.abs(nw - this.calendarWidth) >= 4) {
        this.calendarWidth = nw;
      }
    })
  }
}
