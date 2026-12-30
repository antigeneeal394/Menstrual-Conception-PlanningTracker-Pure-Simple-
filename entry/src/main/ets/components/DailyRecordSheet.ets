import {
  BLOOD_COLOR_OPTIONS,
  BLOOD_TEXTURE_OPTIONS,
  BloodColor,
  BloodColorOption,
  BloodMetaHelper,
  BloodTexture,
  BloodTextureOption,
  DailyLog,
  FLOW_LEVEL_OPTIONS,
  IntimacyType,
  LevelChoiceOption,
  LhTestResult,
  MOOD_OPTIONS,
  MucusType,
  PAIN_LEVEL_OPTIONS,
  SYMPTOM_OPTIONS,
  SymptomOption,
  TrackingMode
} from '../model/CycleModels';
import { DateUtil } from '../domain/DateUtil';
import { AppMetrics, ThemePalette, ThemeRegistry } from '../theme/AppTheme';

interface LhItem {
  value: LhTestResult;
  label: string;
}

interface MucusItem {
  value: MucusType;
  label: string;
}

interface IntimacyItem {
  value: IntimacyType;
  label: string;
}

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

const INTIMACY_ITEMS: IntimacyItem[] = [
  { value: IntimacyType.NONE, label: '未记录' },
  { value: IntimacyType.UNPROTECTED, label: '无措施 · 备孕' },
  { value: IntimacyType.PROTECTED, label: '有防护' }
];

@Component
struct SheetSectionTitle {
  @StorageProp('activeTheme') theme: ThemePalette = ThemeRegistry.defaultLight();
  @Prop title: string = '';
  @Prop subtitle: string = '';

  build() {
    Row({ space: 8 }) {
      Text(this.title)
        .fontSize(14)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.theme.inkPrimary)
      if (this.subtitle.length > 0) {
        Text(this.subtitle)
          .fontSize(11)
          .fontColor(this.theme.inkMuted)
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
    }
    .width('100%')
    .alignItems(VerticalAlign.Bottom)
    .margin({ top: 14, bottom: 8 })
  }
}

/**
 * 每日纯净记录底部抽屉（经期/流量/经血颜色与性状/痛经 + 备孕同房/基础体温 BBT/排卵试纸 LH/宫颈黏液 + 症状情绪打卡备注）
 */
@Component
export struct DailyRecordSheet {
  @StorageProp('activeTheme') theme: ThemePalette = ThemeRegistry.defaultLight();
  @Prop @Watch('syncFromInitialProps') targetDate: string = '';
  @Prop mode: TrackingMode = TrackingMode.PERIOD;
  @Prop @Watch('syncFromInitialProps') initialIsPeriod: boolean = false;
  @Prop @Watch('syncFromInitialProps') initialLog: DailyLog = new DailyLog('');

  onSave: (isPeriod: boolean, log: DailyLog) => void = (_p: boolean, _l: DailyLog) => {};
  onClose: () => void = () => {};

  @State isPeriodDay: boolean = false;
  @State flowLevel: number = 0;
  @State painLevel: number = 0;
  @State bloodColor: BloodColor = BloodColor.NONE;
  @State bloodTexture: BloodTexture = BloodTexture.NONE;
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

  private autoFilledFlow: boolean = false;

  aboutToAppear(): void {
    this.syncFromInitialProps();
  }

  syncFromInitialProps(): void {
    this.isPeriodDay = this.initialIsPeriod;
    this.flowLevel = this.initialLog.flowLevel;
    this.painLevel = this.initialLog.painLevel;
    this.bloodColor = this.initialLog.bloodColor;
    this.bloodTexture = this.initialLog.bloodTexture;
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
    this.autoFilledFlow = false;
  }

  private intimacyColor(val: IntimacyType): string {
    if (val === IntimacyType.UNPROTECTED) {
      return this.theme.coral;
    }
    if (val === IntimacyType.PROTECTED) {
      return this.theme.sage;
    }
    return this.theme.stone;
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
    if (!DateUtil.isValidDateString(this.targetDate)) {
      return;
    }
    const clearedByToggleOff: boolean = this.initialIsPeriod && !this.isPeriodDay;
    const nextLog: DailyLog = new DailyLog(
      this.targetDate,
      clearedByToggleOff ? 0 : this.flowLevel,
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
      this.weightKg,
      clearedByToggleOff ? BloodColor.NONE : this.bloodColor,
      clearedByToggleOff ? BloodTexture.NONE : this.bloodTexture
    );
    this.onSave(this.isPeriodDay, nextLog);
  }

  build() {
    Column() {
      // 顶部标题栏
      Row({ space: 8 }) {
        Column({ space: 2 }) {
          Text(DateUtil.isValidDateString(this.targetDate)
            ? DateUtil.formatShortChinese(this.targetDate) + ' · ' + DateUtil.weekdayLabel(this.targetDate)
            : '每日记录')
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.theme.inkPrimary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(this.targetDate)
            .fontSize(11)
            .fontColor(this.theme.inkMuted)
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
          .accessibilityText('取消并关闭记录抽屉')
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
          .accessibilityText('保存当日记录')
          .onClick(() => {
            this.handleSave();
          })
      }
      .width('100%')
      .constraintSize({ maxWidth: 600 })
      .padding({ left: AppMetrics.PAGE_PADDING, right: AppMetrics.PAGE_PADDING, top: 14, bottom: 12 })
      .border({ width: { bottom: 1 }, color: this.theme.divider })

      Scroll() {
        Column() {
          // 1. 经期开关、流量、经血颜色与经血性状
          Row({ space: 12 }) {
            Column({ space: 2 }) {
              Text('今日经期中')
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.theme.inkPrimary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Text(this.isPeriodDay ? '已标记为经期，可细化经量与经血特征' : '开启后自动合并相邻经期并记录经血特征')
                .fontSize(12)
                .fontColor(this.theme.inkMuted)
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            Toggle({ type: ToggleType.Switch, isOn: this.isPeriodDay })
              .selectedColor(this.theme.coral)
              .accessibilityText('切换今日经期状态')
              .onChange((isOn: boolean) => {
                if (isOn === this.isPeriodDay) {
                  return;
                }
                this.isPeriodDay = isOn;
                if (isOn && this.flowLevel === 0) {
                  this.flowLevel = 2;
                  this.autoFilledFlow = true;
                } else if (!isOn && this.autoFilledFlow && !this.initialIsPeriod) {
                  this.flowLevel = 0;
                  this.autoFilledFlow = false;
                }
              })
          }
          .width('100%')
          .padding(14)
          .backgroundColor(this.isPeriodDay ? this.theme.coralSoft : this.theme.bgCard)
          .borderRadius(AppMetrics.RADIUS_MD)
          .border({ width: 1, color: this.isPeriodDay ? this.theme.coralTint : this.theme.borderLight })
          .margin({ top: 12 })

          if (this.isPeriodDay) {
            SheetSectionTitle({ title: '经量记录' })
            Row({ space: 8 }) {
              ForEach(FLOW_LEVEL_OPTIONS, (item: LevelChoiceOption) => {
                Text(item.label)
                  .layoutWeight(1)
                  .height(40)
                  .textAlign(TextAlign.Center)
                  .fontSize(13)
                  .fontWeight(this.flowLevel === item.level ? FontWeight.Bold : FontWeight.Normal)
                  .fontColor(this.flowLevel === item.level ? this.theme.inkOnAccent : this.theme.inkPrimary)
                  .backgroundColor(this.flowLevel === item.level ? this.theme.coral : this.theme.bgCard)
                  .borderRadius(AppMetrics.RADIUS_MD)
                  .border({ width: 1, color: this.flowLevel === item.level ? this.theme.coral : this.theme.borderLight })
                  .accessibilitySelected(this.flowLevel === item.level)
                  .onClick(() => {
                    this.flowLevel = item.level;
                    this.autoFilledFlow = false;
                  })
              }, (item: LevelChoiceOption) => `flow_${item.level}_${this.flowLevel === item.level}_${this.theme.id}_${this.theme.isDark}`)
            }
            .width('100%')

            SheetSectionTitle({ title: '经血颜色', subtitle: '再次点击可取消选中' })
            Row({ space: 6 }) {
              ForEach(BLOOD_COLOR_OPTIONS, (opt: BloodColorOption) => {
                Column({ space: 4 }) {
                  Row()
                    .width(14)
                    .height(14)
                    .borderRadius(7)
                    .backgroundColor(opt.swatchHex)
                    .border({
                      width: this.bloodColor === opt.value ? 1.5 : 1,
                      color: this.bloodColor === opt.value ? this.theme.inkOnAccent : this.theme.borderStrong
                    })
                  Text(opt.label)
                    .fontSize(11)
                    .minFontSize(10)
                    .maxFontSize(11)
                    .fontWeight(this.bloodColor === opt.value ? FontWeight.Bold : FontWeight.Normal)
                    .fontColor(this.bloodColor === opt.value ? this.theme.inkOnAccent : this.theme.inkPrimary)
                    .maxLines(1)
                }
                .layoutWeight(1)
                .constraintSize({ minHeight: 44 })
                .justifyContent(FlexAlign.Center)
                .padding({ top: 7, bottom: 7, left: 2, right: 2 })
                .backgroundColor(this.bloodColor === opt.value ? this.theme.coral : this.theme.bgCard)
                .borderRadius(AppMetrics.RADIUS_MD)
                .border({
                  width: 1,
                  color: this.bloodColor === opt.value ? this.theme.coral : this.theme.borderLight
                })
                .alignItems(HorizontalAlign.Center)
                .accessibilitySelected(this.bloodColor === opt.value)
                .onClick(() => {
                  this.bloodColor = this.bloodColor === opt.value ? BloodColor.NONE : opt.value;
                  this.autoFilledFlow = false;
                })
              }, (opt: BloodColorOption) => `bcolor_${opt.value}_${this.bloodColor === opt.value}_${this.theme.id}_${this.theme.isDark}`)
            }
            .width('100%')

            if (this.bloodColor !== BloodColor.NONE) {
              Row({ space: 6 }) {
                Row()
                  .width(8)
                  .height(8)
                  .borderRadius(4)
                  .backgroundColor(BloodMetaHelper.colorSwatch(this.bloodColor))
                Text(`${BloodMetaHelper.colorLabel(this.bloodColor)}：${BloodMetaHelper.colorDesc(this.bloodColor)}`)
                  .fontSize(11)
                  .fontColor(this.theme.inkSecondary)
                  .layoutWeight(1)
                  .lineHeight(16)
              }
              .width('100%')
              .padding({ left: 10, right: 10, top: 7, bottom: 7 })
              .margin({ top: 8 })
              .backgroundColor(this.theme.bgSoft)
              .borderRadius(AppMetrics.RADIUS_SM)
              .alignItems(VerticalAlign.Center)
            }

            SheetSectionTitle({ title: '经血性状与血块', subtitle: '辅助自检周期气血状态' })
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(BLOOD_TEXTURE_OPTIONS, (opt: BloodTextureOption) => {
                Text(opt.label)
                  .fontSize(12)
                  .fontWeight(this.bloodTexture === opt.value ? FontWeight.Bold : FontWeight.Normal)
                  .fontColor(this.bloodTexture === opt.value ? this.theme.inkOnAccent : this.theme.inkPrimary)
                  .backgroundColor(this.bloodTexture === opt.value ? this.theme.coral : this.theme.bgCard)
                  .constraintSize({ minHeight: 40, minWidth: 44 })
                  .textAlign(TextAlign.Center)
                  .padding({ left: 12, right: 12, top: 7, bottom: 7 })
                  .borderRadius(AppMetrics.RADIUS_PILL)
                  .border({
                    width: 1,
                    color: this.bloodTexture === opt.value ? this.theme.coral : this.theme.borderLight
                  })
                  .margin({ right: 8, bottom: 8 })
                  .accessibilitySelected(this.bloodTexture === opt.value)
                  .onClick(() => {
                    this.bloodTexture = this.bloodTexture === opt.value ? BloodTexture.NONE : opt.value;
                    this.autoFilledFlow = false;
                  })
              }, (opt: BloodTextureOption) => `btex_${opt.value}_${this.bloodTexture === opt.value}_${this.theme.id}_${this.theme.isDark}`)
            }
            .width('100%')

            if (this.bloodTexture !== BloodTexture.NONE) {
              Text(`${BloodMetaHelper.textureLabel(this.bloodTexture)}：${BloodMetaHelper.textureDesc(this.bloodTexture)}`)
                .fontSize(11)
                .fontColor(this.bloodTexture === BloodTexture.LARGE_CLOTS ? this.theme.coralDeep : this.theme.inkSecondary)
                .width('100%')
                .padding({ left: 10, right: 10, top: 7, bottom: 7 })
                .backgroundColor(this.bloodTexture === BloodTexture.LARGE_CLOTS ? this.theme.coralSoft : this.theme.bgSoft)
                .borderRadius(AppMetrics.RADIUS_SM)
                .lineHeight(16)
            }
          } else if (this.flowLevel > 0 || this.bloodColor !== BloodColor.NONE || this.bloodTexture !== BloodTexture.NONE) {
            Row({ space: 8 }) {
              Text('已保留当日非经期出血/血色观察记录（保存其他字段不会清空）')
                .fontSize(11)
                .fontColor(this.theme.coralDeep)
                .lineHeight(16)
                .layoutWeight(1)
              Text('清除')
                .fontSize(11)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.theme.inkPrimary)
                .backgroundColor(this.theme.bgCard)
                .border({ width: 1, color: this.theme.borderStrong })
                .borderRadius(AppMetrics.RADIUS_PILL)
                .constraintSize({ minHeight: 40, minWidth: 44 })
                .textAlign(TextAlign.Center)
                .padding({ left: 12, right: 12, top: 6, bottom: 6 })
                .accessibilityText('清除当日非经期出血记录')
                .onClick(() => {
                  this.flowLevel = 0;
                  this.bloodColor = BloodColor.NONE;
                  this.bloodTexture = BloodTexture.NONE;
                  this.autoFilledFlow = false;
                })
            }
            .width('100%')
            .padding({ left: 12, right: 10, top: 8, bottom: 8 })
            .margin({ top: 8 })
            .backgroundColor(this.theme.coralSoft)
            .borderRadius(AppMetrics.RADIUS_MD)
            .alignItems(VerticalAlign.Center)
          }

          // 2. 备孕与亲密核心模块
          SheetSectionTitle({
            title: '同房记录',
            subtitle: this.mode === TrackingMode.CONCEPTION ? '备孕关键指标' : '私密离线保存'
          })
          Row({ space: 8 }) {
            ForEach(INTIMACY_ITEMS, (item: IntimacyItem) => {
              Text(item.label)
                .layoutWeight(1)
                .height(40)
                .textAlign(TextAlign.Center)
                .fontSize(13)
                .minFontSize(10)
                .maxFontSize(13)
                .maxLines(1)
                .fontWeight(this.intimacy === item.value ? FontWeight.Bold : FontWeight.Normal)
                .fontColor(this.intimacy === item.value ? this.theme.inkOnAccent : this.theme.inkPrimary)
                .backgroundColor(this.intimacy === item.value ? this.intimacyColor(item.value) : this.theme.bgCard)
                .borderRadius(AppMetrics.RADIUS_MD)
                .border({
                  width: 1,
                  color: this.intimacy === item.value ? this.intimacyColor(item.value) : this.theme.borderLight
                })
                .accessibilitySelected(this.intimacy === item.value)
                .onClick(() => {
                  this.intimacy = item.value;
                })
            }, (item: IntimacyItem) => `intimacy_${item.value}_${this.intimacy === item.value}_${this.theme.id}_${this.theme.isDark}`)
          }
          .width('100%')

          SheetSectionTitle({ title: '基础体温 BBT', subtitle: '晨起静息舌下测量，用于绘制双相升温线' })
          Row({ space: 6 }) {
            Button({ type: ButtonType.Normal, stateEffect: true }) {
              Text('−0.05')
                .fontSize(13)
                .minFontSize(11)
                .maxFontSize(13)
                .maxLines(1)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.theme.inkPrimary)
            }
            .height(40)
            .padding({ left: 10, right: 10 })
            .backgroundColor(this.theme.bgSoft)
            .border({ width: 1.2, color: this.theme.borderStrong })
            .borderRadius(AppMetrics.RADIUS_MD)
            .accessibilityText('降低0.05摄氏度基础体温')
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
                .fontColor(this.bbtTemp >= 35.0 ? this.theme.sageDeep : this.theme.inkMuted)
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Center)

            Button({ type: ButtonType.Normal, stateEffect: true }) {
              Text('+0.05')
                .fontSize(13)
                .minFontSize(11)
                .maxFontSize(13)
                .maxLines(1)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.theme.inkPrimary)
            }
            .height(40)
            .padding({ left: 10, right: 10 })
            .backgroundColor(this.theme.bgSoft)
            .border({ width: 1.2, color: this.theme.borderStrong })
            .borderRadius(AppMetrics.RADIUS_MD)
            .accessibilityText('升高0.05摄氏度基础体温')
            .onClick(() => {
              this.adjustBbt(0.05);
            })

            if (this.bbtTemp >= 35.0) {
              Button({ type: ButtonType.Normal, stateEffect: true }) {
                Text('清除')
                  .fontSize(12)
                  .minFontSize(10)
                  .maxFontSize(12)
                  .maxLines(1)
                  .fontColor(this.theme.inkSecondary)
              }
              .height(40)
              .padding({ left: 9, right: 9 })
              .backgroundColor(this.theme.bgCard)
              .border({ width: 1, color: this.theme.borderStrong })
              .borderRadius(AppMetrics.RADIUS_MD)
              .accessibilityText('清除基础体温记录')
              .onClick(() => {
                this.bbtTemp = 0;
              })
            }
          }
          .width('100%')
          .padding(10)
          .backgroundColor(this.theme.bgCard)
          .borderRadius(AppMetrics.RADIUS_MD)
          .border({ width: 1, color: this.theme.borderLight })

          SheetSectionTitle({ title: '排卵试纸 LH', subtitle: '标记「强阳」将自动校准本周期排卵日' })
          Row({ space: 6 }) {
            ForEach(LH_ITEMS, (item: LhItem) => {
              Text(item.label)
                .layoutWeight(1)
                .height(40)
                .textAlign(TextAlign.Center)
                .fontSize(12)
                .minFontSize(10)
                .maxFontSize(12)
                .maxLines(1)
                .fontWeight(this.lhResult === item.value ? FontWeight.Bold : FontWeight.Normal)
                .fontColor(this.lhResult === item.value ? this.theme.inkOnAccent : this.theme.inkPrimary)
                .backgroundColor(this.lhResult === item.value
                  ? (item.value === LhTestResult.PEAK || item.value === LhTestResult.POSITIVE ? this.theme.amber : this.theme.sage)
                  : this.theme.bgCard)
                .borderRadius(AppMetrics.RADIUS_SM)
                .border({ width: 1, color: this.lhResult === item.value ? '#00000000' : this.theme.borderLight })
                .accessibilitySelected(this.lhResult === item.value)
                .onClick(() => {
                  this.lhResult = item.value;
                })
            }, (item: LhItem) => `lh_${item.value}_${this.lhResult === item.value}_${this.theme.id}_${this.theme.isDark}`)
          }
          .width('100%')

          SheetSectionTitle({ title: '宫颈黏液观察' })
          Row({ space: 6 }) {
            ForEach(MUCUS_ITEMS, (item: MucusItem) => {
              Text(item.label)
                .layoutWeight(1)
                .height(40)
                .textAlign(TextAlign.Center)
                .fontSize(11)
                .minFontSize(9)
                .maxFontSize(11)
                .maxLines(1)
                .fontWeight(this.mucus === item.value ? FontWeight.Bold : FontWeight.Normal)
                .fontColor(this.mucus === item.value ? this.theme.inkOnAccent : this.theme.inkPrimary)
                .backgroundColor(this.mucus === item.value ? this.theme.sage : this.theme.bgCard)
                .borderRadius(AppMetrics.RADIUS_SM)
                .border({ width: 1, color: this.mucus === item.value ? this.theme.sage : this.theme.borderLight })
                .accessibilitySelected(this.mucus === item.value)
                .onClick(() => {
                  this.mucus = item.value;
                })
            }, (item: MucusItem) => `mucus_${item.value}_${this.mucus === item.value}_${this.theme.id}_${this.theme.isDark}`)
          }
          .width('100%')

          // 3. 痛经程度与身体症状
          SheetSectionTitle({ title: '痛经程度' })
          Row({ space: 8 }) {
            ForEach(PAIN_LEVEL_OPTIONS, (item: LevelChoiceOption) => {
              Text(item.label)
                .layoutWeight(1)
                .height(40)
                .textAlign(TextAlign.Center)
                .fontSize(12)
                .minFontSize(10)
                .maxFontSize(12)
                .maxLines(1)
                .fontColor(this.painLevel === item.level ? this.theme.inkOnAccent : this.theme.inkPrimary)
                .backgroundColor(this.painLevel === item.level ? this.theme.coral : this.theme.bgCard)
                .borderRadius(AppMetrics.RADIUS_SM)
                .border({ width: 1, color: this.painLevel === item.level ? this.theme.coral : this.theme.borderLight })
                .accessibilitySelected(this.painLevel === item.level)
                .onClick(() => {
                  this.painLevel = item.level;
                })
            }, (item: LevelChoiceOption) => `pain_${item.level}_${this.painLevel === item.level}_${this.theme.id}_${this.theme.isDark}`)
          }
          .width('100%')

          SheetSectionTitle({ title: '身体体感', subtitle: '可多选' })
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(SYMPTOM_OPTIONS, (opt: SymptomOption) => {
              Text(opt.label)
                .fontSize(12)
                .fontColor(this.hasSymptom(opt.code) ? this.theme.coralDeep : this.theme.inkSecondary)
                .backgroundColor(this.hasSymptom(opt.code) ? this.theme.coralSoft : this.theme.bgCard)
                .constraintSize({ minHeight: 40, minWidth: 44 })
                .textAlign(TextAlign.Center)
                .padding({ left: 12, right: 12, top: 7, bottom: 7 })
                .borderRadius(AppMetrics.RADIUS_PILL)
                .border({
                  width: 1,
                  color: this.hasSymptom(opt.code) ? this.theme.coral : this.theme.borderLight
                })
                .margin({ right: 8, bottom: 8 })
                .accessibilityChecked(this.hasSymptom(opt.code))
                .onClick(() => {
                  this.toggleSymptom(opt.code);
                })
            }, (opt: SymptomOption) => `${opt.code}_${this.hasSymptom(opt.code)}_${this.theme.id}_${this.theme.isDark}`)
          }
          .width('100%')

          SheetSectionTitle({ title: '今日情绪' })
          Row({ space: 8 }) {
            ForEach(MOOD_OPTIONS, (opt: SymptomOption) => {
              Text(opt.label)
                .layoutWeight(1)
                .height(40)
                .textAlign(TextAlign.Center)
                .fontSize(12)
                .minFontSize(10)
                .maxFontSize(12)
                .maxLines(1)
                .fontColor(this.mood === opt.code ? this.theme.sageDeep : this.theme.inkSecondary)
                .backgroundColor(this.mood === opt.code ? this.theme.sageSoft : this.theme.bgCard)
                .borderRadius(AppMetrics.RADIUS_PILL)
                .border({
                  width: 1,
                  color: this.mood === opt.code ? this.theme.sage : this.theme.borderLight
                })
                .accessibilitySelected(this.mood === opt.code)
                .onClick(() => {
                  this.mood = this.mood === opt.code ? '' : opt.code;
                })
            }, (opt: SymptomOption) => `mood_${opt.code}_${this.mood === opt.code}_${this.theme.id}_${this.theme.isDark}`)
          }
          .width('100%')

          SheetSectionTitle({ title: '日常健康打卡', subtitle: '饮水 · 叶酸 · 体重（纯本机保存）' })
          Column({ space: 10 }) {
            // 饮水杯数
            Row({ space: 8 }) {
              Text('每日饮水')
                .fontSize(13)
                .minFontSize(11)
                .maxFontSize(13)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .fontWeight(FontWeight.Medium)
                .fontColor(this.theme.inkPrimary)
                .layoutWeight(1)
              Button({ type: ButtonType.Normal, stateEffect: true }) {
                Text('−1')
                  .fontSize(13)
                  .maxLines(1)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.theme.inkPrimary)
              }
              .height(40)
              .padding({ left: 12, right: 12 })
              .backgroundColor(this.theme.bgSoft)
              .border({ width: 1.2, color: this.theme.borderStrong })
              .borderRadius(AppMetrics.RADIUS_MD)
              .accessibilityText('减少一杯饮水')
              .onClick(() => {
                this.waterCups = Math.max(0, this.waterCups - 1);
              })
              Text(`${this.waterCups} / 8 杯`)
                .fontSize(13)
                .minFontSize(11)
                .maxFontSize(13)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.theme.sageDeep)
                .constraintSize({ minWidth: 52 })
                .textAlign(TextAlign.Center)
                .maxLines(1)
              Button({ type: ButtonType.Normal, stateEffect: true }) {
                Text('+1')
                  .fontSize(13)
                  .maxLines(1)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.theme.inkOnAccent)
              }
              .height(40)
              .padding({ left: 12, right: 12 })
              .backgroundColor(this.theme.sage)
              .borderRadius(AppMetrics.RADIUS_MD)
              .accessibilityText('增加一杯饮水')
              .onClick(() => {
                this.waterCups = Math.min(12, this.waterCups + 1);
              })
            }
            .width('100%')

            Divider().color(this.theme.divider)

            // 每日叶酸开关
            Row({ space: 12 }) {
              Column({ space: 2 }) {
                Text('今日已服叶酸')
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.theme.inkPrimary)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                Text('备孕及孕早期建议规律每日补充')
                  .fontSize(11)
                  .fontColor(this.theme.inkMuted)
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)

              Toggle({ type: ToggleType.Switch, isOn: this.folicAcidTaken })
                .selectedColor(this.theme.sage)
                .accessibilityText('切换今日叶酸打卡状态')
                .onChange((isOn: boolean) => {
                  if (isOn === this.folicAcidTaken) {
                    return;
                  }
                  this.folicAcidTaken = isOn;
                })
            }
            .width('100%')

            Divider().color(this.theme.divider)

            // 轻体重记录
            Row({ space: 6 }) {
              Button({ type: ButtonType.Normal, stateEffect: true }) {
                Text('−0.1')
                  .fontSize(13)
                  .minFontSize(11)
                  .maxFontSize(13)
                  .maxLines(1)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.theme.inkPrimary)
              }
              .height(40)
              .padding({ left: 10, right: 10 })
              .backgroundColor(this.theme.bgSoft)
              .border({ width: 1.2, color: this.theme.borderStrong })
              .borderRadius(AppMetrics.RADIUS_MD)
              .accessibilityText('减少0.1公斤体重')
              .onClick(() => {
                this.adjustWeight(-0.1);
              })

              Column() {
                Text(this.weightKg >= 30.0 ? `${this.weightKg.toFixed(1)} kg` : '体重未记录')
                  .fontSize(15)
                  .minFontSize(11)
                  .maxFontSize(15)
                  .maxLines(1)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.weightKg >= 30.0 ? this.theme.inkPrimary : this.theme.inkMuted)
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Center)

              Button({ type: ButtonType.Normal, stateEffect: true }) {
                Text('+0.1')
                  .fontSize(13)
                  .minFontSize(11)
                  .maxFontSize(13)
                  .maxLines(1)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.theme.inkPrimary)
              }
              .height(40)
              .padding({ left: 10, right: 10 })
              .backgroundColor(this.theme.bgSoft)
              .border({ width: 1.2, color: this.theme.borderStrong })
              .borderRadius(AppMetrics.RADIUS_MD)
              .accessibilityText('增加0.1公斤体重')
              .onClick(() => {
                this.adjustWeight(0.1);
              })

              if (this.weightKg >= 30.0) {
                Button({ type: ButtonType.Normal, stateEffect: true }) {
                  Text('清除')
                    .fontSize(12)
                    .minFontSize(10)
                    .maxFontSize(12)
                    .maxLines(1)
                    .fontColor(this.theme.inkSecondary)
                }
                .height(40)
                .padding({ left: 9, right: 9 })
                .backgroundColor(this.theme.bgCard)
                .border({ width: 1, color: this.theme.borderStrong })
                .borderRadius(AppMetrics.RADIUS_MD)
                .accessibilityText('清除体重记录')
                .onClick(() => {
                  this.weightKg = 0;
                })
              }
            }
            .width('100%')
          }
          .width('100%')
          .padding(12)
          .backgroundColor(this.theme.bgCard)
          .borderRadius(AppMetrics.RADIUS_MD)
          .border({ width: 1, color: this.theme.borderLight })

          SheetSectionTitle({ title: '私密备注' })
          TextArea({ placeholder: '记录今日感受、经血观察、饮食或医生建议（仅保存在本机）', text: this.note })
            .width('100%')
            .height(84)
            .fontSize(13)
            .fontColor(this.theme.inkPrimary)
            .placeholderColor(this.theme.inkMuted)
            .caretColor(this.theme.coral)
            .maxLength(500)
            .showCounter(true, { thresholdPercentage: 80, highlightBorder: true })
            .backgroundColor(this.theme.bgCard)
            .borderRadius(AppMetrics.RADIUS_MD)
            .border({ width: 1, color: this.theme.borderLight })
            .onChange((val: string) => {
              this.note = val;
            })

          Blank().height(28)
        }
        .width('100%')
        .constraintSize({ maxWidth: 600 })
        .padding({ left: AppMetrics.PAGE_PADDING, right: AppMetrics.PAGE_PADDING, bottom: 16 })
      }
      .width('100%')
      .layoutWeight(1)
      .align(Alignment.Top)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.theme.bgCanvas)
    .alignItems(HorizontalAlign.Center)
  }
}
