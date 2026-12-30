/**
 * 素月鸿蒙桌面万能卡片 UI（自适应 2×2 与 2×4）
 * 严格遵循 ArkTS 卡片运行约束：不导入外部业务模块、不使用定时器、仅使用受支持的基础声明式组件。
 */
const widgetStorage: LocalStorage = new LocalStorage();

@Entry(widgetStorage)
@Component
struct CycleWidgetCard {
  @LocalStorageProp('phaseTitle') phaseTitle: string = '素月';
  @LocalStorageProp('mainCountText') mainCountText: string = '记录首次经期';
  @LocalStorageProp('accentHex') accentHex: string = '#C47072';
  @LocalStorageProp('bgTintHex') bgTintHex: string = '#FAEAE9';
  @LocalStorageProp('cycleDayText') cycleDayText: string = '本地离线';
  @LocalStorageProp('progressPercent') progressPercent: number = 0;
  @LocalStorageProp('nextMilestoneText') nextMilestoneText: string = '点击进入记录';
  @LocalStorageProp('cardBgHex') cardBgHex: string = '#FAF7F4';
  @LocalStorageProp('inkPrimaryHex') inkPrimaryHex: string = '#2F2A28';
  @LocalStorageProp('inkSecondaryHex') inkSecondaryHex: string = '#736862';
  @LocalStorageProp('inkMutedHex') inkMutedHex: string = '#8A807A';
  @LocalStorageProp('trackHex') trackHex: string = '#EDE6DF';

  build() {
    Column() {
      // 顶部状态胶囊 + 品牌月牙标记（约束最大宽防止 2×2 卡片挤压右侧图标）
      Row({ space: 4 }) {
        Text(this.phaseTitle)
          .fontSize(11)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.inkPrimaryHex)
          .backgroundColor(this.bgTintHex)
          .padding({ left: 8, right: 8, top: 3, bottom: 3 })
          .borderRadius(999)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .constraintSize({ maxWidth: '72%' })

        Blank()

        Text('☾')
          .fontSize(12)
          .fontColor(this.accentHex)
          .accessibilityLevel('no')
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      Blank()

      // 核心倒计时/阶段大字
      Text(this.mainCountText)
        .fontSize(19)
        .minFontSize(14)
        .maxFontSize(19)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.inkPrimaryHex)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })

      // 下一个关键里程碑
      Text(this.nextMilestoneText)
        .fontSize(11)
        .fontColor(this.inkSecondaryHex)
        .margin({ top: 3 })
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })

      // 周期进度条 + 周期天数
      Column({ space: 4 }) {
        Progress({ value: this.progressPercent, total: 100, type: ProgressType.Linear })
          .width('100%')
          .height(5)
          .color(this.accentHex)
          .backgroundColor(this.trackHex)

        Row() {
          Text(this.cycleDayText)
            .layoutWeight(1)
            .fontSize(10)
            .fontColor(this.inkMutedHex)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .margin({ right: 6 })
          Text('记一笔 ›')
            .fontSize(10)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.inkSecondaryHex)
            .maxLines(1)
        }
        .width('100%')
      }
      .width('100%')
      .margin({ top: 10 })
    }
    .width('100%')
    .height('100%')
    .padding(14)
    .backgroundColor(this.cardBgHex)
    .alignItems(HorizontalAlign.Start)
    .onClick(() => {
      postCardAction(this, {
        action: 'router',
        abilityName: 'EntryAbility',
        params: {
          targetTab: 0
        }
      });
    })
  }
}
