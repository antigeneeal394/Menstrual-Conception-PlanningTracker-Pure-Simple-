import {
  BLOOD_COLOR_OPTIONS,
  BLOOD_TEXTURE_OPTIONS,
  BloodColor,
  BloodColorOption,
  BloodMetaHelper,
  BloodTexture,
  BloodTextureOption,
  CyclePhase,
  CycleSummary,
  DailyLog,
  FLOW_LEVEL_OPTIONS,
  IntimacyType,
  LevelChoiceOption,
  LhTestResult,
  LogLabelHelper,
  MucusType,
  PAIN_LEVEL_OPTIONS,
  TrackingMode,
  UserSettings
} from '../model/CycleModels';
import { DateUtil } from '../domain/DateUtil';
import { LunarUtil } from '../domain/LunarUtil';
import { CycleRingCard } from '../components/CycleRingCard';
import { CyclePhaseTimeline } from '../components/CyclePhaseTimeline';
import { AppMetrics, ThemePalette, ThemeRegistry } from '../theme/AppTheme';

const WATER_SLOTS: number[] = [1, 2, 3, 4, 5, 6, 7, 8];

@Component
struct QuickMetricCard {
  @StorageProp('activeTheme') theme: ThemePalette = ThemeRegistry.defaultLight();
  @Prop title: string = '';
  @Prop value: string = '';
  @Prop accentHex: string = '#9B8F89';
  @Prop hasValue: boolean = false;
  onCardTap: () => void = () => {};

  build() {
    Column({ space: 6 }) {
      Row() {
        Row()
          .width(8)
          .height(8)
          .borderRadius(4)
          .backgroundColor(this.accentHex)
        Text(this.title)
          .fontSize(12)
          .fontColor(this.theme.inkSecondary)
          .margin({ left: 6 })
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .alignItems(VerticalAlign.Center)

      Text(this.value)
        .fontSize(15)
        .fontWeight(this.hasValue ? FontWeight.Bold : FontWeight.Medium)
        .fontColor(this.hasValue ? this.theme.inkPrimary : this.theme.inkMuted)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .layoutWeight(1)
    .padding(14)
    .backgroundColor(this.theme.bgCard)
    .borderRadius(AppMetrics.RADIUS_MD)
    .border({ width: 1, color: this.hasValue ? this.accentHex : this.theme.borderLight })
    .alignItems(HorizontalAlign.Start)
    .onClick(() => {
      this.onCardTap();
    })
  }
}

/**
 * 首页「今日」标签页
 */
@Component
export struct TodayTab {
  @StorageProp('activeTheme') theme: ThemePalette = ThemeRegistry.defaultLight();
  @Prop summary: CycleSummary = new CycleSummary('');
  @Prop todayLog: DailyLog = new DailyLog('');
  @Prop settings: UserSettings = new UserSettings();

  onSwitchMode: (mode: TrackingMode) => void = (_mode: TrackingMode) => {};
  onPeriodAction: () => void = () => {};
  onOpenTodaySheet: () => void = () => {};
  onAdjustWater: (delta: number) => void = (_delta: number) => {};
  onToggleFolic: () => void = () => {};
  onQuickFlowPain: (flowLevel: number, painLevel: number) => void = (_f: number, _p: number) => {};
  onQuickBlood: (bloodColor: BloodColor, bloodTexture: BloodTexture) => void = (_c: BloodColor, _t: BloodTexture) => {};

  private bodyStatusLabel(): string {
    const parts: string[] = [];
    const flowText: string = LogLabelHelper.flowLabel(this.todayLog.flowLevel);
    if (flowText.length > 0) {
      parts.push(`经量${flowText}`);
    }
    const painText: string = LogLabelHelper.painLabel(this.todayLog.painLevel);
    if (painText.length > 0) {
      parts.push(painText);
    }
    const bloodDesc: string = BloodMetaHelper.describe(this.todayLog.bloodColor, this.todayLog.bloodTexture);
    if (bloodDesc.length > 0) {
      parts.push(bloodDesc);
    }
    if (this.todayLog.symptoms.length > 0) {
      parts.push(`${this.todayLog.symptoms.length}项体感`);
    }
    const mucusText: string = LogLabelHelper.mucusLabel(this.todayLog.mucus);
    if (mucusText.length > 0) {
      parts.push(mucusText);
    }
    const moodText: string = LogLabelHelper.moodLabel(this.todayLog.mood);
    if (moodText.length > 0) {
      parts.push(moodText);
    }
    if (this.todayLog.note.trim().length > 0) {
      parts.push('有备注');
    }
    return parts.length > 0 ? parts.join(' · ') : '流量 / 经血 / 症状';
  }

  private bloodHintLine(): string {
    const hints: string[] = [];
    if (this.todayLog.bloodColor !== BloodColor.NONE) {
      hints.push(`${BloodMetaHelper.colorLabel(this.todayLog.bloodColor)}：${BloodMetaHelper.colorDesc(this.todayLog.bloodColor)}`);
    }
    if (this.todayLog.bloodTexture !== BloodTexture.NONE) {
      hints.push(`${BloodMetaHelper.textureLabel(this.todayLog.bloodTexture)}：${BloodMetaHelper.textureDesc(this.todayLog.bloodTexture)}`);
    }
    return hints.join('；');
  }

  private hasBodyStatus(): boolean {
    return this.todayLog.flowLevel > 0 ||
      this.todayLog.painLevel > 0 ||
      this.todayLog.bloodColor !== BloodColor.NONE ||
      this.todayLog.bloodTexture !== BloodTexture.NONE ||
      this.todayLog.symptoms.length > 0 ||
      this.todayLog.mucus !== MucusType.NONE ||
      this.todayLog.mood.length > 0 ||
      this.todayLog.note.trim().length > 0;
  }

  private todayDateSubtitle(): string {
    if (!DateUtil.isValidDateString(this.summary.today)) {
      return '--';
    }
    const base: string = `${DateUtil.formatShortChinese(this.summary.today)} · ${DateUtil.weekdayLabel(this.summary.today)}`;
    const lunar: string = LunarUtil.formatShort(this.summary.today);
    return lunar.length > 0 ? `${base} · ${lunar}` : base;
  }

  build() {
    Scroll() {
      Column({ space: AppMetrics.SECTION_GAP }) {
        // 顶部日期 + 经期 / 备孕 / 好孕三态切换胶囊
        Row({ space: 8 }) {
          Column({ space: 2 }) {
            Text('素月')
              .fontSize(22)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.theme.inkPrimary)
            Text(this.todayDateSubtitle())
              .fontSize(12)
              .minFontSize(10)
              .maxFontSize(12)
              .fontColor(this.theme.inkSecondary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          Row({ space: 2 }) {
            Text('经期')
              .fontSize(12)
              .minFontSize(10)
              .maxFontSize(12)
              .maxLines(1)
              .fontWeight(this.settings.mode === TrackingMode.PERIOD ? FontWeight.Bold : FontWeight.Normal)
              .fontColor(this.settings.mode === TrackingMode.PERIOD ? this.theme.inkOnAccent : this.theme.inkSecondary)
              .backgroundColor(this.settings.mode === TrackingMode.PERIOD ? this.theme.coral : '#00000000')
              .constraintSize({ minHeight: 40 })
              .textAlign(TextAlign.Center)
              .padding({ left: 10, right: 10, top: 6, bottom: 6 })
              .borderRadius(AppMetrics.RADIUS_PILL)
              .animation({ duration: 180, curve: Curve.EaseOut })
              .accessibilitySelected(this.settings.mode === TrackingMode.PERIOD)
              .onClick(() => {
                this.onSwitchMode(TrackingMode.PERIOD);
              })

            Text('备孕')
              .fontSize(12)
              .minFontSize(10)
              .maxFontSize(12)
              .maxLines(1)
              .fontWeight(this.settings.mode === TrackingMode.CONCEPTION ? FontWeight.Bold : FontWeight.Normal)
              .fontColor(this.settings.mode === TrackingMode.CONCEPTION ? this.theme.inkOnAccent : this.theme.inkSecondary)
              .backgroundColor(this.settings.mode === TrackingMode.CONCEPTION ? this.theme.sage : '#00000000')
              .constraintSize({ minHeight: 40 })
              .textAlign(TextAlign.Center)
              .padding({ left: 10, right: 10, top: 6, bottom: 6 })
              .borderRadius(AppMetrics.RADIUS_PILL)
              .animation({ duration: 180, curve: Curve.EaseOut })
              .accessibilitySelected(this.settings.mode === TrackingMode.CONCEPTION)
              .onClick(() => {
                this.onSwitchMode(TrackingMode.CONCEPTION);
              })

            Text('好孕')
              .fontSize(12)
              .minFontSize(10)
              .maxFontSize(12)
              .maxLines(1)
              .fontWeight(this.settings.mode === TrackingMode.PREGNANCY ? FontWeight.Bold : FontWeight.Normal)
              .fontColor(this.settings.mode === TrackingMode.PREGNANCY ? this.theme.inkOnAccent : this.theme.inkSecondary)
              .backgroundColor(this.settings.mode === TrackingMode.PREGNANCY ? this.theme.amber : '#00000000')
              .constraintSize({ minHeight: 40 })
              .textAlign(TextAlign.Center)
              .padding({ left: 10, right: 10, top: 6, bottom: 6 })
              .borderRadius(AppMetrics.RADIUS_PILL)
              .animation({ duration: 180, curve: Curve.EaseOut })
              .accessibilitySelected(this.settings.mode === TrackingMode.PREGNANCY)
              .onClick(() => {
                this.onSwitchMode(TrackingMode.PREGNANCY);
              })
          }
          .padding(3)
          .backgroundColor(this.theme.bgSoft)
          .borderRadius(AppMetrics.RADIUS_PILL)
        }
        .width('100%')
        .padding({ top: 6 })

        // 离线贴心提醒横幅（经期提前提醒 / 排卵黄金窗 / 叶酸打卡 / 产检节点）
        if (this.summary.reminderBannerText.length > 0) {
          Row({ space: 8 }) {
            Text('提醒')
              .fontSize(10)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.theme.inkOnAccent)
              .backgroundColor(ThemeRegistry.accentForPhase(this.summary.phase, this.theme))
              .padding({ left: 7, right: 7, top: 2, bottom: 2 })
              .borderRadius(AppMetrics.RADIUS_PILL)
            Text(this.summary.reminderBannerText)
              .fontSize(12)
              .fontColor(this.theme.inkPrimary)
              .layoutWeight(1)
              .lineHeight(17)
          }
          .width('100%')
          .padding({ left: 12, right: 12, top: 10, bottom: 10 })
          .backgroundColor(this.theme.amberSoft)
          .borderRadius(AppMetrics.RADIUS_MD)
          .alignItems(VerticalAlign.Center)
        }

        // 主圆环卡片
        CycleRingCard({
          summary: this.summary,
          mode: this.settings.mode,
          lutealLength: this.settings.lutealPhaseLength,
          onPeriodAction: this.onPeriodAction,
          onQuickLog: this.onOpenTodaySheet
        })

        // 经期中一键快捷经量 / 痛经 / 经血颜色 / 经血性状记录条（免弹窗直达）
        if (this.summary.isInPeriod && this.settings.mode !== TrackingMode.PREGNANCY) {
          Column({ space: 10 }) {
            Row() {
              Text('经期快捷记录')
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.theme.coralDeep)
              Blank()
              Text('轻点即存')
                .fontSize(11)
                .fontColor(this.theme.inkSecondary)
            }
            .width('100%')

            Row({ space: 6 }) {
              Text('经量')
                .fontSize(12)
                .minFontSize(10)
                .maxFontSize(12)
                .maxLines(1)
                .fontColor(this.theme.inkSecondary)
                .width(34)
              ForEach(FLOW_LEVEL_OPTIONS, (item: LevelChoiceOption) => {
                Text(item.label)
                  .layoutWeight(1)
                  .height(40)
                  .textAlign(TextAlign.Center)
                  .fontSize(12)
                  .minFontSize(10)
                  .maxFontSize(12)
                  .maxLines(1)
                  .fontWeight(this.todayLog.flowLevel === item.level ? FontWeight.Bold : FontWeight.Normal)
                  .fontColor(this.todayLog.flowLevel === item.level ? this.theme.inkOnAccent : this.theme.inkPrimary)
                  .backgroundColor(this.todayLog.flowLevel === item.level ? this.theme.coral : this.theme.bgCard)
                  .borderRadius(AppMetrics.RADIUS_PILL)
                  .border({ width: 1, color: this.todayLog.flowLevel === item.level ? this.theme.coral : this.theme.coralTint })
                  .accessibilitySelected(this.todayLog.flowLevel === item.level)
                  .onClick(() => {
                    this.onQuickFlowPain(item.level, this.todayLog.painLevel);
                  })
              }, (item: LevelChoiceOption) => `inline_flow_${item.level}_${this.todayLog.flowLevel === item.level}_${this.theme.id}_${this.theme.isDark}`)
            }
            .width('100%')

            Row({ space: 6 }) {
              Text('痛经')
                .fontSize(12)
                .minFontSize(10)
                .maxFontSize(12)
                .maxLines(1)
                .fontColor(this.theme.inkSecondary)
                .width(34)
              ForEach(PAIN_LEVEL_OPTIONS, (item: LevelChoiceOption) => {
                Text(item.label)
                  .layoutWeight(1)
                  .height(40)
                  .textAlign(TextAlign.Center)
                  .fontSize(12)
                  .minFontSize(10)
                  .maxFontSize(12)
                  .maxLines(1)
                  .fontWeight(this.todayLog.painLevel === item.level ? FontWeight.Bold : FontWeight.Normal)
                  .fontColor(this.todayLog.painLevel === item.level ? this.theme.inkOnAccent : this.theme.inkPrimary)
                  .backgroundColor(this.todayLog.painLevel === item.level ? this.theme.coral : this.theme.bgCard)
                  .borderRadius(AppMetrics.RADIUS_PILL)
                  .border({ width: 1, color: this.todayLog.painLevel === item.level ? this.theme.coral : this.theme.coralTint })
                  .accessibilitySelected(this.todayLog.painLevel === item.level)
                  .onClick(() => {
                    this.onQuickFlowPain(this.todayLog.flowLevel, item.level);
                  })
              }, (item: LevelChoiceOption) => `inline_pain_${item.level}_${this.todayLog.painLevel === item.level}_${this.theme.id}_${this.theme.isDark}`)
            }
            .width('100%')

            // 经血颜色快捷行（自动换行 Flex 胶囊，窄屏不挤压裁切）
            Row({ space: 6 }) {
              Text('血色')
                .fontSize(12)
                .minFontSize(10)
                .maxFontSize(12)
                .maxLines(1)
                .fontColor(this.theme.inkSecondary)
                .width(34)
                .padding({ top: 11 })
              Flex({ wrap: FlexWrap.Wrap }) {
                ForEach(BLOOD_COLOR_OPTIONS, (opt: BloodColorOption) => {
                  Row({ space: 4 }) {
                    Row()
                      .width(9)
                      .height(9)
                      .borderRadius(5)
                      .backgroundColor(opt.swatchHex)
                      .border({
                        width: this.todayLog.bloodColor === opt.value ? 1 : 0,
                        color: this.theme.inkOnAccent
                      })
                    Text(opt.label)
                      .fontSize(12)
                      .maxLines(1)
                      .fontWeight(this.todayLog.bloodColor === opt.value ? FontWeight.Bold : FontWeight.Normal)
                      .fontColor(this.todayLog.bloodColor === opt.value ? this.theme.inkOnAccent : this.theme.inkPrimary)
                  }
                  .height(40)
                  .padding({ left: 9, right: 10 })
                  .margin({ right: 6, bottom: 6 })
                  .justifyContent(FlexAlign.Center)
                  .alignItems(VerticalAlign.Center)
                  .backgroundColor(this.todayLog.bloodColor === opt.value ? this.theme.coral : this.theme.bgCard)
                  .borderRadius(AppMetrics.RADIUS_PILL)
                  .border({
                    width: 1,
                    color: this.todayLog.bloodColor === opt.value ? this.theme.coral : this.theme.coralTint
                  })
                  .accessibilitySelected(this.todayLog.bloodColor === opt.value)
                  .onClick(() => {
                    const nextColor: BloodColor = this.todayLog.bloodColor === opt.value ? BloodColor.NONE : opt.value;
                    this.onQuickBlood(nextColor, this.todayLog.bloodTexture);
                  })
                }, (opt: BloodColorOption) => `inline_bcolor_${opt.value}_${this.todayLog.bloodColor === opt.value}_${this.theme.id}_${this.theme.isDark}`)
              }
              .layoutWeight(1)
            }
            .width('100%')
            .alignItems(VerticalAlign.Top)

            // 经血性状/血块快捷行（自动换行 Flex 胶囊，避免 3 字文案缩小失真）
            Row({ space: 6 }) {
              Text('性状')
                .fontSize(12)
                .minFontSize(10)
                .maxFontSize(12)
                .maxLines(1)
                .fontColor(this.theme.inkSecondary)
                .width(34)
                .padding({ top: 11 })
              Flex({ wrap: FlexWrap.Wrap }) {
                ForEach(BLOOD_TEXTURE_OPTIONS, (opt: BloodTextureOption) => {
                  Text(opt.shortLabel)
                    .height(40)
                    .padding({ left: 10, right: 10 })
                    .margin({ right: 6, bottom: 6 })
                    .textAlign(TextAlign.Center)
                    .fontSize(12)
                    .maxLines(1)
                    .fontWeight(this.todayLog.bloodTexture === opt.value ? FontWeight.Bold : FontWeight.Normal)
                    .fontColor(this.todayLog.bloodTexture === opt.value ? this.theme.inkOnAccent : this.theme.inkPrimary)
                    .backgroundColor(this.todayLog.bloodTexture === opt.value ? this.theme.coral : this.theme.bgCard)
                    .borderRadius(AppMetrics.RADIUS_PILL)
                    .border({
                      width: 1,
                      color: this.todayLog.bloodTexture === opt.value ? this.theme.coral : this.theme.coralTint
                    })
                    .accessibilitySelected(this.todayLog.bloodTexture === opt.value)
                    .onClick(() => {
                      const nextTex: BloodTexture = this.todayLog.bloodTexture === opt.value ? BloodTexture.NONE : opt.value;
                      this.onQuickBlood(this.todayLog.bloodColor, nextTex);
                    })
                }, (opt: BloodTextureOption) => `inline_btex_${opt.value}_${this.todayLog.bloodTexture === opt.value}_${this.theme.id}_${this.theme.isDark}`)
              }
              .layoutWeight(1)
            }
            .width('100%')
            .alignItems(VerticalAlign.Top)

            if (this.bloodHintLine().length > 0) {
              Text(this.bloodHintLine())
                .fontSize(11)
                .fontColor(this.theme.inkSecondary)
                .lineHeight(16)
                .width('100%')
                .padding({ top: 2 })
            }
          }
          .width('100%')
          .padding(14)
          .backgroundColor(this.theme.coralSoft)
          .borderRadius(AppMetrics.RADIUS_LG)
        }

        // 预测关键节点双栏（孕期模式展示预产期 + 胎宝大小）
        if (this.summary.phase === CyclePhase.PREGNANCY && this.summary.dueDate.length > 0) {
          Row({ space: 10 }) {
            Column({ space: 4 }) {
              Text('预计预产期')
                .fontSize(12)
                .fontColor(this.theme.inkSecondary)
              Text(DateUtil.formatShortChinese(this.summary.dueDate))
                .fontSize(17)
                .minFontSize(13)
                .maxFontSize(17)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.theme.sageDeep)
                .maxLines(1)
              Text(this.summary.daysUntilDue > 0
                ? `距离还有 ${this.summary.daysUntilDue} 天`
                : (this.summary.daysUntilDue === 0 ? '今日预产期' : `已过预产期 ${Math.abs(this.summary.daysUntilDue)} 天`))
                .fontSize(11)
                .minFontSize(9)
                .maxFontSize(11)
                .fontColor(this.theme.inkSecondary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .layoutWeight(1)
            .padding(12)
            .backgroundColor(this.theme.sageSoft)
            .borderRadius(AppMetrics.RADIUS_MD)
            .alignItems(HorizontalAlign.Start)

            Column({ space: 4 }) {
              Text(this.summary.trimesterLabel)
                .fontSize(12)
                .fontColor(this.theme.inkSecondary)
                .maxLines(1)
              Text(this.summary.babySizeText)
                .fontSize(14)
                .minFontSize(11)
                .maxFontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.theme.coralDeep)
                .maxLines(2)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .layoutWeight(1)
            .padding(12)
            .backgroundColor(this.theme.coralSoft)
            .borderRadius(AppMetrics.RADIUS_MD)
            .alignItems(HorizontalAlign.Start)
          }
          .width('100%')
        } else if (this.summary.nextPeriodDate.length > 0) {
          Row({ space: 10 }) {
            Column({ space: 4 }) {
              Text('预计下次经期')
                .fontSize(12)
                .fontColor(this.theme.inkSecondary)
                .maxLines(1)
              Text(DateUtil.formatShortChinese(this.summary.nextPeriodDate))
                .fontSize(17)
                .minFontSize(13)
                .maxFontSize(17)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.theme.coralDeep)
                .maxLines(1)
              Text(this.summary.predictionSpreadDays > 0
                ? `参考周期 ${this.summary.cycleLength} 天 · 约±${this.summary.predictionSpreadDays}天`
                : `参考周期 ${this.summary.cycleLength} 天`)
                .fontSize(11)
                .minFontSize(9)
                .maxFontSize(11)
                .fontColor(this.theme.inkSecondary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .layoutWeight(1)
            .padding(12)
            .backgroundColor(this.theme.coralSoft)
            .borderRadius(AppMetrics.RADIUS_MD)
            .alignItems(HorizontalAlign.Start)

            Column({ space: 4 }) {
              Text(this.summary.calibratedByLh
                ? '排卵日 · 试纸校准'
                : (this.summary.calibratedByBbt ? '排卵日 · 体温校准' : '预计排卵日'))
                .fontSize(12)
                .minFontSize(10)
                .maxFontSize(12)
                .fontColor(this.theme.inkSecondary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Text(DateUtil.formatShortChinese(this.summary.nextOvulationDate))
                .fontSize(17)
                .minFontSize(13)
                .maxFontSize(17)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.theme.sageDeep)
                .maxLines(1)
              Text(this.settings.mode === TrackingMode.CONCEPTION && this.summary.dpo > 0
                ? `当前排卵后 DPO ${this.summary.dpo}`
                : (this.summary.daysUntilOvulation >= 0 ? `距离还有 ${this.summary.daysUntilOvulation} 天` : '本周期已过排卵'))
                .fontSize(11)
                .minFontSize(9)
                .maxFontSize(11)
                .fontColor(this.theme.inkSecondary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .layoutWeight(1)
            .padding(12)
            .backgroundColor(this.theme.sageSoft)
            .borderRadius(AppMetrics.RADIUS_MD)
            .alignItems(HorizontalAlign.Start)
          }
          .width('100%')
        }

        // Clue 风格周期节律 / 孕期三阶段互动条（含备孕精准时机提示）
        if (this.summary.phaseSegments.length > 0) {
          CyclePhaseTimeline({
            segments: this.summary.phaseSegments,
            isPregnancy: this.summary.phase === CyclePhase.PREGNANCY,
            fertilityAdvice: this.summary.fertilityAdvice
          })
        }

        // 本地暖心健康贴士卡
        Column({ space: 6 }) {
          Row({ space: 8 }) {
            Text(this.summary.dailyTipTitle)
              .fontSize(14)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.theme.inkPrimary)
              .layoutWeight(1)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            Text('纯离线贴士')
              .fontSize(10)
              .fontColor(this.theme.sageDeep)
              .backgroundColor(this.theme.sageSoft)
              .padding({ left: 8, right: 8, top: 2, bottom: 2 })
              .borderRadius(AppMetrics.RADIUS_PILL)
              .maxLines(1)
              .flexShrink(0)
          }
          .width('100%')

          Text(this.summary.dailyTipBody)
            .fontSize(12)
            .fontColor(this.theme.inkSecondary)
            .lineHeight(18)
            .width('100%')
        }
        .width('100%')
        .padding(14)
        .backgroundColor(this.theme.bgCard)
        .borderRadius(AppMetrics.RADIUS_LG)
        .border({ width: 1, color: this.theme.borderLight })

        // 美柚风格轻量每日健康打卡（饮水 / 叶酸 / 体重）
        Column({ space: 10 }) {
          Row({ space: 8 }) {
            Column({ space: 2 }) {
              Text('每日健康打卡')
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.theme.inkPrimary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Text(`今日饮水 ${this.todayLog.waterCups} / 8 杯`)
                .fontSize(11)
                .fontColor(this.theme.sageDeep)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            Button({ type: ButtonType.Circle, stateEffect: true }) {
              Text('−')
                .fontSize(19)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.theme.inkPrimary)
            }
            .width(40)
            .height(40)
            .padding(0)
            .backgroundColor(this.theme.bgSoft)
            .border({ width: 1.2, color: this.theme.borderStrong })
            .accessibilityText('减少一杯饮水')
            .onClick(() => {
              this.onAdjustWater(-1);
            })

            Button('+1 杯')
              .height(40)
              .padding({ left: 12, right: 12 })
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.theme.inkOnAccent)
              .backgroundColor(this.theme.sage)
              .borderRadius(AppMetrics.RADIUS_PILL)
              .onClick(() => {
                this.onAdjustWater(1);
              })
          }
          .width('100%')

          // 8 段温水进度条
          Row({ space: 4 }) {
            ForEach(WATER_SLOTS, (slot: number) => {
              Row()
                .layoutWeight(1)
                .height(6)
                .borderRadius(3)
                .backgroundColor(this.todayLog.waterCups >= slot ? this.theme.sage : this.theme.bgSoft)
            }, (slot: number) => `water_slot_${slot}_${this.todayLog.waterCups >= slot}_${this.theme.id}_${this.theme.isDark}`)
          }
          .width('100%')

          Row({ space: 10 }) {
            Row({ space: 6 }) {
              Text(this.todayLog.folicAcidTaken ? '✓ 今日已服叶酸' : '+ 每日叶酸打卡')
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.todayLog.folicAcidTaken ? this.theme.inkOnAccent : this.theme.sageDeep)
                .maxLines(1)
                .minFontSize(10)
                .maxFontSize(12)
            }
            .layoutWeight(1)
            .height(40)
            .justifyContent(FlexAlign.Center)
            .backgroundColor(this.todayLog.folicAcidTaken ? this.theme.sage : this.theme.sageSoft)
            .borderRadius(AppMetrics.RADIUS_MD)
            .animation({ duration: 180, curve: Curve.EaseOut })
            .accessibilitySelected(this.todayLog.folicAcidTaken)
            .onClick(() => {
              this.onToggleFolic();
            })

            Row({ space: 6 }) {
              Text(this.todayLog.weightKg >= 30.0
                ? `体重 ${this.todayLog.weightKg.toFixed(1)} kg`
                : '记录今日体重 ›')
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.todayLog.weightKg >= 30.0 ? this.theme.inkPrimary : this.theme.inkSecondary)
                .maxLines(1)
                .minFontSize(10)
                .maxFontSize(12)
            }
            .layoutWeight(1)
            .height(40)
            .justifyContent(FlexAlign.Center)
            .backgroundColor(this.theme.bgSoft)
            .border({ width: 1, color: this.theme.borderLight })
            .borderRadius(AppMetrics.RADIUS_MD)
            .onClick(() => {
              this.onOpenTodaySheet();
            })
          }
          .width('100%')
        }
        .width('100%')
        .padding(14)
        .backgroundColor(this.theme.bgCard)
        .borderRadius(AppMetrics.RADIUS_LG)
        .border({ width: 1, color: this.theme.borderLight })

        // 今日快捷记录网格
        Row() {
          Text('今日记录')
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.theme.inkPrimary)
          Blank()
          Text('点击任意项补记 ›')
            .fontSize(12)
            .fontColor(this.theme.inkMuted)
            .constraintSize({ minHeight: 40 })
            .textAlign(TextAlign.Center)
            .padding({ left: 10, top: 6, bottom: 6 })
            .onClick(() => {
              this.onOpenTodaySheet();
            })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
        .padding({ top: 2 })

        Row({ space: 10 }) {
          QuickMetricCard({
            title: '基础体温 BBT',
            value: this.todayLog.bbtTemp >= 35.0 ? `${this.todayLog.bbtTemp.toFixed(2)} ℃` : '点击记录',
            accentHex: this.theme.sage,
            hasValue: this.todayLog.bbtTemp >= 35.0,
            onCardTap: this.onOpenTodaySheet
          })
          QuickMetricCard({
            title: '排卵试纸 LH',
            value: LogLabelHelper.lhLabel(this.todayLog.lhResult, true, '点击记录'),
            accentHex: this.theme.amber,
            hasValue: this.todayLog.lhResult !== LhTestResult.NONE,
            onCardTap: this.onOpenTodaySheet
          })
        }
        .width('100%')

        Row({ space: 10 }) {
          QuickMetricCard({
            title: '同房记录',
            value: LogLabelHelper.intimacyLabel(this.todayLog.intimacy, '点击记录'),
            accentHex: this.theme.coral,
            hasValue: this.todayLog.intimacy !== IntimacyType.NONE,
            onCardTap: this.onOpenTodaySheet
          })
          QuickMetricCard({
            title: '经血与体感',
            value: this.bodyStatusLabel(),
            accentHex: this.todayLog.bloodColor !== BloodColor.NONE
              ? BloodMetaHelper.colorSwatch(this.todayLog.bloodColor)
              : this.theme.stone,
            hasValue: this.hasBodyStatus(),
            onCardTap: this.onOpenTodaySheet
          })
        }
        .width('100%')

        // 纯净离线底注
        Row({ space: 6 }) {
          Text('●')
            .fontSize(9)
            .fontColor(this.theme.sage)
            .accessibilityLevel('no')
          Text('纯离线本地加密存储 · 无账号 · 无广告 · 零网络权限')
            .fontSize(11)
            .fontColor(this.theme.inkMuted)
            .flexShrink(1)
            .textAlign(TextAlign.Center)
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
        .padding({ top: 8, bottom: 18 })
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
