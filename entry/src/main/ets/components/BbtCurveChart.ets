import { BbtPoint, IntimacyType, LhTestResult } from '../model/CycleModels';
import { DateUtil } from '../domain/DateUtil';
import { AppMetrics, ThemePalette, ThemeRegistry } from '../theme/AppTheme';

@Component
struct BbtMiniLegend {
  @StorageProp('activeTheme') theme: ThemePalette = ThemeRegistry.defaultLight();
  @Prop hex: string = '';
  @Prop label: string = '';

  build() {
    Row({ space: 4 }) {
      Row()
        .width(8)
        .height(8)
        .borderRadius(4)
        .backgroundColor(this.hex)
      Text(this.label)
        .fontSize(10)
        .fontColor(this.theme.inkMuted)
    }
    .margin({ left: 6, right: 6, bottom: 4 })
  }
}

/**
 * 基础体温 BBT 与排卵试纸 LH 联合曲线图（ArkUI Canvas 绘制）
 * 标注易孕窗淡绿底色、3-over-6 双相覆盖线、LH 强阳徽标与同房节点，支持多配色与深浅色实时重绘。
 */
@Component
export struct BbtCurveChart {
  @StorageProp('activeTheme') @Watch('onDataChanged') theme: ThemePalette = ThemeRegistry.defaultLight();
  @Prop @Watch('onDataChanged') points: BbtPoint[] = [];
  @Prop @Watch('onDataChanged') coverline: number = 0;
  @Prop @Watch('onDataChanged') shiftDate: string = '';

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private canvasWidth: number = 320;
  private canvasHeight: number = 192;
  private ready: boolean = false;

  onDataChanged(): void {
    if (this.ready) {
      this.drawChart();
    }
  }

  private getTempPoints(): BbtPoint[] {
    const out: BbtPoint[] = [];
    for (let i = 0; i < this.points.length; i++) {
      if (this.points[i].temp >= 35.0 && this.points[i].temp <= 40.0) {
        out.push(this.points[i]);
      }
    }
    return out;
  }

  private chartAccessibilitySummary(): string {
    const temps: BbtPoint[] = this.getTempPoints();
    if (temps.length === 0) {
      return '基础体温曲线图，暂无有效体温记录';
    }
    const latest: BbtPoint = temps[temps.length - 1];
    let text: string = `基础体温曲线图，共 ${temps.length} 条有效体温记录，最新体温 ${latest.temp.toFixed(2)} 摄氏度`;
    if (this.coverline >= 35.0 && this.coverline <= 40.0) {
      text += `，双相覆盖线 ${this.coverline.toFixed(2)} 摄氏度`;
    }
    if (this.shiftDate.length > 0) {
      text += `，升温起始于 ${DateUtil.formatShortChinese(this.shiftDate)}`;
    }
    return text;
  }

  private drawChart(): void {
    const w: number = this.canvasWidth;
    const h: number = this.canvasHeight;
    this.ctx.clearRect(0, 0, w, h);

    const tempPts: BbtPoint[] = this.getTempPoints();
    if (tempPts.length === 0) {
      return;
    }

    const padLeft: number = 38;
    const padRight: number = 16;
    const padTop: number = 22;
    const padBottom: number = 26;
    const chartW: number = w - padLeft - padRight;
    const chartH: number = h - padTop - padBottom;

    // 计算纵轴温度范围（默认 36.0 ~ 37.2，动态扩展）
    let minT: number = 36.0;
    let maxT: number = 37.2;
    for (let i = 0; i < tempPts.length; i++) {
      if (tempPts[i].temp - 0.15 < minT) {
        minT = Math.floor((tempPts[i].temp - 0.15) * 10) / 10;
      }
      if (tempPts[i].temp + 0.15 > maxT) {
        maxT = Math.ceil((tempPts[i].temp + 0.15) * 10) / 10;
      }
    }
    const spanT: number = Math.max(0.8, maxT - minT);

    // 横轴天数范围
    let maxDay: number = 16;
    for (let i = 0; i < this.points.length; i++) {
      if (this.points[i].cycleDay > maxDay) {
        maxDay = this.points[i].cycleDay;
      }
    }

    const xForDay = (day: number): number => {
      if (maxDay <= 1) {
        return padLeft + chartW / 2;
      }
      return padLeft + ((day - 1) / (maxDay - 1)) * chartW;
    };

    const yForTemp = (t: number): number => {
      const ratio: number = (t - minT) / spanT;
      return padTop + chartH * (1 - ratio);
    };

    // 1. 绘制易孕窗背景带
    let fertileStartDay: number = 0;
    let fertileEndDay: number = 0;
    for (let i = 0; i < this.points.length; i++) {
      if (this.points[i].isFertile) {
        if (fertileStartDay === 0 || this.points[i].cycleDay < fertileStartDay) {
          fertileStartDay = this.points[i].cycleDay;
        }
        if (this.points[i].cycleDay > fertileEndDay) {
          fertileEndDay = this.points[i].cycleDay;
        }
      }
    }
    if (fertileStartDay > 0 && fertileEndDay >= fertileStartDay) {
      const fx1: number = Math.max(padLeft, xForDay(fertileStartDay) - 6);
      const fx2: number = Math.min(w - padRight, xForDay(fertileEndDay) + 6);
      this.ctx.fillStyle = this.theme.sageSoft;
      this.ctx.fillRect(fx1, padTop, fx2 - fx1, chartH);
    }

    // 2. 水平辅助刻度线
    const gridSteps: number = 3;
    for (let i = 0; i <= gridSteps; i++) {
      const tempVal: number = minT + (spanT * i) / gridSteps;
      const gy: number = yForTemp(tempVal);
      this.ctx.beginPath();
      this.ctx.moveTo(padLeft, gy);
      this.ctx.lineTo(w - padRight, gy);
      this.ctx.strokeStyle = this.theme.chartGrid;
      this.ctx.lineWidth = 1;
      this.ctx.stroke();

      this.ctx.font = '10vp sans-serif';
      this.ctx.fillStyle = this.theme.inkMuted;
      this.ctx.textAlign = 'right';
      this.ctx.fillText(tempVal.toFixed(1), padLeft - 6, gy + 3);
    }

    // 3. 若检测到双相升温覆盖线，绘制琥珀虚线
    if (this.coverline >= minT && this.coverline <= maxT) {
      const cy: number = yForTemp(this.coverline);
      this.ctx.save();
      this.ctx.setLineDash([5, 4]);
      this.ctx.beginPath();
      this.ctx.moveTo(padLeft, cy);
      this.ctx.lineTo(w - padRight, cy);
      this.ctx.strokeStyle = this.theme.amber;
      this.ctx.lineWidth = 1.4;
      this.ctx.stroke();
      this.ctx.restore();

      this.ctx.font = '10vp sans-serif';
      this.ctx.fillStyle = this.theme.amber;
      this.ctx.textAlign = 'right';
      this.ctx.fillText(`覆盖线 ${this.coverline.toFixed(2)}℃`, w - padRight, cy - 4);
    }

    // 4. 温度折线
    this.ctx.beginPath();
    for (let i = 0; i < tempPts.length; i++) {
      const px: number = xForDay(tempPts[i].cycleDay);
      const py: number = yForTemp(tempPts[i].temp);
      if (i === 0) {
        this.ctx.moveTo(px, py);
      } else {
        this.ctx.lineTo(px, py);
      }
    }
    this.ctx.strokeStyle = this.theme.sage;
    this.ctx.lineWidth = 2.2;
    this.ctx.lineJoin = 'round';
    this.ctx.stroke();

    // 5. 温度节点
    for (let i = 0; i < tempPts.length; i++) {
      const pt: BbtPoint = tempPts[i];
      const px: number = xForDay(pt.cycleDay);
      const py: number = yForTemp(pt.temp);

      this.ctx.beginPath();
      this.ctx.arc(px, py, 4, 0, Math.PI * 2);
      this.ctx.fillStyle = this.theme.bgCard;
      this.ctx.fill();
      this.ctx.strokeStyle = pt.isOvulation ? this.theme.amber : this.theme.sageDeep;
      this.ctx.lineWidth = 2;
      this.ctx.stroke();
    }

    // 5b. LH 强阳/阳性徽标与备孕同房节点（覆盖仅记录试纸/同房而未测体温的日期）
    for (let i = 0; i < this.points.length; i++) {
      const pt: BbtPoint = this.points[i];
      const px: number = xForDay(pt.cycleDay);
      if (pt.lhResult === LhTestResult.PEAK || pt.lhResult === LhTestResult.POSITIVE) {
        const badgeY: number = pt.temp >= 35.0 ? Math.max(padTop + 9, yForTemp(pt.temp) - 9) : padTop + 10;
        this.ctx.font = '9vp sans-serif';
        this.ctx.fillStyle = this.theme.amber;
        this.ctx.textAlign = 'center';
        this.ctx.fillText(pt.lhResult === LhTestResult.PEAK ? '强阳' : '阳', px, badgeY);
      }

      if (pt.intimacy === IntimacyType.UNPROTECTED) {
        this.ctx.beginPath();
        this.ctx.arc(px, padTop + chartH - 5, 3, 0, Math.PI * 2);
        this.ctx.fillStyle = this.theme.coral;
        this.ctx.fill();
      }
    }

    // 6. X 轴周期天刻度
    const xStep: number = w < 260 ? (maxDay <= 15 ? 4 : 6) : (maxDay <= 15 ? 3 : 5);
    for (let d = 1; d <= maxDay; d += xStep) {
      const dx: number = xForDay(d);
      this.ctx.font = w < 260 ? '9vp sans-serif' : '10vp sans-serif';
      this.ctx.fillStyle = this.theme.inkMuted;
      this.ctx.textAlign = 'center';
      this.ctx.fillText(`D${d}`, dx, h - 7);
    }
  }

  build() {
    Column({ space: 8 }) {
      Row({ space: 8 }) {
        Text('基础体温（BBT）与排卵曲线')
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.theme.inkPrimary)
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (this.coverline > 0) {
          Text(DateUtil.isValidDateString(this.shiftDate)
            ? `双相升温 ${DateUtil.formatShortChinese(this.shiftDate)}`
            : '双相升温已确认')
            .fontSize(11)
            .minFontSize(9)
            .maxFontSize(11)
            .fontColor(this.theme.amber)
            .backgroundColor(this.theme.amberSoft)
            .padding({ left: 8, right: 8, top: 3, bottom: 3 })
            .borderRadius(AppMetrics.RADIUS_PILL)
            .maxLines(1)
            .flexShrink(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        } else {
          Text('℃ · 本周期')
            .fontSize(11)
            .fontColor(this.theme.inkMuted)
            .maxLines(1)
        }
      }
      .width('100%')

      if (this.getTempPoints().length < 2) {
        Column({ space: 6 }) {
          Text('连续记录 2 天以上晨起体温后自动绘制 BBT 曲线')
            .fontSize(13)
            .fontColor(this.theme.inkSecondary)
            .textAlign(TextAlign.Center)
          Text('排卵后基础体温通常会上升 0.3~0.5℃，结合 LH 强阳更易锁定受孕窗')
            .fontSize(11)
            .fontColor(this.theme.inkMuted)
            .textAlign(TextAlign.Center)
        }
        .width('100%')
        .height(126)
        .padding({ left: 16, right: 16 })
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .backgroundColor(this.theme.bgSoft)
        .borderRadius(AppMetrics.RADIUS_MD)
      } else {
        Canvas(this.ctx)
          .width('100%')
          .height(this.canvasHeight)
          .accessibilityText(this.chartAccessibilitySummary())
          .onAreaChange((_oldVal: Area, newVal: Area) => {
            const nw: number = Number(newVal.width);
            if (nw > 0) {
              this.canvasWidth = nw;
              if (this.ready) {
                this.drawChart();
              }
            }
          })
          .onReady(() => {
            if (this.ctx.width > 0) {
              this.canvasWidth = this.ctx.width;
            }
            this.ready = true;
            this.drawChart();
          })
          .onDisAppear(() => {
            this.ready = false;
          })

        Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Center }) {
          BbtMiniLegend({ hex: this.theme.sage, label: '体温折线' })
          BbtMiniLegend({ hex: this.theme.sageTint, label: '易孕期' })
          BbtMiniLegend({ hex: this.theme.amber, label: 'LH强阳/覆盖线' })
          BbtMiniLegend({ hex: this.theme.coral, label: '备孕同房' })
        }
        .width('100%')
        .padding({ top: 2 })
      }
    }
    .width('100%')
    .padding(16)
    .backgroundColor(this.theme.bgCard)
    .borderRadius(AppMetrics.RADIUS_LG)
    .border({ width: 1, color: this.theme.borderLight })
  }
}
