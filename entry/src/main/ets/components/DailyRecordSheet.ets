import {
  DailyLog,
  IntimacyType,
  LhTestResult,
  MOOD_OPTIONS,
  MucusType,
  SYMPTOM_OPTIONS,
  SymptomOption,
  TrackingMode
} from '../model/CycleModels';
import { DateUtil } from '../domain/DateUtil';
import { AppColors, AppMetrics } from '../theme/AppTheme';

interface FlowItem {
  level: number;
  label: string;
}

interface LhItem {
  value: LhTestResult;
  label: string;
}

interface MucusItem {
  value: MucusType;
  label: string;
}

const FLOW_ITEMS: FlowItem[] = [
  { level: 1, label: '点滴' },
  { level: 2, label: '偏少' },
  { level: 3, label: '适中' },
  { level: 4, label: '偏多' }
];

const PAIN_ITEMS: FlowItem[] = [
  { level: 0, label: '无痛' },
  { level: 1, label: '轻微' },
  { level: 2, label: '中度' },
  { level: 3, label: '明显' }
];

const LH_ITEMS: LhItem[] = [
  { value: LhTestResult.NONE, label: '未测' },
  { value: LhTestResult.NEGATIVE, label: '阴性' },
  { value: LhTestResult.WEAK, label: '弱阳' },
  { value: LhTestResult.POSITIVE, label: '阳性' },
  { value: LhTestResult.PEAK, label: '强阳' }
];

const MUCUS_ITEMS: MucusItem[] = [
  { value: MucusType.NONE, label: '未选' },
  { value: MucusType.DRY, label: '干燥' },
  { value: MucusType.STICKY, label: '粘稠' },
  { value: MucusType.CREAMY, label: '乳状' },
  { value: MucusType.EGGWHITE, label: '拉丝' }
];

interface IntimacyItem {
  value: IntimacyType;
  label: string;
  color: string;
}

const INTIMACY_ITEMS: IntimacyItem[] = [
  { value: IntimacyType.NONE, label: '未记录', color: AppColors.STONE },
  { value: IntimacyType.UNPROTECTED, label: '无措施 · 备孕', color: AppColors.CORAL },
  { value: IntimacyType.PROTECTED, label: '有防护', color: AppColors.SAGE }
];

/**
 * 每日纯净记录底部抽屉（经期/流量/痛经 + 备孕同房/基础体温 BBT/排卵试纸 LH/宫颈黏液 + 症状情绪备注）
 */
@Component
export struct DailyRecordSheet {
  @Prop @Watch('syncFromInitialProps') targetDate: string = '';
  @Prop mode: TrackingMode = TrackingMode.PERIOD;
  @Prop @Watch('syncFromInitialProps') initialIsPeriod: boolean = false;
  @Prop @Watch('syncFromInitialProps') initialLog: DailyLog = new DailyLog('');

  onSave: (isPeriod: boolean, log: DailyLog) => void = (_p: boolean, _l: DailyLog) => {};
  onClose: () => void = () => {};

  @State isPeriodDay: boolean = false;
  @State flowLevel: number = 0;
  @State painLevel: number = 0;
  @State selectedSymptoms: string[] = [];
  @State mood: string = '';
  @State intimacy: IntimacyType = IntimacyType.NONE;
  @State bbtTemp: number = 0;
  @State lhResult: LhTestResult = LhTestResult.NONE;
  @State mucus: MucusType = MucusType.NONE;
  @State note: string = '';
  @State waterCups: number = 0;
  @State folicAcidTaken: boolean = false;
  @State weightKg: number = 0;

  aboutToAppear(): void {
    this.syncFromInitialProps();
  }

  syncFromInitialProps(): void {
    this.isPeriodDay = this.initialIsPeriod;
    this.flowLevel = this.initialLog.flowLevel;
    this.painLevel = this.initialLog.painLevel;
    this.selectedSymptoms = this.initialLog.symptoms.slice();
    this.mood = this.initialLog.mood;
    this.intimacy = this.initialLog.intimacy;
    this.bbtTemp = this.initialLog.bbtTemp;
    this.lhResult = this.initialLog.lhResult;
    this.mucus = this.initialLog.mucus;
    this.note = this.initialLog.note;
    this.waterCups = this.initialLog.waterCups;
    this.folicAcidTaken = this.initialLog.folicAcidTaken;
    this.weightKg = this.initialLog.weightKg;
  }

  private toggleSymptom(code: string): void {
    const next: string[] = [];
    let found: boolean = false;
    for (let i = 0; i < this.selectedSymptoms.length; i++) {
      if (this.selectedSymptoms[i] === code) {
        found = true;
      } else {
        next.push(this.selectedSymptoms[i]);
      }
    }
    if (!found) {
      next.push(code);
    }
    this.selectedSymptoms = next;
  }

  private hasSymptom(code: string): boolean {
    for (let i = 0; i < this.selectedSymptoms.length; i++) {
      if (this.selectedSymptoms[i] === code) {
        return true;
      }
    }
    return false;
  }

  private adjustBbt(delta: number): void {
    let base: number = this.bbtTemp >= 35.0 ? this.bbtTemp : 36.40;
    base = Math.round((base + delta) * 100) / 100;
    if (base < 35.20) {
      base = 35.20;
    }
    if (base > 39.50) {
      base = 39.50;
    }
    this.bbtTemp = base;
  }

  private adjustWeight(delta: number): void {
    let base: number = this.weightKg >= 30.0 ? this.weightKg : 52.0;
    base = Math.round((base + delta) * 10) / 10;
    if (base < 30.0) {
      base = 30.0;
    }
    if (base > 150.0) {
      base = 150.0;
    }
    this.weightKg = base;
  }

  private handleSave(): void {
    const nextLog: DailyLog = new DailyLog(
      this.targetDate,
      this.isPeriodDay ? this.flowLevel : 0,
      this.painLevel,
      this.selectedSymptoms.slice(),
      this.mood,
      this.intimacy,
      this.bbtTemp,
      this.lhResult,
      this.mucus,
      this.note.trim(),
      Date.now(),
      this.waterCups,
      this.folicAcidTaken,
      this.weightKg
    );
    this.onSave(this.isPeriodDay, nextLog);
  }

  @Builder
  private SectionTitle(title: string, subtitle: string = '') {
    Row({ space: 8 }) {
      Text(title)
        .fontSize(14)
        .fontWeight(FontWeight.Bold)
        .fontColor(AppColors.INK_PRIMARY)
      if (subtitle.length > 0) {
        Text(subtitle)
          .fontSize(11)
          .fontColor(AppColors.INK_MUTED)
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
    }
    .width('100%')
    .alignItems(VerticalAlign.Bottom)
    .margin({ top: 14, bottom: 8 })
  }

  build() {
    Column() {
      // 顶部标题栏
      Row({ space: 8 }) {
        Column({ space: 2 }) {
          Text(DateUtil.formatShortChinese(this.targetDate) + ' · ' + DateUtil.weekdayLabel(this.targetDate))
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor(AppColors.INK_PRIMARY)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(this.targetDate)
            .fontSize(11)
            .fontColor(AppColors.INK_MUTED)
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        Button('取消')
          .height(34)
          .fontSize(13)
          .fontColor(AppColors.INK_SECONDARY)
          .backgroundColor(AppColors.BG_SOFT)
          .borderRadius(AppMetrics.RADIUS_PILL)
          .onClick(() => {
            this.onClose();
          })

        Button('保存')
          .height(34)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(AppColors.INK_ON_ACCENT)
          .backgroundColor(AppColors.CORAL)
          .borderRadius(AppMetrics.RADIUS_PILL)
          .onClick(() => {
            this.handleSave();
          })
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 14, bottom: 12 })
      .border({ width: { bottom: 1 }, color: AppColors.DIVIDER })

      Scroll() {
        Column() {
          // 1. 经期开关与流量
          Row({ space: 12 }) {
            Column({ space: 2 }) {
              Text('今日经期中')
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor(AppColors.INK_PRIMARY)
              Text(this.isPeriodDay ? '已标记为经期，将参与周期预测' : '开启后自动合并相邻经期日期')
                .fontSize(12)
                .fontColor(AppColors.INK_MUTED)
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            Toggle({ type: ToggleType.Switch, isOn: this.isPeriodDay })
              .selectedColor(AppColors.CORAL)
              .onChange((isOn: boolean) => {
                this.isPeriodDay = isOn;
                if (isOn && this.flowLevel === 0) {
                  this.flowLevel = 2;
                }
              })
          }
          .width('100%')
          .padding(14)
          .backgroundColor(this.isPeriodDay ? AppColors.CORAL_SOFT : AppColors.BG_CARD)
          .borderRadius(AppMetrics.RADIUS_MD)
          .border({ width: 1, color: this.isPeriodDay ? AppColors.CORAL_TINT : AppColors.BORDER_LIGHT })
          .margin({ top: 12 })

          if (this.isPeriodDay) {
            this.SectionTitle('经量记录')
            Row({ space: 8 }) {
              ForEach(FLOW_ITEMS, (item: FlowItem) => {
                Text(item.label)
                  .layoutWeight(1)
                  .height(36)
                  .textAlign(TextAlign.Center)
                  .fontSize(13)
                  .fontWeight(this.flowLevel === item.level ? FontWeight.Bold : FontWeight.Normal)
                  .fontColor(this.flowLevel === item.level ? AppColors.INK_ON_ACCENT : AppColors.INK_PRIMARY)
                  .backgroundColor(this.flowLevel === item.level ? AppColors.CORAL : AppColors.BG_CARD)
                  .borderRadius(AppMetrics.RADIUS_MD)
                  .border({ width: 1, color: this.flowLevel === item.level ? AppColors.CORAL : AppColors.BORDER_LIGHT })
                  .onClick(() => {
                    this.flowLevel = item.level;
                  })
              }, (item: FlowItem) => `flow_${item.level}`)
            }
            .width('100%')
          }

          // 2. 备孕与亲密核心模块
          this.SectionTitle(
            '同房记录',
            this.mode === TrackingMode.CONCEPTION ? '备孕关键指标' : '私密离线保存'
          )
          Row({ space: 8 }) {
            ForEach(INTIMACY_ITEMS, (item: IntimacyItem) => {
              Text(item.label)
                .layoutWeight(1)
                .height(38)
                .textAlign(TextAlign.Center)
                .fontSize(13)
                .minFontSize(10)
                .maxFontSize(13)
                .maxLines(1)
                .fontWeight(this.intimacy === item.value ? FontWeight.Bold : FontWeight.Normal)
                .fontColor(this.intimacy === item.value ? AppColors.INK_ON_ACCENT : AppColors.INK_PRIMARY)
                .backgroundColor(this.intimacy === item.value ? item.color : AppColors.BG_CARD)
                .borderRadius(AppMetrics.RADIUS_MD)
                .border({ width: 1, color: this.intimacy === item.value ? item.color : AppColors.BORDER_LIGHT })
                .onClick(() => {
                  this.intimacy = item.value;
                })
            }, (item: IntimacyItem) => `intimacy_${item.value}`)
          }
          .width('100%')

          this.SectionTitle('基础体温 BBT', '晨起静息舌下测量，用于绘制双相升温线')
          Row({ space: 6 }) {
            Button('-0.05')
              .height(36)
              .padding({ left: 10, right: 10 })
              .fontSize(12)
              .fontColor(AppColors.INK_PRIMARY)
              .backgroundColor(AppColors.BG_SOFT)
              .borderRadius(AppMetrics.RADIUS_MD)
              .onClick(() => {
                this.adjustBbt(-0.05);
              })

            Column() {
              Text(this.bbtTemp >= 35.0 ? `${this.bbtTemp.toFixed(2)} ℃` : '未记录')
                .fontSize(17)
                .minFontSize(13)
                .maxFontSize(17)
                .maxLines(1)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.bbtTemp >= 35.0 ? AppColors.SAGE_DEEP : AppColors.INK_MUTED)
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Center)

            Button('+0.05')
              .height(36)
              .padding({ left: 10, right: 10 })
              .fontSize(12)
              .fontColor(AppColors.INK_PRIMARY)
              .backgroundColor(AppColors.BG_SOFT)
              .borderRadius(AppMetrics.RADIUS_MD)
              .onClick(() => {
                this.adjustBbt(0.05);
              })

            if (this.bbtTemp >= 35.0) {
              Button('清除')
                .height(36)
                .padding({ left: 10, right: 10 })
                .fontSize(12)
                .fontColor(AppColors.INK_SECONDARY)
                .backgroundColor(AppColors.BG_CARD)
                .border({ width: 1, color: AppColors.BORDER_LIGHT })
                .borderRadius(AppMetrics.RADIUS_MD)
                .onClick(() => {
                  this.bbtTemp = 0;
                })
            }
          }
          .width('100%')
          .padding(10)
          .backgroundColor(AppColors.BG_CARD)
          .borderRadius(AppMetrics.RADIUS_MD)
          .border({ width: 1, color: AppColors.BORDER_LIGHT })

          this.SectionTitle('排卵试纸 LH', '标记「强阳」将自动校准本周期排卵日')
          Row({ space: 6 }) {
            ForEach(LH_ITEMS, (item: LhItem) => {
              Text(item.label)
                .layoutWeight(1)
                .height(34)
                .textAlign(TextAlign.Center)
                .fontSize(12)
                .fontWeight(this.lhResult === item.value ? FontWeight.Bold : FontWeight.Normal)
                .fontColor(this.lhResult === item.value ? AppColors.INK_ON_ACCENT : AppColors.INK_PRIMARY)
                .backgroundColor(this.lhResult === item.value
                  ? (item.value === LhTestResult.PEAK || item.value === LhTestResult.POSITIVE ? AppColors.AMBER : AppColors.SAGE)
                  : AppColors.BG_CARD)
                .borderRadius(AppMetrics.RADIUS_SM)
                .border({ width: 1, color: this.lhResult === item.value ? '#00000000' : AppColors.BORDER_LIGHT })
                .onClick(() => {
                  this.lhResult = item.value;
                })
            }, (item: LhItem) => `lh_${item.value}`)
          }
          .width('100%')

          this.SectionTitle('宫颈黏液观察')
          Row({ space: 6 }) {
            ForEach(MUCUS_ITEMS, (item: MucusItem) => {
              Text(item.label)
                .layoutWeight(1)
                .height(34)
                .textAlign(TextAlign.Center)
                .fontSize(11)
                .fontWeight(this.mucus === item.value ? FontWeight.Bold : FontWeight.Normal)
                .fontColor(this.mucus === item.value ? AppColors.INK_ON_ACCENT : AppColors.INK_PRIMARY)
                .backgroundColor(this.mucus === item.value ? AppColors.SAGE : AppColors.BG_CARD)
                .borderRadius(AppMetrics.RADIUS_SM)
                .border({ width: 1, color: this.mucus === item.value ? AppColors.SAGE : AppColors.BORDER_LIGHT })
                .onClick(() => {
                  this.mucus = item.value;
                })
            }, (item: MucusItem) => `mucus_${item.value}`)
          }
          .width('100%')

          // 3. 痛经程度与身体症状
          this.SectionTitle('痛经程度')
          Row({ space: 8 }) {
            ForEach(PAIN_ITEMS, (item: FlowItem) => {
              Text(item.label)
                .layoutWeight(1)
                .height(34)
                .textAlign(TextAlign.Center)
                .fontSize(12)
                .fontColor(this.painLevel === item.level ? AppColors.INK_ON_ACCENT : AppColors.INK_PRIMARY)
                .backgroundColor(this.painLevel === item.level ? AppColors.CORAL : AppColors.BG_CARD)
                .borderRadius(AppMetrics.RADIUS_SM)
                .border({ width: 1, color: this.painLevel === item.level ? AppColors.CORAL : AppColors.BORDER_LIGHT })
                .onClick(() => {
                  this.painLevel = item.level;
                })
            }, (item: FlowItem) => `pain_${item.level}`)
          }
          .width('100%')

          this.SectionTitle('身体体感', '可多选')
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(SYMPTOM_OPTIONS, (opt: SymptomOption) => {
              Text(opt.label)
                .fontSize(12)
                .fontColor(this.hasSymptom(opt.code) ? AppColors.CORAL_DEEP : AppColors.INK_SECONDARY)
                .backgroundColor(this.hasSymptom(opt.code) ? AppColors.CORAL_SOFT : AppColors.BG_CARD)
                .padding({ left: 12, right: 12, top: 7, bottom: 7 })
                .borderRadius(AppMetrics.RADIUS_PILL)
                .border({
                  width: 1,
                  color: this.hasSymptom(opt.code) ? AppColors.CORAL : AppColors.BORDER_LIGHT
                })
                .margin({ right: 8, bottom: 8 })
                .onClick(() => {
                  this.toggleSymptom(opt.code);
                })
            }, (opt: SymptomOption) => `${opt.code}_${this.hasSymptom(opt.code)}`)
          }
          .width('100%')

          this.SectionTitle('今日情绪')
          Row({ space: 8 }) {
            ForEach(MOOD_OPTIONS, (opt: SymptomOption) => {
              Text(opt.label)
                .layoutWeight(1)
                .height(34)
                .textAlign(TextAlign.Center)
                .fontSize(12)
                .fontColor(this.mood === opt.code ? AppColors.SAGE_DEEP : AppColors.INK_SECONDARY)
                .backgroundColor(this.mood === opt.code ? AppColors.SAGE_SOFT : AppColors.BG_CARD)
                .borderRadius(AppMetrics.RADIUS_PILL)
                .border({
                  width: 1,
                  color: this.mood === opt.code ? AppColors.SAGE : AppColors.BORDER_LIGHT
                })
                .onClick(() => {
                  this.mood = this.mood === opt.code ? '' : opt.code;
                })
            }, (opt: SymptomOption) => `mood_${opt.code}`)
          }
          .width('100%')

          this.SectionTitle('日常健康打卡', '饮水 · 叶酸 · 体重（纯本机保存）')
          Column({ space: 10 }) {
            // 饮水杯数
            Row({ space: 8 }) {
              Text('每日饮水')
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor(AppColors.INK_PRIMARY)
                .layoutWeight(1)
              Button('-1')
                .height(32)
                .padding({ left: 10, right: 10 })
                .fontSize(12)
                .fontColor(AppColors.INK_PRIMARY)
                .backgroundColor(AppColors.BG_SOFT)
                .borderRadius(AppMetrics.RADIUS_MD)
                .onClick(() => {
                  this.waterCups = Math.max(0, this.waterCups - 1);
                })
              Text(`${this.waterCups} / 8 杯`)
                .fontSize(13)
                .fontWeight(FontWeight.Bold)
                .fontColor(AppColors.SAGE_DEEP)
                .width(64)
                .textAlign(TextAlign.Center)
                .maxLines(1)
              Button('+1')
                .height(32)
                .padding({ left: 10, right: 10 })
                .fontSize(12)
                .fontColor(AppColors.INK_ON_ACCENT)
                .backgroundColor(AppColors.SAGE)
                .borderRadius(AppMetrics.RADIUS_MD)
                .onClick(() => {
                  this.waterCups = Math.min(12, this.waterCups + 1);
                })
            }
            .width('100%')

            Divider().color(AppColors.DIVIDER)

            // 每日叶酸开关
            Row({ space: 12 }) {
              Column({ space: 2 }) {
                Text('今日已服叶酸')
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(AppColors.INK_PRIMARY)
                Text('备孕及孕早期建议规律每日补充')
                  .fontSize(11)
                  .fontColor(AppColors.INK_MUTED)
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)

              Toggle({ type: ToggleType.Switch, isOn: this.folicAcidTaken })
                .selectedColor(AppColors.SAGE)
                .onChange((isOn: boolean) => {
                  this.folicAcidTaken = isOn;
                })
            }
            .width('100%')

            Divider().color(AppColors.DIVIDER)

            // 轻体重记录
            Row({ space: 6 }) {
              Button('-0.1')
                .height(34)
                .padding({ left: 10, right: 10 })
                .fontSize(12)
                .fontColor(AppColors.INK_PRIMARY)
                .backgroundColor(AppColors.BG_SOFT)
                .borderRadius(AppMetrics.RADIUS_MD)
                .onClick(() => {
                  this.adjustWeight(-0.1);
                })

              Column() {
                Text(this.weightKg >= 30.0 ? `${this.weightKg.toFixed(1)} kg` : '体重未记录')
                  .fontSize(15)
                  .minFontSize(12)
                  .maxFontSize(15)
                  .maxLines(1)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.weightKg >= 30.0 ? AppColors.INK_PRIMARY : AppColors.INK_MUTED)
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Center)

              Button('+0.1')
                .height(34)
                .padding({ left: 10, right: 10 })
                .fontSize(12)
                .fontColor(AppColors.INK_PRIMARY)
                .backgroundColor(AppColors.BG_SOFT)
                .borderRadius(AppMetrics.RADIUS_MD)
                .onClick(() => {
                  this.adjustWeight(0.1);
                })

              if (this.weightKg >= 30.0) {
                Button('清除')
                  .height(34)
                  .padding({ left: 10, right: 10 })
                  .fontSize(12)
                  .fontColor(AppColors.INK_SECONDARY)
                  .backgroundColor(AppColors.BG_CARD)
                  .border({ width: 1, color: AppColors.BORDER_LIGHT })
                  .borderRadius(AppMetrics.RADIUS_MD)
                  .onClick(() => {
                    this.weightKg = 0;
                  })
              }
            }
            .width('100%')
          }
          .width('100%')
          .padding(12)
          .backgroundColor(AppColors.BG_CARD)
          .borderRadius(AppMetrics.RADIUS_MD)
          .border({ width: 1, color: AppColors.BORDER_LIGHT })

          this.SectionTitle('私密备注')
          TextArea({ placeholder: '记录今日感受、饮食或医生建议（仅保存在本机）', text: this.note })
            .width('100%')
            .height(78)
            .fontSize(13)
            .fontColor(AppColors.INK_PRIMARY)
            .backgroundColor(AppColors.BG_CARD)
            .borderRadius(AppMetrics.RADIUS_MD)
            .border({ width: 1, color: AppColors.BORDER_LIGHT })
            .onChange((val: string) => {
              this.note = val;
            })

          Blank().height(28)
        }
        .padding({ left: 20, right: 20, bottom: 16 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppColors.BG_CANVAS)
  }
}
