import { describe, expect, it } from '@ohos/hypium';
import {
  BbtPoint,
  BloodColor,
  BloodTexture,
  ColorSchemeMode,
  CyclePhase,
  DailyLog,
  IntimacyType,
  LhTestResult,
  MucusType,
  PeriodRecord,
  ThemePaletteId,
  TrackingMode,
  UserSettings
} from '../../../main/ets/model/CycleModels';
import { BackupCodec } from '../../../main/ets/domain/BackupCodec';
import { CycleEngine } from '../../../main/ets/domain/CycleEngine';
import { DateUtil } from '../../../main/ets/domain/DateUtil';
import { LunarUtil } from '../../../main/ets/domain/LunarUtil';
import { PrivacyHash } from '../../../main/ets/domain/PrivacyHash';
import { ThemeRegistry } from '../../../main/ets/theme/AppTheme';

export default function cycleEngineTest(): void {
  describe('PureMoonCycleEngineTest', () => {
    it('date_util_handles_leap_years_and_diff_days', 0, () => {
      expect(DateUtil.isValidDateString('2024-02-29')).assertTrue();
      expect(DateUtil.isValidDateString('2026-02-29')).assertFalse();
      expect(DateUtil.diffDays('2026-02-28', '2026-03-01')).assertEqual(1);
      expect(DateUtil.addDays('2026-12-30', 3)).assertEqual('2027-01-02');
    });

    it('normalizes_and_splits_period_records', 0, () => {
      const merged = CycleEngine.normalizePeriods([
        new PeriodRecord('p1', '2026-10-01', '2026-10-03'),
        new PeriodRecord('p2', '2026-10-04', '2026-10-05')
      ]);
      expect(merged.length).assertEqual(1);
      expect(merged[0].startDate).assertEqual('2026-10-01');
      expect(merged[0].endDate).assertEqual('2026-10-05');

      const split = CycleEngine.togglePeriodDay(merged, '2026-10-03', 5);
      expect(split.length).assertEqual(2);
      expect(split[0].endDate).assertEqual('2026-10-02');
      expect(split[1].startDate).assertEqual('2026-10-04');
    });

    it('calibrates_ovulation_with_lh_peak', 0, () => {
      const periods: PeriodRecord[] = [
        new PeriodRecord('p1', '2026-11-01', '2026-11-05'),
        new PeriodRecord('p2', '2026-12-01', '2026-12-05')
      ];
      const logs: DailyLog[] = [
        new DailyLog('2026-12-13', 0, 0, [], '', IntimacyType.UNPROTECTED, 36.24, LhTestResult.PEAK)
      ];
      const settings: UserSettings = new UserSettings(TrackingMode.CONCEPTION, 28, 5, 14);
      const preds = CycleEngine.generatePredictions(periods, logs, settings, '2026-12-13', 2);

      expect(preds[0].calibratedByLh).assertTrue();
      expect(preds[0].ovulationDate).assertEqual('2026-12-14');
      expect(preds[1].periodStart).assertEqual('2026-12-28');
    });

    it('detects_bbt_3_over_6_biphasic_shift', 0, () => {
      const temps: number[] = [36.32, 36.28, 36.35, 36.30, 36.29, 36.33, 36.52, 36.56, 36.64];
      const pts: BbtPoint[] = [];
      for (let i = 0; i < temps.length; i++) {
        pts.push(new BbtPoint(DateUtil.addDays('2026-12-06', i), temps[i], i + 6));
      }
      const shift = CycleEngine.detectBbtShift(pts);
      expect(shift.detected).assertTrue();
      expect(shift.shiftDate).assertEqual('2026-12-12');
    });

    it('masks_sensitive_terms_on_widget_snapshot', 0, () => {
      const periods: PeriodRecord[] = [new PeriodRecord('p1', '2026-12-18', '2026-12-22')];
      const settings: UserSettings = new UserSettings(TrackingMode.CONCEPTION, 28, 5, 14);
      settings.widgetPrivacyMask = true;
      const summary = CycleEngine.computeTodaySummary(periods, [], settings, '2026-12-19');
      const snap = CycleEngine.buildWidgetSnapshot(summary, settings);

      expect(summary.phase).assertEqual(CyclePhase.PERIOD);
      expect(snap.isMasked).assertTrue();
      expect(snap.phaseTitle.indexOf('经期')).assertEqual(-1);
    });

    it('anchors_current_cycle_on_latest_non_future_period', 0, () => {
      const periods: PeriodRecord[] = [
        new PeriodRecord('p1', '2026-12-01', '2026-12-05'),
        new PeriodRecord('future', '2026-12-30', '2027-01-03')
      ];
      const settings: UserSettings = new UserSettings(TrackingMode.CONCEPTION, 28, 5, 14);
      const summary = CycleEngine.computeTodaySummary(periods, [], settings, '2026-12-15');
      expect(summary.cycleDay).assertEqual(15);
      expect(summary.phase).assertEqual(CyclePhase.OVULATION);
    });

    it('hashes_pin_and_roundtrips_backup_without_pin_leak', 0, () => {
      const salt = PrivacyHash.generateSalt();
      const hash = PrivacyHash.hashPin('2580', salt);
      expect(PrivacyHash.verifyPin('2580', salt, hash)).assertTrue();
      expect(PrivacyHash.verifyPin('0000', salt, hash)).assertFalse();

      const settings: UserSettings = new UserSettings(TrackingMode.CONCEPTION, 30, 5, 14, true, hash, salt, true, true, true);
      const encoded = BackupCodec.encode(settings, [new PeriodRecord('p1', '2026-12-01', '2026-12-05')], [], '2026-12-19');
      expect(encoded.indexOf(hash)).assertEqual(-1);

      const decoded = BackupCodec.decode(encoded, new UserSettings());
      expect(decoded.ok).assertTrue();
      expect(decoded.payload !== null).assertTrue();
    });

    it('computes_pregnancy_mode_weeks_due_date_and_masked_widget', 0, () => {
      const settings: UserSettings = new UserSettings(TrackingMode.PREGNANCY, 28, 5, 14);
      settings.pregnancyLmpDate = '2026-10-10';
      settings.widgetPrivacyMask = true;
      const summary = CycleEngine.computeTodaySummary([], [], settings, '2026-12-19');
      expect(summary.phase).assertEqual(CyclePhase.PREGNANCY);
      expect(summary.gestationWeeks).assertEqual(10);
      expect(summary.gestationDaysRemainder).assertEqual(0);
      expect(summary.dueDate).assertEqual('2027-07-17');

      const snap = CycleEngine.buildWidgetSnapshot(summary, settings);
      expect(snap.isMasked).assertTrue();
      expect(snap.phaseTitle.indexOf('孕')).assertEqual(-1);
      expect(snap.nextMilestoneText.indexOf('预产期')).assertEqual(-1);
    });

    it('computes_conception_rate_health_checks_and_symptom_top', 0, () => {
      const periods: PeriodRecord[] = [
        new PeriodRecord('p1', '2026-10-01', '2026-10-05'),
        new PeriodRecord('p2', '2026-10-29', '2026-11-02'),
        new PeriodRecord('p3', '2026-11-26', '2026-11-30')
      ];
      const logs: DailyLog[] = [
        new DailyLog('2026-12-09', 0, 0, ['cramps', 'fatigue'], 'calm', IntimacyType.UNPROTECTED, 36.25, LhTestResult.PEAK, MucusType.NONE, '', 0, 7, true, 52.4),
        new DailyLog('2026-12-10', 0, 0, ['cramps'], 'happy', IntimacyType.NONE, 36.45, LhTestResult.NONE, MucusType.NONE, '', 0, 8, true, 52.3)
      ];
      const settings: UserSettings = new UserSettings(TrackingMode.CONCEPTION, 28, 5, 14);
      const summary = CycleEngine.computeTodaySummary(periods, logs, settings, '2026-12-10');
      expect(summary.conceptionRatePercent).assertEqual(33);

      const stats = CycleEngine.computeStats(periods, logs, settings, '2026-12-10');
      expect(stats.healthChecks.length).assertEqual(4);
      expect(stats.symptomTop[0].code).assertEqual('cramps');
      expect(stats.symptomTop[0].count).assertEqual(2);
      expect(stats.habits.folicDaysLast14).assertEqual(2);
      expect(stats.habits.latestWeightKg).assertEqual(52.3);
    });

    it('tracks_menstrual_blood_color_texture_tips_and_stats', 0, () => {
      const periods: PeriodRecord[] = [new PeriodRecord('p1', '2026-12-18', '2026-12-22')];
      const logs: DailyLog[] = [
        new DailyLog('2026-12-18', 2, 1, [], '', IntimacyType.NONE, 0, LhTestResult.NONE, MucusType.NONE, '', 0, 0, false, 0, BloodColor.BROWN, BloodTexture.NORMAL),
        new DailyLog('2026-12-19', 3, 1, [], '', IntimacyType.NONE, 0, LhTestResult.NONE, MucusType.NONE, '', 0, 0, false, 0, BloodColor.DARK_BROWN, BloodTexture.LARGE_CLOTS)
      ];
      const settings: UserSettings = new UserSettings(TrackingMode.PERIOD, 28, 5, 14);
      const summary = CycleEngine.computeTodaySummary(periods, logs, settings, '2026-12-19');
      expect(summary.dailyTipTitle.indexOf('经血')).assertLarger(-1);

      const stats = CycleEngine.computeStats(periods, logs, settings, '2026-12-19');
      expect(stats.bloodDaysLogged).assertEqual(2);
      expect(stats.bloodAttentionCount).assertEqual(1);
      expect(stats.recentBloodSummary.length).assertLarger(0);
    });

    it('resolves_multi_palettes_and_preserves_theme_and_blood_in_backup', 0, () => {
      const darkLavender = ThemeRegistry.resolve(ThemePaletteId.LAVENDER, true);
      expect(darkLavender.isDark).assertTrue();
      expect(ThemeRegistry.resolveEffectiveDark(ColorSchemeMode.SYSTEM, true)).assertTrue();
      expect(ThemeRegistry.resolveEffectiveDark(ColorSchemeMode.LIGHT, true)).assertFalse();

      const settings: UserSettings = new UserSettings(
        TrackingMode.CONCEPTION, 29, 5, 14, false, '', '', false, false, true,
        2, true, true, '', ThemePaletteId.LAVENDER, ColorSchemeMode.DARK
      );
      const logs: DailyLog[] = [
        new DailyLog('2026-12-19', 2, 0, [], '', IntimacyType.NONE, 0, LhTestResult.NONE, MucusType.NONE, '', 0, 0, false, 0, BloodColor.BRIGHT_RED, BloodTexture.SMALL_CLOTS)
      ];
      const encoded: string = BackupCodec.encode(settings, [new PeriodRecord('p1', '2026-12-18', '2026-12-22')], logs, '2026-12-19');
      const decoded = BackupCodec.decode(encoded, new UserSettings());
      expect(decoded.ok).assertTrue();
      expect(decoded.payload !== null).assertTrue();
      if (decoded.payload !== null) {
        expect(decoded.payload.settings.themePalette).assertEqual(ThemePaletteId.LAVENDER);
        expect(decoded.payload.settings.colorSchemeMode).assertEqual(ColorSchemeMode.DARK);
        expect(decoded.payload.dailyLogs[0].bloodColor).assertEqual(BloodColor.BRIGHT_RED);
        expect(decoded.payload.dailyLogs[0].bloodTexture).assertEqual(BloodTexture.SMALL_CLOTS);
      }
    });

    it('handles_empty_weekday_cycle_fallback_bounds_and_same_day_reminder', 0, () => {
      expect(DateUtil.weekdayLabel('')).assertEqual('');
      expect(CycleEngine.computeWeightedCycleLength([], 20)).assertEqual(20);
      expect(CycleEngine.computeWeightedCycleLength([], 50)).assertEqual(50);

      const periods: PeriodRecord[] = [
        new PeriodRecord('p1', '2026-11-01', '2026-11-05'),
        new PeriodRecord('p2', '2026-11-29', '2026-12-03')
      ];
      const summary = CycleEngine.computeTodaySummary(periods, [], new UserSettings(TrackingMode.PERIOD, 28, 5, 14), '2026-12-27');
      expect(summary.daysUntilNextPeriod).assertEqual(0);
      expect(summary.reminderBannerText.indexOf('今日')).assertLarger(-1);
    });

    it('handles_float_bbt_overdue_delay_predicted_period_rate_and_spotting_guard', 0, () => {
      // IEEE-754 边界: 36.28 + 0.2 = 36.480000000000004 >= 36.48 应准确识别升温
      const bbtTemps: number[] = [36.25, 36.28, 36.24, 36.27, 36.26, 36.25, 36.43, 36.43, 36.48];
      const pts: BbtPoint[] = [];
      for (let i = 0; i < bbtTemps.length; i++) {
        pts.push(new BbtPoint(DateUtil.addDays('2026-12-06', i), bbtTemps[i], i + 6));
      }
      const shift = CycleEngine.detectBbtShift(pts);
      expect(shift.detected).assertTrue();
      expect(shift.shiftDate).assertEqual('2026-12-12');

      // 超期 > 60 天仍保持 DELAYED 且日历未来月份仍连贯预测经期
      const oldPeriod: PeriodRecord[] = [new PeriodRecord('old', '2026-09-01', '2026-09-05')];
      const settings: UserSettings = new UserSettings(TrackingMode.CONCEPTION, 28, 5, 14);
      const delayedSum = CycleEngine.computeTodaySummary(oldPeriod, [], settings, '2026-12-10');
      expect(delayedSum.phase).assertEqual(CyclePhase.DELAYED);
      expect(delayedSum.daysUntilNextPeriod < 0).assertTrue();
      expect(delayedSum.calibratedByLh).assertFalse();
      const jan2027 = CycleEngine.buildMonthCalendar(2027, 1, oldPeriod, [], settings, '2026-12-10');
      let hasPredInJan: boolean = false;
      for (let i = 0; i < jan2027.length; i++) {
        if (jan2027[i].inCurrentMonth && jan2027[i].isPredictedPeriod) {
          hasPredInJan = true;
          break;
        }
      }
      expect(hasPredInJan).assertTrue();

      // 预测经期日受孕几率应为 1%（非 2%）
      const preds = CycleEngine.generatePredictions([new PeriodRecord('p1', '2026-12-01', '2026-12-05')], [], settings, '2026-12-10', 2);
      expect(CycleEngine.estimateConceptionRate(preds[1].periodStart, false, preds)).assertEqual(1);

      // 间隔 < 15 天的异常短周期不参与历史排卵估算
      const shortPair: PeriodRecord[] = [
        new PeriodRecord('s1', '2026-11-01', '2026-11-02'),
        new PeriodRecord('s2', '2026-11-10', '2026-11-11')
      ];
      const octCells = CycleEngine.buildMonthCalendar(2026, 10, shortPair, [], settings, '2026-12-10');
      let octOvulFound: boolean = false;
      for (let i = 0; i < octCells.length; i++) {
        if (octCells[i].date === '2026-10-27' && octCells[i].isOvulation) {
          octOvulFound = true;
        }
      }
      expect(octOvulFound).assertFalse();

      // 黄体期 nextOvulationDate 指向下一周期未校准排卵日，calibratedByLh 须为 false
      const lhPeriods: PeriodRecord[] = [new PeriodRecord('lh1', '2026-12-01', '2026-12-05')];
      const lhLogs: DailyLog[] = [
        new DailyLog('2026-12-13', 0, 0, [], '', IntimacyType.NONE, 0, LhTestResult.PEAK)
      ];
      const lutealSum = CycleEngine.computeTodaySummary(lhPeriods, lhLogs, settings, '2026-12-18');
      expect(lutealSum.phase).assertEqual(CyclePhase.LUTEAL);
      expect(lutealSum.calibratedByLh).assertFalse();
    });

    it('sanitizes_bom_and_null_entries_in_backup_and_validates_bbt_content', 0, () => {
      const invalidBbtLog: DailyLog = new DailyLog('2026-12-10', 0, 0, [], '', IntimacyType.NONE, 20.0);
      expect(invalidBbtLog.hasAnyContent()).assertFalse();

      const validBbtLog: DailyLog = new DailyLog('2026-12-10', 0, 0, [], '', IntimacyType.NONE, 36.40);
      expect(validBbtLog.hasAnyContent()).assertTrue();

      const bomJson: string = '\uFEFF{"schemaVersion":1,"appName":"PureMoon","exportedAt":"bad-date","periods":[null,{"id":"ok","startDate":"2026-12-01","endDate":"2026-12-05"}],"dailyLogs":[null,123,{"date":"2026-12-02","flowLevel":2}]}';
      const decoded = BackupCodec.decode(bomJson, new UserSettings());
      expect(decoded.ok).assertTrue();
      expect(decoded.payload !== null).assertTrue();
      if (decoded.payload !== null) {
        expect(decoded.payload.periods.length).assertEqual(1);
        expect(decoded.payload.dailyLogs.length).assertEqual(1);
        expect(DateUtil.isValidDateString(decoded.payload.exportedAt)).assertTrue();
      }

      const arrayDecoded = BackupCodec.decode('[]', new UserSettings());
      expect(arrayDecoded.ok).assertFalse();
    });

    it('handles_utf8_surrogate_sha256_and_intimacy_only_bbt_points', 0, () => {
      // UTF-8 4 字节代理对与末尾孤立高代理项须与标准 UTF-8 SHA-256 摘要完全一致
      expect(PrivacyHash.sha256Hex('素月🌙')).assertEqual('efa1b1a37c29bac821abceaf8eeb34f935d6c6f3d7ff2ff7a4a21a3fb444698e');
      expect(PrivacyHash.sha256Hex('a\uD800')).assertEqual('51d277510ba4bf97b25f12d38513c1b620a2a33fc83b3beeeb0dd971bf429e6d');
      expect(PrivacyHash.sha256Hex('\uDC00a')).assertEqual('94b964456d33b6a0fb82bd59fb16d700eb6d2fea5366d4974e28980cc9c7144e');

      // 仅记录同房且无体温/LH 时也应进入 stats.bbtPoints 供曲线标记，且不干扰升温检测
      const periods: PeriodRecord[] = [new PeriodRecord('p1', '2026-12-01', '2026-12-05')];
      const logs: DailyLog[] = [
        new DailyLog('2026-12-10', 0, 0, [], '', IntimacyType.UNPROTECTED, 0, LhTestResult.NONE)
      ];
      const stats = CycleEngine.computeStats(periods, logs, new UserSettings(TrackingMode.CONCEPTION, 28, 5, 14), '2026-12-15');
      let foundIntimacyOnly: boolean = false;
      for (let i = 0; i < stats.bbtPoints.length; i++) {
        if (stats.bbtPoints[i].date === '2026-12-10' && stats.bbtPoints[i].intimacy === IntimacyType.UNPROTECTED) {
          foundIntimacyOnly = true;
        }
      }
      expect(foundIntimacyOnly).assertTrue();
      expect(stats.bbtCoverline).assertEqual(0);
    });

    it('builds_phase_timeline_deviations_symptom_clustering_medical_report_and_safe_csv', 0, () => {
      const periods: PeriodRecord[] = [
        new PeriodRecord('p1', '2026-09-01', '2026-09-09'), // 9 天偏长
        new PeriodRecord('p2', '2026-09-20', '2026-09-24'), // 间隔 19 天偏短
        new PeriodRecord('p3', '2026-10-28', '2026-11-01'), // 间隔 38 天偏长，波动 19 天
        new PeriodRecord('p4', '2026-11-25', '2026-11-29')
      ];
      const logs: DailyLog[] = [
        new DailyLog('2026-11-26', 3, 2, ['cramps'], '', IntimacyType.NONE, 0, LhTestResult.NONE, MucusType.NONE, '=SUM(A1)'),
        new DailyLog('2026-11-27', 2, 1, ['cramps']),
        new DailyLog('2026-12-10', 1, 0, [], '', IntimacyType.NONE, 0, LhTestResult.NONE, MucusType.NONE, '', 0, 0, false, 0, BloodColor.LIGHT_PINK)
      ];
      const settings: UserSettings = new UserSettings(TrackingMode.CONCEPTION, 28, 5, 14);
      const summary = CycleEngine.computeTodaySummary(periods, logs, settings, '2026-12-09');
      expect(summary.phaseSegments.length).assertLarger(2);
      expect(summary.fertilityAdvice.length > 0).assertTrue();

      const stats = CycleEngine.computeStats(periods, logs, settings, '2026-12-15');
      expect(stats.spottingDaysLast90).assertEqual(1);
      expect(stats.painDaysLast90).assertEqual(2);
      expect(stats.deviations.length).assertLarger(3);
      expect(stats.symptomTop.length > 0).assertTrue();
      expect(stats.symptomTop[0].dominantPhase).assertEqual('经期');
      expect(stats.symptomTop[0].phaseRatioPercent).assertEqual(100);

      const pregSettings: UserSettings = new UserSettings(TrackingMode.PREGNANCY, 28, 5, 14);
      pregSettings.pregnancyLmpDate = '2026-10-10';
      const pregSummary = CycleEngine.computeTodaySummary(periods, logs, pregSettings, '2026-12-15');
      expect(pregSummary.phaseSegments.length).assertEqual(3);
      const pregStats = CycleEngine.computeStats(periods, logs, pregSettings, '2026-12-15');
      expect(pregStats.deviations.length).assertEqual(0);

      const report: string = CycleEngine.buildMedicalSummaryReport(periods, logs, settings, '2026-12-15');
      expect(report.indexOf('个人周期健康摘要报告')).assertLarger(-1);
      expect(report.indexOf('非经期出血记录')).assertLarger(-1);

      const csv: string = CycleEngine.buildCsvExport(periods, logs);
      expect(csv.charCodeAt(0)).assertEqual(0xFEFF);
      expect(csv.indexOf("'=SUM(A1)")).assertLarger(-1);
    });

    it('deduplicates_symptoms_and_rejects_out_of_range_bbt_and_negative_timestamp', 0, () => {
      const json: string = '{"schemaVersion":1,"appName":"PureMoon","exportedAt":"2026-12-15","periods":[],"dailyLogs":[{"date":"2026-12-10","symptoms":["cramps","cramps"," cramps ",""],"updatedAt":-1}]}';
      const decoded = BackupCodec.decode(json, new UserSettings());
      expect(decoded.ok).assertTrue();
      if (decoded.payload !== null) {
        expect(decoded.payload.dailyLogs[0].symptoms.length).assertEqual(1);
        expect(decoded.payload.dailyLogs[0].updatedAt > 0).assertTrue();
      }

      const periods: PeriodRecord[] = [new PeriodRecord('p1', '2026-12-01', '2026-12-05')];
      const logs: DailyLog[] = [new DailyLog('2026-12-02', 2, 1, ['cramps', 'cramps'], '', IntimacyType.NONE, 45.0)];
      const stats = CycleEngine.computeStats(periods, logs, new UserSettings(), '2026-12-15');
      expect(stats.symptomTop[0].count).assertEqual(1);
      expect(stats.bbtPoints.length).assertEqual(0);
      const decCells = CycleEngine.buildMonthCalendar(2026, 12, periods, logs, new UserSettings(), '2026-12-15');
      let feverHasBbt: boolean = false;
      for (let i = 0; i < decCells.length; i++) {
        if (decCells[i].date === '2026-12-02' && decCells[i].hasBbt) {
          feverHasBbt = true;
        }
      }
      expect(feverHasBbt).assertFalse();
    });

    it('lunar_util_prediction_spread_and_schedule_text', 0, () => {
      expect(LunarUtil.formatShort('1970-02-05')).assertEqual('');
      expect(LunarUtil.formatShort('1970-02-06')).assertEqual('正月初一');
      expect(LunarUtil.formatShort('2025-07-25')).assertEqual('闰六月初一');
      expect(LunarUtil.formatShort('2026-12-24')).assertEqual('冬月十六');
      expect(LunarUtil.formatShort('2026-12-28')).assertEqual('冬月二十');
      expect(LunarUtil.formatShort('2027-02-05')).assertEqual('腊月廿九');
      expect(LunarUtil.formatShort('2027-02-06')).assertEqual('正月初一');
      expect(LunarUtil.formatShort('2030-02-02')).assertEqual('腊月三十');
      expect(LunarUtil.formatShort('2030-02-03')).assertEqual('正月初一');

      const oneCycle: PeriodRecord[] = [
        new PeriodRecord('p1', '2026-11-01', '2026-11-05'),
        new PeriodRecord('p2', '2026-11-29', '2026-12-03')
      ];
      expect(CycleEngine.computePredictionSpreadDays(oneCycle, '2026-12-28')).assertEqual(0);

      const threeCycles: PeriodRecord[] = [
        new PeriodRecord('p1', '2026-09-01', '2026-09-05'),
        new PeriodRecord('p2', '2026-09-29', '2026-10-03'),
        new PeriodRecord('p3', '2026-10-30', '2026-11-03'),
        new PeriodRecord('p4', '2026-11-26', '2026-11-30')
      ];
      // gaps: 28, 31, 27 => ceil((31 - 27) / 2) = 2
      expect(CycleEngine.computePredictionSpreadDays(threeCycles, '2026-12-28')).assertEqual(2);

      const summary = CycleEngine.computeTodaySummary(threeCycles, [], new UserSettings(), '2026-12-28');
      expect(summary.predictionSpreadDays).assertEqual(2);

      const preds = CycleEngine.generatePredictions(threeCycles, [], new UserSettings(), '2026-12-28', 3).slice(1);
      const plain = CycleEngine.buildUpcomingScheduleText(preds, 2, false);
      const masked = CycleEngine.buildUpcomingScheduleText(preds, 2, true);
      expect(plain.indexOf('预计经期') >= 0).assertTrue();
      expect(plain.indexOf('±2 天') >= 0).assertTrue();
      expect(masked.indexOf('暖休窗口') >= 0).assertTrue();
      expect(masked.indexOf('经期') < 0).assertTrue();
    });

    it('hides_fertile_metrics_when_disabled_in_period_mode', 0, () => {
      const periods: PeriodRecord[] = [new PeriodRecord('p1', '2026-12-01', '2026-12-05')];
      const settings: UserSettings = new UserSettings(TrackingMode.PERIOD, 28, 5, 14);
      settings.showFertileInPeriodMode = false;
      const cells = CycleEngine.buildMonthCalendar(2026, 12, periods, [], settings, '2026-12-10');
      let anyRate: boolean = false;
      for (let i = 0; i < cells.length; i++) {
        if (cells[i].conceptionRate > 0) {
          anyRate = true;
          break;
        }
      }
      expect(anyRate).assertFalse();

      const preds = CycleEngine.generatePredictions(periods, [], settings, '2026-12-10', 3).slice(1);
      const schedNoFertile = CycleEngine.buildUpcomingScheduleText(preds, 0, false, false);
      expect(schedNoFertile.indexOf('预计经期') >= 0).assertTrue();
      expect(schedNoFertile.indexOf('易孕窗')).assertEqual(-1);
    });
  });
}
