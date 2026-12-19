# 素月 PureMoon — 鸿蒙版经期与备孕纯净记录 App

> 专为 **HarmonyOS NEXT（纯血鸿蒙 API 12+ / ArkTS Stage 模型）** 打造的纯离线、零广告、零账号经期与科学备孕记录应用。  
> 采用 **柔和暖白 + 莫兰迪珊瑚粉 / 鼠尾草绿** 视觉体系，所有数据仅保存在本机硬件级加密数据库中，不申请任何网络权限。

---

## 核心特性

### 1. 经期 · 备孕 · 好孕三态纯净闭环
- **经期守护模式**：一键标记「大姨妈来了 / 走了」，经期中首页直达经量与痛经快捷记录条；日历支持精确标记某日为「这天大姨妈来了 / 走了」及单日切换。
- **科学备孕模式**：完整记录**基础体温（BBT）**、**排卵试纸（LH 阴/弱阳/阳/强阳）**、**同房记录（无措施/有防护）**与**宫颈黏液**；自动估算**每日受孕几率百分比（1%~33%）**、易孕窗口与黄体期 **DPO** 倒计时。
- **好孕守护模式（孕期模式）**：基于末次经期（LMP）按医学标准 280 天推算**孕周（孕 X 周 + Y 天）**、**预产期倒计时**、**胎宝果蔬大小比喻**与孕早/中/晚期离线产检节点提醒。
- **每日健康打卡与离线暖心贴士**：首页免弹窗一键打卡**每日 8 杯饮水**、**每日叶酸**与**轻体重（kg）**；结合当日体感/试纸/周期阶段离线生成暖心小贴士与提前提醒横幅。
- **智能校准预测引擎**：
  - 近 6 个生理周期的近期加权移动平均，自动过滤异常长间隔（<15 天或 >90 天）。
  - 标记 **LH 排卵试纸强阳** 后，自动校准本周期排卵日为次日并联动更新下次经期预测。
  - **基础体温 3-over-6 双相升温法**自动识别排卵升温点并绘制覆盖线（Coverline）。

### 2. 纯净离线与硬件级隐私保护
- **零网络权限**：`module.json5` 严格不声明 `ohos.permission.INTERNET`，从系统层杜绝数据上传与广告 SDK。
- **本地 S2 级加密数据库**：使用 `@kit.ArkData` 的 `relationalStore` 开启 `SecurityLevel.S2` 与 `encrypt: true`，支持增量列平滑迁移。
- **应用隐私锁**：支持 4 位 PIN 密码（纯本地 1000 轮加盐 SHA-256 校验，不保存明文）+ 鸿蒙原生 `@kit.UserAuthenticationKit` 指纹/面容解锁；切换后台再回到前台自动重锁。
- **JSON 本地导入/导出备份**：通过 `@kit.CoreFileKit` 系统文件选择器零权限导出/恢复 JSON 备份，且导出时自动剥离本机 PIN 哈希。

### 3. 周期健康自检报告与原生 Canvas 图表
- **4 维周期健康自检报告**：从周期长度（21~35 天）、经期时长（3~7 天）、周期波动差值（≤7 天）与近 14 日养护习惯给出清晰状态评估与建议。
- **常见体感 Top 5 排行**：自动汇总历史高频症状与出现次数，直观掌握身体节律。
- **周期趋势柱状图 & BBT 双相曲线**：原生 ArkUI Canvas 绘制近期周期波动、均值参考线、易孕带、双相升温覆盖线、LH 强阳与同房节点。

### 4. 鸿蒙桌面万能卡片（FormExtensionAbility）
- 支持 **2×2** 与 **2×4** 两种规格动态卡片，覆盖经期 / 备孕 / 好孕三态，每日凌晨 `00:05` 自动刷新，主应用修改记录时即时同步。
- 独创 **桌面卡片隐私脱敏开关**：开启后将「经期/排卵/孕周/预产期」替换为「暖休期/核心节点/安养期/目标节点」等含蓄文案，兼顾便捷与隐私。

---

## 工程目录结构

```text
├── AppScope/                             # 应用级配置与分层图标（素月 PureMoon）
├── build-profile.json5                   # HarmonyOS NEXT 5.0.0(12) 构建配置
├── hvigor/hvigor-config.json5            # Hvigor 5.0.0 工具链配置
├── scripts/run-tests.mjs                 # 零依赖 Node 22 算法单测 + 资源/ArkTS 静态检查
└── entry/
    └── src/
        ├── main/
        │   ├── module.json5              # EntryAbility + CycleFormAbility（零网络权限）
        │   ├── resources/                # 暖白/莫兰迪色板、中文字串、main_pages、form_config
        │   └── ets/
        │       ├── entryability/         # EntryAbility（沉浸式状态栏、后台隐私重锁、卡片跳转）
        │       ├── entryformability/     # CycleFormAbility（桌面万能卡片生命周期管理）
        │       ├── widget/pages/         # CycleWidgetCard（2×2 / 2×4 自适应卡片 UI）
        │       ├── model/                # 严格 ArkTS 领域模型
        │       ├── domain/               # DateUtil / CycleEngine / BackupCodec / PrivacyHash
        │       ├── data/                 # 加密 RDB 数据库 / Preferences / FileBackupService / AppRepository
        │       ├── service/              # BiometricAuthService / WidgetSyncService
        │       ├── theme/                # AppTheme 设计令牌
        │       ├── components/           # CycleRingCard / MonthCalendarView / DailyRecordSheet / 图表 / 隐私锁
        │       └── pages/                # Index / TodayTab / CalendarTab / InsightsTab / SettingsTab
        └── ohosTest/ets/test/            # DevEco Studio Hypium 单元测试
```

---

## 在 DevEco Studio 中运行

1. 使用 **DevEco Studio 5.0.3+**（含 HarmonyOS 5.0.0 API 12 或更高版本 SDK）打开本仓库根目录。
2. 等待 Hvigor 与 `ohpm` 自动同步完成。
3. 如需在真机运行，在 `File > Project Structure > Signing Configs` 勾选自动签名（Automatically generate signature）；或启动 Local Emulator（Phone API 12+）。
4. 点击 **Run `entry`** 安装运行；首次进入可在首页点击「载入示例周期数据」快速体验日历、体温曲线与桌面卡片预览。
5. 添加桌面卡片：回到鸿蒙桌面 → 双指捏合 → 服务卡片 → 搜索「素月」添加 2×2 或 2×4 卡片。

---

## 本地运行单元测试与静态校验

在已安装 Node.js 22+ 的环境中，可直接执行核心算法测试与 HarmonyOS 工程完整性校验：

```bash
node --experimental-transform-types scripts/run-tests.mjs
```
