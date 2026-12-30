#!/usr/bin/env node
/**
 * 素月 PureMoon 全功能自动化测试与 HarmonyOS ArkTS 静态审计脚本（零依赖，Node 22 原生执行）
 * 覆盖：
 *   1. 日期引擎、经期 CRUD/合并/拆分、加权周期、LH 强阳校准、BBT 3-over-6 覆盖线、DPO、42格月历、统计规律评分、桌面卡片全阶段脱敏、SHA-256 PIN、JSON 备份编解码
 *   2. 全量配置文件解析、资源引用完整性、零网络权限红线
 *   3. 严格 ArkTS 语法扫描、导入符号校验、桌面卡片约束、ArkUI 响应性最佳实践检查
 */

import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import { pathToFileURL } from 'node:url';

const ROOT = path.resolve(path.dirname(new URL(import.meta.url).pathname), '..');

let passed = 0;
let failed = 0;

function test(name, fn) {
  try {
    fn();
    console.log(`  ✓ ${name}`);
    passed++;
  } catch (err) {
    console.error(`  ✗ ${name}`);
    console.error(`    ${err && err.message ? err.message : err}`);
    failed++;
  }
}

const tempDir = fs.mkdtempSync(path.join(os.tmpdir(), 'puremoon-test-'));

function copyEtsAsTs(relSrc, relDst) {
  const srcPath = path.join(ROOT, relSrc);
  const dstPath = path.join(tempDir, relDst);
  fs.mkdirSync(path.dirname(dstPath), { recursive: true });
  let content = fs.readFileSync(srcPath, 'utf8');
  content = content.replace(/from\s+['"](\.[^'"]+)['"]/g, (_m, p) => {
    return p.endsWith('.ts') ? `from '${p}'` : `from '${p}.ts'`;
  });
  fs.writeFileSync(dstPath, content, 'utf8');
  return dstPath;
}

const modelTs = copyEtsAsTs('entry/src/main/ets/model/CycleModels.ets', 'model/CycleModels.ts');
const themeTs = copyEtsAsTs('entry/src/main/ets/theme/AppTheme.ets', 'theme/AppTheme.ts');
const dateTs = copyEtsAsTs('entry/src/main/ets/domain/DateUtil.ets', 'domain/DateUtil.ts');
const lunarTs = copyEtsAsTs('entry/src/main/ets/domain/LunarUtil.ets', 'domain/LunarUtil.ts');
const hashTs = copyEtsAsTs('entry/src/main/ets/domain/PrivacyHash.ets', 'domain/PrivacyHash.ts');
const engineTs = copyEtsAsTs('entry/src/main/ets/domain/CycleEngine.ets', 'domain/CycleEngine.ts');
const codecTs = copyEtsAsTs('entry/src/main/ets/domain/BackupCodec.ets', 'domain/BackupCodec.ts');
const migrationTs = copyEtsAsTs('entry/src/main/ets/domain/SchemaMigrationPlan.ets', 'domain/SchemaMigrationPlan.ts');

const {
  BbtPoint,
  BLOOD_COLOR_OPTIONS,
  BLOOD_TEXTURE_OPTIONS,
  BloodColor,
  BloodMetaHelper,
  BloodTexture,
  CalendarViewStyle,
  ColorSchemeMode,
  CyclePhase,
  DailyLog,
  EnumParsers,
  HealthCheckStatus,
  IntimacyType,
  LhTestResult,
  LogLabelHelper,
  MucusType,
  PeriodRecord,
  ThemePaletteId,
  TrackingMode,
  UserSettings
} = await import(pathToFileURL(modelTs).href);
const { THEME_SWATCHES, ThemeRegistry } = await import(pathToFileURL(themeTs).href);
const { DateUtil } = await import(pathToFileURL(dateTs).href);
const { LunarUtil } = await import(pathToFileURL(lunarTs).href);
const { PrivacyHash } = await import(pathToFileURL(hashTs).href);
const { CycleEngine } = await import(pathToFileURL(engineTs).href);
const { BackupCodec } = await import(pathToFileURL(codecTs).href);
const {
  CURRENT_DB_SCHEMA_VERSION,
  CURRENT_SETTINGS_SCHEMA_VERSION,
  PERMANENT_DB_NAME,
  PERMANENT_PREFS_NAME,
  SchemaMigrationPlan,
  TABLE_LOGS
} = await import(pathToFileURL(migrationTs).href);

console.log('\n[1/4] 日期工具与数据模型测试...');

test('DateUtil: 闰年、世纪年、大小月与非法日期校验', () => {
  assert.equal(DateUtil.isValidDateString('2024-02-29'), true);
  assert.equal(DateUtil.isValidDateString('2000-02-29'), true);
  assert.equal(DateUtil.isValidDateString('2100-02-29'), false);
  assert.equal(DateUtil.isValidDateString('2026-02-29'), false);
  assert.equal(DateUtil.isValidDateString('2026-04-31'), false);
  assert.equal(DateUtil.isValidDateString('2026-00-10'), false);
  assert.equal(DateUtil.isValidDateString('2026-13-01'), false);
  assert.equal(DateUtil.isValidDateString('not-a-date'), false);
  assert.equal(DateUtil.isValidDateString('2026-12-19'), true);
});

test('DateUtil: 跨年/跨月加减、UTC 精确天差与周一首日星期', () => {
  assert.equal(DateUtil.addDays('2026-12-30', 3), '2027-01-02');
  assert.equal(DateUtil.addDays('2027-01-02', -3), '2026-12-30');
  assert.equal(DateUtil.addDays('2024-02-28', 2), '2024-03-01');
  assert.equal(DateUtil.diffDays('2026-02-28', '2026-03-01'), 1);
  assert.equal(DateUtil.diffDays('2026-12-19', '2026-12-10'), -9);
  assert.equal(DateUtil.weekdayMondayFirst('2026-12-19'), 5);
  assert.equal(DateUtil.weekdayLabel('2026-12-19'), '周六');
  const nextYm = DateUtil.shiftMonth(2026, 12, 1);
  assert.deepEqual([nextYm.year, nextYm.month], [2027, 1]);
  const prevYm = DateUtil.shiftMonth(2026, 1, -1);
  assert.deepEqual([prevYm.year, prevYm.month], [2025, 12]);
  assert.equal(DateUtil.formatShortChinese('2026-03-08'), '3月8日');
  assert.equal(DateUtil.formatShortChinese('invalid'), '--');
});

test('DailyLog: hasAnyContent 全字段判定与 clone 深拷贝隔离', () => {
  const empty = new DailyLog('2026-12-19');
  assert.equal(empty.hasAnyContent(), false);

  const blankNote = new DailyLog('2026-12-19', 0, 0, [], '', IntimacyType.NONE, 0, LhTestResult.NONE, MucusType.NONE, '   ');
  assert.equal(blankNote.hasAnyContent(), false);

  const withSym = new DailyLog('2026-12-19', 0, 0, ['cramps']);
  assert.equal(withSym.hasAnyContent(), true);
  const cloned = withSym.clone();
  cloned.symptoms.push('fatigue');
  assert.equal(withSym.symptoms.length, 1, 'clone 后的 symptoms 数组应独立不污染原对象');

  const withBbt = new DailyLog('2026-12-19', 0, 0, [], '', IntimacyType.NONE, 36.42);
  assert.equal(withBbt.hasAnyContent(), true);
  const withMucus = new DailyLog('2026-12-19', 0, 0, [], '', IntimacyType.NONE, 0, LhTestResult.NONE, MucusType.EGGWHITE);
  assert.equal(withMucus.hasAnyContent(), true);
});

console.log('\n[2/4] 经期守护、科学备孕、排卵校准、体温曲线与日历统计测试...');

test('经期规范化：乱序排序、反转日期修正、重叠/相邻自动合并', () => {
  const out = CycleEngine.normalizePeriods([
    new PeriodRecord('b', '2026-11-04', '2026-11-06'),
    new PeriodRecord('a', '2026-11-01', '2026-11-03'),
    new PeriodRecord('bad', 'invalid-date', '2026-11-10'),
    new PeriodRecord('rev', '2026-12-05', '2026-12-01'),
    new PeriodRecord('c', '2026-12-01', '2026-12-05')
  ]);
  assert.equal(out.length, 2);
  assert.equal(out[0].startDate, '2026-11-01');
  assert.equal(out[0].endDate, '2026-11-06');
  assert.equal(out[1].startDate, '2026-12-01');
  assert.equal(out[1].endDate, '2026-12-05');
});

test('一键开始/结束经期与日历单日切换（前延/后延/截头/截尾/中拆/重合/防误并/删除）', () => {
  let periods = CycleEngine.startPeriodOnDate([], '2026-12-01', 5);
  assert.equal(periods.length, 1);
  assert.equal(periods[0].endDate, '2026-12-05');
  assert.equal(periods[0].isConfirmedEnd, false);

  // 提前在第 4 天结束
  periods = CycleEngine.endPeriodOnDate(periods, '2026-12-04');
  assert.equal(periods[0].endDate, '2026-12-04');
  assert.equal(periods[0].isConfirmedEnd, true);

  // 前一天延伸 & 后一天延伸
  periods = CycleEngine.togglePeriodDay(periods, '2026-11-30', 5);
  assert.equal(periods[0].startDate, '2026-11-30');
  periods = CycleEngine.togglePeriodDay(periods, '2026-12-05', 5);
  assert.equal(periods[0].endDate, '2026-12-05');

  // 截头 & 截尾
  periods = CycleEngine.togglePeriodDay(periods, '2026-11-30', 5);
  assert.equal(periods[0].startDate, '2026-12-01');
  periods = CycleEngine.togglePeriodDay(periods, '2026-12-05', 5);
  assert.equal(periods[0].endDate, '2026-12-04');

  // 中间拆分再补回自动合并
  periods = CycleEngine.togglePeriodDay(periods, '2026-12-02', 5);
  assert.equal(periods.length, 2);
  periods = CycleEngine.togglePeriodDay(periods, '2026-12-02', 5);
  assert.equal(periods.length, 1);

  // 临近已有未来经期前 4 天标记时仅标单日避免误合并
  const nearAdded = CycleEngine.togglePeriodDay([new PeriodRecord('f', '2026-12-20', '2026-12-24')], '2026-12-16', 5);
  assert.equal(nearAdded.length, 2);
  assert.equal(nearAdded[0].startDate, '2026-12-16');
  assert.equal(nearAdded[0].endDate, '2026-12-16');

  // 单日经期再次切换直接删除
  const empty = CycleEngine.togglePeriodDay([new PeriodRecord('s', '2026-12-10', '2026-12-10')], '2026-12-10', 5);
  assert.equal(empty.length, 0);
});

test('加权周期长度计算：近期权重更高且过滤 <15 天 / >90 天异常间隔', () => {
  const periods = [
    new PeriodRecord('p0', '2026-01-01', '2026-01-05'), // 120天异常间隔，忽略
    new PeriodRecord('p1', '2026-05-01', '2026-05-05'),
    new PeriodRecord('p2', '2026-05-29', '2026-06-02'), // 28
    new PeriodRecord('p3', '2026-06-28', '2026-07-02'), // 30
    new PeriodRecord('p4', '2026-07-29', '2026-08-02')  // 31
  ];
  assert.equal(CycleEngine.computeWeightedCycleLength(periods, 28), 30);
  // 无足够记录回退默认值
  assert.equal(CycleEngine.computeWeightedCycleLength([], 32), 32);
  assert.equal(CycleEngine.computeAveragePeriodLength(periods, 5), 5);
});

test('LH 排卵试纸强阳校准：仅当前周期强阳生效、忽略历史周期与弱阳', () => {
  const periods = [
    new PeriodRecord('p1', '2026-11-01', '2026-11-05'),
    new PeriodRecord('p2', '2026-12-01', '2026-12-05')
  ];
  const logs = [
    // 上一周期强阳不应干扰本周期
    new DailyLog('2026-11-12', 0, 0, [], '', IntimacyType.NONE, 0, LhTestResult.PEAK),
    // 本周期弱阳不应触发校准
    new DailyLog('2026-12-10', 0, 0, [], '', IntimacyType.NONE, 0, LhTestResult.WEAK),
    // 本周期强阳（12-13 -> 排卵校准至 12-14）
    new DailyLog('2026-12-13', 0, 0, [], '', IntimacyType.UNPROTECTED, 36.22, LhTestResult.PEAK)
  ];
  const settings = new UserSettings(TrackingMode.CONCEPTION, 28, 5, 14);
  const preds = CycleEngine.generatePredictions(periods, logs, settings, '2026-12-13', 3);

  assert.equal(preds[0].calibratedByLh, true);
  assert.equal(preds[0].ovulationDate, '2026-12-14');
  assert.equal(preds[1].periodStart, '2026-12-28');

  // 今日（12-13）处于强阳后高峰窗，摘要应标明试纸校准与排卵圆环日
  const sum = CycleEngine.computeTodaySummary(periods, logs, settings, '2026-12-13');
  assert.equal(sum.phase, CyclePhase.FERTILE);
  assert.equal(sum.calibratedByLh, true);
  assert.ok(sum.phaseLabel.includes('试纸校准'));
  assert.equal(sum.ovulationCycleDay, 14);
});

test('BBT 3-over-6 双相升温法：自动检测覆盖线并在无 LH 强阳时校准排卵日', () => {
  const periods = [new PeriodRecord('p1', '2026-12-01', '2026-12-05')];
  const temps = [36.32, 36.28, 36.35, 36.30, 36.29, 36.33, 36.52, 36.56, 36.64];
  const logs = temps.map((t, i) => new DailyLog(DateUtil.addDays('2026-12-06', i), 0, 0, [], '', IntimacyType.NONE, t));
  const settings = new UserSettings(TrackingMode.CONCEPTION, 28, 5, 14);

  const stats = CycleEngine.computeStats(periods, logs, settings, '2026-12-15');
  assert.equal(stats.bbtShiftDate, '2026-12-12');
  assert.equal(stats.bbtCoverline, 36.4);

  // 无 LH 强阳时，BBT 升温前一天（12-11）自动作为排卵校准日
  const preds = CycleEngine.generatePredictions(periods, logs, settings, '2026-12-15', 2);
  assert.equal(preds[0].calibratedByBbt, true);
  assert.equal(preds[0].ovulationDate, '2026-12-11');

  const ovulDaySummary = CycleEngine.computeTodaySummary(periods, logs, settings, '2026-12-11');
  assert.equal(ovulDaySummary.calibratedByBbt, true);
  assert.ok(ovulDaySummary.phaseLabel.includes('体温校准'));

  // 少于 9 个体温点不应误报升温
  const shortPts = temps.slice(0, 7).map((t, i) => new BbtPoint(DateUtil.addDays('2026-12-06', i), t, i + 6));
  assert.equal(CycleEngine.detectBbtShift(shortPts).detected, false);
});

test('未来日期误标经期时：当前周期锚点仍准确锁定在 <= today 的最近经期', () => {
  const periods = [
    new PeriodRecord('p1', '2026-12-01', '2026-12-05'),
    new PeriodRecord('future', '2026-12-30', '2027-01-03')
  ];
  const settings = new UserSettings(TrackingMode.CONCEPTION, 28, 5, 14);
  const sum = CycleEngine.computeTodaySummary(periods, [], settings, '2026-12-15');
  // 以 12-01 为锚点，12-15 是第 15 天排卵日，而不是被 12-30 未来经期误判为第 1 天
  assert.equal(sum.cycleDay, 15);
  assert.equal(sum.phase, CyclePhase.OVULATION);
});

test('全 7 种周期阶段（含经期守护与科学备孕）状态与卡片脱敏全覆盖校验', () => {
  const forbiddenWords = ['经期', '大姨妈', '排卵', '易孕', '备孕', '受孕', 'DPO', '黄体', '卵泡', '早孕'];
  const basePeriods = [new PeriodRecord('p1', '2026-12-01', '2026-12-05')];
  const scenarios = [
    { name: 'EMPTY', periods: [], today: '2026-12-10', expected: CyclePhase.EMPTY },
    { name: 'PERIOD', periods: basePeriods, today: '2026-12-03', expected: CyclePhase.PERIOD },
    { name: 'FOLLICULAR', periods: basePeriods, today: '2026-12-08', expected: CyclePhase.FOLLICULAR },
    { name: 'FERTILE', periods: basePeriods, today: '2026-12-13', expected: CyclePhase.FERTILE },
    { name: 'OVULATION', periods: basePeriods, today: '2026-12-15', expected: CyclePhase.OVULATION },
    { name: 'LUTEAL', periods: basePeriods, today: '2026-12-22', expected: CyclePhase.LUTEAL },
    { name: 'DELAYED', periods: basePeriods, today: '2026-12-31', expected: CyclePhase.DELAYED }
  ];

  for (const mode of [TrackingMode.PERIOD, TrackingMode.CONCEPTION]) {
    for (const sc of scenarios) {
      const settings = new UserSettings(mode, 28, 5, 14);
      settings.widgetPrivacyMask = true;
      const sum = CycleEngine.computeTodaySummary(sc.periods, [], settings, sc.today);
      assert.equal(sum.phase, sc.expected, `阶段不匹配 ${mode}/${sc.name}`);

      const snap = CycleEngine.buildWidgetSnapshot(sum, settings);
      assert.equal(snap.isMasked, true);
      const allText = `${snap.phaseTitle} ${snap.mainCountText} ${snap.subText} ${snap.modeTag} ${snap.nextMilestoneText}`;
      for (const bad of forbiddenWords) {
        assert.equal(allText.includes(bad), false, `脱敏卡片 [${mode}/${sc.name}] 泄露敏感词 "${bad}": ${allText}`);
      }
      if (sc.expected === CyclePhase.DELAYED) {
        assert.ok(snap.nextMilestoneText.includes('原节点'), `推迟态脱敏里程碑应提示原节点: ${snap.nextMilestoneText}`);
      }
    }
  }
});

test('月历 42 格构建：经期模式隐藏易孕期开关、跨年月份与多状态微点', () => {
  const periods = [new PeriodRecord('p1', '2026-12-01', '2026-12-05')];
  const logs = [
    new DailyLog('2026-12-14', 0, 0, [], 'happy', IntimacyType.PROTECTED, 36.25, LhTestResult.POSITIVE)
  ];
  // 经期模式关闭显示易孕期
  const hideFertSettings = new UserSettings(TrackingMode.PERIOD, 28, 5, 14, false, '', '', false, false, false);
  const cellsHidden = CycleEngine.buildMonthCalendar(2026, 12, periods, logs, hideFertSettings, '2026-12-19');
  assert.equal(cellsHidden.length, 42);
  assert.equal(cellsHidden.some(c => c.isFertile || c.isOvulation), false);
  const dec14 = cellsHidden.find(c => c.date === '2026-12-14');
  assert.equal(dec14.intimacy, IntimacyType.PROTECTED);
  assert.equal(dec14.hasBbt, true);
  assert.equal(dec14.lhResult, LhTestResult.POSITIVE);

  // 备孕模式即使 showFertileInPeriodMode=false 也必须展示易孕期与排卵日
  const conceptionSettings = new UserSettings(TrackingMode.CONCEPTION, 28, 5, 14, false, '', '', false, false, false);
  const cellsConception = CycleEngine.buildMonthCalendar(2026, 12, periods, logs, conceptionSettings, '2026-12-19');
  assert.equal(cellsConception.some(c => c.isOvulation), true);

  // 跨年 2027年1月应包含预测经期
  const janCells = CycleEngine.buildMonthCalendar(2027, 1, periods, logs, conceptionSettings, '2026-12-19');
  assert.equal(janCells.some(c => c.inCurrentMonth && c.isPredictedPeriod), true);
});

test('统计规律度三档评分（非常规律 / 基本规律 / 略有波动）与边界', () => {
  const settings = new UserSettings(TrackingMode.PERIOD, 28, 5, 14);

  const regular = [
    new PeriodRecord('1', '2026-08-01', '2026-08-05'),
    new PeriodRecord('2', '2026-08-29', '2026-09-02'), // 28
    new PeriodRecord('3', '2026-09-27', '2026-10-01'), // 29
    new PeriodRecord('4', '2026-10-25', '2026-10-29')  // 28
  ];
  const sReg = CycleEngine.computeStats(regular, [], settings, '2026-11-01');
  assert.equal(sReg.regularityLabel, '非常规律');
  assert.ok(sReg.regularityScore >= 86);
  assert.equal(sReg.history[0].cycleLength, 0);

  const varied = [
    new PeriodRecord('1', '2026-06-01', '2026-06-05'),
    new PeriodRecord('2', '2026-06-24', '2026-06-28'), // 23
    new PeriodRecord('3', '2026-08-03', '2026-08-07'), // 40
    new PeriodRecord('4', '2026-08-27', '2026-08-31')  // 24
  ];
  const sVar = CycleEngine.computeStats(varied, [], settings, '2026-09-05');
  assert.equal(sVar.regularityLabel, '略有波动');
  assert.equal(sVar.shortestCycle, 23);
  assert.equal(sVar.longestCycle, 40);
});

test('美柚精粹：每日受孕率百分比、离线暖心贴士与提醒横幅精准触发', () => {
  const periods = [
    new PeriodRecord('1', '2026-11-01', '2026-11-05'),
    new PeriodRecord('2', '2026-11-29', '2026-12-03')
  ];
  const logs = [
    new DailyLog('2026-12-12', 0, 0, [], 'happy', IntimacyType.UNPROTECTED, 36.22, LhTestResult.PEAK, MucusType.EGGWHITE, '', 0, 6, false, 52.5)
  ];
  const settings = new UserSettings(TrackingMode.CONCEPTION, 28, 5, 14);
  // LH 强阳当天（排卵前 1 天）受孕率应为 31%，贴士优先响应 LH 强阳，且触发排卵黄金提醒
  const sPeak = CycleEngine.computeTodaySummary(periods, logs, settings, '2026-12-12');
  assert.equal(sPeak.conceptionRatePercent, 31);
  assert.ok(sPeak.dailyTipTitle.includes('LH'));
  assert.ok(sPeak.reminderBannerText.includes('排卵'));

  // 排卵日次日（2026-12-13）受孕率应达 33%
  const sOvul = CycleEngine.computeTodaySummary(periods, logs, settings, '2026-12-13');
  assert.equal(sOvul.conceptionRatePercent, 33);

  // 腹痛/中度痛经优先触发暖宫舒缓贴士
  const crampLogs = [new DailyLog('2026-12-01', 3, 2, ['cramps'], 'tired', IntimacyType.NONE, 0, LhTestResult.NONE, MucusType.NONE, '', 0, 4, false, 0)];
  const sCramp = CycleEngine.computeTodaySummary(periods, crampLogs, settings, '2026-12-01');
  assert.equal(sCramp.conceptionRatePercent, 1);
  assert.ok(sCramp.dailyTipTitle.includes('暖宫'));

  // 经期提前提醒横幅（距离预计下次经期 2026-12-27 还有 2 天，默认提前 2 天触发）
  const sRemind = CycleEngine.computeTodaySummary(periods, logs, settings, '2026-12-25');
  assert.ok(sRemind.reminderBannerText.includes('经期提前提醒'));
});

test('美柚精粹：好孕（孕期守护）模式孕周、280天预产期、果蔬比喻与卡片脱敏', () => {
  const periods = [new PeriodRecord('1', '2026-10-10', '2026-10-14')];
  const settings = new UserSettings(TrackingMode.PREGNANCY, 28, 5, 14);
  settings.pregnancyLmpDate = '2026-10-10';
  settings.widgetPrivacyMask = true;

  // 2026-10-10 -> 2026-12-19 正好 70 天 = 孕 10 周 + 0 天，预产期 2027-07-17
  const sum = CycleEngine.computeTodaySummary(periods, [], settings, '2026-12-19');
  assert.equal(sum.phase, CyclePhase.PREGNANCY);
  assert.equal(sum.gestationWeeks, 10);
  assert.equal(sum.gestationDaysRemainder, 0);
  assert.equal(sum.dueDate, '2027-07-17');
  assert.equal(sum.trimesterLabel, '孕早期');
  assert.ok(sum.babySizeText.includes('金橘'));
  assert.ok(sum.reminderBannerText.includes('叶酸'));

  // 孕期日历不应叠加未来预计经期或易孕期
  const pregCal = CycleEngine.buildMonthCalendar(2026, 12, periods, [], settings, '2026-12-19');
  assert.equal(pregCal.some(c => c.isPredictedPeriod || c.isFertile || c.isOvulation), false);

  // 孕期桌面卡片开启脱敏后绝不出现“孕/预产期”字样
  const snap = CycleEngine.buildWidgetSnapshot(sum, settings);
  assert.equal(snap.isMasked, true);
  assert.equal(snap.phaseTitle.includes('孕'), false);
  assert.equal(snap.mainCountText.includes('孕'), false);
  assert.equal(snap.nextMilestoneText.includes('预产期'), false);
});

test('美柚精粹：4 维健康体检报告、高频体感 Top 5 与近 14 日饮水/叶酸/体重统计', () => {
  const settings = new UserSettings(TrackingMode.CONCEPTION, 28, 5, 14);
  const periods = [
    new PeriodRecord('1', '2026-09-01', '2026-09-05'),
    new PeriodRecord('2', '2026-09-29', '2026-10-03'),
    new PeriodRecord('3', '2026-10-28', '2026-11-01')
  ];
  const logs = [
    new DailyLog('2026-10-28', 2, 1, ['cramps', 'backache'], '', IntimacyType.NONE, 0, LhTestResult.NONE, MucusType.NONE, '', 0, 7, true, 52.8),
    new DailyLog('2026-10-29', 3, 1, ['cramps', 'fatigue'], '', IntimacyType.NONE, 0, LhTestResult.NONE, MucusType.NONE, '', 0, 8, true, 52.5),
    new DailyLog('2026-10-30', 2, 0, ['cramps'], '', IntimacyType.NONE, 0, LhTestResult.NONE, MucusType.NONE, '', 0, 6, true, 0)
  ];
  const stats = CycleEngine.computeStats(periods, logs, settings, '2026-11-05');
  assert.equal(stats.healthChecks.length, 4);
  assert.equal(stats.healthChecks[0].status, HealthCheckStatus.NORMAL); // 周期长度正常
  assert.equal(stats.healthChecks[1].status, HealthCheckStatus.NORMAL); // 经期时长正常
  assert.equal(stats.healthChecks[2].status, HealthCheckStatus.NORMAL); // 波动差 1 天 <= 7
  assert.equal(stats.symptomTop[0].code, 'cramps');
  assert.equal(stats.symptomTop[0].count, 3);
  assert.equal(stats.symptomTop[0].ratioPercent, 100);
  assert.equal(stats.habits.folicDaysLast14, 3);
  assert.equal(stats.habits.avgWaterCups, 7);
  assert.equal(stats.habits.latestWeightKg, 52.5);
});

test('多配色主题系统：5 套配色 × 浅深双模式（10 组完整令牌）、跟随系统与主题化桌面卡片', () => {
  assert.equal(THEME_SWATCHES.length, 5);
  const allIds = [
    ThemePaletteId.CORAL,
    ThemePaletteId.SAKURA,
    ThemePaletteId.SAGE,
    ThemePaletteId.LAVENDER,
    ThemePaletteId.PEACH
  ];
  const hexRe = /^#[0-9A-Fa-f]{6}$/;
  for (const id of allIds) {
    const light = ThemeRegistry.resolve(id, false);
    const dark = ThemeRegistry.resolve(id, true);
    assert.equal(light.id, id);
    assert.equal(light.isDark, false);
    assert.equal(dark.id, id);
    assert.equal(dark.isDark, true);
    assert.notEqual(light.bgCanvas, dark.bgCanvas);
    assert.notEqual(light.inkPrimary, dark.inkPrimary);
    for (const token of [light.bgCanvas, light.bgCard, light.borderStrong, light.coral, light.sage, dark.bgCanvas, dark.bgCard, dark.borderStrong, dark.coral, dark.sage]) {
      assert.ok(hexRe.test(token), `主题令牌非合法 Hex: ${id} -> ${token}`);
    }
  }
  assert.equal(ThemeRegistry.resolveEffectiveDark(ColorSchemeMode.SYSTEM, true), true);
  assert.equal(ThemeRegistry.resolveEffectiveDark(ColorSchemeMode.SYSTEM, false), false);
  assert.equal(ThemeRegistry.resolveEffectiveDark(ColorSchemeMode.LIGHT, true), false);
  assert.equal(ThemeRegistry.resolveEffectiveDark(ColorSchemeMode.DARK, false), true);

  // 主题化桌面卡片快照应随当前配色与深浅模式同步色彩
  const darkSage = ThemeRegistry.resolve(ThemePaletteId.SAGE, true);
  const settings = new UserSettings(TrackingMode.CONCEPTION, 28, 5, 14);
  const sum = CycleEngine.computeTodaySummary([new PeriodRecord('p1', '2026-12-18', '2026-12-22')], [], settings, '2026-12-19');
  const snap = CycleEngine.buildWidgetSnapshot(sum, settings, darkSage);
  assert.equal(snap.cardBgHex, darkSage.bgCanvas);
  assert.equal(snap.inkPrimaryHex, darkSage.inkPrimary);
  assert.equal(snap.accentHex, darkSage.coral);
  assert.equal(snap.trackHex, darkSage.ringTrack);
});

test('经血描述与观察闭环：颜色/性状元数据、DailyLog 判定、日历透传、90天统计与温和贴士', () => {
  assert.equal(BLOOD_COLOR_OPTIONS.length, 5);
  assert.equal(BLOOD_TEXTURE_OPTIONS.length, 5);
  for (const opt of BLOOD_COLOR_OPTIONS) {
    assert.ok(/^#[0-9A-Fa-f]{6}$/.test(BloodMetaHelper.colorSwatch(opt.value)));
  }
  assert.equal(BloodMetaHelper.describe(BloodColor.BRIGHT_RED, BloodTexture.SMALL_CLOTS), '鲜红 · 少量血块');
  assert.equal(BloodMetaHelper.describe(BloodColor.BROWN, BloodTexture.NONE), '褐棕');
  assert.equal(BloodMetaHelper.describe(BloodColor.NONE, BloodTexture.NONE), '');

  const onlyColor = new DailyLog('2026-12-19', 0, 0, [], '', IntimacyType.NONE, 0, LhTestResult.NONE, MucusType.NONE, '', 0, 0, false, 0, BloodColor.DARK_RED, BloodTexture.NONE);
  const onlyTexture = new DailyLog('2026-12-19', 0, 0, [], '', IntimacyType.NONE, 0, LhTestResult.NONE, MucusType.NONE, '', 0, 0, false, 0, BloodColor.NONE, BloodTexture.THICK);
  assert.equal(onlyColor.hasAnyContent(), true);
  assert.equal(onlyTexture.hasAnyContent(), true);
  assert.equal(onlyColor.clone().bloodColor, BloodColor.DARK_RED);

  const periods = [new PeriodRecord('p1', '2026-12-17', '2026-12-21')];
  const logs = [
    new DailyLog('2026-08-01', 2, 0, [], '', IntimacyType.NONE, 0, LhTestResult.NONE, MucusType.NONE, '', 0, 0, false, 0, BloodColor.DARK_BROWN, BloodTexture.LARGE_CLOTS), // >90天外应忽略
    new DailyLog('2026-12-17', 2, 0, [], '', IntimacyType.NONE, 0, LhTestResult.NONE, MucusType.NONE, '', 0, 0, false, 0, BloodColor.BROWN, BloodTexture.NORMAL),
    new DailyLog('2026-12-18', 3, 0, [], '', IntimacyType.NONE, 0, LhTestResult.NONE, MucusType.NONE, '', 0, 0, false, 0, BloodColor.LIGHT_PINK, BloodTexture.WATERY),
    new DailyLog('2026-12-19', 3, 1, [], '', IntimacyType.NONE, 0, LhTestResult.NONE, MucusType.NONE, '', 0, 0, false, 0, BloodColor.DARK_BROWN, BloodTexture.LARGE_CLOTS)
  ];
  const settings = new UserSettings(TrackingMode.PERIOD, 28, 5, 14);

  // 三档温和血色贴士验证
  const tipBrown = CycleEngine.computeTodaySummary(periods, logs, settings, '2026-12-17');
  assert.ok(tipBrown.dailyTipTitle.includes('经血色泽') && tipBrown.dailyTipBody.includes('氧化'), `褐棕应触发色泽氧化小贴士: ${tipBrown.dailyTipTitle}`);
  const tipPink = CycleEngine.computeTodaySummary(periods, logs, settings, '2026-12-18');
  assert.ok(tipPink.dailyTipTitle.includes('经血色泽') && tipPink.dailyTipBody.includes('浅粉'), `浅粉应触发浅粉观察小贴士: ${tipPink.dailyTipTitle}`);
  const tipDark = CycleEngine.computeTodaySummary(periods, logs, settings, '2026-12-19');
  assert.ok(tipDark.dailyTipTitle.includes('经血观察') && tipDark.dailyTipBody.includes('保暖'), `黑褐/多血块应触发保暖提示: ${tipDark.dailyTipTitle}`);

  // 月历格透传经血字段
  const cells = CycleEngine.buildMonthCalendar(2026, 12, periods, logs, settings, '2026-12-19');
  const dec19 = cells.find(c => c.date === '2026-12-19');
  assert.equal(dec19.bloodColor, BloodColor.DARK_BROWN);
  assert.equal(dec19.bloodTexture, BloodTexture.LARGE_CLOTS);

  // 90 天经血统计（排除 8 月旧记录）
  const stats = CycleEngine.computeStats(periods, logs, settings, '2026-12-19');
  assert.equal(stats.bloodDaysLogged, 3);
  assert.equal(stats.bloodAttentionCount, 1);
  assert.ok(stats.recentBloodSummary.includes('近 90 天记录 3 天'));
});

console.log('\n[3/4] 隐私锁 SHA-256 与离线 JSON 备份边界测试...');

test('PrivacyHash: NIST 标准向量、UTF-8 编码与盐值 PIN 验证', () => {
  assert.equal(
    PrivacyHash.sha256Hex(''),
    'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855'
  );
  assert.equal(
    PrivacyHash.sha256Hex('abc'),
    'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad'
  );
  const s1 = PrivacyHash.generateSalt();
  const s2 = PrivacyHash.generateSalt();
  assert.equal(s1.length, 16);
  assert.notEqual(s1, s2);
  const h = PrivacyHash.hashPin('2026', s1);
  assert.equal(PrivacyHash.verifyPin('2026', s1, h), true);
  assert.equal(PrivacyHash.verifyPin('2025', s1, h), false);
  assert.equal(PrivacyHash.verifyPin('12', s1, h), false);
  assert.equal(PrivacyHash.verifyPin('2026', s1, ''), false);
});

test('BackupCodec: 完整往返（含主题/日历样式/经血/打卡/提醒/好孕）、PIN 剥离、本机锁保留与脏数据清洗', () => {
  const salt = PrivacyHash.generateSalt();
  const hash = PrivacyHash.hashPin('2026', salt);
  const srcSettings = new UserSettings(
    TrackingMode.PREGNANCY, 30, 6, 13, true, hash, salt, true, true, false,
    3, false, true, '2026-10-10', ThemePaletteId.LAVENDER, ColorSchemeMode.DARK,
    CalendarViewStyle.MONTH_CARDS
  );
  const periods = [new PeriodRecord('p1', '2026-11-01', '2026-11-06', true, '正常')];
  const logs = [new DailyLog(
    '2026-11-15', 3, 1, ['cramps'], 'calm', IntimacyType.UNPROTECTED, 36.45,
    LhTestResult.PEAK, MucusType.EGGWHITE, '一切顺利', 1700000000, 8, true, 52.4,
    BloodColor.DARK_RED, BloodTexture.SMALL_CLOTS
  )];

  const exported = BackupCodec.encode(srcSettings, periods, logs, '2026-12-19');
  assert.equal(exported.includes(hash), false);
  assert.equal(exported.includes(salt), false);

  // 导入到已开启本机隐私锁的设备时，应保留目标设备隐私锁配置，并完整还原主题、日历样式与经血字段
  const targetSettings = new UserSettings(TrackingMode.PERIOD, 28, 5, 14, true, 'local_hash', 'local_salt', true, false, true);
  const decoded = BackupCodec.decode(exported, targetSettings);
  assert.equal(decoded.ok, true);
  assert.equal(decoded.payload.settings.privacyLockEnabled, true);
  assert.equal(decoded.payload.settings.pinHash, 'local_hash');
  assert.equal(decoded.payload.settings.mode, TrackingMode.PREGNANCY);
  assert.equal(decoded.payload.settings.periodReminderDays, 3);
  assert.equal(decoded.payload.settings.ovulationReminderEnabled, false);
  assert.equal(decoded.payload.settings.pregnancyLmpDate, '2026-10-10');
  assert.equal(decoded.payload.settings.themePalette, ThemePaletteId.LAVENDER);
  assert.equal(decoded.payload.settings.colorSchemeMode, ColorSchemeMode.DARK);
  assert.equal(decoded.payload.settings.calendarViewStyle, CalendarViewStyle.MONTH_CARDS);
  assert.equal(decoded.payload.dailyLogs[0].bbtTemp, 36.45);
  assert.equal(decoded.payload.dailyLogs[0].waterCups, 8);
  assert.equal(decoded.payload.dailyLogs[0].folicAcidTaken, true);
  assert.equal(decoded.payload.dailyLogs[0].weightKg, 52.4);
  assert.equal(decoded.payload.dailyLogs[0].bloodColor, BloodColor.DARK_RED);
  assert.equal(decoded.payload.dailyLogs[0].bloodTexture, BloodTexture.SMALL_CLOTS);

  // 脏数据清洗：重复日期、非法 BBT、非法饮水/体重/提醒/主题/日历样式/经血枚举
  const dirtyJson = JSON.stringify({
    schemaVersion: 1,
    appName: 'PureMoon',
    settings: {
      defaultCycleLength: 999,
      lutealPhaseLength: 3,
      periodReminderDays: 99,
      pregnancyLmpDate: '2026-02-30',
      themePalette: 'neon_unknown',
      colorSchemeMode: 'ultra_dark',
      calendarViewStyle: 'hologram_3d'
    },
    periods: [
      { startDate: '2026-02-29', endDate: '2026-03-03' },
      { startDate: '2026-12-01', endDate: '2026-12-05' }
    ],
    dailyLogs: [
      {
        date: '2026-12-01', bbtTemp: 45.2, flowLevel: 99, intimacy: 'hack', lhResult: 'weird',
        waterCups: 99, weightKg: 999, bloodColor: 'rainbow', bloodTexture: 'alien'
      },
      { date: '2026-12-01', bbtTemp: 36.5 } // 重复日期应去重
    ]
  });
  const cleaned = BackupCodec.decode(dirtyJson, new UserSettings());
  assert.equal(cleaned.ok, true);
  assert.equal(cleaned.payload.periods.length, 1);
  assert.equal(cleaned.payload.dailyLogs.length, 1);
  assert.equal(cleaned.payload.dailyLogs[0].bbtTemp, 0);
  assert.equal(cleaned.payload.dailyLogs[0].flowLevel, 0);
  assert.equal(cleaned.payload.dailyLogs[0].intimacy, IntimacyType.NONE);
  assert.equal(cleaned.payload.dailyLogs[0].waterCups, 0);
  assert.equal(cleaned.payload.dailyLogs[0].weightKg, 0);
  assert.equal(cleaned.payload.dailyLogs[0].bloodColor, BloodColor.NONE);
  assert.equal(cleaned.payload.dailyLogs[0].bloodTexture, BloodTexture.NONE);
  assert.equal(cleaned.payload.settings.defaultCycleLength, 28);
  assert.equal(cleaned.payload.settings.periodReminderDays, 2);
  assert.equal(cleaned.payload.settings.pregnancyLmpDate, '');
  assert.equal(cleaned.payload.settings.themePalette, ThemePaletteId.CORAL);
  assert.equal(cleaned.payload.settings.colorSchemeMode, ColorSchemeMode.SYSTEM);
  assert.equal(cleaned.payload.settings.calendarViewStyle, CalendarViewStyle.CLASSIC);

  // 异常拒绝
  assert.equal(BackupCodec.decode('', new UserSettings()).ok, false);
  assert.equal(BackupCodec.decode('{invalid', new UserSettings()).ok, false);
  assert.equal(BackupCodec.decode('{"appName":"Other","schemaVersion":1}', new UserSettings()).ok, false);
  assert.equal(BackupCodec.decode('{"appName":"PureMoon","schemaVersion":99}', new UserSettings()).ok, false);
});

console.log('\n[4/4] 鸿蒙工程配置、隐私红线、原生备份扩展与 ArkTS/ArkUI 严格规范审计...');

function readJson(relPath) {
  return JSON.parse(fs.readFileSync(path.join(ROOT, relPath), 'utf8'));
}

test('公共 EnumParsers 与 LogLabelHelper 统一解析与文案映射（防多文件漂移）', () => {
  assert.equal(EnumParsers.parseTrackingMode('conception'), TrackingMode.CONCEPTION);
  assert.equal(EnumParsers.parseTrackingMode('pregnancy'), TrackingMode.PREGNANCY);
  assert.equal(EnumParsers.parseTrackingMode('invalid'), TrackingMode.PERIOD);
  assert.equal(EnumParsers.parseTrackingModeOrNull('unknown'), null);

  assert.equal(EnumParsers.parseThemePalette('lavender'), ThemePaletteId.LAVENDER);
  assert.equal(EnumParsers.parseThemePalette('nope'), ThemePaletteId.CORAL);
  assert.equal(EnumParsers.parseThemePaletteOrNull('nope'), null);

  assert.equal(EnumParsers.parseColorScheme('dark'), ColorSchemeMode.DARK);
  assert.equal(EnumParsers.parseColorScheme('invalid'), ColorSchemeMode.SYSTEM);
  assert.equal(EnumParsers.parseColorSchemeOrNull('invalid'), null);

  assert.equal(EnumParsers.parseCalendarViewStyle('week_cards'), CalendarViewStyle.WEEK_CARDS);
  assert.equal(EnumParsers.parseCalendarViewStyle('month_cards'), CalendarViewStyle.MONTH_CARDS);
  assert.equal(EnumParsers.parseCalendarViewStyle('bad'), CalendarViewStyle.CLASSIC);
  assert.equal(EnumParsers.parseCalendarViewStyleOrNull('bad'), null);

  assert.equal(EnumParsers.parseIntimacy('unprotected'), IntimacyType.UNPROTECTED);
  assert.equal(EnumParsers.parseIntimacy('protected'), IntimacyType.PROTECTED);
  assert.equal(EnumParsers.parseIntimacy(undefined), IntimacyType.NONE);

  assert.equal(EnumParsers.parseLh('peak'), LhTestResult.PEAK);
  assert.equal(EnumParsers.parseLh('weird'), LhTestResult.NONE);
  assert.equal(EnumParsers.parseMucus('eggwhite'), MucusType.EGGWHITE);
  assert.equal(EnumParsers.parseMucus('weird'), MucusType.NONE);
  assert.equal(EnumParsers.parseBloodColor('bright_red'), BloodColor.BRIGHT_RED);
  assert.equal(EnumParsers.parseBloodColor('invalid'), BloodColor.NONE);
  assert.equal(EnumParsers.parseBloodTexture('small_clots'), BloodTexture.SMALL_CLOTS);
  assert.equal(EnumParsers.parseBloodTexture('invalid'), BloodTexture.NONE);

  assert.equal(LogLabelHelper.flowLabel(3), '适中');
  assert.equal(LogLabelHelper.flowLabel(0), '');
  assert.equal(LogLabelHelper.painLabel(2), '中度痛经');
  assert.equal(LogLabelHelper.lhLabel(LhTestResult.PEAK, true), '强阳 · 黄金窗');
  assert.equal(LogLabelHelper.lhLabel(LhTestResult.PEAK, false), '强阳');
  assert.equal(LogLabelHelper.lhLabel(LhTestResult.NONE, true, '点击记录'), '点击记录');
  assert.equal(LogLabelHelper.mucusLabel(MucusType.EGGWHITE), '蛋清拉丝');
  assert.equal(LogLabelHelper.intimacyLabel(IntimacyType.UNPROTECTED), '无措施 · 备孕');
  assert.equal(LogLabelHelper.symptomNames(['cramps', 'fatigue']), '小腹隐痛、容易疲倦');
  assert.equal(LogLabelHelper.moodLabel('calm'), '平静');
  assert.equal(LogLabelHelper.moodLabel('unknown'), '');
  assert.equal(LogLabelHelper.moodLabel('unknown', '未记录'), '未记录');
});

test('全部 JSON / JSON5 配置文件语法正确（含深色资源与 backup_config）', () => {
  const files = [
    'build-profile.json5',
    'oh-package.json5',
    'hvigor/hvigor-config.json5',
    'code-linter.json5',
    'AppScope/app.json5',
    'AppScope/resources/base/element/string.json',
    'AppScope/resources/base/media/layered_image.json',
    'entry/build-profile.json5',
    'entry/oh-package.json5',
    'entry/src/main/module.json5',
    'entry/src/main/resources/base/element/color.json',
    'entry/src/main/resources/dark/element/color.json',
    'entry/src/main/resources/base/element/string.json',
    'entry/src/main/resources/zh_CN/element/string.json',
    'entry/src/main/resources/base/profile/main_pages.json',
    'entry/src/main/resources/base/profile/form_config.json',
    'entry/src/main/resources/base/profile/backup_config.json',
    'entry/src/main/resources/base/media/layered_image.json'
  ];
  for (const f of files) {
    assert.doesNotThrow(() => readJson(f), `解析失败: ${f}`);
  }
});

test('版本更新防丢数据：SchemaMigrationPlan 跨版本演练（v0/v1/v2→v3、幂等列过滤、降级只读保护、严禁破坏性 DDL）', () => {
  assert.equal(PERMANENT_DB_NAME, 'puremoon_cycle_v1.db', '数据库名必须永久冻结，禁止随版本改名');
  assert.equal(PERMANENT_PREFS_NAME, 'puremoon_settings_v1', '偏好文件名必须永久冻结，禁止随版本改名');
  assert.ok(CURRENT_DB_SCHEMA_VERSION >= 3);
  assert.ok(CURRENT_SETTINGS_SCHEMA_VERSION >= 2);
  assert.equal(SchemaMigrationPlan.validateNoDestructiveSql(), true, '迁移步骤必须连续且严禁 DROP TABLE / TRUNCATE / DELETE FROM');

  // 1. 首次安装或未写入版本号的 v1.0.0 旧库（db.version === 0）升级至最新
  const from0 = SchemaMigrationPlan.computeSteps(0, CURRENT_DB_SCHEMA_VERSION);
  assert.equal(from0.length, CURRENT_DB_SCHEMA_VERSION);
  assert.equal(from0[0].fromVersion, 0);
  assert.equal(from0[from0.length - 1].toVersion, CURRENT_DB_SCHEMA_VERSION);

  // 2. 模拟 v1.0.0 旧库已有表且部分列已存在时的幂等过滤（确保不重复 ALTER 也不覆盖旧列）
  const stepV2 = SchemaMigrationPlan.computeSteps(1, 2)[0];
  const existingColsPartial = new Map([[TABLE_LOGS, new Set(['date', 'flow_level', 'water_cups'])]]);
  const pendingV2 = SchemaMigrationPlan.filterMissingColumns(stepV2, existingColsPartial);
  assert.deepEqual(pendingV2.map(c => c.column), ['folic_acid', 'weight_kg']);

  const stepV3 = SchemaMigrationPlan.computeSteps(2, 3)[0];
  const existingColsFull = new Map([[TABLE_LOGS, new Set(['date', 'blood_color', 'blood_texture'])]]);
  assert.equal(SchemaMigrationPlan.filterMissingColumns(stepV3, existingColsFull).length, 0);

  // 3. 已是最新版本不重复迁移
  assert.equal(SchemaMigrationPlan.computeSteps(CURRENT_DB_SCHEMA_VERSION, CURRENT_DB_SCHEMA_VERSION).length, 0);

  // 4. 降级保护：旧版应用误打开高版本库（如 v99）时不返回迁移步骤且标记 isDowngrade=true，绝不重置数据
  assert.equal(SchemaMigrationPlan.isDowngrade(99, CURRENT_DB_SCHEMA_VERSION), true);
  assert.equal(SchemaMigrationPlan.computeSteps(99, CURRENT_DB_SCHEMA_VERSION).length, 0);

  // 5. 模拟极早期 v1.0.0 最小备份（缺少经血、饮水、主题、日历样式等后期字段）+ 未来未知字段兼容恢复
  const legacyV1Backup = JSON.stringify({
    schemaVersion: 1,
    appName: 'PureMoon',
    exportedAt: '2026-01-05',
    settings: {
      mode: 'period',
      defaultCycleLength: 31,
      defaultPeriodLength: 6,
      lutealPhaseLength: 13,
      futureExperimentalFlag: true
    },
    periods: [{ id: 'old_1', startDate: '2026-01-01', endDate: '2026-01-06', isConfirmedEnd: true }],
    dailyLogs: [{ date: '2026-01-02', flowLevel: 3, painLevel: 1, bbtTemp: 36.42, futureMetric: 999 }]
  });
  const localLocked = new UserSettings(TrackingMode.CONCEPTION, 28, 5, 14, true, 'keep_hash', 'keep_salt', true);
  const restored = BackupCodec.decode(legacyV1Backup, localLocked);
  assert.equal(restored.ok, true);
  assert.equal(restored.payload.periods.length, 1);
  assert.equal(restored.payload.dailyLogs.length, 1);
  assert.equal(restored.payload.dailyLogs[0].bbtTemp, 36.42);
  assert.equal(restored.payload.dailyLogs[0].bloodColor, BloodColor.NONE);
  assert.equal(restored.payload.dailyLogs[0].waterCups, 0);
  assert.equal(restored.payload.settings.defaultCycleLength, 31);
  assert.equal(restored.payload.settings.privacyLockEnabled, true);
  assert.equal(restored.payload.settings.pinHash, 'keep_hash');
});

test('隐私红线与版本升级零丢数据工程铁律（库名冻结、S2 加密、原生热备、单事务原子写与防误删）', () => {
  const appCfg = readJson('AppScope/app.json5');
  assert.equal(appCfg.app.bundleName, 'com.puremoon.cycletracker', 'bundleName 必须永久固定以确保覆盖安装保留沙箱');
  assert.ok(typeof appCfg.app.versionCode === 'number' && appCfg.app.versionCode >= 1000000);

  const mod = readJson('entry/src/main/module.json5');
  assert.equal(mod.module.installationFree, false, 'installationFree 必须保持 false 避免作为临时免安装服务清除数据');
  const perms = (mod.module.requestPermissions || []).map(p => p.name);
  assert.equal(perms.includes('ohos.permission.INTERNET'), false);
  assert.equal(perms.includes('ohos.permission.GET_NETWORK_INFO'), false);

  const migCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/domain/SchemaMigrationPlan.ets'), 'utf8');
  assert.ok(migCode.includes('water_cups') && migCode.includes('folic_acid') && migCode.includes('weight_kg'));
  assert.ok(migCode.includes('blood_color') && migCode.includes('blood_texture'));
  assert.ok(migCode.includes('ALTER TABLE daily_logs ADD COLUMN'));

  const dbCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/data/CycleDatabase.ets'), 'utf8');
  const dbExecutable = dbCode.replace(/\/\*[\s\S]*?\*\//g, '').replace(/\/\/.*$/gm, '');
  assert.ok(dbCode.includes('PERMANENT_DB_NAME'));
  assert.ok(dbCode.includes('SecurityLevel.S2'));
  assert.ok(dbCode.includes('encrypt: true'));
  assert.ok(dbCode.includes('PRAGMA table_info('), 'CycleDatabase 必须先通过 PRAGMA table_info 检查列再执行增量 ALTER');
  assert.ok(dbCode.includes('db.backup(') && dbCode.includes('db.restore('), 'CycleDatabase 必须具备升级前原生 backup 与损坏自愈 restore');
  assert.ok(dbCode.includes('db.version ='), 'CycleDatabase 必须按步推进 RdbStore.version');
  assert.ok(dbCode.includes('replaceAllDataAtomically('), 'CycleDatabase 必须提供单事务双表原子替换');
  assert.ok(dbCode.includes('isColumnNull('), 'CycleDatabase 所有 ResultSet 读取必须支持 isColumnNull 判空');
  assert.equal(dbExecutable.includes('deleteRdbStore'), false, '严禁调用 relationalStore.deleteRdbStore 清库');
  assert.equal(/DROP\s+TABLE/i.test(dbExecutable), false, '严禁在数据库中执行 DROP TABLE');

  const prefsCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/data/SettingsStore.ets'), 'utf8');
  const prefsExecutable = prefsCode.replace(/\/\*[\s\S]*?\*\//g, '').replace(/\/\/.*$/gm, '');
  assert.ok(prefsCode.includes('PERMANENT_PREFS_NAME'));
  assert.ok(prefsCode.includes('KEY_SETTINGS_SCHEMA_VERSION'));
  assert.equal(prefsExecutable.includes('.clear('), false, 'SettingsStore 严禁调用 clear() 清空旧版用户偏好');
  assert.equal(prefsExecutable.includes('deletePreferences'), false, 'SettingsStore 严禁删除偏好文件');

  const repoCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/data/AppRepository.ets'), 'utf8');
  assert.ok(repoCode.includes('replaceAllDataAtomically('), 'AppRepository 批量写入必须使用单事务原子替换');
  assert.ok(repoCode.includes('UpgradeSafetyService.loadLatestSnapshot('), 'AppRepository 启动时应具备升级兜底快照自愈');
  assert.ok(repoCode.includes('UpgradeSafetyService.saveLatestSnapshot('), 'AppRepository 变更数据时应刷新本机安全快照');
  assert.ok(repoCode.includes('UpgradeSafetyService.savePreOverwriteSnapshot('), '覆盖写入前应保留旧数据快照');
  assert.ok(repoCode.includes('UpgradeSafetyService.clearSnapshots('), '用户主动清空全部记录时应同步清理本地兜底快照');
});

test('鸿蒙原生 BackupExtensionAbility（手机克隆 + 系统整机云备份）配置与受限模块防线', () => {
  const mod = readJson('entry/src/main/module.json5');
  const backupExt = (mod.module.extensionAbilities || []).find(e => e.type === 'backup');
  assert.ok(backupExt, 'module.json5 必须注册 type="backup" 的扩展能力');
  assert.equal(backupExt.name, 'PureMoonBackupAbility');
  assert.equal(backupExt.exported, false, 'BackupExtensionAbility 应设置 exported: false');
  const backupMeta = (backupExt.metadata || []).find(m => m.name === 'ohos.extension.backup');
  assert.ok(backupMeta && backupMeta.resource === '$profile:backup_config');

  const backupCfg = readJson('entry/src/main/resources/base/profile/backup_config.json');
  assert.equal(backupCfg.allowToBackupRestore, true);
  assert.equal(backupCfg.fullBackupOnly, true, '必须启用 fullBackupOnly 隔离恢复区以兼容 S2 加密库跨机重加密');
  assert.ok(Array.isArray(backupCfg.includes) && backupCfg.includes.some(p => p.includes('puremoon_sys_backup')));
  assert.equal(backupCfg.includes.some(p => p.includes('database')), false, '禁止直接搬运绑定源机 HUKS 的原始加密 database 目录');

  const backupCode = fs.readFileSync(path.join(ROOT, 'entry/src/main', backupExt.srcEntry), 'utf8');
  assert.ok(backupCode.includes('extends BackupExtensionAbility'));
  assert.ok(backupCode.includes('async onBackupEx(') && backupCode.includes('async onRestoreEx('));
  assert.ok(backupCode.includes('BackupCodec.encode') && backupCode.includes('BackupCodec.decode'));
  assert.ok(backupCode.includes('replaceAllDataAtomically('), 'onRestoreEx 应以单事务原子写入经期与日志表');
  assert.ok(backupCode.includes('trimTrailingSlash('), 'BackupExtensionAbility 应规范化 backupDir/filesDir 尾部斜杠');
  assert.ok(backupCode.includes('saveWidgetSnapshot('), 'onRestoreEx 恢复完成后应通过纯 ArkTS 引擎预热桌面卡片快照');
  // 严格遵守 BackupExtensionAbility 受限模块导入规范（含公共依赖 LocalFileUtil），禁止引入 FormKit / ArkUI / UserAuthenticationKit / AppRepository
  const fileUtilCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/data/LocalFileUtil.ets'), 'utf8');
  for (const [label, src] of [['PureMoonBackupAbility', backupCode], ['LocalFileUtil', fileUtilCode]]) {
    assert.equal(src.includes('@kit.FormKit'), false, `${label} 禁止导入 @kit.FormKit`);
    assert.equal(src.includes('@kit.ArkUI'), false, `${label} 禁止导入 @kit.ArkUI`);
    assert.equal(src.includes('@kit.UserAuthenticationKit'), false, `${label} 禁止导入 @kit.UserAuthenticationKit`);
    assert.equal(src.includes('AppRepository'), false, `${label} 不得经由 AppRepository 间接引入受限模块`);
  }
});

test('资源引用完整性与零冗余键：$string / $color（含深色限定词）/ $media / $profile 全量解析到位', () => {
  const appCfg = readJson('AppScope/app.json5');
  const modCfg = readJson('entry/src/main/module.json5');
  const formCfg = readJson('entry/src/main/resources/base/profile/form_config.json');
  const pagesCfg = readJson('entry/src/main/resources/base/profile/main_pages.json');

  const appStrings = new Set(readJson('AppScope/resources/base/element/string.json').string.map(s => s.name));
  const entryStrings = new Set(readJson('entry/src/main/resources/base/element/string.json').string.map(s => s.name));
  const zhStrings = new Set(readJson('entry/src/main/resources/zh_CN/element/string.json').string.map(s => s.name));
  const entryColors = new Set(readJson('entry/src/main/resources/base/element/color.json').color.map(c => c.name));
  const darkColors = new Set(readJson('entry/src/main/resources/dark/element/color.json').color.map(c => c.name));

  const usedEntryStrings = new Set();
  const usedEntryColors = new Set();

  assert.ok(appStrings.has(appCfg.app.label.replace('$string:', '')));
  assert.ok(fs.existsSync(path.join(ROOT, 'AppScope/resources/base/media/layered_image.json')));
  assert.ok(fs.existsSync(path.join(ROOT, 'AppScope/resources/base/media/background.png')));
  assert.ok(fs.existsSync(path.join(ROOT, 'AppScope/resources/base/media/foreground.png')));

  const modDescKey = modCfg.module.description.replace('$string:', '');
  assert.ok(entryStrings.has(modDescKey));
  usedEntryStrings.add(modDescKey);

  const ab = modCfg.module.abilities[0];
  const abLblKey = ab.label.replace('$string:', '');
  const abDescKey = ab.description.replace('$string:', '');
  const abBgKey = ab.startWindowBackground.replace('$color:', '');
  assert.ok(entryStrings.has(abLblKey));
  assert.ok(entryStrings.has(abDescKey));
  assert.ok(entryColors.has(abBgKey));
  assert.ok(darkColors.has(abBgKey), 'dark 限定词色表需包含 start_window_background 防止深色冷启白屏');
  usedEntryStrings.add(abLblKey);
  usedEntryStrings.add(abDescKey);
  usedEntryColors.add(abBgKey);
  assert.ok(fs.existsSync(path.join(ROOT, 'entry/src/main', ab.srcEntry)));
  assert.ok(fs.existsSync(path.join(ROOT, 'entry/src/main/resources/base/media/startIcon.png')));

  for (const ext of modCfg.module.extensionAbilities) {
    assert.ok(fs.existsSync(path.join(ROOT, 'entry/src/main', ext.srcEntry)), `缺少扩展入口: ${ext.srcEntry}`);
    const lblKey = ext.label.replace('$string:', '');
    const descKey = ext.description.replace('$string:', '');
    assert.ok(entryStrings.has(lblKey) && zhStrings.has(lblKey), `缺少字串: ${lblKey}`);
    assert.ok(entryStrings.has(descKey) && zhStrings.has(descKey), `缺少字串: ${descKey}`);
    usedEntryStrings.add(lblKey);
    usedEntryStrings.add(descKey);
    for (const meta of (ext.metadata || [])) {
      if (meta.resource && meta.resource.startsWith('$profile:')) {
        const profName = meta.resource.replace('$profile:', '');
        assert.ok(fs.existsSync(path.join(ROOT, `entry/src/main/resources/base/profile/${profName}.json`)), `缺少 profile: ${profName}`);
      }
    }
  }

  const form = formCfg.forms[0];
  assert.ok(fs.existsSync(path.join(ROOT, 'entry/src/main', form.src)));
  const formNameKey = form.displayName.replace('$string:', '');
  const formDescKey = form.description.replace('$string:', '');
  assert.ok(entryStrings.has(formNameKey));
  assert.ok(entryStrings.has(formDescKey));
  usedEntryStrings.add(formNameKey);
  usedEntryStrings.add(formDescKey);

  // 确保 base/zh_CN string.json 与 base/dark color.json 中没有冗余未引用键
  for (const k of entryStrings) {
    assert.ok(usedEntryStrings.has(k), `base/string.json 存在未引用冗余键: ${k}`);
  }
  for (const k of zhStrings) {
    assert.ok(usedEntryStrings.has(k), `zh_CN/string.json 存在未引用冗余键: ${k}`);
  }
  for (const k of entryColors) {
    assert.ok(usedEntryColors.has(k), `base/color.json 存在未引用冗余键: ${k}`);
  }
  for (const k of darkColors) {
    assert.ok(usedEntryColors.has(k), `dark/color.json 存在未引用冗余键: ${k}`);
  }

  for (const page of pagesCfg.src) {
    assert.ok(fs.existsSync(path.join(ROOT, 'entry/src/main/ets', `${page}.ets`)));
  }
});

function walkEts(dir, out = []) {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      walkEts(full, out);
    } else if (entry.name.endsWith('.ets')) {
      out.push(full);
    }
  }
  return out;
}

const etsFiles = walkEts(path.join(ROOT, 'entry/src/main/ets'));
const testEtsFiles = walkEts(path.join(ROOT, 'entry/src/ohosTest/ets'));
const allEtsFiles = [...etsFiles, ...testEtsFiles];

test(`严格 ArkTS 规范：扫描 ${allEtsFiles.length} 个 .ets 文件（含 ohosTest）无禁用语法、悬空导入与未使用导入`, () => {
  const issues = [];
  const relImportRegex = /import\s+\{([^}]+)\}\s+from\s+['"](\.[^'"]+)['"]/g;
  const anyImportRegex = /import\s+\{([^}]+)\}\s+from\s+['"][^'"]+['"]/g;

  for (const file of allEtsFiles) {
    const rel = path.relative(ROOT, file);
    const code = fs.readFileSync(file, 'utf8');
    const stripped = code.replace(/\/\*[\s\S]*?\*\//g, '').replace(/\/\/.*$/gm, '');

    if (/:\s*any\b|\bas\s+any\b/.test(stripped)) issues.push(`${rel}: 禁止使用 any`);
    if (/:\s*unknown\b|\bas\s+unknown\b/.test(stripped)) issues.push(`${rel}: 禁止使用 unknown`);
    if (/\bfor\s*\([^)]*\bin\b/.test(stripped)) issues.push(`${rel}: 禁止使用 for...in`);
    if (/\{\s*\.\.\./.test(stripped)) issues.push(`${rel}: 禁止使用对象展开 {...obj}`);
    if (/\b(?:const|let|var)\s*\{[^}]+\}\s*=/.test(stripped)) issues.push(`${rel}: 禁止使用对象解构`);
    if (/Color\.Transparent\.toString\(\)/.test(stripped)) issues.push(`${rel}: 禁止对枚举 Color.Transparent 调用 toString()`);

    let match;
    relImportRegex.lastIndex = 0;
    while ((match = relImportRegex.exec(code)) !== null) {
      const symbols = match[1].split(',').map(s => s.trim().split(/\s+as\s+/)[0].trim()).filter(Boolean);
      const targetRel = match[2];
      const resolved = path.resolve(path.dirname(file), targetRel.endsWith('.ets') ? targetRel : `${targetRel}.ets`);
      if (!fs.existsSync(resolved)) {
        issues.push(`${rel}: 找不到导入文件 ${targetRel}`);
        continue;
      }
      const targetCode = fs.readFileSync(resolved, 'utf8');
      for (const sym of symbols) {
        const exportPattern = new RegExp(`\\bexport\\s+(?:class|enum|interface|const|function|struct|type)\\s+${sym}\\b`);
        if (!exportPattern.test(targetCode)) {
          issues.push(`${rel}: ${targetRel} 未导出符号 ${sym}`);
        }
      }
    }

    anyImportRegex.lastIndex = 0;
    while ((match = anyImportRegex.exec(stripped)) !== null) {
      const localSyms = match[1]
        .split(',')
        .map(s => {
          const trimmed = s.trim();
          if (!trimmed) return '';
          const parts = trimmed.split(/\s+as\s+/);
          return (parts[1] || parts[0]).trim();
        })
        .filter(Boolean);
      const bodyWithoutThisImport = stripped.replace(match[0], '');
      for (const sym of localSyms) {
        if (!new RegExp(`\\b${sym}\\b`).test(bodyWithoutThisImport)) {
          issues.push(`${rel}: 存在未使用的冗余导入 ${sym}`);
        }
      }
    }
  }
  assert.deepEqual(issues, [], `发现 ArkTS 规范问题:\n${issues.join('\n')}`);
});

test('ArkUI 响应性、系统色调响应、层级点击防阻断、Canvas 生命周期与排版最佳实践检查', () => {
  const issues = [];

  // 检查页面与组件中的动态 @Builder 值传参反模式
  const reactiveTargets = [
    ['entry/src/main/ets/components/DailyRecordSheet.ets', /private\s+ChoiceChip\s*\(/],
    ['entry/src/main/ets/pages/TodayTab.ets', /private\s+QuickCard\s*\(/],
    ['entry/src/main/ets/pages/CalendarTab.ets', /private\s+DetailRow\s*\(/],
    ['entry/src/main/ets/pages/InsightsTab.ets', /private\s+MetricBox\s*\(/],
    ['entry/src/main/ets/pages/SettingsTab.ets', /private\s+StepperRow\s*\(/]
  ];
  for (const [rel, badPat] of reactiveTargets) {
    const code = fs.readFileSync(path.join(ROOT, rel), 'utf8');
    if (badPat.test(code)) {
      issues.push(`${rel}: 存在值传递动态 @Builder，应改为 @Component 或 ForEach 内联确保状态更新刷新`);
    }
  }

  // 检查 DailyRecordSheet 是否监听 targetDate 变化且所有交互 ForEach 键包含选中态
  const sheetCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/DailyRecordSheet.ets'), 'utf8');
  if (!sheetCode.includes("@Watch('syncFromInitialProps')")) {
    issues.push('DailyRecordSheet.ets: 应通过 @Watch 监听 targetDate/initialLog 变化以支持跨日期复用');
  }
  const sheetKeys = [
    'flow_${item.level}_${this.flowLevel === item.level}',
    'intimacy_${item.value}_${this.intimacy === item.value}',
    'lh_${item.value}_${this.lhResult === item.value}',
    'mucus_${item.value}_${this.mucus === item.value}',
    'pain_${item.level}_${this.painLevel === item.level}',
    'mood_${opt.code}_${this.mood === opt.code}'
  ];
  for (const keyFrag of sheetKeys) {
    if (!sheetCode.includes(keyFrag)) {
      issues.push(`DailyRecordSheet.ets: ForEach key 须包含选中态 (${keyFrag}) 以防 ArkUI 跳过重绘`);
    }
  }

  // 检查 TodayTab 交互 ForEach 键含选中态 + 经血行采用可换行 Flex
  const todayCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/TodayTab.ets'), 'utf8');
  const todayKeys = [
    'inline_flow_${item.level}_${this.todayLog.flowLevel === item.level}',
    'inline_pain_${item.level}_${this.todayLog.painLevel === item.level}',
    'water_slot_${slot}_${this.todayLog.waterCups >= slot}'
  ];
  for (const keyFrag of todayKeys) {
    if (!todayCode.includes(keyFrag)) {
      issues.push(`TodayTab.ets: ForEach key 须包含状态布尔值 (${keyFrag})`);
    }
  }
  if (!todayCode.includes('Flex({ wrap: FlexWrap.Wrap })')) {
    issues.push('TodayTab.ets: 经血血色与性状快捷行应采用可换行 Flex 防止 360vp 窄屏拥挤');
  }

  // 检查 AppRepository init 并发去重与 registerWidgetForm 透传 palette
  const repoCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/data/AppRepository.ets'), 'utf8');
  if (!repoCode.includes('initPromise')) {
    issues.push('AppRepository.ets: 应使用 initPromise 防止 EntryAbility 与 Index 并发初始化竞态');
  }
  if (!repoCode.includes('registerWidgetForm(formId: string, dimension: string, palette?: ThemePalette)')) {
    issues.push('AppRepository.ets: registerWidgetForm 应接受可选 palette 参数避免卡片进程首次推送错主题');
  }

  // 检查 CycleFormAbility 系统色调同步、单次注册推送与缓存兜底
  const formAbilityCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/entryformability/CycleFormAbility.ets'), 'utf8');
  if (!formAbilityCode.includes('onConfigurationUpdate(')) {
    issues.push('CycleFormAbility.ets: 应实现 onConfigurationUpdate 在系统深浅色切换时同步刷新桌面卡片');
  }
  if (!formAbilityCode.includes('loadCachedWidgetSnapshot(')) {
    issues.push('CycleFormAbility.ets: 应在数据库读取失败时回退至 SettingsStore 缓存卡片快照');
  }

  // 检查 EntryAbility & ThemeRuntimeService 系统色调监听、DARK->SYSTEM 同步、安全区读取与窗口解绑
  const abilityCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/entryability/EntryAbility.ets'), 'utf8');
  const usesUiCtxPx2vp =
    abilityCode.includes('getUIContext().px2vp') ||
    (abilityCode.includes('win.getUIContext()') && abilityCode.includes('uiCtx.px2vp('));
  if (!usesUiCtxPx2vp) {
    issues.push('EntryAbility.ets: 应在 loadContent 后通过 win.getUIContext().px2vp 读取安全区');
  }
  if (!abilityCode.includes('onConfigurationUpdate(') || !abilityCode.includes('ThemeRuntimeService')) {
    issues.push('EntryAbility.ets: 应实现 onConfigurationUpdate 并接入 ThemeRuntimeService 以实时跟随系统深浅色');
  }
  if (!abilityCode.includes('detachWindow()')) {
    issues.push('EntryAbility.ets: 应在 onWindowStageDestroy/onDestroy 释放窗口引用防止泄漏');
  }
  const themeSvcCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/service/ThemeRuntimeService.ets'), 'utf8');
  if (!themeSvcCode.includes('currentColorMode?: ConfigurationConstant.ColorMode')) {
    issues.push('ThemeRuntimeService.ets: applySettings 应支持 currentColorMode 以修复 DARK->SYSTEM 回切不同步');
  }

  // 检查圆形符号按钮防裁切（显式 .padding(0) + borderStrong 高对比描边）
  const symbolButtonFiles = [
    'entry/src/main/ets/pages/SettingsTab.ets',
    'entry/src/main/ets/pages/TodayTab.ets',
    'entry/src/main/ets/components/MonthCalendarView.ets',
    'entry/src/main/ets/components/PrivacyLockOverlay.ets'
  ];
  for (const rel of symbolButtonFiles) {
    const code = fs.readFileSync(path.join(ROOT, rel), 'utf8');
    if (!code.includes('.padding(0)') || !code.includes('borderStrong')) {
      issues.push(`${rel}: 圆形符号/步进按钮须配置 .padding(0) 与 theme.borderStrong 防止真机符号不可见`);
    }
  }

  // 检查 CycleWidgetCard.ets 严禁导入外部模块或定时器
  const cardCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/widget/pages/CycleWidgetCard.ets'), 'utf8');
  if (/^\s*import\s+/m.test(cardCode)) issues.push('CycleWidgetCard.ets: 卡片不应导入外部模块');
  if (/\bsetTimeout\b|\bsetInterval\b/.test(cardCode)) issues.push('CycleWidgetCard.ets: 卡片禁止使用定时器');

  // 检查 PrivacyLockOverlay：独立全屏 Block 遮罩与键盘层在 Stack 中同级，严禁将 HitTestMode.Block 挂在包裹子按钮的根 Column 上
  const lockCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/PrivacyLockOverlay.ets'), 'utf8');
  const blockIdx = lockCode.indexOf('HitTestMode.Block');
  const keypadIdx = lockCode.indexOf('ForEach(KEY_ROWS');
  if (!lockCode.includes('Stack()') || blockIdx < 0 || !lockCode.includes('.zIndex(') || blockIdx > keypadIdx) {
    issues.push('PrivacyLockOverlay.ets: 必须在 Stack 中将 HitTestMode.Block 置于独立同级背景层（位于键盘层之前），避免阻断子数字键点击');
  }

  const indexCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/Index.ets'), 'utf8');
  if (!indexCode.includes('onAppLockedChanged')) {
    issues.push('Index.ets: 锁屏时应自动关闭已打开的 bindSheet 模态抽屉');
  }
  if (!indexCode.includes('onPageShow()')) {
    issues.push('Index.ets: 应实现 onPageShow() 在跨午夜或系统恢复后回前台自动刷新今日日期与状态');
  }

  const calCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/MonthCalendarView.ets'), 'utf8');
  if (!calCode.includes('enableScrollInteraction(false)')) {
    issues.push('MonthCalendarView.ets: 日历 Grid 应关闭内部滑动避免与外层 Scroll 抢占手势');
  }
  if (!calCode.includes('${wk}_${this.theme.id}_${this.theme.isDark}')) {
    issues.push('MonthCalendarView.ets: 星期标题 ForEach key 应包含 theme.id/isDark 确保切换主题立即刷新');
  }
  if (!calCode.includes('CalendarViewStyle.MONTH_CARDS') || !calCode.includes('CalendarViewStyle.WEEK_CARDS')) {
    issues.push('MonthCalendarView.ets: 应支持卡片月历与周卡片视图切换');
  }
  if (!calCode.includes('NestedScrollMode.SELF_FIRST') || !calCode.includes('mcard_${cell.date}') || !calCode.includes('wkcard_${cell.date}')) {
    issues.push('MonthCalendarView.ets: 周卡片横向滚动应配置 NestedScrollMode.SELF_FIRST 且卡片 ForEach key 包含选中态与主题态');
  }

  const calTabCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/CalendarTab.ets'), 'utf8');
  if (!calTabCode.includes('minHeight: 44')) {
    issues.push('CalendarTab.ets: 经期快捷切换行应保留 >=44vp 整行点击热区');
  }
  if (!calTabCode.includes('.flexShrink(1)') || !calTabCode.includes('TextAlign.End')) {
    issues.push('CalendarTab.ets: DayDetailRow 右侧长症状文案应支持 flexShrink(1) 与右对齐换行');
  }
  if (!calTabCode.includes('CALENDAR_STYLE_OPTIONS') || !calTabCode.includes('cal_style_${opt.value}_${this.calendarViewStyle === opt.value}')) {
    issues.push('CalendarTab.ets: 周期日历页应内置日历样式选择器且 ForEach key 包含当前选中态');
  }

  const settingsCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/SettingsTab.ets'), 'utf8');
  if (!settingsCode.includes(".width('48.5%')") || !settingsCode.includes('FlexAlign.SpaceBetween')) {
    issues.push('SettingsTab.ets: 5 套主题配色卡片应采用对称 2 列布局（48.5% + SpaceBetween）防止窄屏参差换行');
  }
  if (!settingsCode.includes('CURRENT_DB_SCHEMA_VERSION')) {
    issues.push('SettingsTab.ets: 应引用 CURRENT_DB_SCHEMA_VERSION 动态展示版本号而非硬编码');
  }

  const insightsCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/InsightsTab.ets'), 'utf8');
  if (!insightsCode.includes('${sym.code}_${sym.count}_${sym.ratioPercent}')) {
    issues.push('InsightsTab.ets: 常见体感排行 ForEach key 应包含 ratioPercent 确保进度条宽度同步更新');
  }

  const buildProfile = readJson('build-profile.json5');
  const defaultProduct = (buildProfile.app.products || []).find(p => p.name === 'default');
  if (!defaultProduct || !defaultProduct.targetSdkVersion) {
    issues.push('build-profile.json5: 应显式配置 targetSdkVersion 以消除 hvigor 警告');
  }

  for (const file of etsFiles) {
    const rel = path.relative(ROOT, file);
    const code = fs.readFileSync(file, 'utf8');
    if (/\.onDisappear\s*\(/.test(code)) {
      issues.push(`${rel}: ArkUI 组件生命周期方法拼写为 .onDisAppear(...)（大写 A），禁止写成 .onDisappear(...)`);
    }
  }

  const ringCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/CycleRingCard.ets'), 'utf8');
  if (!ringCode.includes('.onDisAppear(')) {
    issues.push('CycleRingCard.ets: Canvas 应绑定 onDisAppear 重置就绪态');
  }
  const bbtChartCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/BbtCurveChart.ets'), 'utf8');
  if (!bbtChartCode.includes('this.ctx.width') || !bbtChartCode.includes('FlexWrap.Wrap') || !bbtChartCode.includes('.onDisAppear(') || !bbtChartCode.includes('this.shiftDate')) {
    issues.push('BbtCurveChart.ets: 应同步 ctx.width、绑定 onDisAppear、展示 shiftDate 并使用可换行 Flex 图例');
  }
  const trendChartCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/CycleTrendChart.ets'), 'utf8');
  if (!trendChartCode.includes('this.ctx.width') || !trendChartCode.includes('.onDisAppear(')) {
    issues.push('CycleTrendChart.ets: 应在 onReady 中同步 ctx.width 并绑定 onDisAppear 重置就绪态');
  }
  const widgetPrevCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/WidgetPreviewCard.ets'), 'utf8');
  if (!widgetPrevCode.includes('.layoutWeight(5)') || !widgetPrevCode.includes('.layoutWeight(7)')) {
    issues.push('WidgetPreviewCard.ets: 2x2 / 2x4 预览卡片应使用比例 layoutWeight 适配窄屏与宽屏');
  }
  if (!sheetCode.includes('.minFontSize(10)') || !sheetCode.includes('.minFontSize(13)')) {
    issues.push('DailyRecordSheet.ets: 同房选项与 BBT 体温读数需设置 minFontSize + maxLines(1) 防止窄屏换行');
  }

  assert.deepEqual(issues, [], `发现 ArkUI 最佳实践问题:\n${issues.join('\n')}`);
});

function readPngHeader(relPath) {
  const buf = fs.readFileSync(path.join(ROOT, relPath));
  const sig = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];
  for (let i = 0; i < sig.length; i++) {
    assert.equal(buf[i], sig[i], `${relPath} 不是合法 PNG 文件`);
  }
  assert.equal(buf.toString('ascii', 12, 16), 'IHDR', `${relPath} 缺少 IHDR 头`);
  return {
    width: buf.readUInt32BE(16),
    height: buf.readUInt32BE(20),
    bitDepth: buf[24],
    colorType: buf[25]
  };
}

test('上线打包门禁：零演示/调试代码、1024×1024 分层图标规范、ArkGuard 混淆白名单与版本/免责合规', () => {
  // 1. 生产源码目录严禁残留演示数据、演示回调、console.log 或 TODO/FIXME
  const bannedPatterns = [
    [/\bloadDemoData\b/, 'loadDemoData'],
    [/\bhandleLoadDemo\b/, 'handleLoadDemo'],
    [/\bonLoadDemo\b/, 'onLoadDemo'],
    [/demo_1/, 'demo_1'],
    [/载入示例/, '载入示例'],
    [/\bconsole\.log\s*\(/, 'console.log'],
    [/\b(?:TODO|FIXME)\b/, 'TODO/FIXME']
  ];
  for (const file of etsFiles) {
    const rel = path.relative(ROOT, file);
    const code = fs.readFileSync(file, 'utf8');
    for (const [re, label] of bannedPatterns) {
      assert.equal(re.test(code), false, `${rel} 仍残留上线禁用内容: ${label}`);
    }
  }
  const readmeText = fs.readFileSync(path.join(ROOT, 'README.md'), 'utf8');
  assert.equal(readmeText.includes('载入示例'), false, 'README.md 不应残留示例数据入口说明');

  // 2. 华为应用市场 1024×1024 分层图标（不透明背景 + 透明前景）与 512×512 透明启动图标规范
  for (const bgRel of ['AppScope/resources/base/media/background.png', 'entry/src/main/resources/base/media/background.png']) {
    const h = readPngHeader(bgRel);
    assert.equal(h.width, 1024, `${bgRel} 宽度须为 1024`);
    assert.equal(h.height, 1024, `${bgRel} 高度须为 1024`);
    assert.equal(h.colorType, 2, `${bgRel} 须为不透明 RGB（colorType=2，严禁含透明像素）`);
  }
  for (const fgRel of ['AppScope/resources/base/media/foreground.png', 'entry/src/main/resources/base/media/foreground.png']) {
    const h = readPngHeader(fgRel);
    assert.equal(h.width, 1024, `${fgRel} 宽度须为 1024`);
    assert.equal(h.height, 1024, `${fgRel} 高度须为 1024`);
    assert.equal(h.colorType, 6, `${fgRel} 须为透明背景 RGBA（colorType=6）`);
  }
  const startHdr = readPngHeader('entry/src/main/resources/base/media/startIcon.png');
  assert.equal(startHdr.width, 512, 'startIcon.png 宽度须为 512');
  assert.equal(startHdr.height, 512, 'startIcon.png 高度须为 512');
  assert.equal(startHdr.colorType, 6, 'startIcon.png 须为透明背景 RGBA（兼容深色模式启动页）');

  // 3. ArkGuard 混淆白名单完整性校验（1-to-1 覆盖 BackupPayload / UserSettings / PeriodRecord / DailyLog / WidgetSnapshot 全部字段）
  const obfText = fs.readFileSync(path.join(ROOT, 'entry/obfuscation-rules.txt'), 'utf8');
  assert.ok(obfText.includes('-keep-property-name'), 'obfuscation-rules.txt 必须声明 -keep-property-name');
  const obfKeys = new Set(
    obfText.split(/\r?\n/).map(l => l.trim()).filter(l => l.length > 0 && !l.startsWith('#') && !l.startsWith('-'))
  );
  const modelsText = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/model/CycleModels.ets'), 'utf8');
  for (const clsName of ['BackupPayload', 'UserSettings', 'PeriodRecord', 'DailyLog', 'WidgetSnapshot']) {
    const clsMatch = modelsText.match(new RegExp(`export class ${clsName}\\s*\\{([\\s\\S]*?)^\\}`, 'm'));
    assert.ok(clsMatch, `CycleModels.ets 中未找到类 ${clsName}`);
    const fieldMatches = [...clsMatch[1].matchAll(/^\s+([a-z][A-Za-z0-9_]*)\s*:\s*[^;(]+;/gm)];
    for (const fm of fieldMatches) {
      assert.ok(obfKeys.has(fm[1]), `obfuscation-rules.txt 缺少 ${clsName}.${fm[1]} 字段`);
    }
  }
  for (const extraProp of ['type', 'errorCode', 'errorInfo', 'targetTab']) {
    assert.ok(obfKeys.has(extraProp), `obfuscation-rules.txt 缺少必保字段: ${extraProp}`);
  }

  // 4. 版本号同步、AppScope bundleType/本地化与健康类参考免责声明校验
  const appCfg = readJson('AppScope/app.json5');
  assert.equal(appCfg.app.bundleType, 'app', 'AppScope/app.json5 必须显式声明 bundleType: "app"');
  const appZhStrings = new Set(readJson('AppScope/resources/zh_CN/element/string.json').string.map(s => s.name));
  assert.ok(appZhStrings.has('app_name'), 'AppScope/resources/zh_CN/element/string.json 须包含 app_name');

  const entryPkg = readJson('entry/oh-package.json5');
  assert.equal(entryPkg.version, appCfg.app.versionName, 'entry/oh-package.json5 version 须与 AppScope/app.json5 versionName 一致');
  const settingsCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/SettingsTab.ets'), 'utf8');
  assert.ok(settingsCode.includes(`PureMoon v${appCfg.app.versionName}`), 'SettingsTab.ets 页脚版本号须与 app.json5 一致');
  assert.ok(settingsCode.includes('不作为避孕或医疗诊断依据'), 'SettingsTab.ets 须包含健康类参考免责声明');
  assert.ok(settingsCode.includes('隐私声明与权限说明') && settingsCode.includes('onOpenPrivacyStatement'), 'SettingsTab.ets 须提供应用内隐私声明入口');
  assert.ok(settingsCode.includes('swatch_${swatch.id}_${this.settings.themePalette === swatch.id}_${this.theme.id}_${this.theme.isDark}'), 'SettingsTab.ets 主题色卡 ForEach key 须包含 theme.id 以防切换配色时未选中卡片不刷新');

  // 5. 华为开发规范：动态安全区监听配对注销（WindowListenerNotOff）、Window API try/catch、后台即时隐私锁、返回手势、宽屏/平板适配、无障碍、表单上限与数值防御
  const abilityCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/entryability/EntryAbility.ets'), 'utf8');
  assert.ok(abilityCode.includes("win.on('avoidAreaChange'") && abilityCode.includes(".off('avoidAreaChange'"), 'EntryAbility 须注册 avoidAreaChange 并在销毁时配对 off 注销');
  assert.ok(abilityCode.includes('try {\n      win.setWindowLayoutFullScreen(true)'), 'EntryAbility 须以 try/catch 包裹 setWindowLayoutFullScreen');
  const onBgIdx = abilityCode.indexOf('onBackground(): void');
  assert.ok(onBgIdx > 0 && abilityCode.slice(onBgIdx).includes("AppStorage.setOrCreate('appLocked', true)"), 'EntryAbility.onBackground() 在开启隐私锁时应立即锁定防多任务缩略图泄露');

  const themeRuntimeCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/service/ThemeRuntimeService.ets'), 'utf8');
  assert.ok(themeRuntimeCode.includes('try {\n      win.setWindowSystemBarProperties('), 'ThemeRuntimeService 须以 try/catch 包裹 setWindowSystemBarProperties');

  const settingsStoreCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/data/SettingsStore.ets'), 'utf8');
  assert.ok(settingsStoreCode.includes('Number.isFinite('), 'SettingsStore.readInt 须通过 Number.isFinite 拒绝 NaN/Infinity');

  const engineCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/domain/CycleEngine.ets'), 'utf8');
  assert.equal(/\b(?:CORAL_HEX|SAGE_HEX|AMBER_HEX|STONE_HEX|CORAL_SOFT_HEX|SAGE_SOFT_HEX|AMBER_SOFT_HEX|STONE_SOFT_HEX)\b/.test(engineCode), false, 'CycleEngine 应统一复用 ThemeRegistry.defaultLight()，禁止重复硬编码色值常量');

  const indexCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/Index.ets'), 'utf8');
  assert.ok(indexCode.includes('onBackPress(): boolean'), 'Index.ets 须实现 onBackPress 优雅关闭抽屉/设置锁遮罩');
  assert.ok(indexCode.includes('PrivacyStatementSheet') && indexCode.includes('showPrivacySheet'), 'Index.ets 须挂载应用内离线隐私声明抽屉');
  assert.ok(indexCode.includes('.zIndex(120)') && indexCode.includes('.zIndex(100)'), 'Index.ets Stack 内 PrivacyLockOverlay 须显式声明 sibling zIndex（解锁层高于设置层）');
  assert.ok(indexCode.includes('try {\n      this.getUIContext().showAlertDialog({'), 'Index.ets showAlertDialog 须包裹在 try/catch 中避免异常崩溃');

  const calTabMoodCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/CalendarTab.ets'), 'utf8');
  assert.ok(calTabMoodCode.includes('LogLabelHelper.moodLabel(this.selectedLog.mood)'), 'CalendarTab 须展示已保存的今日情绪记录');

  const todayMoodCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/TodayTab.ets'), 'utf8');
  assert.ok(todayMoodCode.includes('LogLabelHelper.moodLabel(this.todayLog.mood)') && todayMoodCode.includes('LogLabelHelper.mucusLabel(this.todayLog.mucus)'), 'TodayTab 经血与体感汇总卡须包含情绪与宫颈黏液');

  const ringHitCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/CycleRingCard.ets'), 'utf8');
  assert.ok(ringHitCode.includes('.hitTestBehavior(HitTestMode.None)'), 'CycleRingCard 装饰性 Canvas 须标记 HitTestMode.None 避免吞噬点击事件');

  assert.ok(settingsCode.includes('Math.min(60, next.defaultCycleLength + delta)'), 'SettingsTab 默认周期长度上限须与 SettingsStore/BackupCodec 保持一致（60 天）');
  const lockOverlayCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/PrivacyLockOverlay.ets'), 'utf8');
  assert.ok(lockOverlayCode.includes('关闭后将不再需要密码保护'), 'PrivacyLockOverlay DISABLE 模式须展示专属副标题而非解锁文案');

  const privacySheetCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/PrivacyStatementSheet.ets'), 'utf8');
  assert.ok(privacySheetCode.includes('ohos.permission.ACCESS_BIOMETRIC') && privacySheetCode.includes('不构成任何医疗诊断'), 'PrivacyStatementSheet 须清晰披露权限用途与非医疗免责声明');

  const formAbilityCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/entryformability/CycleFormAbility.ets'), 'utf8');
  assert.ok(formAbilityCode.includes('onCastToNormalForm('), 'CycleFormAbility 须实现 onCastToNormalForm 生命周期回调');

  const bioCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/service/BiometricAuthService.ets'), 'utf8');
  assert.ok(bioCode.includes('authInFlight'), 'BiometricAuthService 须具备防重入锁避免并发认证冲突');

  const fileBackupCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/data/FileBackupService.ets'), 'utf8');
  assert.equal(fileBackupCode.includes('fileIo.closeSync('), false, 'FileBackupService 应使用 LocalFileUtil.safeClose 避免 finally 裸调 @throws closeSync');

  const sheetCode = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/DailyRecordSheet.ets'), 'utf8');
  assert.ok(sheetCode.includes('.maxLength(500)') && sheetCode.includes('.showCounter(true'), 'DailyRecordSheet 备注输入框须配置 maxLength(500) 与字数计数');

  for (const tabRel of [
    'entry/src/main/ets/pages/TodayTab.ets',
    'entry/src/main/ets/pages/CalendarTab.ets',
    'entry/src/main/ets/pages/InsightsTab.ets',
    'entry/src/main/ets/pages/SettingsTab.ets'
  ]) {
    const tabCode = fs.readFileSync(path.join(ROOT, tabRel), 'utf8');
    assert.ok(tabCode.includes('maxWidth: 600'), `${tabRel} 须配置 maxWidth: 600 适配平板/折叠屏宽屏展示`);
  }

  for (const a11yRel of [
    'entry/src/main/ets/pages/TodayTab.ets',
    'entry/src/main/ets/pages/SettingsTab.ets',
    'entry/src/main/ets/components/MonthCalendarView.ets',
    'entry/src/main/ets/components/PrivacyLockOverlay.ets'
  ]) {
    const a11yCode = fs.readFileSync(path.join(ROOT, a11yRel), 'utf8');
    assert.ok(a11yCode.includes('.accessibilityText('), `${a11yRel} 图标按钮须补充 accessibilityText 无障碍播报文案`);
  }
});

test('全工程深度审计回归防线：边界值、异常隔离、ForEach键、生命周期与状态一致性', () => {
  // 1. DateUtil.weekdayLabel 非法/空日期返回空串而非 undefined
  assert.equal(DateUtil.weekdayLabel(''), '');
  assert.equal(DateUtil.weekdayLabel('2026-02-29'), '');
  assert.equal(DateUtil.weekdayLabel('2026-12-25'), '周五');

  // 2. computeWeightedCycleLength 缺省回退范围与设置一致（20..60，不被截断为 21..45）
  assert.equal(CycleEngine.computeWeightedCycleLength([], 20), 20);
  assert.equal(CycleEngine.computeWeightedCycleLength([], 50), 50);
  assert.equal(CycleEngine.computeWeightedCycleLength([], 60), 60);
  assert.equal(CycleEngine.computeWeightedCycleLength([], 75), 60);
  assert.equal(CycleEngine.computeWeightedCycleLength([], 10), 20);

  // 3. 预计经期当日（daysUntilNextPeriod === 0）同样触发提醒横幅
  const periodsDue = [
    new PeriodRecord('1', '2026-11-01', '2026-11-05'),
    new PeriodRecord('2', '2026-11-29', '2026-12-03')
  ];
  const sDue = CycleEngine.computeTodaySummary(periodsDue, [], new UserSettings(TrackingMode.PERIOD, 28, 5, 14), '2026-12-27');
  assert.equal(sDue.daysUntilNextPeriod, 0);
  assert.ok(sDue.reminderBannerText.includes('经期今日提醒'));

  // 4. Schema SQL 标准单引号与数据层/扩展能力健壮性守卫
  const migSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/domain/SchemaMigrationPlan.ets'), 'utf8');
  assert.equal(/DEFAULT\s+"/.test(migSrc), false, 'SQLite DEFAULT 字符串须使用标准单引号而非双引号');

  const localUtilSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/data/LocalFileUtil.ets'), 'utf8');
  assert.ok(localUtilSrc.includes('LocalFileUtil.unlinkIfExists(tmpFilePath)'), 'writeUtf8Atomically 异常时须清理 tmp 文件');

  const repoSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/data/AppRepository.ets'), 'utf8');
  assert.ok(repoSrc.includes('Widget sync skipped after storage commit'), 'AppRepository.syncWidgets 须隔离异常避免误报保存失败');

  const storeSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/data/SettingsStore.ets'), 'utf8');
  assert.ok(storeSrc.includes("typeof parsed.phaseTitle !== 'string'"), 'loadCachedWidgetSnapshot 须校验 JSON 结构');

  const dbSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/data/CycleDatabase.ets'), 'utf8');
  assert.ok(dbSrc.includes('Failed to read RDB schema version'), 'CycleDatabase.runVersionedMigrations 须捕获 db.version 读取异常');
  assert.ok(dbSrc.includes("typeof item === 'string'"), 'parseStringArray 须过滤非字符串元素');

  const abilitySrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/entryability/EntryAbility.ets'), 'utf8');
  assert.equal((abilitySrc.match(/repo\.syncWidgets\([^)]*\)\.catch\(/g) || []).length, 2, 'EntryAbility 两处 syncWidgets 须附带 catch');

  const backupSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/entrybackupability/PureMoonBackupAbility.ets'), 'utf8');
  assert.ok(backupSrc.includes('ThemeRegistry.resolveEffectiveDark(restoredSettings.colorSchemeMode, sysDark)'), 'onRestoreEx 应跟随目标设备系统深浅模式');
  assert.ok(backupSrc.includes('${BACKUP_TMP_DIR_NAME}/${SNAPSHOT_FILE_NAME}.tmp'), 'cleanupSnapshotFiles 应一并清理残留 tmp 快照');

  const widgetSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/widget/pages/CycleWidgetCard.ets'), 'utf8');
  assert.ok(widgetSrc.includes('.layoutWeight(1)') && widgetSrc.includes('TextOverflow.Ellipsis'), 'CycleWidgetCard 底部文案须防大字号溢出');

  const calViewSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/MonthCalendarView.ets'), 'utf8');
  assert.ok(calViewSrc.includes('mcard_${cell.date}_${cell.inCurrentMonth}_${cell.isToday}_'), 'MONTH_CARDS ForEach key 须包含 inCurrentMonth 与 isToday');
  assert.ok(calViewSrc.includes('classic_${cell.date}_${cell.inCurrentMonth}_${cell.isToday}_'), 'CLASSIC ForEach key 须包含 inCurrentMonth 与 isToday');
  assert.ok(calViewSrc.includes('wkcard_${cell.date}_${cell.isToday}_') && calViewSrc.includes('${cell.isPeakFertile}_'), 'WEEK_CARDS ForEach key 须包含 isToday 与 isPeakFertile');

  const lockSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/PrivacyLockOverlay.ets'), 'utf8');
  assert.ok(lockSrc.includes('aboutToDisappear()') && lockSrc.includes('if (ok && this.isActive)'), 'PrivacyLockOverlay 须防范销毁后异步生物识别回调');

  const idxSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/Index.ets'), 'utf8');
  assert.ok(idxSrc.includes('this.biometricAvailable = BiometricAuthService.isBiometricAvailable();') && idxSrc.includes('onPageShow()'), 'Index.onPageShow 须刷新生物识别可用态');
  assert.ok(idxSrc.includes('该日期已处于经期记录范围内') && idxSrc.includes('未找到 14 天内可结束的经期开始记录'), 'Index 起止经期按钮须识别无变化场景并如实提示');

  const todaySrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/TodayTab.ets'), 'utf8');
  assert.ok(todaySrc.includes('LogLabelHelper.painLabel(this.todayLog.painLevel)') && todaySrc.includes('this.todayLog.painLevel > 0'), 'TodayTab 经血与体感汇总卡须包含痛经状态');
  assert.ok(todaySrc.includes('this.settings.mode === TrackingMode.CONCEPTION && this.summary.dpo > 0'), 'TodayTab 仅在备孕模式展示 DPO 文案');

  const calTabSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/CalendarTab.ets'), 'utf8');
  assert.ok(calTabSrc.includes('LogLabelHelper.symptomNames(this.selectedLog.symptoms).length > 0'), 'CalendarTab 须避免未知体感码渲染空行');

  const insSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/InsightsTab.ets'), 'utf8');
  assert.ok(insSrc.includes('近 90 天 ${this.stats.bloodDaysLogged} 天'), 'InsightsTab 经血观察计数文案须与 90 天口径一致');

  const setSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/SettingsTab.ets'), 'utf8');
  assert.equal((setSrc.match(/if \(isOn === this\.settings\./g) || []).length, 5, 'SettingsTab 全部 5 个 Toggle.onChange 须具备同值防重入守卫');
});

test('二轮深查回归：浮点 BBT 边界、超期预测、1% 预测经期率、短间隔历史排卵守卫、10 套主题 WCAG 对比度与并发串行锁', () => {
  // 1. IEEE-754 浮点精度边界：36.28 + 0.2 = 36.480000000000004
  const bbtTemps = [36.25, 36.28, 36.24, 36.27, 36.26, 36.25, 36.43, 36.43, 36.48];
  const bbtPts = bbtTemps.map((t, i) => new BbtPoint(DateUtil.addDays('2026-12-06', i), t, i + 6));
  const shift = CycleEngine.detectBbtShift(bbtPts);
  assert.equal(shift.detected, true, 'IEEE-754 边界升温点（36.28 + 0.2 vs 36.48）应判定为已升温');
  assert.equal(shift.shiftDate, '2026-12-12');

  // 2. 超期 > 60 天与 > 12 个月均保持 DELAYED，同时未来月份日历仍连贯显示预测经期
  const settings = new UserSettings(TrackingMode.CONCEPTION, 28, 5, 14);
  const oldPeriod = [new PeriodRecord('old', '2026-09-01', '2026-09-05')];
  const predsOld = CycleEngine.generatePredictions(oldPeriod, [], settings, '2026-12-10', 3);
  assert.equal(predsOld[1].periodStart, '2026-09-29', 'predictions[1] 不得跳过真实逾期日');
  const delayedSum = CycleEngine.computeTodaySummary(oldPeriod, [], settings, '2026-12-10');
  assert.equal(delayedSum.phase, CyclePhase.DELAYED);
  assert.ok(delayedSum.daysUntilNextPeriod < -60);
  const janCells = CycleEngine.buildMonthCalendar(2027, 1, oldPeriod, [], settings, '2026-12-10');
  assert.equal(janCells.some(c => c.inCurrentMonth && c.isPredictedPeriod), true, '超期 > 60 天时 2027-01 日历仍须展示预测经期');

  const yearOldPeriod = [new PeriodRecord('yold', '2025-11-01', '2025-11-05')];
  const yearDelayedSum = CycleEngine.computeTodaySummary(yearOldPeriod, [], settings, '2026-12-10');
  assert.equal(yearDelayedSum.phase, CyclePhase.DELAYED);
  const janCellsYear = CycleEngine.buildMonthCalendar(2027, 1, yearOldPeriod, [], settings, '2026-12-10');
  assert.equal(janCellsYear.some(c => c.inCurrentMonth && c.isPredictedPeriod), true, '超期 > 12 个月时 2027-01 日历仍须展示预测经期');

  // 3. 预测经期日受孕率应准确返回 1%（而非因 bestRate 初值 2 误返 2%）
  const curPeriods = [new PeriodRecord('p1', '2026-12-01', '2026-12-05')];
  const predsCur = CycleEngine.generatePredictions(curPeriods, [], settings, '2026-12-10', 2);
  assert.equal(CycleEngine.estimateConceptionRate(predsCur[1].periodStart, false, predsCur), 1);

  // 4. 间隔 < 15 天的异常短周期/点滴出血不参与历史排卵估算
  const shortPair = [
    new PeriodRecord('s1', '2026-11-01', '2026-11-02'),
    new PeriodRecord('s2', '2026-11-10', '2026-11-11')
  ];
  const octCells = CycleEngine.buildMonthCalendar(2026, 10, shortPair, [], settings, '2026-12-10');
  const oct27 = octCells.find(c => c.date === '2026-10-27');
  assert.equal(oct27.isOvulation, false, '9 天短间隔不应倒推历史排卵日 2026-10-27');

  // 5. 黄体期/推迟态 nextOvulationDate 指向下一周期未校准排卵日，calibratedByLh/calibratedByBbt 须为 false
  const lhLogs = [new DailyLog('2026-12-13', 0, 0, [], '', IntimacyType.NONE, 0, LhTestResult.PEAK)];
  const lutealSum = CycleEngine.computeTodaySummary(curPeriods, lhLogs, settings, '2026-12-18');
  assert.equal(lutealSum.phase, CyclePhase.LUTEAL);
  assert.equal(lutealSum.calibratedByLh, false, '黄体期 nextOvulationDate 已切换至下周期，不应误标试纸校准');

  // 6. 全 10 套主题 × 18 组关键前背景色 WCAG 对比度零失败校验
  const srgb = (c) => {
    const v = c / 255.0;
    return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
  };
  const lum = (hex) => {
    const h = hex.replace('#', '');
    const r = parseInt(h.slice(0, 2), 16);
    const g = parseInt(h.slice(2, 4), 16);
    const b = parseInt(h.slice(4, 6), 16);
    return 0.2126 * srgb(r) + 0.7152 * srgb(g) + 0.0722 * srgb(b);
  };
  const contrast = (a, b) => {
    const la = lum(a);
    const lb = lum(b);
    return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05);
  };
  const wcagPairs = [
    ['inkPrimary', 'bgCanvas', 4.5],
    ['inkPrimary', 'bgCard', 4.5],
    ['inkPrimary', 'bgSoft', 4.5],
    ['inkSecondary', 'bgCanvas', 4.5],
    ['inkSecondary', 'bgCard', 4.5],
    ['inkSecondary', 'bgSoft', 4.5],
    ['inkSecondary', 'coralSoft', 4.5],
    ['inkSecondary', 'sageSoft', 4.5],
    ['inkPrimary', 'coralSoft', 4.5],
    ['inkPrimary', 'sageSoft', 4.5],
    ['inkPrimary', 'amberSoft', 4.5],
    ['inkMuted', 'bgCanvas', 3.5],
    ['inkMuted', 'bgCard', 3.5],
    ['inkOnAccent', 'coral', 3.0],
    ['inkOnAccent', 'sage', 3.0],
    ['inkOnAccent', 'amber', 3.0],
    ['inkOnAccent', 'danger', 3.0],
    ['inkOnAccent', 'stone', 3.0],
    ['coralDeep', 'coralSoft', 4.5],
    ['coralDeep', 'bgCard', 4.5],
    ['sageDeep', 'sageSoft', 4.5],
    ['sageDeep', 'bgCard', 4.5],
    ['danger', 'dangerSoft', 4.5],
    ['amber', 'amberSoft', 4.5],
    ['inkSecondary', 'amberSoft', 4.5],
    ['inkPrimary', 'amberSoft', 4.5],
    ['amber', 'bgCard', 4.5],
    ['inkPrimary', 'sageTint', 4.5],
    ['inkSecondary', 'stoneSoft', 4.5]
  ];
  for (const sw of THEME_SWATCHES) {
    for (const isDark of [false, true]) {
      const p = ThemeRegistry.resolve(sw.id, isDark);
      for (const [fg, bg, minRatio] of wcagPairs) {
        const r = contrast(p[fg], p[bg]);
        assert.ok(
          r >= minRatio,
          `对比度不足 [${sw.id}/${isDark ? 'dark' : 'light'}] ${fg}(${p[fg]}) on ${bg}(${p[bg]}) = ${r.toFixed(2)} < ${minRatio}`
        );
      }
      for (const phase of Object.values(CyclePhase)) {
        const fgHex = ThemeRegistry.badgeInkForPhase(phase, p);
        const bgHex = ThemeRegistry.softBgForPhase(phase, p);
        const br = contrast(fgHex, bgHex);
        assert.ok(br >= 4.5, `阶段徽章对比度不足 [${sw.id}/${isDark ? 'dark' : 'light'}/${phase}] ${fgHex} on ${bgHex} = ${br.toFixed(2)} < 4.5`);
      }
      if (isDark) {
        assert.equal(p.inkOnAccent, '#1B1615', `深色主题 ${sw.id} 须使用深色前景色 inkOnAccent 以保障按钮文字清晰`);
      }
    }
  }

  // 7. CycleDatabase 全部读写事务与 AppRepository 读改写均须经由串行队列防止并发交错
  const dbSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/data/CycleDatabase.ets'), 'utf8');
  assert.ok(dbSrc.includes('private runExclusive<T>('), 'CycleDatabase 须提供 runExclusive 串行事务队列');
  for (const m of ['replaceAllPeriods', 'upsertDailyLog', 'replaceAllDataAtomically', 'clearAllRecords', 'saveFormId', 'removeFormId', 'loadAllPeriods', 'loadAllDailyLogs', 'loadAllFormIds']) {
    const idx = dbSrc.indexOf(`async ${m}(`);
    assert.ok(idx > 0 && dbSrc.slice(idx, idx + 220).includes('this.runExclusive<'), `CycleDatabase.${m} 须经由 runExclusive 串行化`);
  }

  const repoSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/data/AppRepository.ets'), 'utf8');
  assert.ok(repoSrc.includes('private enqueueMutation<T>('), 'AppRepository 须提供 enqueueMutation 串行变更队列');
  for (const m of ['startPeriod', 'endPeriod', 'togglePeriodDay', 'deletePeriodById', 'saveDailyLog', 'adjustWaterCups', 'toggleFolicAcid', 'quickUpdateFlowPain', 'quickUpdateBlood', 'updateSettings', 'enablePinLock', 'disablePinLock', 'clearAllData']) {
    const idx = repoSrc.indexOf(`async ${m}(`);
    assert.ok(idx > 0 && repoSrc.slice(idx, idx + 220).includes('this.enqueueMutation<'), `AppRepository.${m} 须经由 enqueueMutation 串行化`);
  }
  assert.equal(repoSrc.includes('err instanceof Error'), false, 'AppRepository catch 块不应依赖 instanceof Error 以确保严格 ArkTS 兼容');
  assert.ok(repoSrc.includes('await this.reloadFromStorage();') && repoSrc.includes('importBackup failed saving settings'), 'importBackup 设置落盘失败时须重载内存态');
});

test('三轮逐文件全量审阅回归：BOM/空元素防崩、BBT 有效范围、锁屏防闪、短屏滚动、生物识别防锁死与旧色值清零', () => {
  // 1. DailyLog.hasAnyContent 须拒绝 <35.0 的异常体温
  const badBbt = new DailyLog('2026-12-10', 0, 0, [], '', IntimacyType.NONE, 20.0);
  assert.equal(badBbt.hasAnyContent(), false);
  const goodBbt = new DailyLog('2026-12-10', 0, 0, [], '', IntimacyType.NONE, 36.4);
  assert.equal(goodBbt.hasAnyContent(), true);

  // 2. BackupCodec BOM 兼容、顶级数组拒绝、periods/dailyLogs 内 null/原始值防崩与 exportedAt 清洗
  const bomJson = '\uFEFF{"schemaVersion":1,"appName":"PureMoon","exportedAt":"bad-date","periods":[null,123,{"id":"ok","startDate":"2026-12-01","endDate":"2026-12-05"}],"dailyLogs":[null,456,[],{"date":"2026-12-02","flowLevel":2}]}';
  const decoded = BackupCodec.decode(bomJson, new UserSettings());
  assert.equal(decoded.ok, true);
  assert.equal(decoded.payload.periods.length, 1);
  assert.equal(decoded.payload.dailyLogs.length, 1);
  assert.equal(DateUtil.isValidDateString(decoded.payload.exportedAt), true);
  assert.equal(BackupCodec.decode('[]', new UserSettings()).ok, false);

  // 3. 生产源码中不再残留旧版低对比默认珊瑚色 #D97C7E（THEME_SWATCHES 品牌色卡除外）
  for (const rel of [
    'entry/src/main/ets/model/CycleModels.ets',
    'entry/src/main/ets/widget/pages/CycleWidgetCard.ets',
    'entry/src/main/ets/components/WidgetPreviewCard.ets',
    'entry/src/main/ets/pages/Index.ets',
    'entry/src/main/ets/pages/SettingsTab.ets'
  ]) {
    const code = fs.readFileSync(path.join(ROOT, rel), 'utf8');
    assert.equal(code.includes('#D97C7E'), false, `${rel} 不应残留旧版低对比默认色 #D97C7E`);
  }

  // 4. UI 交互、防闪、防锁死与防裁切守卫
  const ringSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/CycleRingCard.ets'), 'utf8');
  assert.ok(ringSrc.includes('ThemeRegistry.badgeInkForPhase('), 'CycleRingCard 阶段徽章须使用 WCAG AA badgeInkForPhase');

  const widgetSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/widget/pages/CycleWidgetCard.ets'), 'utf8');
  assert.ok(widgetSrc.includes('.fontColor(this.inkPrimaryHex)') && widgetSrc.includes('.fontColor(this.inkSecondaryHex)'), 'CycleWidgetCard 小字徽章与操作文字须使用高对比 inkPrimaryHex/inkSecondaryHex');

  const calViewSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/MonthCalendarView.ets'), 'utf8');
  assert.ok(calViewSrc.includes('.onAppear(() => {\n          this.scrollSelectedWeekCardIntoView();'), 'MonthCalendarView 周卡片首屏挂载时须自动滚动到选中日');
  assert.ok(calViewSrc.includes('classic_${cell.date}_${cell.inCurrentMonth}_${cell.isToday}_${cell.isRecordedPeriod}_${cell.isPredictedPeriod}_${cell.isFertile}_${cell.isPeakFertile}_'), 'CLASSIC ForEach key 须与周/月卡片对齐包含 isPeakFertile');

  const idxSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/Index.ets'), 'utf8');
  assert.ok(idxSrc.indexOf('if (this.repo.getSettings().privacyLockEnabled)') < idxSrc.indexOf('this.refreshViewState();\n      this.applyPendingTab();'), 'Index 冷启动须在 refreshViewState 前置位 appLocked');
  assert.equal((idxSrc.match(/const targetDate: string = this\.selectedDate;/g) || []).length, 2, 'Index 起止经期回调须在异步前捕获 targetDate');

  const todaySrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/TodayTab.ets'), 'utf8');
  assert.equal((todaySrc.match(/this\.todayLog\.note\.trim\(\)\.length > 0/g) || []).length, 2, 'TodayTab 备注判定须忽略纯空白');
  assert.ok(todaySrc.includes('已过预产期'), 'TodayTab 孕期预产期卡片须区分今日/已过预产期');

  const calTabSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/CalendarTab.ets'), 'utf8');
  assert.ok(calTabSrc.includes('this.selectedLog.note.trim().length > 0'), 'CalendarTab 备注判定须忽略纯空白');

  const setSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/SettingsTab.ets'), 'utf8');
  assert.ok(setSrc.includes('.enabled(this.biometricAvailable || this.settings.biometricEnabled)'), 'SettingsTab 生物识别开关须允许用户在移除系统生物信息后手动关闭');

  const sheetSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/DailyRecordSheet.ets'), 'utf8');
  assert.ok(sheetSrc.includes('if (isOn === this.isPeriodDay)') && sheetSrc.includes('if (isOn === this.folicAcidTaken)'), 'DailyRecordSheet 两个 Toggle.onChange 须具备同值防重入守卫');

  const lockSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/PrivacyLockOverlay.ets'), 'utf8');
  assert.ok(lockSrc.includes('Scroll() {') && lockSrc.includes('minHeight: \'100%\''), 'PrivacyLockOverlay 须包裹 Scroll 防止分屏/横屏裁切 0 与退格键');

  const bioSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/service/BiometricAuthService.ets'), 'utf8');
  assert.ok(bioSrc.includes('if (authInstance !== null)'), 'BiometricAuthService start 抛异常时须释放 result 监听器');

  const storeSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/data/SettingsStore.ets'), 'utf8');
  assert.ok(storeSrc.includes('validLock && biometric'), 'SettingsStore 须确保无有效锁时 biometricEnabled 为 false');

  const engSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/domain/CycleEngine.ets'), 'utf8');
  assert.ok(engSrc.includes('${Date.now()}_s'), 'CycleEngine 拆分经期生成 ID 须带时间戳防主键冲突');
});

test('四轮收尾深查回归：UTF-8 代理对/孤立代理 SHA-256、生物识别 CSPRNG、无体温曲线标记、转正卡片保留尺寸与安全重载串行化', () => {
  // 1. PrivacyHash.sha256Hex 对 4 字节 UTF-8 代理对及孤立高/低代理（含末尾孤立高代理）须与 Node crypto UTF-8 摘要一致
  for (const sample of ['素月🌙', 'a\uD800b', '\uDC00a', 'a\uD800']) {
    const expected = crypto.createHash('sha256').update(sample, 'utf8').digest('hex');
    assert.equal(PrivacyHash.sha256Hex(sample), expected, `SHA-256 不一致: ${JSON.stringify(sample)}`);
  }

  // 2. 仅记录同房（无体温、无 LH）的日期也应进入 stats.bbtPoints 且不影响 BBT 覆盖线判定
  const periods = [new PeriodRecord('p1', '2026-12-01', '2026-12-05')];
  const intimacyOnlyLogs = [
    new DailyLog('2026-12-10', 0, 0, [], '', IntimacyType.UNPROTECTED, 0, LhTestResult.NONE)
  ];
  const stats = CycleEngine.computeStats(periods, intimacyOnlyLogs, new UserSettings(TrackingMode.CONCEPTION, 28, 5, 14), '2026-12-15');
  assert.ok(
    stats.bbtPoints.some(p => p.date === '2026-12-10' && p.intimacy === IntimacyType.UNPROTECTED),
    '仅记录无措施同房的日期应纳入 stats.bbtPoints 供曲线底部打点'
  );
  assert.equal(stats.bbtCoverline, 0, '无体温记录时不得误检升温覆盖线');

  // 3. BbtCurveChart 第 5b 步须遍历 this.points 以渲染无体温日期的 LH 徽标与同房节点
  const chartSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/BbtCurveChart.ets'), 'utf8');
  assert.ok(
    chartSrc.includes('// 5b.') && chartSrc.includes('for (let i = 0; i < this.points.length; i++)') && chartSrc.includes('pt.temp >= 35.0 ?'),
    'BbtCurveChart 须单独遍历 this.points 绘制无体温日期的 LH/同房标记'
  );

  // 4. BiometricAuthService 须使用 @kit.CryptoArchitectureKit 的 CSPRNG 生成 challenge
  const bioSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/service/BiometricAuthService.ets'), 'utf8');
  assert.ok(
    bioSrc.includes("import { cryptoFramework } from '@kit.CryptoArchitectureKit';") && bioSrc.includes('generateRandomSync(16)'),
    'BiometricAuthService.createChallenge 须优先使用 cryptoFramework CSPRNG'
  );

  // 5. CycleDatabase.saveFormId 须在 dimension 为空时保留已有尺寸且在 finally 关闭 existingSet
  const dbSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/data/CycleDatabase.ets'), 'utf8');
  assert.ok(
    dbSrc.includes('if (finalDim.length === 0)') && dbSrc.includes('this.safeCloseResultSet(existingSet);'),
    'CycleDatabase.saveFormId 须支持保留已有卡片尺寸并在 finally 中关闭 ResultSet'
  );

  // 6. AppRepository.safeReloadFromStorage 须经由 enqueueMutation 串行化
  const repoSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/data/AppRepository.ets'), 'utf8');
  const reloadIdx = repoSrc.indexOf('async safeReloadFromStorage(');
  assert.ok(
    reloadIdx > 0 && repoSrc.slice(reloadIdx, reloadIdx + 180).includes('this.enqueueMutation<void>('),
    'AppRepository.safeReloadFromStorage 须经由 enqueueMutation<void> 串行化'
  );

  // 7. CycleFormAbility 转正卡片时传空串以保留原尺寸，且两处重载均改用 safeReloadFromStorage
  const formSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/entryformability/CycleFormAbility.ets'), 'utf8');
  assert.ok(formSrc.includes("this.refreshSingleForm(formId, '', true);"), 'onCastToNormalForm 须传空串保留已有 2*4 卡片尺寸');
  assert.equal((formSrc.match(/await repo\.safeReloadFromStorage\(\);/g) || []).length, 2, 'CycleFormAbility 两处重载须使用 safeReloadFromStorage');
});

test('行业对标功能与页面升级：Clue 节律条、Apple 偏移筛查、Bearable 症状阶段聚集、Flo 就诊摘要与安全 CSV 导出', () => {
  const settings = new UserSettings(TrackingMode.CONCEPTION, 28, 5, 14);
  const periods = [
    new PeriodRecord('p1', '2026-09-01', '2026-09-09'), // 9 天（>7 偏长）
    new PeriodRecord('p2', '2026-09-20', '2026-09-24'), // 间隔 19 天（<21 偏短）
    new PeriodRecord('p3', '2026-10-28', '2026-11-01'), // 间隔 38 天（>35 偏长），波动差 19 天
    new PeriodRecord('p4', '2026-11-25', '2026-11-29')
  ];
  const shortLutealLogs = [
    // 11-25 周期内的 BBT 升温日 12-08 -> 若下一经期为 12-16（8 天后）则触发黄体期偏短提示
    new DailyLog('2026-11-26', 3, 2, ['cramps'], 'tired', IntimacyType.NONE, 0, LhTestResult.NONE, MucusType.NONE, '=SUM(A1), "quoted"'),
    new DailyLog('2026-11-27', 2, 1, ['cramps']),
    new DailyLog('2026-12-10', 1, 0, [], '', IntimacyType.NONE, 0, LhTestResult.NONE, MucusType.NONE, '', 0, 0, false, 0, BloodColor.LIGHT_PINK)
  ];

  // 1. Clue 周期节律条（4 阶段权重大于 0 且总和等于周期长度）+ 备孕时机建议
  const sum = CycleEngine.computeTodaySummary(periods, shortLutealLogs, settings, '2026-12-09');
  assert.equal(sum.phaseSegments.length, 4);
  const weightSum = sum.phaseSegments.reduce((acc, s) => acc + s.weight, 0);
  assert.equal(weightSum, sum.cycleLength, '节律条各阶段权重之和须等于周期长度');
  assert.ok(sum.phaseSegments.some(s => s.isCurrent), '必须恰有当前高亮阶段');
  assert.ok(sum.fertilityAdvice.length > 0, '备孕模式须提供精准时机指引');

  // 非备孕模式不应展示备孕建议文案
  const periodSum = CycleEngine.computeTodaySummary(periods, shortLutealLogs, new UserSettings(TrackingMode.PERIOD, 28, 5, 14), '2026-12-09');
  assert.equal(periodSum.fertilityAdvice, '');

  // 好孕模式展示孕早/中/晚 3 阶段且关闭节律偏移告警
  const pregSettings = new UserSettings(TrackingMode.PREGNANCY, 28, 5, 14);
  pregSettings.pregnancyLmpDate = '2026-10-10';
  const pregSum = CycleEngine.computeTodaySummary(periods, shortLutealLogs, pregSettings, '2026-12-15');
  assert.equal(pregSum.phaseSegments.length, 3);
  assert.equal(pregSum.phaseSegments[0].isCurrent, true);
  assert.equal(CycleEngine.computeStats(periods, shortLutealLogs, pregSettings, '2026-12-15').deviations.length, 0);

  // 2. Apple 节律偏移筛查（经期偏长 / 周期偏短 / 周期偏长 / 波动较大 / 非经期出血 / 黄体期偏短）
  const stats = CycleEngine.computeStats(periods, shortLutealLogs, settings, '2026-12-15');
  const devCodes = new Set(stats.deviations.map(d => d.code));
  assert.ok(devCodes.has('prolonged_period'), '应检出经期偏长');
  assert.ok(devCodes.has('short_cycle'), '应检出周期偏短');
  assert.ok(devCodes.has('long_cycle'), '应检出周期偏长');
  assert.ok(devCodes.has('irregular_range'), '应检出周期波动较大');
  assert.ok(devCodes.has('intermenstrual_spotting'), '应检出非经期出血');
  assert.equal(stats.spottingDaysLast90, 1);
  assert.equal(stats.painDaysLast90, 2);

  // 单独验证基于 BBT 双相升温的黄体期偏短 (<10 天)
  const lutPeriods = [
    new PeriodRecord('lp1', '2026-11-01', '2026-11-05'),
    new PeriodRecord('lp2', '2026-11-22', '2026-11-26')
  ];
  const lutTemps = [36.25, 36.26, 36.24, 36.27, 36.25, 36.26, 36.48, 36.52, 36.58];
  const lutLogs = lutTemps.map((t, idx) => new DailyLog(DateUtil.addDays('2026-11-08', idx), 0, 0, [], '', IntimacyType.NONE, t));
  // 升温日 2026-11-14 -> 距下一次 2026-11-22 仅 8 天 (<10)
  const lutStats = CycleEngine.computeStats(lutPeriods, lutLogs, settings, '2026-11-28');
  assert.ok(lutStats.deviations.some(d => d.code === 'short_luteal'), '实际黄体期仅 8 天时应触发黄体期偏短提示');

  // 3. Bearable 症状与周期阶段聚集分析
  assert.equal(stats.symptomTop[0].code, 'cramps');
  assert.equal(stats.symptomTop[0].dominantPhase, '经期');
  assert.equal(stats.symptomTop[0].phaseRatioPercent, 100);

  // 4. Flo 就诊摘要报告 (TXT) 与防公式注入 CSV 导出
  const report = CycleEngine.buildMedicalSummaryReport(periods, shortLutealLogs, settings, '2026-12-15');
  assert.ok(report.includes('个人周期健康摘要报告'));
  assert.ok(report.includes('非经期出血记录'));
  assert.ok(report.includes('免责声明'));
  assert.ok(report.includes('多见于经期 100%'));

  const pregReport = CycleEngine.buildMedicalSummaryReport(
    [new PeriodRecord('past', '2026-10-10', '2026-10-14'), new PeriodRecord('fut', '2026-12-28', '2027-01-01')],
    [],
    new UserSettings(TrackingMode.PREGNANCY, 28, 5, 14),
    '2026-12-15'
  );
  assert.ok(pregReport.includes('末次经期（LMP）：2026-10-10'), '孕期报告 LMP 回退不得被未来经期污染');

  const csv = CycleEngine.buildCsvExport(periods, shortLutealLogs);
  assert.equal(csv.charCodeAt(0), 0xFEFF, 'CSV 须带 UTF-8 BOM 以兼容 Excel/WPS 中文打开');
  assert.ok(csv.includes('"\'=SUM(A1), ""quoted"""'), 'CSV 须对公式前缀与双引号/逗号安全转义');

  // 5. 月历 cell.painLevel 透传
  const novCells = CycleEngine.buildMonthCalendar(2026, 11, periods, shortLutealLogs, settings, '2026-12-15');
  assert.equal(novCells.find(c => c.date === '2026-11-26').painLevel, 2);

  // 6. 新组件与主框架层级互斥 + 华为热区/对比度/空值守卫
  const timelineSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/CyclePhaseTimeline.ets'), 'utf8');
  assert.ok(timelineSrc.includes('this.toneSoft(seg.toneKey)') && timelineSrc.includes('this.toneDeep(seg.toneKey)'), 'CyclePhaseTimeline 小字芯片须使用高对比 soft 底 + deep 字配色');
  assert.ok(timelineSrc.includes('.height(40)') && timelineSrc.includes('minHeight: 44') && timelineSrc.includes('this.theme.bgCard'), 'CyclePhaseTimeline 须提供 40vp 进度条热区、44vp 阶段芯片与 bgCard 高对比未选中底色');
  assert.equal(timelineSrc.includes('activeSegment()!'), false, 'CyclePhaseTimeline 不得保留非空断言 !');

  const insSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/InsightsTab.ets'), 'utf8');
  assert.ok(insSrc.includes('.fontColor(this.theme.inkSecondary)\n                    }\n                  }\n                  .width(\'100%\')\n                  Text(dev.detail)'), 'InsightsTab 偏移卡片右侧提示文案须使用 inkSecondary 确保 amberSoft 上 >=4.5:1');
  assert.ok(insSrc.includes('.flexShrink(1)\n                      .textOverflow({ overflow: TextOverflow.Ellipsis })'), 'InsightsTab 症状阶段聚集徽章须支持窄屏收缩省略');
  assert.ok(insSrc.includes("Button('就诊报告 ›')\n            .height(40)"), 'InsightsTab 就诊报告按钮须至少 40vp 高');

  const calTabCheckSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/CalendarTab.ets'), 'utf8');
  assert.ok(calTabCheckSrc.includes('.height(40)') && calTabCheckSrc.includes("Text('经期/天')\n                .fontSize(10)\n                .minFontSize(9)"), 'CalendarTab 样式切换条须为 40vp 且月度速览带字号缩放边界');

  const reportSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/DoctorReportSheet.ets'), 'utf8');
  assert.ok(reportSrc.includes('CopyOptions.LocalDevice') && reportSrc.includes('导出 CSV 文件'), 'DoctorReportSheet 须支持正文复制与 TXT/CSV 导出');
  assert.ok(reportSrc.includes('.height(40)') && reportSrc.includes('.accessibilityText(') && reportSrc.includes('.minFontSize(10)') && reportSrc.includes('.minFontSize(11)'), 'DoctorReportSheet 按钮与切换条须配置 40vp 高度、无障碍文案与字号范围');

  const idxSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/Index.ets'), 'utf8');
  assert.ok(idxSrc.includes('pasteboard.MIMETYPE_TEXT_PLAIN') && idxSrc.includes('FileBackupService.exportTextFile('), 'Index 须使用原生零权限 pasteboard 与 DocumentViewPicker 导出');
  assert.equal((idxSrc.match(/if \(content\.trim\(\)\.length === 0\)/g) || []).length, 2, 'Index 复制与导出报告回调须具备空内容守卫');
  assert.equal((idxSrc.match(/this\.showReportSheet = false;/g) || []).length >= 6, true, 'Index 锁屏/返回/切抽屉/切 PIN 均须关闭 showReportSheet 确保层级互斥');

  const privSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/PrivacyStatementSheet.ets'), 'utf8');
  assert.ok(privSrc.includes('TXT 就诊摘要报告') && privSrc.includes('CSV 明细表格'), 'PrivacyStatementSheet 须同步披露 TXT/CSV 导出说明');
});

test('五轮全量逐文件深查回归：非经期出血保真、CSPRNG 盐值、导入锁隔离、窗口销毁防泄漏、症状去重、BBT 上限与全 10 套主题周卡对比度', () => {
  // 1. BackupCodec 症状去重、限长与负时间戳清洗
  const dupJson = '{"schemaVersion":1,"appName":"PureMoon","exportedAt":"2026-12-15","periods":[],"dailyLogs":[{"date":"2026-12-10","symptoms":["cramps","cramps"," cramps ",""],"updatedAt":-5}]}';
  const dupDecoded = BackupCodec.decode(dupJson, new UserSettings());
  assert.equal(dupDecoded.ok, true);
  assert.deepEqual(dupDecoded.payload.dailyLogs[0].symptoms, ['cramps']);
  assert.ok(dupDecoded.payload.dailyLogs[0].updatedAt > 0, '负时间戳须修正为有效正值');

  // 2. CycleEngine.buildSymptomTop 单日重复症状去重 + buildMonthCalendar/collectCycleBbtPoints 拒绝 > 40.0℃ 异常体温
  const periods = [new PeriodRecord('p1', '2026-12-01', '2026-12-05')];
  const weirdLogs = [
    new DailyLog('2026-12-02', 2, 1, ['cramps', 'cramps'], '', IntimacyType.NONE, 45.0)
  ];
  const stats = CycleEngine.computeStats(periods, weirdLogs, new UserSettings(), '2026-12-15');
  assert.equal(stats.symptomTop[0].count, 1, '单日重复体感码只计 1 次');
  assert.equal(stats.bbtPoints.length, 0, '>40℃ 异常体温不得进入 BBT 曲线');
  const decCells = CycleEngine.buildMonthCalendar(2026, 12, periods, weirdLogs, new UserSettings(), '2026-12-15');
  assert.equal(decCells.find(c => c.date === '2026-12-02').hasBbt, false, '>40℃ 异常体温不得点亮日历体温微点');

  // 3. 未来经期记录不应污染 buildMonthCalendar 周期长度估算
  const basePeriods = [
    new PeriodRecord('p1', '2026-11-01', '2026-11-05'),
    new PeriodRecord('p2', '2026-12-01', '2026-12-05')
  ];
  const withFuture = [...basePeriods, new PeriodRecord('pf', '2027-02-01', '2027-02-05')];
  const calBase = CycleEngine.buildMonthCalendar(2027, 1, basePeriods, [], new UserSettings(), '2026-12-15');
  const calFuture = CycleEngine.buildMonthCalendar(2027, 1, withFuture, [], new UserSettings(), '2026-12-15');
  assert.deepEqual(
    calFuture.filter(c => c.inCurrentMonth && c.isPredictedPeriod).map(c => c.date),
    calBase.filter(c => c.inCurrentMonth && c.isPredictedPeriod).map(c => c.date),
    '未来误标经期不得改变 buildMonthCalendar 的周期长度预测'
  );
  const calSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/domain/CycleEngine.ets'), 'utf8');
  assert.ok(calSrc.includes('const occurred: PeriodRecord[] = CycleEngine.filterOccurredPeriods(normalized, today);\n    const cycleLen: number = CycleEngine.computeWeightedCycleLength(occurred, settings.defaultCycleLength);'), 'buildMonthCalendar 须基于已发生经期计算 cycleLen');

  // 4. 关键代码守卫（非经期出血保真、CSPRNG 盐值、导入锁隔离、窗口销毁保护、readDouble 有限值、隐私披露、热区与互斥）
  const sheetSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/DailyRecordSheet.ets'), 'utf8');
  assert.ok(sheetSrc.includes('const clearedByToggleOff: boolean = this.initialIsPeriod && !this.isPeriodDay;'), 'DailyRecordSheet 保存其他字段时不得误清非经期出血观察数据');
  assert.ok(sheetSrc.includes('已保留当日非经期出血/血色观察记录'), 'DailyRecordSheet 须明确展示并允许清除非经期出血数据');

  const repoSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/data/AppRepository.ets'), 'utf8');
  assert.ok(repoSrc.includes('generateSecurePinSalt()') && repoSrc.includes("import { cryptoFramework } from '@kit.CryptoArchitectureKit';"), 'AppRepository 须使用 cryptoFramework CSPRNG 生成 PIN 盐值');
  assert.ok(repoSrc.includes('restoredSettings.pinHash = this.settings.pinHash;'), 'importBackup 须在串行队列内重新锁定最新本机隐私锁凭据');

  const abilitySrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/entryability/EntryAbility.ets'), 'utf8');
  assert.ok(abilitySrc.includes('private isWindowDestroyed: boolean = false;') && abilitySrc.includes('if (this.isWindowDestroyed || this.mainWindow !== win)'), 'EntryAbility 须防范窗口销毁后异步回调继续注册监听');
  assert.ok(abilitySrc.includes('!Array.isArray(parsed)'), 'EntryAbility.handleIncomingWant 须拒绝数组/null JSON 路由参数');

  const dbSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/data/CycleDatabase.ets'), 'utf8');
  assert.ok(dbSrc.includes('return Number.isFinite(val) ? val : fallback;'), 'CycleDatabase.readDouble 须拒绝 NaN/Infinity');

  const formSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/entryformability/CycleFormAbility.ets'), 'utf8');
  assert.equal((formSrc.match(/this\.refreshSingleForm\(formId, '', (true|false)\);/g) || []).length, 3, 'CycleFormAbility 转正与刷新回调应统一传空尺寸串');

  const bbtSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/BbtCurveChart.ets'), 'utf8');
  assert.ok(bbtSrc.includes('this.points[i].temp >= 35.0 && this.points[i].temp <= 40.0'), 'BbtCurveChart 须过滤 >40℃ 异常体温');

  const ringSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/CycleRingCard.ets'), 'utf8');
  assert.ok(ringSrc.includes('Math.min(cycleLen - 1, this.summary.ovulationCycleDay)') && ringSrc.includes('.minFontSize(12)'), 'CycleRingCard 须对齐周期上限并配置按钮字号缩放');

  const idxSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/Index.ets'), 'utf8');
  assert.equal((idxSrc.match(/this\.pinOverlayVisible = false;/g) || []).length >= 7, true, 'Index 三个抽屉入口与锁屏/返回/取消路径均须收起 pinOverlayVisible');

  const calViewSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/MonthCalendarView.ets'), 'utf8');
  assert.equal(calViewSrc.includes('#33FFFFFF'), false, 'WEEK_CARD 经期胶囊不得使用低对比半透明白底 #33FFFFFF');
  assert.ok(calViewSrc.includes('cell.isRecordedPeriod ? this.theme.inkOnAccent : this.theme.inkPrimary'), 'WEEK_CARD 副文案在非经期浅色底须使用 inkPrimary 确保全 10 套主题 >=4.5:1');
  assert.ok(calViewSrc.includes('minHeight: 40'), 'MonthCalendarView 回今天按钮须至少 40vp 高');

  const privSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/PrivacyStatementSheet.ets'), 'utf8');
  assert.ok(privSrc.includes('仅写入系统剪贴板') && privSrc.includes('.height(40)'), 'PrivacyStatementSheet 须完整披露剪贴板/快照脱敏并提升关闭按钮热区至 40vp');
});

test('好评软件对标零冗余升级：离线农历（GB/T 33661-2017）、未来 3 次预测与波动区间、历史经期直编与补记抽屉层级守卫', () => {
  // 1. GB/T 33661-2017 农历基准日校验（含 2025 闰六月、2025-2029 无大年三十、2030 恢复腊月三十）
  assert.equal(LunarUtil.formatShort('invalid'), '');
  assert.equal(LunarUtil.formatShort('1970-02-05'), '');
  assert.equal(LunarUtil.formatShort('1970-02-06'), '正月初一');
  assert.equal(LunarUtil.formatShort('2024-02-10'), '正月初一');
  assert.equal(LunarUtil.formatShort('2025-01-29'), '正月初一');
  assert.equal(LunarUtil.formatShort('2025-07-25'), '闰六月初一');
  assert.equal(LunarUtil.formatShort('2026-02-17'), '正月初一');
  assert.equal(LunarUtil.formatShort('2026-12-24'), '冬月十六');
  assert.equal(LunarUtil.formatShort('2026-12-28'), '冬月二十');
  assert.equal(LunarUtil.formatShort('2027-01-15'), '腊月初八');
  assert.equal(LunarUtil.formatShort('2027-02-05'), '腊月廿九');
  assert.equal(LunarUtil.formatShort('2027-02-06'), '正月初一');
  assert.equal(LunarUtil.formatShort('2028-01-26'), '正月初一');
  assert.equal(LunarUtil.formatShort('2029-02-12'), '腊月廿九');
  assert.equal(LunarUtil.formatShort('2029-02-13'), '正月初一');
  assert.equal(LunarUtil.formatShort('2030-02-02'), '腊月三十');
  assert.equal(LunarUtil.formatShort('2030-02-03'), '正月初一');
  assert.equal(LunarUtil.formatShort('2031-01-23'), '正月初一');
  assert.equal(LunarUtil.formatShort('2034-02-19'), '正月初一');
  assert.equal(LunarUtil.formatShort('2038-02-04'), '正月初一');
  assert.equal(LunarUtil.formatShort('2051-02-12'), '');

  // 2. 预测波动区间（±X 天）：不足 2 个间隔返回 0；正常波动向上取整；极端波动限幅 7 天；忽略未来记录
  const oneGap = [
    new PeriodRecord('p1', '2026-11-01', '2026-11-05'),
    new PeriodRecord('p2', '2026-11-29', '2026-12-03')
  ];
  assert.equal(CycleEngine.computePredictionSpreadDays(oneGap, '2026-12-28'), 0);

  const regularPeriods = [
    new PeriodRecord('p1', '2026-09-01', '2026-09-05'),
    new PeriodRecord('p2', '2026-09-29', '2026-10-03'), // 28
    new PeriodRecord('p3', '2026-10-30', '2026-11-03'), // 31
    new PeriodRecord('p4', '2026-11-26', '2026-11-30'), // 27
    new PeriodRecord('pf', '2027-02-01', '2027-02-05')  // 未来日期不得干扰
  ];
  assert.equal(CycleEngine.computePredictionSpreadDays(regularPeriods, '2026-12-28'), 2);
  const summary = CycleEngine.computeTodaySummary(regularPeriods, [], new UserSettings(), '2026-12-28');
  assert.equal(summary.predictionSpreadDays, 2);

  const widePeriods = [
    new PeriodRecord('w1', '2026-08-01', '2026-08-05'),
    new PeriodRecord('w2', '2026-08-22', '2026-08-26'), // 21
    new PeriodRecord('w3', '2026-10-05', '2026-10-09')  // 44
  ];
  assert.equal(CycleEngine.computePredictionSpreadDays(widePeriods, '2026-12-28'), 7);

  // 3. 未来日程纯离线剪贴板文本（含隐私脱敏校验）
  const preds = CycleEngine.generatePredictions(regularPeriods, [], new UserSettings(), '2026-12-28', 3).slice(1);
  assert.equal(preds.length, 3);
  const plainSched = CycleEngine.buildUpcomingScheduleText(preds, 2, false);
  const maskedSched = CycleEngine.buildUpcomingScheduleText(preds, 2, true);
  assert.ok(plainSched.includes('预计经期') && plainSched.includes('易孕窗') && plainSched.includes('±2 天'));
  assert.ok(maskedSched.includes('暖休窗口') && !maskedSched.includes('经期') && !maskedSched.includes('易孕'));
  assert.equal(CycleEngine.buildUpcomingScheduleText([], 0, false), '');

  // 4. 界面、分层与模态互斥静态审计
  const editSheetSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/PeriodEditSheet.ets'), 'utf8');
  assert.ok(editSheetSrc.includes('开始日期（大姨妈来了）') && editSheetSrc.includes('结束日期（大姨妈走了）'));
  assert.ok(editSheetSrc.includes('DURATION_PRESETS') && editSheetSrc.includes('.height(40)') && editSheetSrc.includes('.accessibilityText('));

  const indexSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/Index.ets'), 'utf8');
  assert.equal((indexSrc.match(/this\.showPeriodEditSheet = false;/g) || []).length >= 9, true, '所有互斥浮层/锁屏/返回/保存路径须关闭 showPeriodEditSheet');
  assert.ok(!indexSrc.includes('InsightsTab({') || indexSrc.includes('Column() {\n              InsightsTab({'), 'PeriodEditSheet bindSheet 须挂载在内置 Column 容器上而非自定义 struct');
  assert.ok(indexSrc.includes('handleCopyUpcomingSchedule') && indexSrc.includes('upsertPeriodRange'));

  const calTabSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/CalendarTab.ets'), 'utf8');
  assert.ok(calTabSrc.includes('未来预测') && calTabSrc.includes('复制日程') && calTabSrc.includes('LunarUtil.formatShort(this.selectedDate)'));
  assert.ok(calTabSrc.includes('minHeight: 44') && calTabSrc.includes('minHeight: 40'));

  const todaySrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/TodayTab.ets'), 'utf8');
  assert.ok(todaySrc.includes('LunarUtil.formatShort(this.summary.today)') && todaySrc.includes('this.summary.predictionSpreadDays > 0'));

  const insightsSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/InsightsTab.ets'), 'utf8');
  assert.ok(insightsSrc.includes('+ 补记') && insightsSrc.includes("Text('编辑')") && insightsSrc.includes("Text('删除')") && insightsSrc.includes('minHeight: 40'));

  const repoSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/data/AppRepository.ets'), 'utf8');
  assert.ok(repoSrc.includes('async upsertPeriodRange(') && repoSrc.includes('CycleEngine.normalizePeriods(nextInput)'));

  const privSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/PrivacyStatementSheet.ets'), 'utf8');
  assert.ok(privSrc.includes('复制就诊摘要与未来日程仅写入系统剪贴板'));
});

test('丝滑无卡顿性能与动效回归：防抖合并快照/卡片同步、生命周期冲刷、Tab 脏标记与 ArkUI 原生过渡配置', () => {
  const repoSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/data/AppRepository.ets'), 'utf8');
  assert.ok(repoSrc.includes('scheduleSafetySnapshot()') && repoSrc.includes('scheduleWidgetSync('), '高频记录路径须使用防抖合并异步队列而非同步阻塞主线程');
  assert.ok(repoSrc.includes('flushPendingWork()') && repoSrc.includes('cancelPendingTimers()'), 'AppRepository 须提供冲刷与取消定时器能力');
  assert.ok(repoSrc.includes('getPeriodCount()') && repoSrc.includes('getDailyLogCount()'), 'AppRepository 须提供 O(1) 计数方法避免为读取数量克隆数组');
  assert.ok((repoSrc.match(/this\.cancelPendingTimers\(\);/g) || []).length >= 2, 'importBackup 与 clearAllData 均须先取消挂起防抖定时器');

  const abilitySrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/entryability/EntryAbility.ets'), 'utf8');
  assert.equal((abilitySrc.match(/repo\.flushPendingWork\(\);/g) || []).length >= 2, true, 'EntryAbility.onBackground 与 onDestroy 均须冲刷挂起快照/卡片同步');

  const indexSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/Index.ets'), 'utf8');
  assert.ok(indexSrc.includes('dirtyCalendar') && indexSrc.includes('dirtyStats'), 'Index 须维护跨 Tab 脏标记延迟刷新');
  assert.ok(indexSrc.includes('flushDirtyForTab(index)'), 'Tabs.onChange 须调用 flushDirtyForTab 避免切页动画期间全量重算');
  assert.ok(indexSrc.includes('.barMode(BarMode.Fixed)') && indexSrc.includes('.animationDuration(240)') && indexSrc.includes('.animationMode(AnimationMode.CONTENT_FIRST)'), 'Tabs 须配置 API 12 原生丝滑切页参数');
  assert.ok(indexSrc.includes('refreshAfterTodayLogChange('), '今日快捷动作须局部刷新避免全量重算');
  const styleFnIdx = indexSrc.indexOf('private async handleChangeCalendarStyle');
  const styleFnEnd = indexSrc.indexOf('private jumpCalendarToToday', styleFnIdx);
  assert.equal(indexSrc.slice(styleFnIdx, styleFnEnd).includes('this.refreshViewState()'), false, '切换日历展示样式不应触发全量 4 Tab 重算');

  const ringSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/CycleRingCard.ets'), 'utf8');
  assert.ok(ringSrc.includes('lastDrawKey') && ringSrc.includes('buildDrawKey()'), 'CycleRingCard 须缓存绘制键跳过重复 Canvas 重绘');

  const calTabSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/CalendarTab.ets'), 'utf8');
  assert.ok(calTabSrc.includes('private selectedDateSubtitle(): string'), 'CalendarTab 须复用 selectedDateSubtitle 减少冗余计算');

  // 仅常驻静态节点保留 .animation({；key 随选中态变化的 ForEach 节点严禁挂载无效属性动画
  for (const rel of [
    'entry/src/main/ets/pages/Index.ets',
    'entry/src/main/ets/pages/TodayTab.ets',
    'entry/src/main/ets/components/DoctorReportSheet.ets',
    'entry/src/main/ets/components/CycleRingCard.ets'
  ]) {
    const src = fs.readFileSync(path.join(ROOT, rel), 'utf8');
    assert.ok(src.includes('.animation({'), `${rel} 常驻静态节点须配置平滑交互动画`);
  }
  for (const rel of [
    'entry/src/main/ets/pages/CalendarTab.ets',
    'entry/src/main/ets/pages/SettingsTab.ets',
    'entry/src/main/ets/components/CyclePhaseTimeline.ets',
    'entry/src/main/ets/components/PeriodEditSheet.ets'
  ]) {
    const src = fs.readFileSync(path.join(ROOT, rel), 'utf8');
    assert.equal(src.includes('.animation({'), false, `${rel} key 变化 ForEach 子节点不得挂载无效 .animation({`);
  }
});

test('华为官方开发手册全量合规回归：bindSheet/Tabs/挖孔安全区/exported/userAuth/迁移版本隔离/最小字号与热区', () => {
  const indexSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/Index.ets'), 'utf8');
  assert.equal((indexSrc.match(/preferType:\s*SheetType\.BOTTOM/g) || []).length, 4, '全部 4 个 bindSheet 须显式声明 preferType: SheetType.BOTTOM 防止平板/折叠屏退化为无蒙层 POPUP');
  assert.equal((indexSrc.match(/showClose:\s*false/g) || []).length, 4, '全部 4 个 bindSheet 须显式声明 showClose: false 防止系统关闭按钮与自定义右上角操作重叠');
  assert.ok(indexSrc.includes('index: $$this.currentTab'), 'Tabs 须使用官方推荐的双向绑定 index: $$this.currentTab');
  assert.ok(indexSrc.includes('leftSafeAreaWidth') && indexSrc.includes('rightSafeAreaWidth'), 'Index 须适配横向挖孔区 left/right safe area');
  assert.ok(indexSrc.includes('.height(this.bottomSafeAreaHeight)\n            .backgroundColor(this.theme.bgCard)'), '底部安全区填充条须与 TabBar 同色 bgCard');
  assert.ok((indexSrc.match(/\.opacity\(this\.currentTab === item\.index/g) || []).length === 2, 'TabBarItem 图标与文案均须在 .animation 之前声明可动画属性 .opacity');

  const abilitySrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/entryability/EntryAbility.ets'), 'utf8');
  assert.ok(abilitySrc.includes('window.AvoidAreaType.TYPE_CUTOUT') && abilitySrc.includes('const uiCtx: UIContext = win.getUIContext();'), 'EntryAbility 须使用 UIContext.px2vp 并监听 TYPE_CUTOUT 挖孔避让区');
  assert.ok(abilitySrc.includes("AppStorage.setOrCreate('leftSafeAreaWidth'") && abilitySrc.includes("AppStorage.setOrCreate('rightSafeAreaWidth'"), 'EntryAbility 须同步左右横向安全区宽度');

  const lockSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/PrivacyLockOverlay.ets'), 'utf8');
  assert.ok(lockSrc.includes('leftSafeAreaWidth') && lockSrc.includes('rightSafeAreaWidth') && lockSrc.includes('minWidth: 48, minHeight: 40'), 'PrivacyLockOverlay 须适配挖孔避让区并保证取消热区 >=40vp');

  const modJson = JSON.parse(fs.readFileSync(path.join(ROOT, 'entry/src/main/module.json5'), 'utf8'));
  assert.equal(modJson.module.installationFree, false, '非元服务主包须声明 installationFree: false');
  assert.equal((modJson.module.requestPermissions || []).some(p => p.name.includes('INTERNET')), false, '纯净离线应用严禁声明 INTERNET 权限');
  for (const ext of modJson.module.extensionAbilities || []) {
    assert.equal(ext.exported, false, `ExtensionAbility ${ext.name} 须显式声明 exported: false 遵循最小暴露原则`);
  }

  const formCfg = JSON.parse(fs.readFileSync(path.join(ROOT, 'entry/src/main/resources/base/profile/form_config.json'), 'utf8'));
  for (const form of formCfg.forms || []) {
    assert.equal(form.updateDuration, 0, '启用 scheduledUpdateTime 须同时设置 updateDuration: 0');
    assert.equal(form.scheduledUpdateTime, '00:05');
    assert.equal(form.uiSyntax, 'arkts');
    assert.equal(form.colorMode, 'auto');
  }

  const backupCfg = JSON.parse(fs.readFileSync(path.join(ROOT, 'entry/src/main/resources/base/profile/backup_config.json'), 'utf8'));
  assert.equal(backupCfg.fullBackupOnly, true);
  for (const p of backupCfg.includes || []) {
    assert.equal(p.startsWith('/'), false, `backup_config.json include 路径 ${p} 须为无前导斜杠相对路径`);
  }

  const bioSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/service/BiometricAuthService.ets'), 'utf8');
  assert.ok(bioSrc.includes('resolveAvailableAuthTypes()') && bioSrc.includes('if (authTypes.length === 0)'), 'BiometricAuthService 须按设备实际录入能力动态过滤 authType');

  const dbSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/data/CycleDatabase.ets'), 'utf8');
  const verIdx = dbSrc.indexOf('db.version = step.toVersion;');
  assert.ok(verIdx > dbSrc.indexOf('inTransaction = false;') && dbSrc.slice(verIdx - 40, verIdx + 80).includes('catch (verErr)'), 'db.version 写入须位于 commit 之后的独立 try/catch 内避免误报回滚');

  // 扫描全部 ArkTS 源码：最小字号不得低于 9fp（高于华为 8fp 底线）；无未受控 <40vp 交互高度
  const walkEts = (dir) => {
    const out = [];
    for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
      const full = path.join(dir, entry.name);
      if (entry.isDirectory()) {
        out.push(...walkEts(full));
      } else if (entry.name.endsWith('.ets')) {
        out.push(full);
      }
    }
    return out;
  };
  for (const file of walkEts(path.join(ROOT, 'entry/src/main/ets'))) {
    const txt = fs.readFileSync(file, 'utf8');
    const rel = path.relative(ROOT, file);
    assert.equal(/\.(?:fontSize|minFontSize)\([0-8]\)/.test(txt), false, `${rel} 不得包含 <=8fp 过小字号`);
    assert.equal(/minHeight:\s*(?:2[0-9]|3[0-9])\b/.test(txt), false, `${rel} 不得包含 <40vp minHeight 交互热区`);
  }
});

test('多手机屏幕尺寸自适应回归：280-460vp 动态圆环、自适应日历网格、图表防撞字、窄屏换行与键盘弹性缩放', () => {
  const ringSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/CycleRingCard.ets'), 'utf8');
  assert.ok(ringSrc.includes('@State ringSize: number = 224;') && ringSrc.includes('.onAreaChange('), 'CycleRingCard 须随容器宽动态缩放 ringSize');
  assert.ok(ringSrc.includes('Math.round(this.ringSize * 0.76)') && ringSrc.includes('const scale: number = size / 224;'), 'CycleRingCard 内文案宽度与弧线圆点须随 ringSize 等比缩放');
  assert.ok(ringSrc.includes('`${this.ringSize}|') && ringSrc.includes('.minFontSize(9)'), 'CycleRingCard 绘制缓存键须含 ringSize 且内文案具备 minFontSize/Ellipsis');

  const calViewSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/MonthCalendarView.ets'), 'utf8');
  assert.ok(calViewSrc.includes('@State calendarWidth: number = 328;') && calViewSrc.includes('classicCircleSize()'), 'MonthCalendarView 须监听容器宽自适应经典圆圈直径');
  assert.ok(calViewSrc.includes('cardGridGap()') && calViewSrc.includes('cardGridHeight()') && calViewSrc.includes('classicGridHeight()'), 'MonthCalendarView 须动态计算网格间距与高度避免窄屏贴边');
  assert.ok(calViewSrc.includes('this.classicCircleSize() - 11') && calViewSrc.includes('.constraintSize({ minHeight: 118 })') && calViewSrc.includes('.constraintSize({ minHeight: 13 })'), '排卵星标须锚定动态圆圈且周卡/微标签使用 minHeight');

  const bbtSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/BbtCurveChart.ets'), 'utf8');
  assert.ok(bbtSrc.includes('w < 260 ? (maxDay <= 15 ? 4 : 6)') && bbtSrc.includes('.flexShrink(1)'), 'BbtCurveChart 窄屏须放宽 X 轴刻度步长并允许徽章收缩省略');

  const trendSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/CycleTrendChart.ets'), 'utf8');
  assert.ok(trendSrc.includes('const isNarrow: boolean = w < 260;') && trendSrc.includes("isNarrow ? '9vp sans-serif' : '10vp sans-serif'"), 'CycleTrendChart 窄屏须收窄左右留白与字号防 7 柱标签相撞');

  const calTabSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/CalendarTab.ets'), 'utf8');
  assert.ok(calTabSrc.includes('Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center })'), 'CalendarTab 选中日期副文案与受孕率在窄屏须自动换行');

  const insSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/InsightsTab.ets'), 'utf8');
  assert.ok(insSrc.includes('Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center })'), 'InsightsTab 历史经期标签在窄屏须自动换行');

  const setSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/SettingsTab.ets'), 'utf8');
  assert.ok(setSrc.includes('constraintSize({ minWidth: 50, maxWidth: 64 })'), 'SettingsTab ParamStepperRow 数值宽须改用弹性区间给左侧标题留出空间');

  const lockSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/PrivacyLockOverlay.ets'), 'utf8');
  assert.ok(lockSrc.includes('@State keySize: number = 66;') && lockSrc.includes('this.keyGap()'), 'PrivacyLockOverlay 数字键盘须在极窄分屏自动缩小直径与间距');
});

test('深度审查回归：PeriodEditSheet @Watch 同步、pendingTab 层级收起、锁屏弹窗防御、PIN 异步失败重试与窄屏省略保护', () => {
  const periodEditSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/PeriodEditSheet.ets'), 'utf8');
  assert.equal((periodEditSrc.match(/@Prop @Watch\('syncFromProps'\)/g) || []).length, 4, 'PeriodEditSheet 4 个入参 Prop 须绑定 @Watch(syncFromProps) 避免抽屉复用显示陈旧区间');
  assert.ok(periodEditSrc.includes('aboutToAppear(): void {\n    this.syncFromProps();\n  }'), 'PeriodEditSheet.aboutToAppear 须复用 syncFromProps');

  const indexSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/Index.ets'), 'utf8');
  const pendingStart = indexSrc.indexOf('private applyPendingTab(): void');
  const pendingEnd = indexSrc.indexOf('}\n', pendingStart);
  const pendingBlock = indexSrc.slice(pendingStart, pendingEnd + 2);
  for (const field of ['this.showRecordSheet = false;', 'this.showPrivacySheet = false;', 'this.showReportSheet = false;', 'this.showPeriodEditSheet = false;', 'this.pinOverlayVisible = false;', 'this.flushDirtyForTab(target);']) {
    assert.ok(pendingBlock.includes(field), `Index.applyPendingTab 须包含: ${field}`);
  }
  for (const fnName of ['openSheetForDate', 'openPrivacyStatement', 'openDoctorReport', 'openPeriodEditor']) {
    const fnIdx = indexSrc.indexOf(`private ${fnName}(`);
    assert.ok(fnIdx > -1, `Index.ets 缺少 ${fnName}`);
    const fnHead = indexSrc.slice(fnIdx, fnIdx + 140);
    assert.ok(fnHead.includes('if (this.appLocked) {\n      return;\n    }'), `Index.${fnName} 顶部须防御 appLocked 状态`);
  }

  const lockSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/PrivacyLockOverlay.ets'), 'utf8');
  assert.ok(lockSrc.includes('this.inputPin = \'\';\n          this.onPinConfigured(code);'), 'PrivacyLockOverlay 设置 PIN 确认回调前须清空 inputPin 防异步失败卡死');
  assert.ok(lockSrc.includes('this.inputPin = \'\';\n          this.onDisableConfirmed();'), 'PrivacyLockOverlay 关闭 PIN 确认回调前须清空 inputPin 防异步失败卡死');

  const setSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/SettingsTab.ets'), 'utf8');
  const backupLineIdx = setSrc.indexOf("Text('已接入鸿蒙原生 BackupExtensionAbility')");
  assert.ok(backupLineIdx > -1);
  assert.ok(setSrc.slice(backupLineIdx, backupLineIdx + 260).includes('.layoutWeight(1)'), 'SettingsTab BackupExtensionAbility 标题须配置 layoutWeight(1) 防窄屏溢出');
  assert.ok(setSrc.slice(backupLineIdx, backupLineIdx + 360).includes('.alignItems(VerticalAlign.Top)'), 'SettingsTab BackupExtensionAbility 行须顶对齐以兼容多行换行');
  const bannerIdx = setSrc.indexOf("Text('纯离线隐私守护')");
  const bannerSlice = setSrc.slice(bannerIdx, setSrc.indexOf("Text('零网络权限')", bannerIdx));
  assert.ok(bannerSlice.includes('.flexShrink(1)') && bannerSlice.includes('TextOverflow.Ellipsis'), 'SettingsTab 纯离线隐私守护标题须支持窄屏收缩省略');
  const previewIdx = setSrc.indexOf("Text('鸿蒙桌面服务卡片预览')");
  const previewSlice = setSrc.slice(previewIdx, setSrc.indexOf('this.settings.widgetPrivacyMask', previewIdx));
  assert.ok(previewSlice.includes('.layoutWeight(1)') && previewSlice.includes('TextOverflow.Ellipsis'), 'SettingsTab 服务卡片预览标题须支持窄屏省略');
  const backupTitleIdx = setSrc.indexOf("Text('备份与换机迁移')");
  const backupTitleSlice = setSrc.slice(backupTitleIdx, setSrc.indexOf('.layoutWeight(1)', backupTitleIdx));
  assert.ok(backupTitleSlice.includes('.minFontSize(12)'), 'SettingsTab 备份与换机迁移标题须配置 minFontSize(12)');

  const phaseSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/CyclePhaseTimeline.ets'), 'utf8');
  const phaseLabelIdx = phaseSrc.indexOf('seg.isCurrent ? `● ${seg.label}` : seg.label');
  const phaseSlice = phaseSrc.slice(phaseLabelIdx, phaseSrc.indexOf('Text(seg.rangeText)', phaseLabelIdx));
  assert.ok(phaseSlice.includes('.textOverflow({ overflow: TextOverflow.Ellipsis })'), 'CyclePhaseTimeline 阶段标签须配置 Ellipsis');

  const todaySrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/TodayTab.ets'), 'utf8');
  const waterIdx = todaySrc.indexOf("Text('每日健康打卡')");
  const waterSlice = todaySrc.slice(waterIdx, todaySrc.indexOf('.layoutWeight(1)', waterIdx));
  assert.equal((waterSlice.match(/TextOverflow\.Ellipsis/g) || []).length, 2, 'TodayTab 每日健康打卡与今日饮水文案均须配置 Ellipsis');
});

test('华为官方开发与上架要求专项回归：follow_desktop 旋转、无障碍朗读/Canvas语义、系统色调同步、导出落盘与隐私声明版本一致', () => {
  const appCfg = readJson('AppScope/app.json5');
  const modJson = JSON.parse(fs.readFileSync(path.join(ROOT, 'entry/src/main/module.json5'), 'utf8'));
  const entryAbility = (modJson.module.abilities || []).find(a => a.name === 'EntryAbility');
  assert.ok(entryAbility, 'module.json5 须声明 EntryAbility');
  assert.equal(entryAbility.orientation, 'follow_desktop', '支持 phone+tablet 的应用须显式配置 orientation: follow_desktop 防折叠屏/平板冷热启动闪烁');

  const privSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/PrivacyStatementSheet.ets'), 'utf8');
  assert.ok(privSrc.includes(`PureMoon v${appCfg.app.versionName}`), 'PrivacyStatementSheet 版本号须与 AppScope/app.json5 versionName 同步');

  const indexSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/Index.ets'), 'utf8');
  const tabFnIdx = indexSrc.indexOf('private TabBarItem(');
  const tabFnSlice = indexSrc.slice(tabFnIdx, indexSrc.indexOf('build() {', tabFnIdx));
  assert.ok(
    tabFnSlice.includes(".accessibilityLevel('no')") &&
    tabFnSlice.includes('.accessibilityGroup(true)') &&
    tabFnSlice.includes('.accessibilityText(item.label)') &&
    tabFnSlice.includes('.accessibilitySelected(this.currentTab === item.index)'),
    'TabBarItem 须屏蔽纯装饰符号并向屏幕朗读暴露标签与选中态'
  );
  for (const label of ['confirmClearAllData(', 'confirmDeletePeriod(', 'onRequestEnablePin: () => {', 'onRequestDisablePin: () => {']) {
    const idx = indexSrc.indexOf(label);
    assert.ok(idx > -1 && indexSrc.slice(idx, idx + 120).includes('if (this.appLocked)'), `Index.${label} 须防御 appLocked 状态`);
  }

  const cardSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/widget/pages/CycleWidgetCard.ets'), 'utf8');
  assert.ok(cardSrc.includes(".accessibilityLevel('no')"), 'CycleWidgetCard 装饰月牙符号须配置 accessibilityLevel(no)');

  const ringSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/CycleRingCard.ets'), 'utf8');
  assert.ok(ringSrc.includes(".accessibilityLevel('no')"), 'CycleRingCard 装饰圆环 Canvas 须配置 accessibilityLevel(no)');

  const bbtSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/BbtCurveChart.ets'), 'utf8');
  assert.ok(bbtSrc.includes('chartAccessibilitySummary()') && bbtSrc.includes('.accessibilityText(this.chartAccessibilitySummary())'), 'BbtCurveChart Canvas 须提供动态无障碍摘要');

  const trendSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/CycleTrendChart.ets'), 'utf8');
  assert.ok(trendSrc.includes('chartAccessibilitySummary()') && trendSrc.includes('.accessibilityText(this.chartAccessibilitySummary())'), 'CycleTrendChart Canvas 须提供动态无障碍摘要');

  const themeSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/service/ThemeRuntimeService.ets'), 'utf8');
  const updIdx = themeSrc.indexOf('static updateSystemColorMode(');
  const updSlice = themeSrc.slice(updIdx, themeSrc.indexOf('static applySettings(', updIdx));
  assert.equal(updSlice.includes('ColorSchemeMode.SYSTEM'), false, 'updateSystemColorMode 应始终同步系统深浅色调以便切回跟随系统时即时生效');

  const backupAbilitySrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/entrybackupability/PureMoonBackupAbility.ets'), 'utf8');
  assert.ok(backupAbilitySrc.includes('this.context.config !== undefined'), 'PureMoonBackupAbility 读取 config.colorMode 前须判空');

  const fileBackupSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/data/FileBackupService.ets'), 'utf8');
  assert.ok(fileBackupSrc.includes('fileIo.fsyncSync(file.fd)'), 'FileBackupService 导出文件写入后须尽力执行 fsyncSync 确保持久化');
});

test('六轮持续审查回归：经期模式隐藏易孕指标不泄露、误触开关不留残余出血、日历缓存与全页无障碍语义', () => {
  // 1. 行为级验证：showFertileInPeriodMode = false 时月历受孕率归零且日程分享文本省略易孕窗
  const periods = [new PeriodRecord('p1', '2026-12-01', '2026-12-05')];
  const hiddenSettings = new UserSettings(TrackingMode.PERIOD, 28, 5, 14);
  hiddenSettings.showFertileInPeriodMode = false;
  const hiddenCells = CycleEngine.buildMonthCalendar(2026, 12, periods, [], hiddenSettings, '2026-12-10');
  assert.equal(hiddenCells.some(c => c.conceptionRate > 0), false, '经期模式关闭易孕期显示后，日历单元格受孕率必须全部为 0');

  const preds = CycleEngine.generatePredictions(periods, [], hiddenSettings, '2026-12-10', 3).slice(1);
  const schedNoFertile = CycleEngine.buildUpcomingScheduleText(preds, 2, false, false);
  assert.ok(schedNoFertile.includes('预计经期') && !schedNoFertile.includes('易孕窗'), '关闭易孕期显示后复制日程不应包含易孕窗');
  assert.ok(CycleEngine.buildUpcomingScheduleText(preds, 2, false, true).includes('易孕窗'), '开启易孕期显示后复制日程应包含易孕窗');

  // 2. 源码级防线：DailyRecordSheet autoFilledFlow、CalendarTab 缓存与 showFertile、全页无障碍与窄屏标题
  const sheetSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/DailyRecordSheet.ets'), 'utf8');
  assert.ok(sheetSrc.includes('private autoFilledFlow: boolean = false;') && sheetSrc.includes('!isOn && this.autoFilledFlow && !this.initialIsPeriod'), 'DailyRecordSheet 须防止误开经期开关再关闭后残留幽灵出血流量');
  assert.ok(sheetSrc.includes('.accessibilityChecked(this.hasSymptom(opt.code))') && sheetSrc.includes(".accessibilityText('切换今日经期状态')") && sheetSrc.includes(".accessibilityText('切换今日叶酸打卡状态')"), 'DailyRecordSheet 须区分单选/多选与开关无障碍语义');

  const calTabSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/CalendarTab.ets'), 'utf8');
  assert.ok(calTabSrc.includes('@Prop showFertile: boolean = true;') && calTabSrc.includes('recomputeDerived()') && calTabSrc.includes('.accessibilityGroup(true)'), 'CalendarTab 须支持 showFertile、缓存派生计数并对预测行启用 accessibilityGroup');
  assert.ok(!calTabSrc.includes('findSelectedCell()') && !calTabSrc.includes('monthPeriodDays()'), 'CalendarTab.build 不应再重复扫描 cells 数组');

  const indexSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/Index.ets'), 'utf8');
  assert.ok(indexSrc.includes('showFertile: this.settings.mode === TrackingMode.CONCEPTION || this.settings.showFertileInPeriodMode'), 'Index 须向 CalendarTab 透传有效 showFertile 状态');

  const insightsSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/InsightsTab.ets'), 'utf8');
  const freqIdx = insightsSrc.indexOf("Text('常见体感频率排行')");
  assert.ok(insightsSrc.slice(freqIdx, insightsSrc.indexOf("Text('Top 5", freqIdx)).includes('TextOverflow.Ellipsis'), 'InsightsTab 常见体感标题须具备 Ellipsis 防窄屏溢出');

  const todaySrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/pages/TodayTab.ets'), 'utf8');
  assert.ok(todaySrc.includes('private hasBodyStatus(): boolean') && todaySrc.includes(".accessibilityLevel('no')"), 'TodayTab 须复用 hasBodyStatus() 并屏蔽底注纯装饰圆点');

  const reportSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/DoctorReportSheet.ets'), 'utf8');
  assert.ok(reportSrc.includes(".accessibilitySelected(this.formatMode === 'txt')") && reportSrc.includes(".accessibilitySelected(this.formatMode === 'csv')"), 'DoctorReportSheet 格式切换须暴露选中态');

  const calViewSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/MonthCalendarView.ets'), 'utf8');
  assert.equal((calViewSrc.match(/Text\('✦'\)[\s\S]{0,260}?\.accessibilityLevel\('no'\)/g) || []).length, 3, 'MonthCalendarView 三种视图的装饰星标均须配置 accessibilityLevel(no)');

  const lockSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/PrivacyLockOverlay.ets'), 'utf8');
  assert.ok(lockSrc.includes(".accessibilityLevel('no')"), 'PrivacyLockOverlay 装饰月牙须配置 accessibilityLevel(no)');

  const previewSrc = fs.readFileSync(path.join(ROOT, 'entry/src/main/ets/components/WidgetPreviewCard.ets'), 'utf8');
  assert.ok(previewSrc.includes(".accessibilityLevel('no')"), 'WidgetPreviewCard 装饰月牙须配置 accessibilityLevel(no)');
});

fs.rmSync(tempDir, { recursive: true, force: true });

console.log(`\n全量测试汇总：${passed} 项通过，${failed} 项失败。`);
if (failed > 0) {
  process.exit(1);
}
