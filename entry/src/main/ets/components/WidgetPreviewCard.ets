import { WidgetSnapshot } from '../model/CycleModels';
import { AppColors, AppMetrics } from '../theme/AppTheme';

/**
 * 鸿蒙桌面万能卡片应用内实时预览组件（2×2 与 2×4）
 * 切换「卡片隐私脱敏」时可即时预览桌面卡片实际呈现文案。
 */
@Component
export struct WidgetPreviewCard {
  @Prop snapshot: WidgetSnapshot = new WidgetSnapshot(
    '准备就绪', '记录首次经期', '纯本地离线', '#D97C7E', '#FAEAE9',
    '经期守护', '本地离线', 0, '点击记录开启预测', false, ''
  );

  build() {
    Column({ space: 12 }) {
      Row({ space: 12 }) {
        // 2x2 迷你卡片预览
        Column() {
          Row({ space: 4 }) {
            Text(this.snapshot.phaseTitle)
              .fontSize(10)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.snapshot.accentHex)
              .backgroundColor(this.snapshot.bgTintHex)
              .padding({ left: 7, right: 7, top: 2, bottom: 2 })
              .borderRadius(AppMetrics.RADIUS_PILL)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .constraintSize({ maxWidth: '75%' })
            Blank()
            Text('☾')
              .fontSize(11)
              .fontColor(this.snapshot.accentHex)
          }
          .width('100%')

          Blank()

          Text(this.snapshot.mainCountText)
            .fontSize(16)
            .minFontSize(13)
            .maxFontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor(AppColors.INK_PRIMARY)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })

          Text(this.snapshot.cycleDayText)
            .fontSize(10)
            .fontColor(AppColors.INK_SECONDARY)
            .margin({ top: 3 })
            .maxLines(1)

          Progress({ value: this.snapshot.progressPercent, total: 100, type: ProgressType.Linear })
            .width('100%')
            .height(5)
            .color(this.snapshot.accentHex)
            .backgroundColor('#EFEAE4')
            .margin({ top: 8 })
        }
        .layoutWeight(5)
        .height(128)
        .padding(12)
        .backgroundColor(AppColors.BG_CARD)
        .borderRadius(18)
        .border({ width: 1, color: AppColors.BORDER_LIGHT })
        .alignItems(HorizontalAlign.Start)

        // 2x4 宽卡预览
        Column() {
          Row({ space: 6 }) {
            Text(this.snapshot.modeTag)
              .fontSize(10)
              .fontColor(AppColors.INK_MUTED)
              .maxLines(1)
            Blank()
            Text(this.snapshot.phaseTitle)
              .fontSize(10)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.snapshot.accentHex)
              .backgroundColor(this.snapshot.bgTintHex)
              .padding({ left: 7, right: 7, top: 2, bottom: 2 })
              .borderRadius(AppMetrics.RADIUS_PILL)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .constraintSize({ maxWidth: '58%' })
          }
          .width('100%')

          Blank()

          Text(this.snapshot.mainCountText)
            .fontSize(18)
            .minFontSize(14)
            .maxFontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor(AppColors.INK_PRIMARY)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })

          Text(this.snapshot.nextMilestoneText)
            .fontSize(11)
            .fontColor(AppColors.INK_SECONDARY)
            .margin({ top: 3 })
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })

          Progress({ value: this.snapshot.progressPercent, total: 100, type: ProgressType.Linear })
            .width('100%')
            .height(5)
            .color(this.snapshot.accentHex)
            .backgroundColor('#EFEAE4')
            .margin({ top: 8 })
        }
        .layoutWeight(7)
        .height(128)
        .padding(12)
        .backgroundColor(AppColors.BG_CARD)
        .borderRadius(18)
        .border({ width: 1, color: AppColors.BORDER_LIGHT })
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')

      Text('在鸿蒙桌面双指捏合 → 服务卡片 → 搜索「素月」，即可添加 2×2 或 2×4 桌面卡片。')
        .fontSize(11)
        .fontColor(AppColors.INK_MUTED)
        .lineHeight(16)
    }
    .width('100%')
  }
}
