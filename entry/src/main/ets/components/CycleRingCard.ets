import { CyclePhase, CycleSummary, TrackingMode } from '../model/CycleModels';
import { AppMetrics, ThemePalette, ThemeRegistry } from '../theme/AppTheme';

/**
 * 首页核心周期圆环卡片
 * 使用 ArkUI Canvas 绘制莫兰迪配色周期环（经期弧 / 易孕弧 / 排卵节点 / 今日光点），支持多配色与深浅色实时重绘。
 */
@Component
export struct CycleRingCard {
  @StorageProp('activeTheme') @Watch('onSummaryChanged') theme: ThemePalette = ThemeRegistry.defaultLight();
  @Prop @Watch('onSummaryChanged') summary: CycleSummary = new CycleSummary('');
  @Prop mode: TrackingMode = TrackingMode.PERIOD;
  @Prop @Watch('onSummaryChanged') lutealLength: number = 14;

  onPeriodAction: () => void = () => {};
  onQuickLog: () => void = () => {};

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private canvasReady: boolean = false;
  private lastDrawKey: string = '';

  @State ringSize: number = 224;

  onSummaryChanged(): void {
    if (this.canvasReady) {
      this.drawRing(false);
    }
  }

  private buildDrawKey(): string {
    return `${this.ringSize}|${this.theme.id}|${this.theme.isDark}|${this.summary.phase}|${this.summary.cycleDay}|${this.summary.cycleLength}|${this.summary.periodLength}|${this.summary.ovulationCycleDay}|${this.lutealLength}|${this.summary.ringProgress.toFixed(3)}`;
  }

  private phaseAccent(): string {
    return ThemeRegistry.accentForPhase(this.summary.phase, this.theme);
  }

  private getPhaseBadgeBg(): string {
    return ThemeRegistry.softBgForPhase(this.summary.phase, this.theme);
  }

  private drawRing(force: boolean = false): void {
    const key: string = this.buildDrawKey();
    if (!force && key === this.lastDrawKey) {
      return;
    }
    this.lastDrawKey = key;
    const size: number = this.ringSize;
    const scale: number = size / 224;
    const cx: number = size / 2;
    const cy: number = size / 2;
    const radius: number = 94 * scale;
    const lineWidth: number = Math.max(9, 13 * scale);
    const outerDotR: number = Math.max(7.5, 10 * scale);
    const innerDotR: number = Math.max(4.8, 6.5 * scale);
    const ovulDotR: number = Math.max(3.5, 4.5 * scale);
    const startBase: number = -Math.PI / 2;

    this.ctx.clearRect(0, 0, size, size);

    // 1. 柔和底环
    this.ctx.beginPath();
    this.ctx.arc(cx, cy, radius, 0, Math.PI * 2);
    this.ctx.strokeStyle = this.theme.ringTrack;
    this.ctx.lineWidth = lineWidth;
    this.ctx.lineCap = 'round';
    this.ctx.stroke();

    const cycleLen: number = Math.max(20, this.summary.cycleLength);
    const periodLen: number = Math.max(2, Math.min(10, this.summary.periodLength));

    if (this.summary.phase === CyclePhase.PREGNANCY) {
      // 孕期进度弧
      const endAngle: number = startBase + Math.PI * 2 * Math.max(0.04, Math.min(1.0, this.summary.ringProgress));
      this.ctx.beginPath();
      this.ctx.arc(cx, cy, radius, startBase, endAngle);
      this.ctx.strokeStyle = this.theme.sage;
      this.ctx.lineWidth = lineWidth;
      this.ctx.lineCap = 'round';
      this.ctx.stroke();

      const tx: number = cx + Math.cos(endAngle) * radius;
      const ty: number = cy + Math.sin(endAngle) * radius;
      this.ctx.beginPath();
      this.ctx.arc(tx, ty, outerDotR, 0, Math.PI * 2);
      this.ctx.fillStyle = this.theme.bgCard;
      this.ctx.fill();

      this.ctx.beginPath();
      this.ctx.arc(tx, ty, innerDotR, 0, Math.PI * 2);
      this.ctx.fillStyle = this.theme.sage;
      this.ctx.fill();
    } else if (this.summary.phase !== CyclePhase.EMPTY) {
      // 2. 经期弧段
      const periodRatio: number = periodLen / cycleLen;
      this.ctx.beginPath();
      this.ctx.arc(cx, cy, radius, startBase, startBase + Math.PI * 2 * periodRatio);
      this.ctx.strokeStyle = this.theme.coral;
      this.ctx.lineWidth = lineWidth;
      this.ctx.lineCap = 'round';
      this.ctx.stroke();

      // 3. 易孕窗口弧段（优先使用 LH/BBT 校准后的真实排卵周期日）
      const fallbackOvul: number = Math.max(periodLen + 2, cycleLen - this.lutealLength + 1);
      const ovulDay: number = this.summary.ovulationCycleDay > periodLen
        ? Math.min(cycleLen - 1, this.summary.ovulationCycleDay)
        : fallbackOvul;
      const fertileStartDay: number = Math.max(periodLen + 1, ovulDay - 5);
      const fertileEndDay: number = Math.min(cycleLen - 1, ovulDay + 1);
      const fertileStartAngle: number = startBase + Math.PI * 2 * ((fertileStartDay - 1) / cycleLen);
      const fertileEndAngle: number = startBase + Math.PI * 2 * (fertileEndDay / cycleLen);

      this.ctx.beginPath();
      this.ctx.arc(cx, cy, radius, fertileStartAngle, fertileEndAngle);
      this.ctx.strokeStyle = this.theme.sage;
      this.ctx.lineWidth = lineWidth;
      this.ctx.lineCap = 'round';
      this.ctx.stroke();

      // 4. 排卵日琥珀金小圆点
      const ovulAngle: number = startBase + Math.PI * 2 * ((ovulDay - 0.5) / cycleLen);
      const ox: number = cx + Math.cos(ovulAngle) * radius;
      const oy: number = cy + Math.sin(ovulAngle) * radius;
      this.ctx.beginPath();
      this.ctx.arc(ox, oy, ovulDotR, 0, Math.PI * 2);
      this.ctx.fillStyle = this.theme.amber;
      this.ctx.fill();

      // 5. 今日指示光点
      const clampedDay: number = Math.min(cycleLen, Math.max(1, this.summary.cycleDay));
      const todayAngle: number = startBase + Math.PI * 2 * ((clampedDay - 0.5) / cycleLen);
      const tx: number = cx + Math.cos(todayAngle) * radius;
      const ty: number = cy + Math.sin(todayAngle) * radius;

      // 柔和外圈
      this.ctx.beginPath();
      this.ctx.arc(tx, ty, outerDotR, 0, Math.PI * 2);
      this.ctx.fillStyle = this.theme.bgCard;
      this.ctx.fill();

      this.ctx.beginPath();
      this.ctx.arc(tx, ty, innerDotR, 0, Math.PI * 2);
      this.ctx.fillStyle = this.phaseAccent();
      this.ctx.fill();
    }
  }

  build() {
    Column({ space: 14 }) {
      Stack({ alignContent: Alignment.Center }) {
        Canvas(this.ctx)
          .width(this.ringSize)
          .height(this.ringSize)
          .hitTestBehavior(HitTestMode.None)
          .accessibilityLevel('no')
          .onReady(() => {
            this.canvasReady = true;
            this.lastDrawKey = '';
            this.drawRing(true);
          })
          .onDisAppear(() => {
            this.canvasReady = false;
            this.lastDrawKey = '';
          })

        Column({ space: 6 }) {
          Text(this.summary.phaseLabel)
            .fontSize(12)
            .minFontSize(10)
            .maxFontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(ThemeRegistry.badgeInkForPhase(this.summary.phase, this.theme))
            .backgroundColor(this.getPhaseBadgeBg())
            .padding({ left: 10, right: 10, top: 4, bottom: 4 })
            .borderRadius(AppMetrics.RADIUS_PILL)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .animation({ duration: 180, curve: Curve.EaseOut })

          Text(this.summary.headline)
            .fontSize(25)
            .minFontSize(15)
            .maxFontSize(25)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.theme.inkPrimary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })

          if (this.summary.phase === CyclePhase.PREGNANCY) {
            Text(this.summary.daysUntilDue > 0
              ? `距预产期 ${this.summary.daysUntilDue} 天`
              : (this.summary.daysUntilDue === 0 ? '今日预产期' : `已过预产期 ${Math.abs(this.summary.daysUntilDue)} 天`))
              .fontSize(12)
              .minFontSize(10)
              .maxFontSize(12)
              .fontColor(this.theme.sageDeep)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          } else if (this.summary.cycleDay > 0) {
            Text(`周期第 ${this.summary.cycleDay} / ${this.summary.cycleLength} 天`)
              .fontSize(12)
              .minFontSize(10)
              .maxFontSize(12)
              .fontColor(this.theme.inkSecondary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          } else {
            Text('零联网 · 纯本地加密')
              .fontSize(12)
              .minFontSize(10)
              .maxFontSize(12)
              .fontColor(this.theme.inkMuted)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }

          if (this.summary.phase !== CyclePhase.EMPTY && this.summary.phase !== CyclePhase.PREGNANCY && this.summary.conceptionRatePercent > 0) {
            Text(this.mode === TrackingMode.CONCEPTION
              ? `受孕几率 ${this.summary.conceptionRatePercent}% · ${this.summary.conceptionChance}`
              : `估算受孕几率 ${this.summary.conceptionRatePercent}%`)
              .fontSize(11)
              .minFontSize(9)
              .maxFontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.summary.conceptionRatePercent >= 15 ? this.theme.sageDeep : this.theme.inkMuted)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .margin({ top: 1 })
          }
        }
        .alignItems(HorizontalAlign.Center)
        .width(Math.round(this.ringSize * 0.76))
      }
      .width(this.ringSize)
      .height(this.ringSize)

      Text(this.summary.subline)
        .fontSize(13)
        .fontColor(this.theme.inkSecondary)
        .textAlign(TextAlign.Center)
        .lineHeight(19)
        .padding({ left: 8, right: 8 })

      // 快捷操作按钮区
      if (this.summary.phase === CyclePhase.PREGNANCY) {
        Button('记今日好孕状态 / 体感')
          .width('100%')
          .height(44)
          .fontSize(15)
          .minFontSize(12)
          .maxFontSize(15)
          .maxLines(1)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.theme.inkOnAccent)
          .backgroundColor(this.theme.sage)
          .borderRadius(AppMetrics.RADIUS_PILL)
          .margin({ top: 4 })
          .onClick(() => {
            this.onQuickLog();
          })
      } else {
        Row({ space: 10 }) {
          Button(this.summary.isInPeriod ? '大姨妈走了' : '大姨妈来了')
            .layoutWeight(1)
            .height(44)
            .padding({ left: 10, right: 10 })
            .fontSize(15)
            .minFontSize(11)
            .maxFontSize(15)
            .maxLines(1)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.theme.inkOnAccent)
            .backgroundColor(this.summary.isInPeriod ? this.theme.sage : this.theme.coral)
            .borderRadius(AppMetrics.RADIUS_PILL)
            .onClick(() => {
              this.onPeriodAction();
            })

          Button('记今日状态')
            .layoutWeight(1)
            .height(44)
            .padding({ left: 10, right: 10 })
            .fontSize(15)
            .minFontSize(11)
            .maxFontSize(15)
            .maxLines(1)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.theme.inkPrimary)
            .backgroundColor(this.theme.bgSoft)
            .border({ width: 1, color: this.theme.borderLight })
            .borderRadius(AppMetrics.RADIUS_PILL)
            .onClick(() => {
              this.onQuickLog();
            })
        }
        .width('100%')
        .padding({ top: 4 })
      }
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 18, bottom: 16 })
    .backgroundColor(this.theme.bgCard)
    .borderRadius(AppMetrics.RADIUS_XL)
    .border({ width: 1, color: this.theme.borderLight })
    .alignItems(HorizontalAlign.Center)
    .onAreaChange((_oldVal: Area, newVal: Area) => {
      const cardW: number = Number(newVal.width);
      if (cardW > 0) {
        const innerW: number = Math.max(120, cardW - 32);
        const target: number = Math.round(Math.max(168, Math.min(236, innerW * 0.80)));
        if (Math.abs(target - this.ringSize) >= 4) {
          this.ringSize = target;
          if (this.canvasReady) {
            this.drawRing(true);
          }
        }
      }
    })
  }
}
