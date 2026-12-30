import { DateUtil } from '../domain/DateUtil';
import { AppMetrics, ThemePalette, ThemeRegistry } from '../theme/AppTheme';

const DURATION_PRESETS: number[] = [3, 4, 5, 6, 7];

/**
 * 历史经期区间编辑与快捷补记抽屉
 * 支持调整开始/结束日期、一键套用常见经期天数（3~7 天）与填写简短备注，保存时自动合并重叠记录。
 */
@Component
export struct PeriodEditSheet {
  @StorageProp('activeTheme') theme: ThemePalette = ThemeRegistry.defaultLight();
  @Prop @Watch('syncFromProps') editingId: string = '';
  @Prop @Watch('syncFromProps') initialStartDate: string = '';
  @Prop @Watch('syncFromProps') initialEndDate: string = '';
  @Prop @Watch('syncFromProps') initialNote: string = '';
  @Prop maxDate: string = '';
  @Prop defaultPeriodLength: number = 5;

  @State startDate: string = '';
  @State endDate: string = '';
  @State note: string = '';
  @State errorMsg: string = '';

  onSave: (existingId: string, startDate: string, endDate: string, note: string) => void =
    (_id: string, _s: string, _e: string, _n: string) => {};
  onClose: () => void = () => {};

  aboutToAppear(): void {
    this.syncFromProps();
  }

  syncFromProps(): void {
    const upper: string = DateUtil.isValidDateString(this.maxDate) ? this.maxDate : DateUtil.todayString();
    const safeLen: number = Math.max(1, Math.min(14, this.defaultPeriodLength));
    if (DateUtil.isValidDateString(this.initialStartDate)) {
      this.startDate = this.initialStartDate;
    } else {
      this.startDate = DateUtil.addDays(upper, -(safeLen - 1));
    }
    if (DateUtil.isValidDateString(this.initialEndDate) && DateUtil.compareDates(this.initialEndDate, this.startDate) >= 0) {
      this.endDate = this.initialEndDate;
    } else {
      const candidateEnd: string = DateUtil.addDays(this.startDate, safeLen - 1);
      this.endDate = DateUtil.compareDates(candidateEnd, upper) > 0 ? upper : candidateEnd;
    }
    if (DateUtil.compareDates(this.startDate, upper) > 0) {
      this.startDate = upper;
    }
    if (DateUtil.compareDates(this.endDate, upper) > 0) {
      this.endDate = upper;
    }
    if (DateUtil.compareDates(this.endDate, this.startDate) < 0) {
      this.endDate = this.startDate;
    }
    this.note = this.initialNote;
    this.errorMsg = '';
  }

  private upperBoundDate(): string {
    return DateUtil.isValidDateString(this.maxDate) ? this.maxDate : DateUtil.todayString();
  }

  private durationDays(): number {
    if (!DateUtil.isValidDateString(this.startDate) || !DateUtil.isValidDateString(this.endDate)) {
      return 0;
    }
    return Math.max(1, DateUtil.diffDays(this.startDate, this.endDate) + 1);
  }

  private shiftStart(delta: number): void {
    if (!DateUtil.isValidDateString(this.startDate)) {
      return;
    }
    const upper: string = this.upperBoundDate();
    const next: string = DateUtil.addDays(this.startDate, delta);
    if (DateUtil.compareDates(next, upper) > 0) {
      this.errorMsg = '开始日期不能晚于今天';
      return;
    }
    if (DateUtil.compareDates(next, '1970-01-01') < 0) {
      return;
    }
    this.startDate = next;
    if (DateUtil.compareDates(this.endDate, this.startDate) < 0) {
      this.endDate = this.startDate;
    } else if (DateUtil.diffDays(this.startDate, this.endDate) > 29) {
      this.endDate = DateUtil.addDays(this.startDate, 29);
    }
    this.errorMsg = '';
  }

  private shiftEnd(delta: number): void {
    if (!DateUtil.isValidDateString(this.endDate)) {
      return;
    }
    const upper: string = this.upperBoundDate();
    const next: string = DateUtil.addDays(this.endDate, delta);
    if (DateUtil.compareDates(next, upper) > 0) {
      this.errorMsg = '结束日期不能晚于今天';
      return;
    }
    if (DateUtil.compareDates(next, this.startDate) < 0) {
      this.errorMsg = '结束日期不能早于开始日期';
      return;
    }
    if (DateUtil.diffDays(this.startDate, next) > 29) {
      this.errorMsg = '单段经期最长支持标记 30 天';
      return;
    }
    this.endDate = next;
    this.errorMsg = '';
  }

  private applyDuration(days: number): void {
    if (!DateUtil.isValidDateString(this.startDate)) {
      return;
    }
    const upper: string = this.upperBoundDate();
    const candidate: string = DateUtil.addDays(this.startDate, days - 1);
    if (DateUtil.compareDates(candidate, upper) > 0) {
      this.endDate = upper;
      this.errorMsg = '已自动截断至今天';
      return;
    }
    this.endDate = candidate;
    this.errorMsg = '';
  }

  private handleSave(): void {
    const upper: string = this.upperBoundDate();
    if (!DateUtil.isValidDateString(this.startDate) || !DateUtil.isValidDateString(this.endDate)) {
      this.errorMsg = '日期格式无效，请重新调整';
      return;
    }
    if (DateUtil.compareDates(this.startDate, upper) > 0 || DateUtil.compareDates(this.endDate, upper) > 0) {
      this.errorMsg = '经期记录不能晚于今天';
      return;
    }
    if (DateUtil.compareDates(this.endDate, this.startDate) < 0) {
      this.errorMsg = '结束日期不能早于开始日期';
      return;
    }
    if (DateUtil.diffDays(this.startDate, this.endDate) > 29) {
      this.errorMsg = '单段经期最长支持标记 30 天';
      return;
    }
    this.onSave(this.editingId, this.startDate, this.endDate, this.note.trim().substring(0, 80));
  }

  build() {
    Column() {
      // 顶部标题栏
      Row({ space: 10 }) {
        Column({ space: 2 }) {
          Text(this.editingId.length > 0 ? '编辑经期区间' : '补记历史经期')
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.theme.inkPrimary)
            .maxLines(1)
          Text('保存后若与已有记录重叠，将自动合并')
            .fontSize(11)
            .fontColor(this.theme.inkMuted)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        Button('取消')
          .height(40)
          .padding({ left: 14, right: 14 })
          .fontSize(13)
          .minFontSize(11)
          .maxFontSize(13)
          .maxLines(1)
          .fontColor(this.theme.inkSecondary)
          .backgroundColor(this.theme.bgSoft)
          .border({ width: 1, color: this.theme.borderLight })
          .borderRadius(AppMetrics.RADIUS_PILL)
          .accessibilityText('取消并关闭经期区间抽屉')
          .onClick(() => {
            this.onClose();
          })

        Button('保存')
          .height(40)
          .padding({ left: 16, right: 16 })
          .fontSize(13)
          .minFontSize(11)
          .maxFontSize(13)
          .maxLines(1)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.theme.inkOnAccent)
          .backgroundColor(this.theme.coral)
          .borderRadius(AppMetrics.RADIUS_PILL)
          .accessibilityText('保存经期区间')
          .onClick(() => {
            this.handleSave();
          })
      }
      .width('100%')
      .constraintSize({ maxWidth: 600 })
      .padding({ left: AppMetrics.PAGE_PADDING, right: AppMetrics.PAGE_PADDING, top: 14, bottom: 12 })
      .border({ width: { bottom: 1 }, color: this.theme.divider })

      Scroll() {
        Column({ space: 14 }) {
          // 时长总览条
          Row({ space: 8 }) {
            Text('当前区间')
              .fontSize(12)
              .fontColor(this.theme.inkSecondary)
            Blank()
            Text(`共 ${this.durationDays()} 天`)
              .fontSize(13)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.theme.coralDeep)
              .backgroundColor(this.theme.coralSoft)
              .padding({ left: 10, right: 10, top: 4, bottom: 4 })
              .borderRadius(AppMetrics.RADIUS_PILL)
          }
          .width('100%')
          .padding({ left: 14, right: 14, top: 12, bottom: 12 })
          .backgroundColor(this.theme.bgCard)
          .borderRadius(AppMetrics.RADIUS_MD)
          .border({ width: 1, color: this.theme.borderLight })

          // 开始日期步进器
          Column({ space: 10 }) {
            Text('开始日期（大姨妈来了）')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.theme.inkPrimary)
              .width('100%')

            Row({ space: 8 }) {
              Button({ type: ButtonType.Circle, stateEffect: true }) {
                Text('−')
                  .fontSize(20)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.theme.inkPrimary)
              }
              .width(40)
              .height(40)
              .padding(0)
              .backgroundColor(this.theme.bgSoft)
              .border({ width: 1.2, color: this.theme.borderStrong })
              .accessibilityText('开始日期提前一天')
              .onClick(() => {
                this.shiftStart(-1);
              })

              Column({ space: 2 }) {
                Text(DateUtil.isValidDateString(this.startDate)
                  ? `${DateUtil.formatFullChinese(this.startDate)}`
                  : '--')
                  .fontSize(15)
                  .minFontSize(12)
                  .maxFontSize(15)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.theme.coralDeep)
                  .maxLines(1)
                Text(DateUtil.weekdayLabel(this.startDate))
                  .fontSize(11)
                  .fontColor(this.theme.inkSecondary)
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Center)

              Button({ type: ButtonType.Circle, stateEffect: true }) {
                Text('+')
                  .fontSize(20)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.theme.inkPrimary)
              }
              .width(40)
              .height(40)
              .padding(0)
              .backgroundColor(this.theme.bgSoft)
              .border({ width: 1.2, color: this.theme.borderStrong })
              .accessibilityText('开始日期延后一天')
              .onClick(() => {
                this.shiftStart(1);
              })
            }
            .width('100%')
          }
          .width('100%')
          .padding(14)
          .backgroundColor(this.theme.bgCard)
          .borderRadius(AppMetrics.RADIUS_MD)
          .border({ width: 1, color: this.theme.borderLight })

          // 结束日期步进器 + 快捷天数
          Column({ space: 10 }) {
            Text('结束日期（大姨妈走了）')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.theme.inkPrimary)
              .width('100%')

            Row({ space: 8 }) {
              Button({ type: ButtonType.Circle, stateEffect: true }) {
                Text('−')
                  .fontSize(20)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.theme.inkPrimary)
              }
              .width(40)
              .height(40)
              .padding(0)
              .backgroundColor(this.theme.bgSoft)
              .border({ width: 1.2, color: this.theme.borderStrong })
              .accessibilityText('结束日期提前一天')
              .onClick(() => {
                this.shiftEnd(-1);
              })

              Column({ space: 2 }) {
                Text(DateUtil.isValidDateString(this.endDate)
                  ? `${DateUtil.formatFullChinese(this.endDate)}`
                  : '--')
                  .fontSize(15)
                  .minFontSize(12)
                  .maxFontSize(15)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.theme.sageDeep)
                  .maxLines(1)
                Text(DateUtil.weekdayLabel(this.endDate))
                  .fontSize(11)
                  .fontColor(this.theme.inkSecondary)
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Center)

              Button({ type: ButtonType.Circle, stateEffect: true }) {
                Text('+')
                  .fontSize(20)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.theme.inkPrimary)
              }
              .width(40)
              .height(40)
              .padding(0)
              .backgroundColor(this.theme.bgSoft)
              .border({ width: 1.2, color: this.theme.borderStrong })
              .accessibilityText('结束日期延后一天')
              .onClick(() => {
                this.shiftEnd(1);
              })
            }
            .width('100%')

            // 一键设置常见持续天数
            Row({ space: 6 }) {
              ForEach(DURATION_PRESETS, (days: number) => {
                Text(`${days} 天`)
                  .layoutWeight(1)
                  .height(40)
                  .textAlign(TextAlign.Center)
                  .fontSize(12)
                  .minFontSize(10)
                  .maxFontSize(12)
                  .maxLines(1)
                  .fontWeight(this.durationDays() === days ? FontWeight.Bold : FontWeight.Normal)
                  .fontColor(this.durationDays() === days ? this.theme.inkOnAccent : this.theme.inkPrimary)
                  .backgroundColor(this.durationDays() === days ? this.theme.sage : this.theme.bgSoft)
                  .borderRadius(AppMetrics.RADIUS_PILL)
                  .accessibilityText(`设为持续${days}天`)
                  .onClick(() => {
                    this.applyDuration(days);
                  })
              }, (days: number) => `dur_${days}_${this.durationDays() === days}_${this.theme.id}_${this.theme.isDark}`)
            }
            .width('100%')
          }
          .width('100%')
          .padding(14)
          .backgroundColor(this.theme.bgCard)
          .borderRadius(AppMetrics.RADIUS_MD)
          .border({ width: 1, color: this.theme.borderLight })

          // 可选备注
          Column({ space: 8 }) {
            Text('周期备注（选填）')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.theme.inkPrimary)
              .width('100%')

            TextInput({
              text: this.note,
              placeholder: '例如：熬夜出差、情绪波动、停药等（最多 80 字）'
            })
              .width('100%')
              .height(42)
              .fontSize(13)
              .maxLength(80)
              .fontColor(this.theme.inkPrimary)
              .placeholderColor(this.theme.inkMuted)
              .backgroundColor(this.theme.bgSoft)
              .borderRadius(AppMetrics.RADIUS_MD)
              .onChange((val: string) => {
                this.note = val;
              })
          }
          .width('100%')
          .padding(14)
          .backgroundColor(this.theme.bgCard)
          .borderRadius(AppMetrics.RADIUS_MD)
          .border({ width: 1, color: this.theme.borderLight })

          if (this.errorMsg.length > 0) {
            Text(this.errorMsg)
              .fontSize(12)
              .fontColor(this.theme.coralDeep)
              .backgroundColor(this.theme.coralSoft)
              .padding({ left: 12, right: 12, top: 8, bottom: 8 })
              .borderRadius(AppMetrics.RADIUS_MD)
              .width('100%')
          }
        }
        .width('100%')
        .constraintSize({ maxWidth: 600 })
        .padding({ left: AppMetrics.PAGE_PADDING, right: AppMetrics.PAGE_PADDING, top: 14, bottom: 24 })
      }
      .layoutWeight(1)
      .width('100%')
      .align(Alignment.Top)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.theme.bgCanvas)
  }
}
