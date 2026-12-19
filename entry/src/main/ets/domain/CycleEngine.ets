import {
  BbtPoint,
  BbtShiftResult,
  CycleHistoryItem,
  CyclePhase,
  CycleStats,
  CycleSummary,
  DailyLog,
  DayCalendarInfo,
  IntimacyType,
  LhTestResult,
  PeriodRecord,
  PredictedCycle,
  TrackingMode,
  UserSettings,
  WidgetSnapshot
} from '../model/CycleModels';
import { DateUtil } from './DateUtil';

const MIN_VALID_CYCLE: number = 15;
const MAX_VALID_CYCLE: number = 90;
const MIN_VALID_PERIOD: number = 2;
const MAX_VALID_PERIOD: number = 10;

const CORAL_HEX: string = '#D97C7E';
const CORAL_SOFT_HEX: string = '#FAEAE9';
const SAGE_HEX: string = '#6E9C87';
const SAGE_SOFT_HEX: string = '#E8F3EE';
const AMBER_HEX: string = '#D89E59';
const AMBER_SOFT_HEX: string = '#FBF2E4';
const STONE_HEX: string = '#8B817C';
const STONE_SOFT_HEX: string = '#F2EDE8';

/**
 * 素月核心经期与备孕算法引擎（纯函数模块，支持跨端单元测试）
 */
export class CycleEngine {
  /**
   * 规范化经期记录：
   * 1. 过滤无效日期，确保 startDate <= endDate
   * 2. 按 startDate 升序排列
   * 3. 自动合并重叠或间隔 <= 1 天的相邻经期
   */
  static normalizePeriods(periods: PeriodRecord[]): PeriodRecord[] {
    const valid: PeriodRecord[] = [];
    for (let i = 0; i < periods.length; i++) {
      const p: PeriodRecord = periods[i];
      if (!DateUtil.isValidDateString(p.startDate)) {
        continue;
      }
      let end: string = DateUtil.isValidDateString(p.endDate) ? p.endDate : p.startDate;
      if (DateUtil.compareDates(end, p.startDate) < 0) {
        end = p.startDate;
      }
      valid.push(new PeriodRecord(p.id, p.startDate, end, p.isConfirmedEnd, p.note));
    }

    valid.sort((a: PeriodRecord, b: PeriodRecord): number => DateUtil.compareDates(a.startDate, b.startDate));

    const merged: PeriodRecord[] = [];
    for (let i = 0; i < valid.length; i++) {
      const curr: PeriodRecord = valid[i];
      if (merged.length === 0) {
        merged.push(curr);
      } else {
        const last: PeriodRecord = merged[merged.length - 1];
        const gap: number = DateUtil.diffDays(last.endDate, curr.startDate);
        if (gap <= 1) {
          if (DateUtil.compareDates(curr.endDate, last.endDate) > 0) {
            last.endDate = curr.endDate;
            last.isConfirmedEnd = curr.isConfirmedEnd;
          }
          if (curr.note.length > 0 && last.note.length === 0) {
            last.note = curr.note;
          }
        } else {
          merged.push(curr);
        }
      }
    }
    return merged;
  }

  /**
   * 标记某天“大姨妈来了”
   */
  static startPeriodOnDate(
    periods: PeriodRecord[],
    date: string,
    defaultPeriodLength: number
  ): PeriodRecord[] {
    const safeLen: number = CycleEngine.clamp(defaultPeriodLength, 2, 10);
    const normalized: PeriodRecord[] = CycleEngine.normalizePeriods(periods);
    const estEnd: string = DateUtil.addDays(date, safeLen - 1);

    // 如果已落在某段经期内，则更新其起始日或保持
    for (let i = 0; i < normalized.length; i++) {
      const p: PeriodRecord = normalized[i];
      if (DateUtil.compareDates(date, p.startDate) >= 0 && DateUtil.compareDates(date, p.endDate) <= 0) {
        return normalized;
      }
    }

    const id: string = `p_${date}_${Date.now()}`;
    normalized.push(new PeriodRecord(id, date, estEnd, false, ''));
    return CycleEngine.normalizePeriods(normalized);
  }

  /**
   * 标记某天“大姨妈走了”（将包含或邻近该日期的经期结束日设为 date）
   */
  static endPeriodOnDate(periods: PeriodRecord[], date: string): PeriodRecord[] {
    const normalized: PeriodRecord[] = CycleEngine.normalizePeriods(periods);
    for (let i = normalized.length - 1; i >= 0; i--) {
      const p: PeriodRecord = normalized[i];
      const sinceStart: number = DateUtil.diffDays(p.startDate, date);
      if (sinceStart >= 0 && sinceStart <= 14) {
        p.endDate = date;
        p.isConfirmedEnd = true;
        return CycleEngine.normalizePeriods(normalized);
      }
    }
    return normalized;
  }

  /**
   * 在日历或单日记录中切换某一天的经期状态（自动合并/截断/拆分/删除）
   */
  static togglePeriodDay(
    periods: PeriodRecord[],
    date: string,
    defaultPeriodLength: number
  ): PeriodRecord[] {
    const normalized: PeriodRecord[] = CycleEngine.normalizePeriods(periods);
    for (let i = 0; i < normalized.length; i++) {
      const p: PeriodRecord = normalized[i];
      if (DateUtil.compareDates(date, p.startDate) >= 0 && DateUtil.compareDates(date, p.endDate) <= 0) {
        // 移除这一天
        const updated: PeriodRecord[] = [];
        for (let j = 0; j < normalized.length; j++) {
          if (j !== i) {
            updated.push(normalized[j].clone());
          }
        }
        const isStart: boolean = date === p.startDate;
        const isEnd: boolean = date === p.endDate;
        if (isStart && isEnd) {
          // 单日经期直接删除
          return CycleEngine.normalizePeriods(updated);
        } else if (isStart) {
          updated.push(new PeriodRecord(p.id, DateUtil.addDays(date, 1), p.endDate, true, p.note));
        } else if (isEnd) {
          updated.push(new PeriodRecord(p.id, p.startDate, DateUtil.addDays(date, -1), true, p.note));
        } else {
          // 从中间拆成两段
          updated.push(new PeriodRecord(p.id, p.startDate, DateUtil.addDays(date, -1), true, p.note));
          updated.push(new PeriodRecord(`p_${DateUtil.addDays(date, 1)}_s`, DateUtil.addDays(date, 1), p.endDate, true, ''));
        }
        return CycleEngine.normalizePeriods(updated);
      }
    }

    // 该天原本不在经期内：检查是否紧挨着某段经期，若是则单日延伸；否则新建单日或默认长度？
    // 紧邻前后 1 天直接拼接单日，体验最自然；完全独立的一天则开启新周期（默认持续天数或单日？采用单日精准标记，让用户可连续点选或用一键“经期开始”快速填充）
    const nextList: PeriodRecord[] = [];
    let extended: boolean = false;
    for (let i = 0; i < normalized.length; i++) {
      const p: PeriodRecord = normalized[i].clone();
      if (DateUtil.diffDays(date, p.startDate) === 1) {
        p.startDate = date;
        extended = true;
      } else if (DateUtil.diffDays(p.endDate, date) === 1) {
        p.endDate = date;
        p.isConfirmedEnd = true;
        extended = true;
      }
      nextList.push(p);
    }

    if (!extended) {
      const safeLen: number = CycleEngine.clamp(defaultPeriodLength, 1, 10);
      // 检查若按默认长度展开是否与后一段经期过近（< 10 天），若过近则仅标单日避免误合并
      let endDate: string = DateUtil.addDays(date, safeLen - 1);
      for (let i = 0; i < normalized.length; i++) {
        const p: PeriodRecord = normalized[i];
        const gapToNext: number = DateUtil.diffDays(date, p.startDate);
        if (gapToNext > 0 && gapToNext <= safeLen + 5) {
          endDate = date;
          break;
        }
      }
      nextList.push(new PeriodRecord(`p_${date}_${Date.now()}`, date, endDate, endDate === date, ''));
    }

    return CycleEngine.normalizePeriods(nextList);
  }

  /**
   * 计算近期加权平均周期长度（最近 6 个有效周期加权，越近权重越高）
   */
  static computeWeightedCycleLength(periods: PeriodRecord[], fallback: number): number {
    const normalized: PeriodRecord[] = CycleEngine.normalizePeriods(periods);
    const validLengths: number[] = [];
    for (let i = 1; i < normalized.length; i++) {
      const len: number = DateUtil.diffDays(normalized[i - 1].startDate, normalized[i].startDate);
      if (len >= MIN_VALID_CYCLE && len <= MAX_VALID_CYCLE) {
        validLengths.push(len);
      }
    }
    if (validLengths.length === 0) {
      return CycleEngine.clamp(Math.round(fallback), 21, 45);
    }
    const recent: number[] = validLengths.length > 6
      ? validLengths.slice(validLengths.length - 6)
      : validLengths;

    let weightedSum: number = 0;
    let weightTotal: number = 0;
    for (let i = 0; i < recent.length; i++) {
      const weight: number = 1.0 + i * 0.3;
      weightedSum += recent[i] * weight;
      weightTotal += weight;
    }
    return CycleEngine.clamp(Math.round(weightedSum / weightTotal), 20, 60);
  }

  /**
   * 计算平均经期长度
   */
  static computeAveragePeriodLength(periods: PeriodRecord[], fallback: number): number {
    const normalized: PeriodRecord[] = CycleEngine.normalizePeriods(periods);
    const validDurations: number[] = [];
    for (let i = 0; i < normalized.length; i++) {
      const len: number = DateUtil.diffDays(normalized[i].startDate, normalized[i].endDate) + 1;
      if (len >= MIN_VALID_PERIOD && len <= MAX_VALID_PERIOD) {
        validDurations.push(len);
      }
    }
    if (validDurations.length === 0) {
      return CycleEngine.clamp(Math.round(fallback), 2, 10);
    }
    const recent: number[] = validDurations.length > 6
      ? validDurations.slice(validDurations.length - 6)
      : validDurations;
    let sum: number = 0;
    for (let i = 0; i < recent.length; i++) {
      sum += recent[i];
    }
    return CycleEngine.clamp(Math.round(sum / recent.length), 2, 10);
  }

  /**
   * 基础体温 3-over-6 双相升温法（症状体温法简化实现）
   * 寻找连续 6 天低温基线后出现连续 3 天高出最高基线 >= 0.2℃ 的升温转折点
   */
  static detectBbtShift(bbtPoints: BbtPoint[]): BbtShiftResult {
    const valid: BbtPoint[] = [];
    for (let i = 0; i < bbtPoints.length; i++) {
      if (bbtPoints[i].temp >= 35.0 && bbtPoints[i].temp <= 40.0) {
        valid.push(bbtPoints[i]);
      }
    }
    if (valid.length < 9) {
      return new BbtShiftResult(false, 0, '');
    }

    for (let i = 6; i <= valid.length - 3; i++) {
      let maxLow: number = 0;
      for (let j = i - 6; j < i; j++) {
        if (valid[j].temp > maxLow) {
          maxLow = valid[j].temp;
        }
      }
      const coverline: number = Math.round((maxLow + 0.05) * 100) / 100;
      const t1: number = valid[i].temp;
      const t2: number = valid[i + 1].temp;
      const t3: number = valid[i + 2].temp;
      if (t1 >= maxLow + 0.15 && t2 >= maxLow + 0.15 && t3 >= maxLow + 0.2) {
        return new BbtShiftResult(true, coverline, valid[i].date);
      }
    }
    return new BbtShiftResult(false, 0, '');
  }

  /**
   * 生成当前周期及未来若干周期的经期、排卵日、易孕期预测
   * 若当前周期内记录了 LH 强阳，自动校准排卵日为强阳后第 1 天
   */
  static generatePredictions(
    periods: PeriodRecord[],
    logs: DailyLog[],
    settings: UserSettings,
    today: string,
    futureCycles: number = 6
  ): PredictedCycle[] {
    const normalized: PeriodRecord[] = CycleEngine.normalizePeriods(periods);
    if (normalized.length === 0) {
      return [];
    }

    const anchor: PeriodRecord = CycleEngine.findAnchorPeriod(normalized, today);
    const occurred: PeriodRecord[] = CycleEngine.filterOccurredPeriods(normalized, today);
    const cycleLen: number = CycleEngine.computeWeightedCycleLength(occurred, settings.defaultCycleLength);
    const periodLen: number = CycleEngine.computeAveragePeriodLength(occurred, settings.defaultPeriodLength);
    const lutealLen: number = CycleEngine.clamp(settings.lutealPhaseLength, 11, 16);
    let currentPeriodStart: string = anchor.startDate;

    // 在当前周期内检查是否存在 LH 强阳（peak）用于精准校准当前周期排卵日
    let lhPeakDate: string = '';
    for (let i = 0; i < logs.length; i++) {
      const log: DailyLog = logs[i];
      if (log.lhResult === LhTestResult.PEAK) {
        const diff: number = DateUtil.diffDays(currentPeriodStart, log.date);
        if (diff >= 5 && diff <= cycleLen + 10) {
          if (lhPeakDate.length === 0 || DateUtil.compareDates(log.date, lhPeakDate) > 0) {
            lhPeakDate = log.date;
          }
        }
      }
    }

    // 检查当前周期 BBT 双相升温校准
    const currentBbtPoints: BbtPoint[] = CycleEngine.collectCycleBbtPoints(currentPeriodStart, cycleLen + 14, logs);
    const bbtShift: BbtShiftResult = CycleEngine.detectBbtShift(currentBbtPoints);

    const predictions: PredictedCycle[] = [];

    // 第 0 个预测代表“当前进行中的周期”（经期为锚点经期，排卵与易孕期为本周期窗口）
    let currentOvulation: string = DateUtil.addDays(currentPeriodStart, cycleLen - lutealLen);
    let calibratedByLh: boolean = false;
    let calibratedByBbt: boolean = false;

    if (lhPeakDate.length > 0) {
      currentOvulation = DateUtil.addDays(lhPeakDate, 1);
      calibratedByLh = true;
    } else if (bbtShift.detected && bbtShift.shiftDate.length > 0) {
      // 体温升高前一天通常接近排卵日
      currentOvulation = DateUtil.addDays(bbtShift.shiftDate, -1);
      calibratedByBbt = true;
    }

    const currFertileStart: string = DateUtil.addDays(currentOvulation, -5);
    const currFertileEnd: string = DateUtil.addDays(currentOvulation, 1);
    const currPeakStart: string = DateUtil.addDays(currentOvulation, -2);
    const currPeakEnd: string = currentOvulation;

    predictions.push(new PredictedCycle(
      0,
      anchor.startDate,
      anchor.endDate,
      currentOvulation,
      currFertileStart,
      currFertileEnd,
      currPeakStart,
      currPeakEnd,
      calibratedByLh,
      calibratedByBbt
    ));

    // 如果经过 LH/BBT 校准，下次预计经期相应更新为 currentOvulation + lutealLen
    let nextPeriodStart: string = (calibratedByLh || calibratedByBbt)
      ? DateUtil.addDays(currentOvulation, lutealLen)
      : DateUtil.addDays(currentPeriodStart, cycleLen);

    // 如果已推迟超过 60 天仍未记录新经期，后续预测仍按锚点顺延，确保日历向后翻页连贯
    const daysSinceLatest: number = DateUtil.diffDays(currentPeriodStart, today);
    if (daysSinceLatest > cycleLen + 60) {
      const skipped: number = Math.floor((daysSinceLatest - cycleLen) / cycleLen);
      if (skipped > 0) {
        nextPeriodStart = DateUtil.addDays(nextPeriodStart, skipped * cycleLen);
      }
    }

    for (let k = 1; k <= futureCycles; k++) {
      const pStart: string = k === 1 ? nextPeriodStart : DateUtil.addDays(nextPeriodStart, (k - 1) * cycleLen);
      const pEnd: string = DateUtil.addDays(pStart, periodLen - 1);
      const ovul: string = DateUtil.addDays(pStart, cycleLen - lutealLen);
      predictions.push(new PredictedCycle(
        k,
        pStart,
        pEnd,
        ovul,
        DateUtil.addDays(ovul, -5),
        DateUtil.addDays(ovul, 1),
        DateUtil.addDays(ovul, -2),
        ovul,
        false,
        false
      ));
    }

    return predictions;
  }

  /**
   * 计算“今日”周期核心总览（驱动首页圆环、备孕 DPO、受孕概率与桌面卡片）
   */
  static computeTodaySummary(
    periods: PeriodRecord[],
    logs: DailyLog[],
    settings: UserSettings,
    today: string
  ): CycleSummary {
    const summary: CycleSummary = new CycleSummary(today);
    const normalized: PeriodRecord[] = CycleEngine.normalizePeriods(periods);
    const occurred: PeriodRecord[] = CycleEngine.filterOccurredPeriods(normalized, today);
    const cycleLen: number = CycleEngine.computeWeightedCycleLength(occurred, settings.defaultCycleLength);
    const periodLen: number = CycleEngine.computeAveragePeriodLength(occurred, settings.defaultPeriodLength);
    summary.cycleLength = cycleLen;
    summary.periodLength = periodLen;

    if (normalized.length === 0) {
      return summary;
    }

    const predictions: PredictedCycle[] = CycleEngine.generatePredictions(normalized, logs, settings, today, 3);
    const currentCycle: PredictedCycle = predictions[0];
    const nextCycle: PredictedCycle = predictions[1];
    const anchor: PeriodRecord = CycleEngine.findAnchorPeriod(normalized, today);

    const cycleDay: number = DateUtil.diffDays(anchor.startDate, today) + 1;
    summary.cycleDay = cycleDay > 0 ? cycleDay : 1;
    summary.nextPeriodDate = nextCycle.periodStart;
    summary.nextOvulationDate = DateUtil.compareDates(today, currentCycle.ovulationDate) <= 0
      ? currentCycle.ovulationDate
      : nextCycle.ovulationDate;
    summary.daysUntilNextPeriod = DateUtil.diffDays(today, nextCycle.periodStart);
    summary.daysUntilOvulation = DateUtil.diffDays(today, summary.nextOvulationDate);
    summary.calibratedByLh = currentCycle.calibratedByLh;
    summary.calibratedByBbt = currentCycle.calibratedByBbt;
    summary.ovulationCycleDay = CycleEngine.clamp(
      DateUtil.diffDays(anchor.startDate, currentCycle.ovulationDate) + 1,
      periodLen + 1,
      cycleLen
    );
    summary.ringProgress = CycleEngine.clamp(summary.cycleDay / cycleLen, 0.04, 1.0);

    // 1. 判断今日是否处于已记录的经期中
    for (let i = normalized.length - 1; i >= 0; i--) {
      const p: PeriodRecord = normalized[i];
      if (DateUtil.compareDates(today, p.startDate) >= 0 && DateUtil.compareDates(today, p.endDate) <= 0) {
        const dayIdx: number = DateUtil.diffDays(p.startDate, today) + 1;
        const remain: number = DateUtil.diffDays(today, p.endDate);
        summary.isInPeriod = true;
        summary.activePeriodId = p.id;
        summary.currentPeriodDay = dayIdx;
        summary.phase = CyclePhase.PERIOD;
        summary.phaseLabel = '经期中';
        summary.maskedPhaseLabel = '暖休期';
        summary.headline = `第 ${dayIdx} 天`;
        summary.maskedHeadline = `暖休 第${dayIdx}天`;
        summary.subline = remain > 0
          ? `预计还有 ${remain} 天结束 · 注意保暖休息`
          : (p.isConfirmedEnd ? '已标记今日经期结束 · 好好休养' : '预计今日接近尾声 · 记得标记结束');
        summary.maskedSubline = remain > 0
          ? `距下阶段约 ${remain} 天`
          : (p.isConfirmedEnd ? '本阶段已平稳收尾' : '今日状态平稳');
        summary.conceptionChance = '极低';
        summary.accentHex = CORAL_HEX;
        return summary;
      }
    }

    // 2. 经期推迟判断（today 已超过预计下次经期日）
    if (summary.daysUntilNextPeriod < 0) {
      const delayDays: number = Math.abs(summary.daysUntilNextPeriod);
      summary.phase = CyclePhase.DELAYED;
      summary.phaseLabel = '经期推迟';
      summary.maskedPhaseLabel = '节律顺延';
      summary.headline = `推迟 ${delayDays} 天`;
      summary.maskedHeadline = `顺延 +${delayDays}天`;
      summary.dpo = DateUtil.diffDays(currentCycle.ovulationDate, today);
      if (settings.mode === TrackingMode.CONCEPTION) {
        summary.subline = `排卵后第 ${summary.dpo} 天 · 可使用早孕试纸晨尿检测`;
        summary.conceptionChance = '待测好孕';
      } else {
        summary.subline = '作息压力可能影响周期，来了可随时一键记录';
        summary.conceptionChance = '较低';
      }
      summary.maskedSubline = `当前周期第 ${summary.cycleDay} 天`;
      summary.accentHex = CORAL_HEX;
      summary.ringProgress = 1.0;
      return summary;
    }

    // 3. 排卵日判断
    if (today === currentCycle.ovulationDate) {
      summary.phase = CyclePhase.OVULATION;
      summary.phaseLabel = currentCycle.calibratedByLh
        ? '排卵日 · 试纸校准'
        : (currentCycle.calibratedByBbt ? '排卵日 · 体温校准' : '预计排卵日');
      summary.maskedPhaseLabel = '核心节点';
      summary.headline = settings.mode === TrackingMode.CONCEPTION ? '黄金受孕日' : '今日排卵';
      summary.maskedHeadline = '关键日';
      summary.subline = settings.mode === TrackingMode.CONCEPTION
        ? '受孕几率最高窗口，建议结合排卵试纸与基础体温'
        : `距下次经期还有 ${summary.daysUntilNextPeriod} 天`;
      summary.maskedSubline = `距下轮节点 ${summary.daysUntilNextPeriod} 天`;
      summary.conceptionChance = '极高';
      summary.accentHex = AMBER_HEX;
      return summary;
    }

    // 4. 易孕期窗口判断
    if (
      DateUtil.compareDates(today, currentCycle.fertileStart) >= 0 &&
      DateUtil.compareDates(today, currentCycle.fertileEnd) <= 0
    ) {
      const isPeak: boolean =
        DateUtil.compareDates(today, currentCycle.peakStart) >= 0 &&
        DateUtil.compareDates(today, currentCycle.peakEnd) <= 0;
      summary.phase = CyclePhase.FERTILE;
      if (isPeak && currentCycle.calibratedByLh) {
        summary.phaseLabel = '易孕高峰 · 试纸校准';
      } else if (isPeak && currentCycle.calibratedByBbt) {
        summary.phaseLabel = '易孕高峰 · 体温校准';
      } else {
        summary.phaseLabel = isPeak ? '易孕高峰期' : '易孕期';
      }
      summary.maskedPhaseLabel = '活力期';
      if (settings.mode === TrackingMode.CONCEPTION) {
        summary.headline = summary.daysUntilOvulation > 0
          ? `距排卵 ${summary.daysUntilOvulation} 天`
          : '易孕窗口尾声';
        summary.subline = isPeak
          ? '黄金受孕窗口 · 可安排同房并监测 LH 强阳'
          : '受孕几率逐步升高 · 建议坚持晨起测基础体温';
      } else {
        summary.headline = `距经期 ${summary.daysUntilNextPeriod} 天`;
        summary.subline = summary.daysUntilOvulation > 0
          ? `当前易孕期 · 预计 ${summary.daysUntilOvulation} 天后排卵`
          : '当前仍处于易孕窗口 · 预计下次经期 ' + DateUtil.formatShortChinese(nextCycle.periodStart);
      }
      summary.maskedHeadline = `距节点 ${summary.daysUntilNextPeriod} 天`;
      summary.maskedSubline = `周期第 ${summary.cycleDay} 天`;
      summary.conceptionChance = isPeak ? '很高' : '较高';
      summary.accentHex = SAGE_HEX;
      return summary;
    }

    // 5. 卵泡期（经期后至易孕期前）
    if (DateUtil.compareDates(today, currentCycle.fertileStart) < 0) {
      const daysToFertile: number = DateUtil.diffDays(today, currentCycle.fertileStart);
      summary.phase = CyclePhase.FOLLICULAR;
      summary.phaseLabel = settings.mode === TrackingMode.CONCEPTION ? '卵泡蓄力期' : '卵泡期 · 安全期';
      summary.maskedPhaseLabel = '平稳期';
      summary.headline = settings.mode === TrackingMode.CONCEPTION
        ? `距易孕 ${daysToFertile} 天`
        : `距经期 ${summary.daysUntilNextPeriod} 天`;
      summary.maskedHeadline = `距节点 ${summary.daysUntilNextPeriod} 天`;
      summary.subline = settings.mode === TrackingMode.CONCEPTION
        ? `预计 ${DateUtil.formatShortChinese(currentCycle.ovulationDate)} 排卵 · 坚持测基础体温建立基线`
        : `预计下次经期 ${DateUtil.formatShortChinese(nextCycle.periodStart)}`;
      summary.maskedSubline = `周期第 ${summary.cycleDay} 天`;
      summary.conceptionChance = '较低';
      summary.accentHex = STONE_HEX;
      return summary;
    }

    // 6. 黄体期（排卵后至下次经期前）
    const dpo: number = DateUtil.diffDays(currentCycle.ovulationDate, today);
    summary.dpo = dpo > 0 ? dpo : 1;
    summary.phase = CyclePhase.LUTEAL;
    summary.phaseLabel = settings.mode === TrackingMode.CONCEPTION
      ? `黄体期 · DPO ${summary.dpo}`
      : '黄体期 · 安全期';
    summary.maskedPhaseLabel = '静养期';
    summary.headline = summary.daysUntilNextPeriod === 0
      ? '预计今日来潮'
      : `距经期 ${summary.daysUntilNextPeriod} 天`;
    summary.maskedHeadline = summary.daysUntilNextPeriod === 0
      ? '今日临近节点'
      : `距节点 ${summary.daysUntilNextPeriod} 天`;

    if (settings.mode === TrackingMode.CONCEPTION) {
      const daysToTest: number = 12 - summary.dpo;
      summary.subline = daysToTest > 0
        ? `排卵后第 ${summary.dpo} 天 · 距建议测早孕还有 ${daysToTest} 天`
        : `排卵后第 ${summary.dpo} 天 · 体温若持续高位可测早孕`;
      summary.conceptionChance = '等待开奖';
    } else {
      summary.subline = `预计 ${DateUtil.formatShortChinese(nextCycle.periodStart)} 迎来下次经期`;
      summary.conceptionChance = '较低';
    }
    summary.maskedSubline = `周期第 ${summary.cycleDay} 天`;
    summary.accentHex = STONE_HEX;
    return summary;
  }

  /**
   * 构建 6x7（42 格，周一起始）月视图日历数据
   */
  static buildMonthCalendar(
    year: number,
    month: number,
    periods: PeriodRecord[],
    logs: DailyLog[],
    settings: UserSettings,
    today: string
  ): DayCalendarInfo[] {
    const normalized: PeriodRecord[] = CycleEngine.normalizePeriods(periods);
    const predictions: PredictedCycle[] = CycleEngine.generatePredictions(normalized, logs, settings, today, 8);

    const logMap: Map<string, DailyLog> = new Map<string, DailyLog>();
    for (let i = 0; i < logs.length; i++) {
      logMap.set(logs[i].date, logs[i]);
    }

    const firstOfMonth: string = DateUtil.formatDateParts(year, month, 1);
    const leadOffset: number = DateUtil.weekdayMondayFirst(firstOfMonth);
    const gridStart: string = DateUtil.addDays(firstOfMonth, -leadOffset);
    const showFertile: boolean = settings.mode === TrackingMode.CONCEPTION || settings.showFertileInPeriodMode;

    const cells: DayCalendarInfo[] = [];
    for (let idx = 0; idx < 42; idx++) {
      const dateStr: string = DateUtil.addDays(gridStart, idx);
      const parts = DateUtil.parseDateParts(dateStr);
      const cell: DayCalendarInfo = new DayCalendarInfo(
        dateStr,
        parts.day,
        parts.year === year && parts.month === month,
        dateStr === today
      );

      // 已记录经期
      for (let i = 0; i < normalized.length; i++) {
        const p: PeriodRecord = normalized[i];
        if (DateUtil.compareDates(dateStr, p.startDate) >= 0 && DateUtil.compareDates(dateStr, p.endDate) <= 0) {
          cell.isRecordedPeriod = true;
          cell.isPeriodStart = dateStr === p.startDate;
          cell.isPeriodEnd = dateStr === p.endDate;
          break;
        }
      }

      // 预测经期、易孕期与排卵日
      for (let i = 0; i < predictions.length; i++) {
        const pred: PredictedCycle = predictions[i];
        if (
          pred.cycleIndex >= 1 &&
          !cell.isRecordedPeriod &&
          DateUtil.compareDates(dateStr, pred.periodStart) >= 0 &&
          DateUtil.compareDates(dateStr, pred.periodEnd) <= 0
        ) {
          cell.isPredictedPeriod = true;
        }
        if (showFertile && !cell.isRecordedPeriod) {
          if (dateStr === pred.ovulationDate) {
            cell.isOvulation = true;
            cell.isFertile = true;
            cell.isPeakFertile = true;
          } else if (
            DateUtil.compareDates(dateStr, pred.fertileStart) >= 0 &&
            DateUtil.compareDates(dateStr, pred.fertileEnd) <= 0
          ) {
            cell.isFertile = true;
            if (
              DateUtil.compareDates(dateStr, pred.peakStart) >= 0 &&
              DateUtil.compareDates(dateStr, pred.peakEnd) <= 0
            ) {
              cell.isPeakFertile = true;
            }
          }
        }
      }

      // 历史周期的回顾排卵估算（仅针对有历史周期且未落在经期内）
      if (showFertile && !cell.isRecordedPeriod && !cell.isFertile && normalized.length >= 2) {
        const luteal: number = CycleEngine.clamp(settings.lutealPhaseLength, 11, 16);
        for (let i = 1; i < normalized.length; i++) {
          const histOvul: string = DateUtil.addDays(normalized[i].startDate, -luteal);
          if (dateStr === histOvul) {
            cell.isOvulation = true;
            cell.isFertile = true;
            break;
          }
          if (
            DateUtil.compareDates(dateStr, DateUtil.addDays(histOvul, -5)) >= 0 &&
            DateUtil.compareDates(dateStr, DateUtil.addDays(histOvul, 1)) <= 0
          ) {
            cell.isFertile = true;
            break;
          }
        }
      }

      const dayLog: DailyLog | undefined = logMap.get(dateStr);
      if (dayLog !== undefined && dayLog.hasAnyContent()) {
        cell.hasLog = true;
        cell.intimacy = dayLog.intimacy;
        cell.hasBbt = dayLog.bbtTemp >= 35.0;
        cell.lhResult = dayLog.lhResult;
        cell.flowLevel = dayLog.flowLevel;
      }

      cells.push(cell);
    }

    return cells;
  }

  /**
   * 统计与趋势分析（周期规律度、历史列表、当前周期 BBT + LH 曲线数据）
   */
  static computeStats(
    periods: PeriodRecord[],
    logs: DailyLog[],
    settings: UserSettings,
    today: string
  ): CycleStats {
    const stats: CycleStats = new CycleStats();
    const normalized: PeriodRecord[] = CycleEngine.normalizePeriods(periods);
    stats.averageCycleLength = CycleEngine.computeWeightedCycleLength(normalized, settings.defaultCycleLength);
    stats.averagePeriodLength = CycleEngine.computeAveragePeriodLength(normalized, settings.defaultPeriodLength);

    const validCycles: number[] = [];
    const history: CycleHistoryItem[] = [];

    for (let i = 0; i < normalized.length; i++) {
      const curr: PeriodRecord = normalized[i];
      const pLen: number = DateUtil.diffDays(curr.startDate, curr.endDate) + 1;
      let cLen: number = 0;
      if (i + 1 < normalized.length) {
        cLen = DateUtil.diffDays(curr.startDate, normalized[i + 1].startDate);
        if (cLen >= MIN_VALID_CYCLE && cLen <= MAX_VALID_CYCLE) {
          validCycles.push(cLen);
        }
      }
      history.push(new CycleHistoryItem(curr.id, curr.startDate, curr.endDate, pLen, cLen));
    }

    // 倒序供展示（最近周期排最前）
    history.reverse();
    stats.history = history;
    stats.completedCyclesCount = validCycles.length;

    if (validCycles.length > 0) {
      let minVal: number = validCycles[0];
      let maxVal: number = validCycles[0];
      let sum: number = 0;
      for (let i = 0; i < validCycles.length; i++) {
        if (validCycles[i] < minVal) {
          minVal = validCycles[i];
        }
        if (validCycles[i] > maxVal) {
          maxVal = validCycles[i];
        }
        sum += validCycles[i];
      }
      stats.shortestCycle = minVal;
      stats.longestCycle = maxVal;

      const mean: number = sum / validCycles.length;
      let varianceSum: number = 0;
      for (let i = 0; i < validCycles.length; i++) {
        const d: number = validCycles[i] - mean;
        varianceSum += d * d;
      }
      const stdDev: number = Math.sqrt(varianceSum / validCycles.length);
      if (validCycles.length === 1) {
        stats.regularityLabel = '持续观察中';
        stats.regularityScore = 82;
      } else if (stdDev <= 2.5) {
        stats.regularityLabel = '非常规律';
        stats.regularityScore = Math.round(CycleEngine.clamp(98 - stdDev * 4, 86, 98));
      } else if (stdDev <= 5.0) {
        stats.regularityLabel = '基本规律';
        stats.regularityScore = Math.round(CycleEngine.clamp(85 - (stdDev - 2.5) * 6, 68, 85));
      } else {
        stats.regularityLabel = '略有波动';
        stats.regularityScore = Math.round(CycleEngine.clamp(65 - (stdDev - 5.0) * 4, 42, 65));
      }
    }

    // 构建当前周期的 BBT 与 LH 趋势点
    const predictions: PredictedCycle[] = CycleEngine.generatePredictions(normalized, logs, settings, today, 2);
    const windowStart: string = normalized.length > 0
      ? CycleEngine.findAnchorPeriod(normalized, today).startDate
      : DateUtil.addDays(today, -27);
    const windowSpan: number = Math.max(stats.averageCycleLength, 28);
    const points: BbtPoint[] = CycleEngine.collectCycleBbtPoints(windowStart, windowSpan + 4, logs);

    if (predictions.length > 0) {
      const currPred: PredictedCycle = predictions[0];
      for (let i = 0; i < points.length; i++) {
        const pt: BbtPoint = points[i];
        if (pt.date === currPred.ovulationDate) {
          pt.isOvulation = true;
          pt.isFertile = true;
        } else if (
          DateUtil.compareDates(pt.date, currPred.fertileStart) >= 0 &&
          DateUtil.compareDates(pt.date, currPred.fertileEnd) <= 0
        ) {
          pt.isFertile = true;
        }
      }
    }

    stats.bbtPoints = points;
    const shift: BbtShiftResult = CycleEngine.detectBbtShift(points);
    if (shift.detected) {
      stats.bbtCoverline = shift.coverline;
      stats.bbtShiftDate = shift.shiftDate;
    }

    return stats;
  }

  /**
   * 生成桌面万能卡片快照（严格尊重隐私脱敏设置）
   */
  static buildWidgetSnapshot(summary: CycleSummary, settings: UserSettings): WidgetSnapshot {
    const masked: boolean = settings.widgetPrivacyMask;
    let bgTint: string = STONE_SOFT_HEX;
    if (summary.phase === CyclePhase.PERIOD || summary.phase === CyclePhase.DELAYED) {
      bgTint = CORAL_SOFT_HEX;
    } else if (summary.phase === CyclePhase.FERTILE) {
      bgTint = SAGE_SOFT_HEX;
    } else if (summary.phase === CyclePhase.OVULATION) {
      bgTint = AMBER_SOFT_HEX;
    }

    const modeTag: string = masked
      ? '素月日历'
      : (settings.mode === TrackingMode.CONCEPTION ? '备孕模式' : '经期守护');

    const cycleDayText: string = summary.cycleDay > 0
      ? `第 ${summary.cycleDay}/${summary.cycleLength} 天`
      : '本地离线';

    let nextMilestone: string = '点击记录开启预测';
    if (summary.nextPeriodDate.length > 0) {
      if (summary.phase === CyclePhase.DELAYED) {
        nextMilestone = masked
          ? `原节点 ${DateUtil.formatShortChinese(summary.nextPeriodDate)}`
          : `原预计 ${DateUtil.formatShortChinese(summary.nextPeriodDate)}`;
      } else if (masked) {
        nextMilestone = `下次节点 ${DateUtil.formatShortChinese(summary.nextPeriodDate)}`;
      } else if (settings.mode === TrackingMode.CONCEPTION && summary.daysUntilOvulation >= 0 && summary.daysUntilOvulation <= 14) {
        nextMilestone = `预计排卵 ${DateUtil.formatShortChinese(summary.nextOvulationDate)}`;
      } else {
        nextMilestone = `预计经期 ${DateUtil.formatShortChinese(summary.nextPeriodDate)}`;
      }
    }

    let shortPhaseTitle: string = summary.phaseLabel;
    if (!masked) {
      if (summary.phase === CyclePhase.OVULATION) {
        shortPhaseTitle = '排卵日';
      } else if (summary.phase === CyclePhase.FERTILE) {
        shortPhaseTitle = summary.phaseLabel.indexOf('高峰') >= 0 ? '易孕高峰' : '易孕期';
      } else if (summary.phase === CyclePhase.FOLLICULAR) {
        shortPhaseTitle = '卵泡期';
      } else if (summary.phase === CyclePhase.LUTEAL) {
        shortPhaseTitle = summary.dpo > 0 ? `DPO ${summary.dpo}` : '黄体期';
      }
    }

    return new WidgetSnapshot(
      masked ? summary.maskedPhaseLabel : shortPhaseTitle,
      masked ? summary.maskedHeadline : summary.headline,
      masked ? summary.maskedSubline : summary.subline,
      summary.accentHex,
      bgTint,
      modeTag,
      cycleDayText,
      Math.round(summary.ringProgress * 100),
      nextMilestone,
      masked,
      summary.today
    );
  }

  private static findAnchorPeriod(normalized: PeriodRecord[], today: string): PeriodRecord {
    for (let i = normalized.length - 1; i >= 0; i--) {
      if (DateUtil.compareDates(normalized[i].startDate, today) <= 0) {
        return normalized[i];
      }
    }
    return normalized[0];
  }

  private static filterOccurredPeriods(normalized: PeriodRecord[], today: string): PeriodRecord[] {
    const past: PeriodRecord[] = [];
    for (let i = 0; i < normalized.length; i++) {
      if (DateUtil.compareDates(normalized[i].startDate, today) <= 0) {
        past.push(normalized[i]);
      }
    }
    return past.length > 0 ? past : normalized;
  }

  private static collectCycleBbtPoints(
    cycleStart: string,
    maxDays: number,
    logs: DailyLog[]
  ): BbtPoint[] {
    const pts: BbtPoint[] = [];
    const sorted: DailyLog[] = logs.slice();
    sorted.sort((a: DailyLog, b: DailyLog): number => DateUtil.compareDates(a.date, b.date));
    for (let i = 0; i < sorted.length; i++) {
      const log: DailyLog = sorted[i];
      const offset: number = DateUtil.diffDays(cycleStart, log.date);
      if (offset >= 0 && offset < maxDays && (log.bbtTemp >= 35.0 || log.lhResult !== LhTestResult.NONE)) {
        pts.push(new BbtPoint(
          log.date,
          log.bbtTemp,
          offset + 1,
          log.lhResult,
          false,
          false,
          log.intimacy
        ));
      }
    }
    return pts;
  }

  private static clamp(val: number, min: number, max: number): number {
    if (val < min) {
      return min;
    }
    if (val > max) {
      return max;
    }
    return val;
  }
}
