import { AppMetrics, ThemePalette, ThemeRegistry } from '../theme/AppTheme';

interface PrivacySection {
  title: string;
  body: string;
}

const PRIVACY_SECTIONS: PrivacySection[] = [
  {
    title: '一、零联网与零数据收集承诺',
    body: '素月 PureMoon 是一款纯离线本地记录应用。本应用未申请任何网络权限（不含 ohos.permission.INTERNET），不接入任何第三方统计、推送、广告或云端分析 SDK，不会向开发者或任何第三方服务器上传、共享或出售您的个人记录。'
  },
  {
    title: '二、本地存储与硬件级加密',
    body: '您主动录入的经期起止、经量、经血观察、体感症状、情绪、基础体温（BBT）、排卵试纸（LH）、同房记录、孕期末次经期、饮水、叶酸、体重与私密备注，均仅保存在您设备的应用私有沙箱内，由 HarmonyOS S2 级加密数据库（relationalStore，encrypt: true）与本地偏好存储进行保护。'
  },
  {
    title: '三、系统权限与调用说明',
    body: '本应用仅声明 1 项系统权限：ohos.permission.ACCESS_BIOMETRIC（生物特征识别），且仅在您主动开启应用隐私锁并点击指纹/面容解锁时，交由鸿蒙系统原生认证框架完成本机核验。本应用不读取、不留存任何指纹或人脸原始生物信息。导入导出 JSON/TXT/CSV 文件直接调用系统文件选择器，复制就诊摘要与未来日程仅写入系统剪贴板（不读取剪贴板），均无需额外权限；应用内升级保护快照亦自动剥离 PIN 哈希与盐值。'
  },
  {
    title: '四、换机迁移与离线备份',
    body: '本应用已接入鸿蒙原生 BackupExtensionAbility，仅在您主动使用华为「手机克隆」或「系统整机云备份」时由系统安全框架完成跨机迁移，并自动剥离本机隐私锁 PIN 哈希与盐值。手动导出的 JSON 备份文件保存在您自行选择的位置，请妥善保管。'
  },
  {
    title: '五、您的查阅、导出与彻底删除权',
    body: '您随时可在应用内查阅、修改或删除单条记录；可在「趋势 → 就诊报告」或「我的 → 备份与换机迁移」随时导出 JSON 备份、TXT 就诊摘要报告或 CSV 明细表格（均通过系统文件选择器完成，不申请额外存储权限），或点击「清空全部记录」立即永久抹除本机加密数据库与本地升级保护快照。卸载应用后，系统将清除应用私有沙箱内的全部本地数据。'
  },
  {
    title: '六、健康参考免责声明',
    body: '本应用提供的经期预测、排卵校准、受孕几率估算、孕周与产检节点提醒以及经血观察贴士，均基于您本机录入数据与一般生理统计规律生成，仅供个人日常健康记录参考，不构成任何医疗诊断、治疗意见或避孕依据。如有身体持续异常或不适，请及时前往正规医疗机构就诊。'
  }
];

/**
 * 纯离线应用内隐私声明与权限说明抽屉（满足华为应用市场隐私透明与健康类合规要求）
 */
@Component
export struct PrivacyStatementSheet {
  @StorageProp('activeTheme') theme: ThemePalette = ThemeRegistry.defaultLight();
  onClose: () => void = () => {};

  build() {
    Column() {
      // 顶部栏
      Row({ space: 10 }) {
        Column({ space: 2 }) {
          Text('隐私声明与权限说明')
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.theme.inkPrimary)
            .maxLines(1)
          Text('素月 PureMoon v1.0.0 · 纯离线零联网')
            .fontSize(11)
            .fontColor(this.theme.inkMuted)
            .maxLines(1)
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        Button('知道了')
          .height(40)
          .padding({ left: 16, right: 16 })
          .fontSize(13)
          .minFontSize(11)
          .maxFontSize(13)
          .maxLines(1)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.theme.inkOnAccent)
          .backgroundColor(this.theme.sage)
          .borderRadius(AppMetrics.RADIUS_PILL)
          .accessibilityText('关闭隐私声明')
          .onClick(() => {
            this.onClose();
          })
      }
      .width('100%')
      .constraintSize({ maxWidth: 600 })
      .padding({ left: 20, right: 20, top: 14, bottom: 12 })
      .border({ width: { bottom: 1 }, color: this.theme.divider })

      Scroll() {
        Column({ space: 12 }) {
          // 核心承诺摘要条
          Row({ space: 8 }) {
            Text('零网络权限')
              .fontSize(11)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.theme.inkOnAccent)
              .backgroundColor(this.theme.sage)
              .padding({ left: 8, right: 8, top: 3, bottom: 3 })
              .borderRadius(AppMetrics.RADIUS_PILL)
            Text('所有数据仅存本机加密沙箱，绝不上传云端')
              .fontSize(12)
              .fontColor(this.theme.sageDeep)
              .layoutWeight(1)
          }
          .width('100%')
          .padding(12)
          .backgroundColor(this.theme.sageSoft)
          .borderRadius(AppMetrics.RADIUS_MD)
          .margin({ top: 12 })

          ForEach(PRIVACY_SECTIONS, (sec: PrivacySection, idx: number) => {
            Column({ space: 6 }) {
              Text(sec.title)
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.theme.inkPrimary)
              Text(sec.body)
                .fontSize(12)
                .fontColor(this.theme.inkSecondary)
                .lineHeight(19)
            }
            .width('100%')
            .padding(14)
            .backgroundColor(this.theme.bgCard)
            .borderRadius(AppMetrics.RADIUS_MD)
            .border({ width: 1, color: this.theme.borderLight })
            .alignItems(HorizontalAlign.Start)
          }, (sec: PrivacySection, idx: number) => `priv_${idx}_${this.theme.id}_${this.theme.isDark}`)

          Blank().height(20)
        }
        .width('100%')
        .constraintSize({ maxWidth: 600 })
        .padding({ left: 20, right: 20, bottom: 16 })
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
