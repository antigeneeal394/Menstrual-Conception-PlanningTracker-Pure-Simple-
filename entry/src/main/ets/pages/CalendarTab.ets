import {
  BloodColor,
  BloodMetaHelper,
  BloodTexture,
  CalendarViewStyle,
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
  @Prop selectedDate: string = '';
  @Prop cells: DayCalendarInfo[] = [];
  @Prop selectedLog: DailyLog = new DailyLog('');
  @Prop mode: TrackingMode = TrackingMode.PERIOD;
  @Prop calendarViewStyle: CalendarViewStyle = CalendarViewStyle.CLASSIC;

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

  private findSelectedCell(): DayCalendarInfo | null {
    for (let i = 0; i < this.cells.length; i++) {
      if (this.cells[i].date === this.selectedDate) {
        return this.cells[i];
      }
    }
    return null;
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
    if (this.selectedLog.flowLevel > 0) {
      const flows: string[] = ['', '点滴', '偏少', '适中', '偏多'];
      parts.push(`经量${flows[this.selectedLog.flowLevel]}`);
    }
    if (this.selectedLog.painLevel > 0) {
      const pains: string[] = ['', '轻微痛经', '中度痛经', '明显痛经'];
      parts.push(pains[this.selectedLog.painLevel]);
    }
    return parts.join(' · ');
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
              .height(34)
              .textAlign(TextAlign.Center)
              .fontSize(12)
              .minFontSize(11)
              .maxFontSize(12)
              .maxLines(1)
              .fontWeight(this.calendarViewStyle === opt.value ? FontWeight.Bold : FontWeight.Medium)
              .fontColor(this.calendarViewStyle === opt.value ? this.theme.inkOnAccent : this.theme.inkSecondary)
              .backgroundColor(this.calendarViewStyle === opt.value ? this.theme.coral : '#00000000')
              .borderRadius(AppMetrics.RADIUS_PILL)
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
                Text(DateUtil.formatShortChinese(this.selectedDate) + ' ' + DateUtil.weekdayLabel(this.selectedDate))
                  .fontSize(16)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.theme.inkPrimary)
                  .maxLines(1)

                Text(this.phaseTagText(this.findSelectedCell()))
                  .fontSize(11)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.theme.inkOnAccent)
                  .backgroundColor(this.phaseTagColor(this.findSelectedCell()))
                  .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                  .borderRadius(AppMetrics.RADIUS_PILL)
                  .maxLines(1)
              }
              Row({ space: 8 }) {
                Text(this.selectedDate)
                  .fontSize(11)
                  .fontColor(this.theme.inkMuted)
                  .maxLines(1)
                if (this.mode !== TrackingMode.PREGNANCY && (this.findSelectedCell()?.conceptionRate ?? 0) > 0) {
                  Text(`估算受孕率 ${this.findSelectedCell()?.conceptionRate ?? 0}%`)
                    .fontSize(11)
                    .fontWeight(FontWeight.Medium)
                    .fontColor((this.findSelectedCell()?.conceptionRate ?? 0) >= 15 ? this.theme.sageDeep : this.theme.inkSecondary)
                    .maxLines(1)
                }
              }
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            Button('编辑记录')
              .height(34)
              .padding({ left: 14, right: 14 })
              .fontSize(12)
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
              Text(this.findSelectedCell()?.isRecordedPeriod ? '当日已标记为经期' : '未标记经期')
                .fontSize(13)
                .fontColor(this.theme.inkSecondary)
                .layoutWeight(1)
              Text(this.findSelectedCell()?.isRecordedPeriod ? '取消当日经期' : '+ 标记当日经期')
                .fontSize(13)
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
                .height(36)
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.theme.coralDeep)
                .backgroundColor(this.theme.coralSoft)
                .borderRadius(AppMetrics.RADIUS_MD)
                .onClick(() => {
                  this.onStartPeriodOnSelected();
                })

              Button('这天大姨妈走了')
                .layoutWeight(1)
                .height(36)
                .fontSize(12)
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
                  value: this.lhText(),
                  accent: this.theme.amber
                })
              }
              if (this.selectedLog.intimacy !== IntimacyType.NONE) {
                DayDetailRow({
                  label: '同房记录',
                  value: this.selectedLog.intimacy === IntimacyType.UNPROTECTED ? '无措施 · 备孕' : '有防护',
                  accent: this.theme.coralDeep
                })
              }
              if (this.selectedLog.mucus !== MucusType.NONE) {
                DayDetailRow({
                  label: '宫颈黏液',
                  value: this.mucusText(),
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
              if (this.selectedLog.symptoms.length > 0) {
                DayDetailRow({
                  label: '身体体感',
                  value: this.symptomNames(),
                  accent: this.theme.inkPrimary
                })
              }
              if (this.selectedLog.note.length > 0) {
                Text(`备注：${this.selectedLog.note}`)
                  .fontSize(12)
                  .fontColor(this.theme.inkSecondary)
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

        Blank().height(16)
      }
      .padding({ left: AppMetrics.PAGE_PADDING, right: AppMetrics.PAGE_PADDING, top: 8 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.theme.bgCanvas)
    .scrollBar(BarState.Off)
  }
}
