import { CyclePhaseBarItem } from '../model/CycleModels';
import { AppMetrics, ThemePalette, ThemeRegistry } from '../theme/AppTheme';

/**
 * 周期节律 / 孕期三阶段速览条（参考 Clue Cycle Phase Insights）
 * 使用比例分段条直观展示当前所处阶段，点击任意阶段可就地查看能量与养护建议。
 */
@Component
export struct CyclePhaseTimeline {
  @StorageProp('activeTheme') theme: ThemePalette = ThemeRegistry.defaultLight();
  @Prop @Watch('onSegmentsChanged') segments: CyclePhaseBarItem[] = [];
  @Prop isPregnancy: boolean = false;
  @Prop fertilityAdvice: string = '';

  @State selectedKey: string = '';

  aboutToAppear(): void {
    this.syncSelectedToCurrent();
  }

  onSegmentsChanged(): void {
    let found: boolean = false;
    for (let i = 0; i < this.segments.length; i++) {
      if (this.segments[i].key === this.selectedKey) {
        found = true;
        break;
      }
    }
    if (!found) {
      this.syncSelectedToCurrent();
    }
  }

  private syncSelectedToCurrent(): void {
    for (let i = 0; i < this.segments.length; i++) {
      if (this.segments[i].isCurrent) {
        this.selectedKey = this.segments[i].key;
        return;
      }
    }
    this.selectedKey = this.segments.length > 0 ? this.segments[0].key : '';
  }

  private activeSegment(): CyclePhaseBarItem | null {
    for (let i = 0; i < this.segments.length; i++) {
      if (this.segments[i].key === this.selectedKey) {
        return this.segments[i];
      }
    }
    for (let i = 0; i < this.segments.length; i++) {
      if (this.segments[i].isCurrent) {
        return this.segments[i];
      }
    }
    return this.segments.length > 0 ? this.segments[0] : null;
  }

  private activeSegTone(): string {
    const seg: CyclePhaseBarItem | null = this.activeSegment();
    return seg !== null ? seg.toneKey : 'stone';
  }

  private activeSegLabel(): string {
    const seg: CyclePhaseBarItem | null = this.activeSegment();
    return seg !== null ? seg.label : '';
  }

  private activeSegEnergy(): string {
    const seg: CyclePhaseBarItem | null = this.activeSegment();
    return seg !== null ? seg.energyHint : '';
  }

  private activeSegAdvice(): string {
    const seg: CyclePhaseBarItem | null = this.activeSegment();
    return seg !== null ? seg.careAdvice : '';
  }

  private activeSegIsCurrent(): boolean {
    const seg: CyclePhaseBarItem | null = this.activeSegment();
    return seg !== null && seg.isCurrent;
  }

  private toneAccent(toneKey: string): string {
    if (toneKey === 'coral') {
      return this.theme.coral;
    }
    if (toneKey === 'sage') {
      return this.theme.sage;
    }
    if (toneKey === 'amber') {
      return this.theme.amber;
    }
    return this.theme.stone;
  }

  private toneDeep(toneKey: string): string {
    if (toneKey === 'coral') {
      return this.theme.coralDeep;
    }
    if (toneKey === 'sage') {
      return this.theme.sageDeep;
    }
    if (toneKey === 'amber') {
      return this.theme.amber;
    }
    return this.theme.inkSecondary;
  }

  private toneSoft(toneKey: string): string {
    if (toneKey === 'coral') {
      return this.theme.coralSoft;
    }
    if (toneKey === 'sage') {
      return this.theme.sageSoft;
    }
    if (toneKey === 'amber') {
      return this.theme.amberSoft;
    }
    return this.theme.stoneSoft;
  }

  build() {
    Column({ space: 10 }) {
      Row({ space: 8 }) {
        Text(this.isPregnancy ? '孕期三阶段旅程' : '本周期节律阶段')
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.theme.inkPrimary)
          .layoutWeight(1)
        Text('点击阶段查看提示')
          .fontSize(11)
          .fontColor(this.theme.inkMuted)
      }
      .width('100%')

      // 比例分段进度条（外层 28vp 触控热区，内层保持纤细 8/12vp 视觉条）
      Row({ space: 3 }) {
        ForEach(this.segments, (seg: CyclePhaseBarItem) => {
          Row() {
            Row()
              .width('100%')
              .height(this.selectedKey === seg.key ? 12 : 8)
              .borderRadius(6)
              .backgroundColor(seg.isCurrent || this.selectedKey === seg.key
                ? this.toneAccent(seg.toneKey)
                : this.toneSoft(seg.toneKey))
              .border({
                width: seg.isCurrent ? 1.5 : 0,
                color: seg.isCurrent ? this.theme.inkPrimary : '#00000000'
              })
              .animation({ duration: 200, curve: Curve.EaseOut })
          }
          .layoutWeight(Math.max(1, seg.weight))
          .height(28)
          .alignItems(VerticalAlign.Center)
          .accessibilityText(`查看${seg.label}阶段进度条`)
          .onClick(() => {
            this.selectedKey = seg.key;
          })
        }, (seg: CyclePhaseBarItem) => `segbar_${seg.key}_${seg.weight}_${seg.isCurrent}_${this.selectedKey === seg.key}_${this.theme.id}_${this.theme.isDark}`)
      }
      .width('100%')
      .height(28)
      .alignItems(VerticalAlign.Center)

      // 可点击阶段标签行（>= 44vp 热区 + bgCard 高对比底色保障全 10 套主题 >= 4.5:1）
      Row({ space: 6 }) {
        ForEach(this.segments, (seg: CyclePhaseBarItem) => {
          Column({ space: 2 }) {
            Text(seg.isCurrent ? `● ${seg.label}` : seg.label)
              .fontSize(11)
              .minFontSize(9)
              .maxFontSize(11)
              .maxLines(1)
              .fontWeight(this.selectedKey === seg.key || seg.isCurrent ? FontWeight.Bold : FontWeight.Medium)
              .fontColor(this.toneDeep(seg.toneKey))
            Text(seg.rangeText)
              .fontSize(9)
              .minFontSize(8)
              .maxFontSize(9)
              .maxLines(1)
              .fontColor(this.selectedKey === seg.key ? this.theme.inkPrimary : this.theme.inkSecondary)
          }
          .layoutWeight(1)
          .constraintSize({ minHeight: 44 })
          .justifyContent(FlexAlign.Center)
          .padding({ left: 4, right: 4, top: 6, bottom: 6 })
          .backgroundColor(this.selectedKey === seg.key ? this.toneSoft(seg.toneKey) : this.theme.bgCard)
          .border({
            width: this.selectedKey === seg.key ? 1.5 : 1,
            color: this.selectedKey === seg.key ? this.toneAccent(seg.toneKey) : this.theme.borderLight
          })
          .borderRadius(AppMetrics.RADIUS_SM)
          .animation({ duration: 180, curve: Curve.EaseOut })
          .alignItems(HorizontalAlign.Center)
          .accessibilityText(`查看${seg.label}${seg.rangeText}养护建议`)
          .onClick(() => {
            this.selectedKey = seg.key;
          })
        }, (seg: CyclePhaseBarItem) => `segchip_${seg.key}_${seg.rangeText}_${seg.isCurrent}_${this.selectedKey === seg.key}_${this.theme.id}_${this.theme.isDark}`)
      }
      .width('100%')

      // 当前选中阶段详情卡
      if (this.activeSegLabel().length > 0) {
        Column({ space: 4 }) {
          Row({ space: 6 }) {
            Text(this.activeSegLabel())
              .fontSize(12)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.toneDeep(this.activeSegTone()))
            Text(this.activeSegEnergy())
              .fontSize(11)
              .fontColor(this.theme.inkSecondary)
              .layoutWeight(1)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            if (this.activeSegIsCurrent()) {
              Text('当前')
                .fontSize(10)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.toneDeep(this.activeSegTone()))
                .backgroundColor(this.theme.bgCard)
                .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                .borderRadius(AppMetrics.RADIUS_PILL)
            }
          }
          .width('100%')

          Text(this.activeSegAdvice())
            .fontSize(12)
            .fontColor(this.theme.inkPrimary)
            .lineHeight(18)
            .width('100%')
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 10, bottom: 10 })
        .backgroundColor(this.toneSoft(this.activeSegTone()))
        .borderRadius(AppMetrics.RADIUS_MD)
      }

      // 备孕模式下额外显示精准时机指引（参考 Premom / Fertility Friend）
      if (this.fertilityAdvice.length > 0 && !this.isPregnancy) {
        Row({ space: 6 }) {
          Text('备孕提示')
            .fontSize(10)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.theme.inkOnAccent)
            .backgroundColor(this.theme.sage)
            .padding({ left: 6, right: 6, top: 2, bottom: 2 })
            .borderRadius(AppMetrics.RADIUS_PILL)
          Text(this.fertilityAdvice)
            .fontSize(11)
            .fontColor(this.theme.sageDeep)
            .lineHeight(16)
            .layoutWeight(1)
        }
        .width('100%')
        .padding({ left: 10, right: 10, top: 8, bottom: 8 })
        .backgroundColor(this.theme.sageSoft)
        .borderRadius(AppMetrics.RADIUS_MD)
        .alignItems(VerticalAlign.Center)
      }
    }
    .width('100%')
    .padding(14)
    .backgroundColor(this.theme.bgCard)
    .borderRadius(AppMetrics.RADIUS_LG)
    .border({ width: 1, color: this.theme.borderLight })
  }
}
