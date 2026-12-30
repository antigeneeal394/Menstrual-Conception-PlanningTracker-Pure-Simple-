import { AppMetrics, ThemePalette, ThemeRegistry } from '../theme/AppTheme';

/**
 * 纯离线就诊健康摘要报告与 CSV 明细导出抽屉（参考 Flo / Apple 健康报告导出体验）
 * 支持切换「就诊摘要 (TXT)」与「明细表格 (CSV)」，一键复制或通过系统文件选择器导出本地文件。
 */
@Component
export struct DoctorReportSheet {
  @StorageProp('activeTheme') theme: ThemePalette = ThemeRegistry.defaultLight();
  @Prop reportText: string = '';
  @Prop csvText: string = '';
  @Prop today: string = '';

  @State formatMode: string = 'txt'; // 'txt' | 'csv'

  onCopyText: (content: string, label: string) => void = (_c: string, _l: string) => {};
  onExportReportFile: (content: string, isCsv: boolean) => void = (_c: string, _isCsv: boolean) => {};
  onClose: () => void = () => {};

  private currentContent(): string {
    return this.formatMode === 'csv' ? this.csvText : this.reportText;
  }

  private csvPreviewLines(): string {
    if (this.csvText.length === 0) {
      return '暂无可导出的表格数据';
    }
    const clean: string = this.csvText.charAt(0) === '\uFEFF' ? this.csvText.slice(1) : this.csvText;
    const lines: string[] = clean.split('\n');
    if (lines.length <= 24) {
      return clean;
    }
    return lines.slice(0, 24).join('\n') + `\n...（共 ${lines.length - 1} 天记录，导出文件包含完整数据）`;
  }

  build() {
    Column() {
      // 顶部栏
      Row({ space: 10 }) {
        Column({ space: 2 }) {
          Text('就诊摘要与明细导出')
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.theme.inkPrimary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(`截至 ${this.today} · 本机离线生成，不联网上传`)
            .fontSize(11)
            .fontColor(this.theme.inkMuted)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        Button('关闭')
          .height(40)
          .padding({ left: 16, right: 16 })
          .fontSize(13)
          .minFontSize(11)
          .maxFontSize(13)
          .maxLines(1)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.theme.inkPrimary)
          .backgroundColor(this.theme.bgSoft)
          .border({ width: 1, color: this.theme.borderLight })
          .borderRadius(AppMetrics.RADIUS_PILL)
          .accessibilityText('关闭就诊摘要抽屉')
          .onClick(() => {
            this.onClose();
          })
      }
      .width('100%')
      .constraintSize({ maxWidth: 600 })
      .padding({ left: 20, right: 20, top: 14, bottom: 12 })
      .border({ width: { bottom: 1 }, color: this.theme.divider })

      // 格式切换分段条
      Row({ space: 4 }) {
        Text('就诊摘要 (TXT)')
          .layoutWeight(1)
          .height(40)
          .textAlign(TextAlign.Center)
          .fontSize(12)
          .minFontSize(10)
          .maxFontSize(12)
          .maxLines(1)
          .fontWeight(this.formatMode === 'txt' ? FontWeight.Bold : FontWeight.Medium)
          .fontColor(this.formatMode === 'txt' ? this.theme.inkOnAccent : this.theme.inkSecondary)
          .backgroundColor(this.formatMode === 'txt' ? this.theme.coral : '#00000000')
          .borderRadius(AppMetrics.RADIUS_PILL)
          .animation({ duration: 180, curve: Curve.EaseOut })
          .accessibilityText('切换为就诊摘要文本格式')
          .accessibilitySelected(this.formatMode === 'txt')
          .onClick(() => {
            this.formatMode = 'txt';
          })

        Text('记录明细 (CSV)')
          .layoutWeight(1)
          .height(40)
          .textAlign(TextAlign.Center)
          .fontSize(12)
          .minFontSize(10)
          .maxFontSize(12)
          .maxLines(1)
          .fontWeight(this.formatMode === 'csv' ? FontWeight.Bold : FontWeight.Medium)
          .fontColor(this.formatMode === 'csv' ? this.theme.inkOnAccent : this.theme.inkSecondary)
          .backgroundColor(this.formatMode === 'csv' ? this.theme.sage : '#00000000')
          .borderRadius(AppMetrics.RADIUS_PILL)
          .animation({ duration: 180, curve: Curve.EaseOut })
          .accessibilityText('切换为记录明细表格格式')
          .accessibilitySelected(this.formatMode === 'csv')
          .onClick(() => {
            this.formatMode = 'csv';
          })
      }
      .width('100%')
      .constraintSize({ maxWidth: 600 })
      .padding(3)
      .margin({ left: 20, right: 20, top: 12, bottom: 10 })
      .backgroundColor(this.theme.bgSoft)
      .borderRadius(AppMetrics.RADIUS_PILL)

      // 预览正文区域
      Scroll() {
        Column({ space: 10 }) {
          Row({ space: 8 }) {
            Text(this.formatMode === 'txt' ? '适合就诊展示' : '兼容 Excel/WPS')
              .fontSize(10)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.theme.inkOnAccent)
              .backgroundColor(this.formatMode === 'txt' ? this.theme.coral : this.theme.sage)
              .padding({ left: 8, right: 8, top: 2, bottom: 2 })
              .borderRadius(AppMetrics.RADIUS_PILL)
            Text(this.formatMode === 'txt'
              ? '含周期范围、节律偏移、经血观察与体感阶段汇总'
              : 'UTF-8 BOM 表格格式，含防公式注入安全转义')
              .fontSize(11)
              .fontColor(this.theme.inkSecondary)
              .layoutWeight(1)
          }
          .width('100%')
          .padding(10)
          .backgroundColor(this.formatMode === 'txt' ? this.theme.coralSoft : this.theme.sageSoft)
          .borderRadius(AppMetrics.RADIUS_MD)

          Text(this.formatMode === 'csv'
            ? this.csvPreviewLines()
            : (this.reportText.length > 0 ? this.reportText : '暂无可生成的就诊摘要'))
            .width('100%')
            .fontSize(12)
            .fontColor(this.theme.inkPrimary)
            .lineHeight(19)
            .copyOption(CopyOptions.LocalDevice)
            .padding(14)
            .backgroundColor(this.theme.bgCard)
            .borderRadius(AppMetrics.RADIUS_MD)
            .border({ width: 1, color: this.theme.borderLight })

          Text('提示：报告内容完全在本机生成，不含任何账号与设备识别信息，仅供就诊沟通与个人留档参考。')
            .fontSize(10)
            .fontColor(this.theme.inkMuted)
            .lineHeight(15)
            .width('100%')
            .padding({ bottom: 12 })
        }
        .width('100%')
        .constraintSize({ maxWidth: 600 })
        .padding({ left: 20, right: 20 })
      }
      .layoutWeight(1)
      .width('100%')
      .align(Alignment.Top)

      // 底部操作栏
      Row({ space: 10 }) {
        Button('一键复制')
          .layoutWeight(1)
          .height(44)
          .fontSize(14)
          .minFontSize(11)
          .maxFontSize(14)
          .maxLines(1)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.theme.inkPrimary)
          .backgroundColor(this.theme.bgSoft)
          .border({ width: 1, color: this.theme.borderStrong })
          .borderRadius(AppMetrics.RADIUS_PILL)
          .onClick(() => {
            this.onCopyText(
              this.currentContent(),
              this.formatMode === 'csv' ? '已复制 CSV 表格内容' : '已复制就诊摘要报告'
            );
          })

        Button(this.formatMode === 'csv' ? '导出 CSV 文件' : '导出 TXT 报告')
          .layoutWeight(1)
          .height(44)
          .fontSize(14)
          .minFontSize(11)
          .maxFontSize(14)
          .maxLines(1)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.theme.inkOnAccent)
          .backgroundColor(this.formatMode === 'csv' ? this.theme.sage : this.theme.coral)
          .borderRadius(AppMetrics.RADIUS_PILL)
          .onClick(() => {
            this.onExportReportFile(this.currentContent(), this.formatMode === 'csv');
          })
      }
      .width('100%')
      .constraintSize({ maxWidth: 600 })
      .padding({ left: 20, right: 20, top: 10, bottom: 18 })
      .border({ width: { top: 1 }, color: this.theme.divider })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.theme.bgCanvas)
  }
}
