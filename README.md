# 素月 PureMoon — 鸿蒙版经期与备孕纯净记录 App

> 专为 **HarmonyOS NEXT（纯血鸿蒙 API 12+ / ArkTS Stage 模型）** 打造的纯离线、零广告、零账号经期与科学备孕记录应用。  
> 采用 **柔和暖白 + 莫兰迪珊瑚粉 / 鼠尾草绿** 视觉体系，所有数据仅保存在本机硬件级加密数据库中，不申请任何网络权限。

---

## 核心特性

### 1. 经期 · 备孕 · 好孕三态纯净闭环
- **经期守护模式**：一键标记「大姨妈来了 / 走了」，经期中首页直达**经量、痛经、经血颜色（5 种标准色块）与经血性状/血块（5 级质地）**快捷记录条；日历支持精确标记某日为「这天大姨妈来了 / 走了」及单日切换，并自动生成温和的本地经血观察贴士与健康统计。
- **科学备孕模式**：完整记录**基础体温（BBT）**、**排卵试纸（LH 阴/弱阳/阳/强阳）**、**同房记录（无措施/有防护）**与**宫颈黏液**；自动估算**每日受孕几率百分比（1%~33%）**、易孕窗口与黄体期 **DPO** 倒计时。
- **好孕守护模式（孕期模式）**：基于末次经期（LMP）按医学标准 280 天推算**孕周（孕 X 周 + Y 天）**、**预产期倒计时**、**胎宝果蔬大小比喻**与孕早/中/晚期离线产检节点提醒。
- **每日健康打卡与离线暖心贴士**：首页免弹窗一键打卡**每日 8 杯饮水**、**每日叶酸**与**轻体重（kg）**；结合当日体感/经血观察/试纸/周期阶段离线生成暖心小贴士与提前提醒横幅。
- **智能校准预测引擎**：
  - 近 6 个生理周期的近期加权移动平均，自动过滤异常长间隔（<15 天或 >90 天）。
  - 标记 **LH 排卵试纸强阳** 后，自动校准本周期排卵日为次日并联动更新下次经期预测。
  - **基础体温 3-over-6 双相升温法**自动识别排卵升温点并绘制覆盖线（Coverline）。

### 2. 多套莫兰迪主题配色 + 鸿蒙系统深浅色调自适应
- **5 套精选温柔配色**：暖月珊瑚 / 樱花浅粉 / 静谧鼠尾草 / 暮云薰衣草 / 奶油蜜桃，每套均独立精调**浅色 + 护眼深色**共 10 套完整令牌，覆盖全部页面、原生 Canvas 图表、状态栏与桌面服务卡片。
- **跟随鸿蒙系统色调**：接入 `ConfigurationConstant.ColorMode`、`EntryAbility.onConfigurationUpdate` 与 `resources/dark/element/color.json`，支持「跟随系统 / 浅色 / 深色」三态无闪烁实时切换。

### 3. 纯净离线、硬件加密与鸿蒙原生换机备份
- **零网络权限**：`module.json5` 严格不声明 `ohos.permission.INTERNET`，从系统层杜绝数据上传与广告 SDK。
- **本地 S2 级加密数据库**：使用 `@kit.ArkData` 的 `relationalStore` 开启 `SecurityLevel.S2` 与 `encrypt: true`，支持增量列平滑迁移。
- **鸿蒙原生 `BackupExtensionAbility`（手机克隆 + 系统整机云备份）**：注册 `PureMoonBackupAbility` 与 `backup_config.json`（`fullBackupOnly: true`）。在源机 `onBackupEx` 解密导出自动剥离 PIN 锁的可移植快照，在目标机 `onRestoreEx` 校验并重新写入新机硬件加密库，彻底解决 HUKS 硬件加密 `.db` 跨机无法解密的痛点，同时保持应用自身零网络权限。
- **应用隐私锁**：支持 4 位 PIN 密码（纯本地 1000 轮加盐 SHA-256 校验，不保存明文）+ 鸿蒙原生 `@kit.UserAuthenticationKit` 指纹/面容解锁；切换后台再回到前台自动重锁。
- **JSON 本地导入/导出备份**：通过 `@kit.CoreFileKit` 系统文件选择器零权限导出/恢复 JSON 备份，且导出时自动剥离本机 PIN 哈希。

### 4. 周期节律条、健康自检、偏移筛查、就诊报告与原生 Canvas 图表
- **周期节律 / 孕期三阶段互动条**（参考 Clue Cycle Phase Insights）：首页按比例展示「经期 / 卵泡期 / 排卵窗 / 黄体期」（孕期模式切换为孕早/中/晚期），点击任意阶段即可查看能量与养护建议，备孕模式额外展示精准时机指引。
- **日历月度速览微条与未来 3 次预测**：切换月份自动统计本月经期天数、同房次数、LH 阳性/强阳天数与痛经天数；新增「未来预测」卡与基于真实历史波动计算的**预测浮动区间（约±X天）**，点击即可跳至目标月份，并支持**一键复制脱敏日程**；今日与日历详情静默显示离线**农历日期**（GB/T 33661-2017，1970–2050）。
- **历史经期区间直编与快捷补记**：趋势页「历史经期明细」支持 `+ 补记` 与每行 `编辑` 起止日期、一键套用 3–7 天时长及可选备注，保存时自动合并重叠区间。
- **4 维周期健康自检报告 + 节律偏移筛查**（参考 Apple Cycle Tracking）：自动评估周期长度（21~35 天）、经期时长（3~7 天）、周期波动差值（≤7 天），并筛查经期过长（>7 天）、周期过短/过长、相邻剧烈波动、近 90 天非经期出血与基于 BBT 的黄体期偏短提示（孕期模式自动静默）。
- **常见体感 Top 5 与周期阶段聚集分析**（参考 Bearable）：自动识别症状高发阶段（如「多见于经期 80%」）。
- **一键就诊摘要报告 (TXT) 与表格明细 (CSV) 离线导出**（参考 Flo / Apple 健康报告）：支持在「趋势 → 就诊报告」或「我的 → 备份与换机迁移」预览、一键复制或零权限导出，CSV 含 UTF-8 BOM 与防公式注入转义。
- **周期趋势柱状图 & BBT 双相曲线**：原生 ArkUI Canvas 绘制近期周期波动、均值参考线、易孕带、双相升温覆盖线、LH 强阳与同房节点，实时响应主题与深浅模式切换。

### 5. 鸿蒙桌面万能卡片（FormExtensionAbility）
- 支持 **2×2** 与 **2×4** 两种规格动态卡片，覆盖经期 / 备孕 / 好孕三态并实时同步当前主题配色与深浅模式，每日凌晨 `00:05` 自动刷新，主应用修改记录时即时同步。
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
        │   ├── module.json5              # EntryAbility + CycleFormAbility + PureMoonBackupAbility（零网络权限）
        │   ├── resources/                # 浅/深色资源、中文字串、main_pages、form_config、backup_config
        │   └── ets/
        │       ├── entryability/         # EntryAbility（沉浸式状态栏、系统色调监听、后台隐私重锁、卡片跳转）
        │       ├── entryformability/     # CycleFormAbility（桌面万能卡片生命周期管理）
        │       ├── entrybackupability/   # PureMoonBackupAbility（手机克隆 + 系统整机云备份跨机迁移）
        │       ├── widget/pages/         # CycleWidgetCard（2×2 / 2×4 主题自适应卡片 UI）
        │       ├── model/                # 严格 ArkTS 领域模型（含经血颜色/性状、节律阶段、偏移筛查与主题模型）
        │       ├── domain/               # DateUtil / LunarUtil / CycleEngine / BackupCodec / PrivacyHash / SchemaMigrationPlan
        │       ├── data/                 # 加密 RDB 数据库 / Preferences / LocalFileUtil / FileBackupService / UpgradeSafetyService / AppRepository
        │       ├── service/              # ThemeRuntimeService / BiometricAuthService / WidgetSyncService
        │       ├── theme/                # AppTheme（5 套主题 × 浅/深色动态令牌注册表）
        │       ├── components/           # CycleRingCard / CyclePhaseTimeline / MonthCalendarView / DailyRecordSheet / PeriodEditSheet / DoctorReportSheet / PrivacyStatementSheet / WidgetPreviewCard / 图表 / 隐私锁
        │       └── pages/                # Index / TodayTab / CalendarTab / InsightsTab / SettingsTab
        └── ohosTest/ets/test/            # DevEco Studio Hypium 单元测试
```

---

## 在 DevEco Studio 中运行

1. 使用 **DevEco Studio 5.0.3+**（含 HarmonyOS 5.0.0 API 12 或更高版本 SDK）打开本仓库根目录。
2. 等待 Hvigor 与 `ohpm` 自动同步完成。
3. 如需在真机运行，在 `File > Project Structure > Signing Configs` 勾选自动签名（Automatically generate signature）；或启动 Local Emulator（Phone API 12+）。
4. 点击 **Run `entry`** 安装运行；首次进入可在首页点击「大姨妈来了」或「记今日状态」开始纯本地记录。
5. 添加桌面卡片：回到鸿蒙桌面 → 双指捏合 → 服务卡片 → 搜索「素月」添加 2×2 或 2×4 卡片。

---

## 发布与上架打包（AppGallery Release）

1. 在 `AppScope/app.json5` 确认正式 `bundleName`、`versionCode` 与 `versionName`（首次上架后 `bundleName` 须永久保持一致，以保障覆盖升级不丢失本地数据）。
2. 在 DevEco Studio 打开 `File > Project Structure > Signing Configs`，导入在 AppGallery Connect 申请的正式发布证书（`.p12` / `.cer` / `.p7b`）。
3. 顶部工具栏切换构建模式为 **release**（如需开启代码混淆，可在 `entry/build-profile.json5` 将 `obfuscation.ruleOptions.enable` 设为 `true`，`entry/obfuscation-rules.txt` 已内置完整的 JSON 备份与卡片字段白名单）。
4. 执行 `Build > Build Hap(s)/APP(s) > Build APP(s)`，在 `build/outputs/default/` 获取已签名的 `.app` 正式上架包。

---

## 本地运行单元测试与静态校验

在已安装 Node.js 22+ 的环境中，可直接执行核心算法测试与 HarmonyOS 工程完整性校验：

```bash
node --experimental-transform-types scripts/run-tests.mjs
```
