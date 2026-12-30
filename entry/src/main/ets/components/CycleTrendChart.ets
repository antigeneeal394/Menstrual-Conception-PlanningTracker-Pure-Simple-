import { CycleHistoryItem } from '../model/CycleModels';
import { DateParts, DateUtil } from '../domain/DateUtil';
import { AppMetrics, ThemePalette, ThemeRegistry } from '../theme/AppTheme';

/**
 * 周期长度趋势柱状图（ArkUI Canvas 绘制）
 * 展示最近最多 7 个已完成周期的长度对比与均值参考线，支持多配色与深浅色实时重绘。
 */
@Component
export struct CycleTrendChart {
  @StorageProp('activeTheme') @Watch('onDataChanged') theme: ThemePalette = ThemeRegistry.defaultLight();
  @Prop @Watch('onDataChanged') history: CycleHistoryItem[] = [];
  @Prop @Watch('onDataChanged') averageCycleLength: number = 28;

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private canvasWidth: number = 320;
  private canvasHeight: number = 176;
  private ready: boolean = false;

  onDataChanged(): void {
    if (this.ready) {
      this.drawChart();
    }
  }

  private getCompletedCycles(): CycleHistoryItem[] {
    const completed: CycleHistoryItem[] = [];
    // history 为倒序，取有 cycleLength > 0 的记录再按时间正序绘制
    for (let i = 0; i < this.history.length; i++) {
      const item: CycleHistoryItem = this.history[i];
      if (item.cycleLength >= 15 && item.cycleLength <= 90) {
        completed.push(item);
      }
      if (completed.length >= 7) {
        break;
      }
    }
    completed.reverse();
    return completed;
  }

  private chartAccessibilitySummary(): string {
    const items: CycleHistoryItem[] = this.getCompletedCycles();
    if (items.length === 0) {
      return '周期长度趋势图，暂无已完成周期数据';
    }
    const latest: CycleHistoryItem = items[items.length - 1];
    return `周期长度趋势图，展示最近 ${items.length} 个周期，平均 ${this.averageCycleLength} 天，最近一次 ${latest.cycleLength} 天`;
  }

  private drawChart(): void {
    const w: number = this.canvasWidth;
    const h: number = this.canvasHeight;
    this.ctx.clearRect(0, 0, w, h);

    const items: CycleHistoryItem[] = this.getCompletedCycles();
    if (items.length === 0) {
      return;
    }

    let maxLen: number = Math.max(this.averageCycleLength + 4, 34);
    let minLen: number = 18;
    for (let i = 0; i < items.length; i++) {
      if (items[i].cycleLength + 3 > maxLen) {
        maxLen = items[i].cycleLength + 3;
      }
      if (items[i].cycleLength - 4 < minLen) {
        minLen = Math.max(10, items[i].cycleLength - 4);
      }
    }

    const padTop: number = 26;
    const padBottom: number = 28;
    const isNarrow: boolean = w < 260;
    const padX: number = isNarrow ? 10 : 18;
    const chartH: number = h - padTop - padBottom;
    const chartW: number = w - padX * 2;

    // 均值虚线
    const avgRatio: number = (this.averageCycleLength - minLen) / Math.max(1, maxLen - minLen);
    const avgY: number = padTop + chartH * (1 - Math.max(0, Math.min(1, avgRatio)));
    this.ctx.save();
    this.ctx.setLineDash([4, 4]);
    this.ctx.beginPath();
    this.ctx.moveTo(padX, avgY);
    this.ctx.lineTo(w - padX, avgY);
    this.ctx.strokeStyle = this.theme.sage;
    this.ctx.lineWidth = 1.2;
    this.ctx.stroke();
    this.ctx.restore();

    // 绘制圆角柱
    const slotW: number = chartW / items.length;
    const barW: number = Math.min(28, slotW * 0.48);

    for (let i = 0; i < items.length; i++) {
      const item: CycleHistoryItem = items[i];
      const ratio: number = (item.cycleLength - minLen) / Math.max(1, maxLen - minLen);
      const barH: number = Math.max(16, chartH * Math.max(0.08, Math.min(1, ratio)));
      const bx: number = padX + slotW * i + (slotW - barW) / 2;
      const by: number = padTop + chartH - barH;
      const isLatest: boolean = i === items.length - 1;

      this.drawRoundedTopRect(bx, by, barW, barH, 7, isLatest ? this.theme.coral : this.theme.chartBarMuted);

      // 柱顶数字
      this.ctx.font = isNarrow ? '10vp sans-serif' : '11vp sans-serif';
      this.ctx.fillStyle = isLatest ? this.theme.coralDeep : this.theme.inkSecondary;
      this.ctx.textAlign = 'center';
      this.ctx.fillText(`${item.cycleLength}`, bx + barW / 2, by - 6);

      // X 轴月日
      const parts: DateParts = DateUtil.parseDateParts(item.startDate);
      this.ctx.font = isNarrow ? '9vp sans-serif' : '10vp sans-serif';
      this.ctx.fillStyle = this.theme.inkMuted;
      this.ctx.fillText(`${parts.month}/${parts.day}`, bx + barW / 2, h - 8);
    }
  }

  private drawRoundedTopRect(x: number, y: number, w: number, h: number, r: number, color: string): void {
    const rad: number = Math.min(r, w / 2, h / 2);
    this.ctx.beginPath();
    this.ctx.moveTo(x, y + h);
    this.ctx.lineTo(x, y + rad);
    this.ctx.quadraticCurveTo(x, y, x + rad, y);
    this.ctx.lineTo(x + w - rad, y);
    this.ctx.quadraticCurveTo(x + w, y, x + w, y + rad);
    this.ctx.lineTo(x + w, y + h);
    this.ctx.closePath();
    this.ctx.fillStyle = color;
    this.ctx.fill();
  }

  build() {
    Column({ space: 8 }) {
      Row({ space: 8 }) {
        Text('近期周期长度趋势')
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.theme.inkPrimary)
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(`均值 ${this.averageCycleLength} 天`)
          .fontSize(11)
          .fontColor(this.theme.sageDeep)
      }
      .width('100%')

      if (this.getCompletedCycles().length === 0) {
        Column({ space: 6 }) {
          Text('记录至少 2 次经期后自动生成周期趋势图')
            .fontSize(13)
            .fontColor(this.theme.inkSecondary)
            .textAlign(TextAlign.Center)
          Text('算法将采用近 6 次周期加权平均，越记录越贴合你的真实节律')
            .fontSize(11)
            .fontColor(this.theme.inkMuted)
            .textAlign(TextAlign.Center)
        }
        .width('100%')
        .height(120)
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
      }
    }
    .width('100%')
    .padding(16)
    .backgroundColor(this.theme.bgCard)
    .borderRadius(AppMetrics.RADIUS_LG)
    .border({ width: 1, color: this.theme.borderLight })
  }
}
