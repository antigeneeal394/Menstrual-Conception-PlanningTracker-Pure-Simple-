import { describe, expect, it } from '@ohos/hypium';
import {
  BbtPoint,
  CyclePhase,
  DailyLog,
  IntimacyType,
  LhTestResult,
  PeriodRecord,
  TrackingMode,
  UserSettings
} from '../../../main/ets/model/CycleModels';
import { BackupCodec } from '../../../main/ets/domain/BackupCodec';
import { CycleEngine } from '../../../main/ets/domain/CycleEngine';
import { DateUtil } from '../../../main/ets/domain/DateUtil';
import { PrivacyHash } from '../../../main/ets/domain/PrivacyHash';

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
  });
}
