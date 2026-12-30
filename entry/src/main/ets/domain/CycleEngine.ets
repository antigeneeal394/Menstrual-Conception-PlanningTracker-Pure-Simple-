import {
  BbtPoint,
  BbtShiftResult,
  BloodColor,
  BloodMetaHelper,
  BloodTexture,
  CycleDeviationItem,
  CycleHistoryItem,
  CyclePhase,
  CyclePhaseBarItem,
  CycleStats,
  CycleSummary,
  DailyLog,
  DayCalendarInfo,
  HabitStatsSummary,
  HealthCheckItem,
  HealthCheckStatus,
  IntimacyType,
  LhTestResult,
  LogLabelHelper,
  PeriodRecord,
  PredictedCycle,
  SYMPTOM_OPTIONS,
  SymptomFrequencyItem,
  TrackingMode,
  UserSettings,
  WidgetSnapshot
} from '../model/CycleModels';
import { ThemePalette, ThemeRegistry } from '../theme/AppTheme';
import { DateParts, DateUtil } from './DateUtil';

const MIN_VALID_CYCLE: number = 15;
const MAX_VALID_CYCLE: number = 90;
const MIN_VALID_PERIOD: number = 2;
const MAX_VALID_PERIOD: number = 10;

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
          updated.push(new PeriodRecord(`p_${DateUtil.addDays(date, 1)}_${Date.now()}_s`, DateUtil.addDays(date, 1), p.endDate, true, ''));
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
      return CycleEngine.clamp(Math.round(fallback), 20, 60);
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
   * 寻找连续 6 天低温基线后出现连续 3 天升温（前两日 >= 基线+0.15℃、第 3 日 >= 基线+0.20℃）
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

    const eps: number = 1e-6;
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
      if (t1 + eps >= maxLow + 0.15 && t2 + eps >= maxLow + 0.15 && t3 + eps >= maxLow + 0.2) {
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
    const currentPeriodStart: string = anchor.startDate;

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

    // 如果经过 LH/BBT 校准，下次预计经期相应更新为 currentOvulation + lutealLen；
    // 保持 predictions[1] 为真实预计经期日（即使超期 > 60 天也不前跳，防止推迟态被误判为黄体期/易孕期）
    const nextPeriodStart: string = (calibratedByLh || calibratedByBbt)
      ? DateUtil.addDays(currentOvulation, lutealLen)
      : DateUtil.addDays(currentPeriodStart, cycleLen);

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
   * 估算指定日期的受孕几率百分比（0 ~ 33，遵循生殖医学排卵窗分布参考）
   */
  static estimateConceptionRate(
    date: string,
    isRecordedPeriod: boolean,
    predictions: PredictedCycle[]
  ): number {
    if (predictions.length === 0) {
      return 0;
    }
    if (isRecordedPeriod) {
      return 1;
    }
    let bestRate: number = 2;
    let inPredictedPeriod: boolean = false;
    for (let i = 0; i < predictions.length; i++) {
      const pred: PredictedCycle = predictions[i];
      const offset: number = DateUtil.diffDays(pred.ovulationDate, date);
      let candidate: number = 2;
      if (offset === 0) {
        candidate = pred.calibratedByLh ? 33 : 30;
      } else if (offset === -1) {
        candidate = pred.calibratedByLh ? 31 : 28;
      } else if (offset === -2) {
        candidate = 25;
      } else if (offset === -3) {
        candidate = 16;
      } else if (offset === -4) {
        candidate = 11;
      } else if (offset === -5) {
        candidate = 8;
      } else if (offset === 1) {
        candidate = 14;
      } else if (
        pred.cycleIndex >= 1 &&
        DateUtil.compareDates(date, pred.periodStart) >= 0 &&
        DateUtil.compareDates(date, pred.periodEnd) <= 0
      ) {
        inPredictedPeriod = true;
        candidate = 1;
      }
      if (candidate > bestRate) {
        bestRate = candidate;
      }
    }
    return (bestRate === 2 && inPredictedPeriod) ? 1 : bestRate;
  }

  /**
   * 根据孕周返回离线宝宝果蔬大小比喻（4~40 周）
   */
  static getBabySizeMetaphor(week: number): string {
    if (week < 4) {
      return '宝宝是一颗正在着床的小种子';
    }
    if (week <= 5) {
      return '宝宝像一颗小芝麻粒';
    }
    if (week <= 6) {
      return '宝宝像一颗小扁豆';
    }
    if (week <= 7) {
      return '宝宝像一颗蓝莓';
    }
    if (week <= 8) {
      return '宝宝像一颗树莓';
    }
    if (week <= 9) {
      return '宝宝像一颗圣女果';
    }
    if (week <= 10) {
      return '宝宝像一颗金橘';
    }
    if (week <= 12) {
      return '宝宝像一颗小青柠';
    }
    if (week <= 14) {
      return '宝宝像一颗小柠檬';
    }
    if (week <= 16) {
      return '宝宝像一颗牛油果';
    }
    if (week <= 18) {
      return '宝宝像一颗甜椒';
    }
    if (week <= 20) {
      return '宝宝像一根小香蕉';
    }
    if (week <= 24) {
      return '宝宝像一根甜玉米';
    }
    if (week <= 28) {
      return '宝宝像一颗紫茄子';
    }
    if (week <= 32) {
      return '宝宝像一颗小椰子';
    }
    if (week <= 36) {
      return '宝宝像一颗香甜蜜瓜';
    }
    return '宝宝像一颗饱满的小西瓜';
  }

  /**
   * 计算“今日”周期核心总览（驱动首页圆环、孕期守护、备孕 DPO、受孕几率与桌面卡片）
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
    const todayLog: DailyLog | null = CycleEngine.findLogByDate(logs, today);
    const defaultPalette: ThemePalette = ThemeRegistry.defaultLight();

    // 0. 好孕守护（孕期模式）
    if (settings.mode === TrackingMode.PREGNANCY) {
      let lmpDate: string = DateUtil.addDays(today, -42);
      if (DateUtil.isValidDateString(settings.pregnancyLmpDate)) {
        lmpDate = settings.pregnancyLmpDate;
      } else if (occurred.length > 0) {
        lmpDate = CycleEngine.findAnchorPeriod(occurred, today).startDate;
      }

      const rawDays: number = DateUtil.diffDays(lmpDate, today);
      const gestDays: number = CycleEngine.clamp(rawDays, 0, 294);
      const weeks: number = Math.floor(gestDays / 7);
      const remDays: number = gestDays % 7;
      const dueDate: string = DateUtil.addDays(lmpDate, 280);
      const daysUntilDue: number = DateUtil.diffDays(today, dueDate);
      const trimester: string = weeks < 13 ? '孕早期' : (weeks < 28 ? '孕中期' : '孕晚期');
      const babySize: string = CycleEngine.getBabySizeMetaphor(weeks);

      summary.phase = CyclePhase.PREGNANCY;
      summary.gestationWeeks = weeks;
      summary.gestationDaysRemainder = remDays;
      summary.dueDate = dueDate;
      summary.daysUntilDue = daysUntilDue;
      summary.babySizeText = babySize;
      summary.trimesterLabel = trimester;
      summary.phaseLabel = `${trimester} · 好孕守护`;
      summary.maskedPhaseLabel = '安养期';
      summary.headline = remDays > 0 ? `孕 ${weeks} 周 + ${remDays} 天` : `孕 ${weeks} 周`;
      summary.maskedHeadline = `安养 第${weeks}周`;
      summary.subline = daysUntilDue > 0
        ? `距预产期还有 ${daysUntilDue} 天 · ${babySize}`
        : (daysUntilDue === 0 ? '今日预产期 · 祝母婴平安顺遂' : `已过预产期 ${Math.abs(daysUntilDue)} 天 · 请遵医嘱按时产检`);
      summary.maskedSubline = daysUntilDue > 0
        ? `距目标节点 ${daysUntilDue} 天`
        : '已进入临近阶段';
      summary.conceptionChance = '好孕守护中';
      summary.conceptionRatePercent = 0;
      summary.ringProgress = CycleEngine.clamp(gestDays / 280, 0.04, 1.0);
      summary.accentHex = defaultPalette.sage;

      if (weeks < 13) {
        summary.dailyTipTitle = '孕早期安胎小贴士';
        summary.dailyTipBody = `${babySize}。坚持每日补充叶酸、规律作息，孕 11~13 周记得预约 NT 检查与建档。`;
      } else if (weeks < 28) {
        summary.dailyTipTitle = '孕中期成长小贴士';
        summary.dailyTipBody = `${babySize}。此时胎宝成长迅速，可均衡补充优质蛋白与钙铁，留意 20~24 周大排畸与糖耐量检查。`;
      } else {
        summary.dailyTipTitle = '孕晚期待产小贴士';
        summary.dailyTipBody = `${babySize}。建议每日定时数胎动、左侧卧位舒缓疲劳，提前整理好待产包并按时胎心监护。`;
      }

      if (settings.folicReminderEnabled && weeks <= 14 && (todayLog === null || !todayLog.folicAcidTaken)) {
        summary.reminderBannerText = '孕早期贴心提醒：今日叶酸尚未打卡，坚持规律补充守护宝宝发育';
      } else if (weeks >= 11 && weeks <= 13) {
        summary.reminderBannerText = '产检节点提醒：孕 11~13 周为 NT 筛查与医院建档窗口期';
      } else if (weeks >= 20 && weeks <= 24) {
        summary.reminderBannerText = '产检节点提醒：孕 20~24 周建议安排系统排畸 B 超检查';
      } else if (weeks >= 36) {
        summary.reminderBannerText = '待产节点提醒：孕 36 周起建议每周产检与胎心监护，留意宫缩信号';
      }
      CycleEngine.populatePregnancyPhaseSegments(summary);
      return summary;
    }

    if (normalized.length === 0) {
      return summary;
    }

    const predictions: PredictedCycle[] = CycleEngine.generatePredictions(normalized, logs, settings, today, 3);
    const currentCycle: PredictedCycle = predictions[0];
    const nextCycle: PredictedCycle = predictions[1];
    const anchor: PeriodRecord = CycleEngine.findAnchorPeriod(normalized, today);

    const cycleDay: number = DateUtil.diffDays(anchor.startDate, today) + 1;
    summary.cycleDay = cycleDay > 0 ? cycleDay : 1;
    summary.predictionSpreadDays = CycleEngine.computePredictionSpreadDays(normalized, today);
    summary.nextPeriodDate = nextCycle.periodStart;
    const isCurrentOvulationTarget: boolean = DateUtil.compareDates(today, currentCycle.ovulationDate) <= 0;
    summary.nextOvulationDate = isCurrentOvulationTarget
      ? currentCycle.ovulationDate
      : nextCycle.ovulationDate;
    summary.daysUntilNextPeriod = DateUtil.diffDays(today, nextCycle.periodStart);
    summary.daysUntilOvulation = DateUtil.diffDays(today, summary.nextOvulationDate);
    summary.calibratedByLh = isCurrentOvulationTarget && currentCycle.calibratedByLh;
    summary.calibratedByBbt = isCurrentOvulationTarget && currentCycle.calibratedByBbt;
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
        summary.conceptionRatePercent = 1;
        summary.accentHex = defaultPalette.coral;
        CycleEngine.populateTipsAndReminders(summary, todayLog, settings);
        return summary;
      }
    }

    summary.conceptionRatePercent = CycleEngine.estimateConceptionRate(today, false, predictions);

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
      summary.accentHex = defaultPalette.coral;
      summary.ringProgress = 1.0;
      CycleEngine.populateTipsAndReminders(summary, todayLog, settings);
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
      summary.accentHex = defaultPalette.amber;
      CycleEngine.populateTipsAndReminders(summary, todayLog, settings);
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
      summary.accentHex = defaultPalette.sage;
      CycleEngine.populateTipsAndReminders(summary, todayLog, settings);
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
      summary.accentHex = defaultPalette.stone;
      CycleEngine.populateTipsAndReminders(summary, todayLog, settings);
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
    summary.accentHex = defaultPalette.stone;
    CycleEngine.populateTipsAndReminders(summary, todayLog, settings);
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
    const occurred: PeriodRecord[] = CycleEngine.filterOccurredPeriods(normalized, today);
    const cycleLen: number = CycleEngine.computeWeightedCycleLength(occurred, settings.defaultCycleLength);
    const firstOfMonth: string = DateUtil.formatDateParts(year, month, 1);
    const leadOffset: number = DateUtil.weekdayMondayFirst(firstOfMonth);
    const gridStart: string = DateUtil.addDays(firstOfMonth, -leadOffset);
    const gridEnd: string = DateUtil.addDays(gridStart, 41);

    // 即使当前已超期 > 60 天，predictions[1] 仍保持真实逾期日；这里按需扩充预测周期数，确保未来月份日历仍连贯显示预测
    let futureCycles: number = 8;
    if (normalized.length > 0) {
      const anchor: PeriodRecord = CycleEngine.findAnchorPeriod(normalized, today);
      const maxSpan: number = Math.max(
        DateUtil.diffDays(anchor.startDate, today),
        DateUtil.diffDays(anchor.startDate, gridEnd)
      );
      if (maxSpan > 0) {
        const needed: number = Math.ceil(maxSpan / cycleLen) + 2;
        if (needed > futureCycles) {
          futureCycles = Math.min(60, needed);
        }
      }
    }
    const predictions: PredictedCycle[] = CycleEngine.generatePredictions(normalized, logs, settings, today, futureCycles);

    const logMap: Map<string, DailyLog> = new Map<string, DailyLog>();
    for (let i = 0; i < logs.length; i++) {
      logMap.set(logs[i].date, logs[i]);
    }

    const isPregnancy: boolean = settings.mode === TrackingMode.PREGNANCY;
    const showFertile: boolean = !isPregnancy && (settings.mode === TrackingMode.CONCEPTION || settings.showFertileInPeriodMode);

    const cells: DayCalendarInfo[] = [];
    for (let idx = 0; idx < 42; idx++) {
      const dateStr: string = DateUtil.addDays(gridStart, idx);
      const parts: DateParts = DateUtil.parseDateParts(dateStr);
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
          break;
        }
      }

      // 预测经期、易孕期与排卵日（孕期模式不叠加未来经期预测）
      if (!isPregnancy) {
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
      }

      // 历史周期的回顾排卵估算（仅针对间隔 >= 15 天的正常周期且未落在经期内）
      if (showFertile && !cell.isRecordedPeriod && !cell.isFertile && normalized.length >= 2) {
        const luteal: number = CycleEngine.clamp(settings.lutealPhaseLength, 11, 16);
        for (let i = 1; i < normalized.length; i++) {
          if (DateUtil.diffDays(normalized[i - 1].startDate, normalized[i].startDate) < MIN_VALID_CYCLE) {
            continue;
          }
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

      cell.conceptionRate = !showFertile
        ? 0
        : CycleEngine.estimateConceptionRate(dateStr, cell.isRecordedPeriod, predictions);

      const dayLog: DailyLog | undefined = logMap.get(dateStr);
      if (dayLog !== undefined && dayLog.hasAnyContent()) {
        cell.intimacy = dayLog.intimacy;
        cell.hasBbt = dayLog.bbtTemp >= 35.0 && dayLog.bbtTemp <= 40.0;
        cell.lhResult = dayLog.lhResult;
        cell.flowLevel = dayLog.flowLevel;
        cell.folicAcidTaken = dayLog.folicAcidTaken;
        cell.waterCups = dayLog.waterCups;
        cell.bloodColor = dayLog.bloodColor;
        cell.bloodTexture = dayLog.bloodTexture;
        cell.painLevel = dayLog.painLevel;
      }

      cells.push(cell);
    }

    return cells;
  }

  /**
   * 统计与趋势分析（周期规律度、4 维健康体检报告、高频体感 Top、习惯统计、经血观察与 BBT 曲线）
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

    let earliest: string = '';
    for (let i = 0; i < normalized.length; i++) {
      if (earliest.length === 0 || DateUtil.compareDates(normalized[i].startDate, earliest) < 0) {
        earliest = normalized[i].startDate;
      }
    }
    let loggedDays: number = 0;
    for (let i = 0; i < logs.length; i++) {
      if (logs[i].hasAnyContent()) {
        loggedDays++;
        if (earliest.length === 0 || DateUtil.compareDates(logs[i].date, earliest) < 0) {
          earliest = logs[i].date;
        }
      }
    }
    stats.earliestRecordDate = earliest;
    stats.totalLoggedDays = loggedDays;

    stats.habits = CycleEngine.buildHabitSummary(logs, today);
    stats.symptomTop = CycleEngine.buildSymptomTop(logs, normalized, settings);
    stats.healthChecks = CycleEngine.buildHealthChecks(stats, normalized.length);
    CycleEngine.populateBloodObservationStats(stats, logs, normalized, today);
    stats.deviations = CycleEngine.computeDeviations(stats, normalized, logs, settings, today);

    return stats;
  }

  private static populateBloodObservationStats(
    stats: CycleStats,
    logs: DailyLog[],
    normalized: PeriodRecord[],
    today: string
  ): void {
    const start90: string = DateUtil.addDays(today, -90);
    let bloodCount: number = 0;
    let attentionCount: number = 0;
    let spottingCount: number = 0;
    let painCount: number = 0;
    let latestDate: string = '';
    let latestDesc: string = '';

    for (let i = 0; i < logs.length; i++) {
      const log: DailyLog = logs[i];
      if (DateUtil.compareDates(log.date, start90) < 0 || DateUtil.compareDates(log.date, today) > 0) {
        continue;
      }
      if (log.painLevel > 0) {
        painCount++;
      }
      if (
        normalized.length > 0 &&
        !CycleEngine.isDateInPeriods(log.date, normalized) &&
        (log.flowLevel > 0 || log.bloodColor !== BloodColor.NONE)
      ) {
        spottingCount++;
      }
      if (log.bloodColor !== BloodColor.NONE || log.bloodTexture !== BloodTexture.NONE) {
        bloodCount++;
        if (log.bloodColor === BloodColor.DARK_BROWN || log.bloodTexture === BloodTexture.LARGE_CLOTS) {
          attentionCount++;
        }
        if (latestDate.length === 0 || DateUtil.compareDates(log.date, latestDate) >= 0) {
          latestDate = log.date;
          latestDesc = BloodMetaHelper.describe(log.bloodColor, log.bloodTexture);
        }
      }
    }

    stats.bloodDaysLogged = bloodCount;
    stats.bloodAttentionCount = attentionCount;
    stats.spottingDaysLast90 = spottingCount;
    stats.painDaysLast90 = painCount;
    if (bloodCount > 0 && latestDesc.length > 0) {
      stats.recentBloodSummary = `近 90 天记录 ${bloodCount} 天 · 最近（${DateUtil.formatShortChinese(latestDate)}）：${latestDesc}`;
    }
  }

  /**
   * 生成桌面万能卡片快照（严格尊重隐私脱敏设置，支持经期/备孕/好孕三态与主题深浅配色同步）
   */
  static buildWidgetSnapshot(
    summary: CycleSummary,
    settings: UserSettings,
    palette?: ThemePalette
  ): WidgetSnapshot {
    const masked: boolean = settings.widgetPrivacyMask;
    const activePalette: ThemePalette = palette !== undefined ? palette : ThemeRegistry.defaultLight();
    const accentHex: string = ThemeRegistry.accentForPhase(summary.phase, activePalette);
    const bgTint: string = ThemeRegistry.softBgForPhase(summary.phase, activePalette);
    const cardBgHex: string = activePalette.bgCanvas;
    const inkPrimaryHex: string = activePalette.inkPrimary;
    const inkSecondaryHex: string = activePalette.inkSecondary;
    const inkMutedHex: string = activePalette.inkMuted;
    const trackHex: string = activePalette.ringTrack;

    let modeTag: string = '经期守护';
    if (masked) {
      modeTag = '素月日历';
    } else if (settings.mode === TrackingMode.PREGNANCY) {
      modeTag = '好孕守护';
    } else if (settings.mode === TrackingMode.CONCEPTION) {
      modeTag = '备孕模式';
    }

    let cycleDayText: string = '本地离线';
    if (summary.phase === CyclePhase.PREGNANCY) {
      cycleDayText = masked
        ? `安养进度 ${Math.round(summary.ringProgress * 100)}%`
        : (summary.daysUntilDue > 0 ? `距预产期 ${summary.daysUntilDue} 天` : '临近预产期');
    } else if (summary.cycleDay > 0) {
      cycleDayText = `第 ${summary.cycleDay}/${summary.cycleLength} 天`;
    }

    let nextMilestone: string = '点击记录开启预测';
    if (summary.phase === CyclePhase.PREGNANCY && summary.dueDate.length > 0) {
      nextMilestone = masked
        ? `目标节点 ${DateUtil.formatShortChinese(summary.dueDate)}`
        : `预产期 ${DateUtil.formatShortChinese(summary.dueDate)}`;
    } else if (summary.nextPeriodDate.length > 0) {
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
      if (summary.phase === CyclePhase.PREGNANCY) {
        shortPhaseTitle = summary.trimesterLabel.length > 0 ? summary.trimesterLabel : '好孕中';
      } else if (summary.phase === CyclePhase.OVULATION) {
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
      accentHex,
      bgTint,
      modeTag,
      cycleDayText,
      Math.round(summary.ringProgress * 100),
      nextMilestone,
      masked,
      summary.today,
      cardBgHex,
      inkPrimaryHex,
      inkSecondaryHex,
      inkMutedHex,
      trackHex
    );
  }

  private static findLogByDate(logs: DailyLog[], date: string): DailyLog | null {
    for (let i = 0; i < logs.length; i++) {
      if (logs[i].date === date) {
        return logs[i];
      }
    }
    return null;
  }

  private static populateTipsAndReminders(
    summary: CycleSummary,
    todayLog: DailyLog | null,
    settings: UserSettings
  ): void {
    const hasCramps: boolean = todayLog !== null &&
      (todayLog.painLevel >= 2 || todayLog.symptoms.indexOf('cramps') >= 0);
    const hasLhPeak: boolean = todayLog !== null && todayLog.lhResult === LhTestResult.PEAK;
    const bloodColor: BloodColor = todayLog !== null ? todayLog.bloodColor : BloodColor.NONE;
    const bloodTexture: BloodTexture = todayLog !== null ? todayLog.bloodTexture : BloodTexture.NONE;
    const hasBloodAttention: boolean = bloodColor === BloodColor.DARK_BROWN || bloodTexture === BloodTexture.LARGE_CLOTS;

    // 1. 本地暖心小贴士（优先响应当日腹痛、经血重点观察与 LH 强阳，其次结合当前周期阶段）
    if (hasCramps) {
      summary.dailyTipTitle = '暖宫舒缓小贴士';
      summary.dailyTipBody = hasBloodAttention
        ? '今日同时记录了腹痛与深色经血/较多血块，建议小腹温敷 15 分钟、慢饮温水并注意保暖；若连续多日伴明显乏力或剧痛建议线下检查。'
        : '今日记录了腹痛或经期不适，建议小腹温敷 15 分钟、慢饮温热水并减少生冷刺激。';
    } else if (hasBloodAttention) {
      summary.dailyTipTitle = '经血观察小贴士';
      summary.dailyTipBody = '今日记录了偏黑褐经血或较多血块，建议注意腰腹保暖、避免久坐与生冷饮食；若频繁出现大血块或经量突增，建议线下妇科排查。';
    } else if (bloodColor === BloodColor.BROWN) {
      summary.dailyTipTitle = '经血色泽小贴士';
      summary.dailyTipBody = '褐棕色多为少量经血缓慢排出后氧化所致，常见于经期首尾阶段，保持温和清洁与规律作息即可。';
    } else if (bloodColor === BloodColor.LIGHT_PINK) {
      summary.dailyTipTitle = '经血色泽小贴士';
      summary.dailyTipBody = '浅粉色经血常见于经期初期、尾声或流量偏少时，留意后续经量变化与铁质蛋白摄入。';
    } else if (hasLhPeak) {
      summary.dailyTipTitle = 'LH 强阳黄金受孕窗';
      summary.dailyTipBody = '强阳通常预示 24~36 小时内排卵，今明两天受孕几率最高，可坚持晨起测基础体温验证升温。';
    } else if (summary.phase === CyclePhase.PERIOD) {
      summary.dailyTipTitle = '经期暖护小贴士';
      summary.dailyTipBody = '经期气血偏弱，注意腰腹保暖与铁质补充，避免熬夜与高强度训练，温和拉伸更舒适。';
    } else if (summary.phase === CyclePhase.OVULATION) {
      summary.dailyTipTitle = settings.mode === TrackingMode.CONCEPTION ? '排卵日黄金攻略' : '排卵期体感提示';
      summary.dailyTipBody = settings.mode === TrackingMode.CONCEPTION
        ? `今日估算受孕率约 ${summary.conceptionRatePercent}%，放松心情更利于受孕，别忘完成今日叶酸与饮水打卡。`
        : '今日处于排卵节点，分泌物可能偏清亮拉丝，若暂无备孕计划请注意做好防护。';
    } else if (summary.phase === CyclePhase.FERTILE) {
      summary.dailyTipTitle = settings.mode === TrackingMode.CONCEPTION ? '易孕窗口蓄力指南' : '易孕期贴心提示';
      summary.dailyTipBody = settings.mode === TrackingMode.CONCEPTION
        ? `当前受孕率约 ${summary.conceptionRatePercent}%，可隔日安排同房并每天固定时间测 LH 试纸，不错过强阳转弱瞬间。`
        : `当前处于易孕期（受孕率约 ${summary.conceptionRatePercent}%），精力通常较为充沛，适合轻有氧与高效作息。`;
    } else if (summary.phase === CyclePhase.FOLLICULAR) {
      summary.dailyTipTitle = '卵泡期焕活小贴士';
      summary.dailyTipBody = '经期刚过代谢回升，是皮肤与体能状态较好的阶段，适合建立晨起基础体温低温基线与规律饮水。';
    } else if (summary.phase === CyclePhase.LUTEAL) {
      summary.dailyTipTitle = settings.mode === TrackingMode.CONCEPTION ? '黄体期静候好孕' : '经前舒缓小贴士';
      summary.dailyTipBody = settings.mode === TrackingMode.CONCEPTION
        ? '排卵后黄体分泌孕酮，体温维持高位属常见现象，保持平稳心态、避免过度套症状，建议 DPO 12 后再测早孕。'
        : '黄体后期易出现水肿、情绪敏感或胸部胀痛，清淡少盐饮食、充足睡眠能明显缓解经前不适。';
    } else if (summary.phase === CyclePhase.DELAYED) {
      summary.dailyTipTitle = '经期顺延小贴士';
      summary.dailyTipBody = settings.mode === TrackingMode.CONCEPTION
        ? '若经期已推迟且基础体温持续高位，建议使用晨尿测早孕试纸，确认后可一键切换至「好孕」模式。'
        : '熬夜、出差或情绪压力均可能让排卵延后，保持平和观察数日；若有无防护同房建议排除早孕。';
    }

    // 2. 离线贴心提醒横幅（遵循用户偏好开关，零联网无弹窗骚扰）
    const reminderDays: number = CycleEngine.clamp(settings.periodReminderDays, 0, 5);
    if (reminderDays > 0 && !summary.isInPeriod && summary.daysUntilNextPeriod >= 0 && summary.daysUntilNextPeriod <= reminderDays) {
      summary.reminderBannerText = summary.daysUntilNextPeriod === 0
        ? '经期今日提醒：预计今日迎来经期，记得备好卫生用品与暖贴'
        : `经期提前提醒：预计 ${summary.daysUntilNextPeriod} 天后迎来经期，记得备好卫生用品与暖贴`;
    } else if (
      settings.mode === TrackingMode.CONCEPTION &&
      settings.ovulationReminderEnabled &&
      (summary.phase === CyclePhase.OVULATION || (summary.phase === CyclePhase.FERTILE && summary.daysUntilOvulation >= 0 && summary.daysUntilOvulation <= 1))
    ) {
      summary.reminderBannerText = `排卵黄金提醒：当前估算受孕率约 ${summary.conceptionRatePercent}%，记得关注试纸与基础体温`;
    } else if (
      settings.mode === TrackingMode.CONCEPTION &&
      settings.folicReminderEnabled &&
      (todayLog === null || !todayLog.folicAcidTaken)
    ) {
      summary.reminderBannerText = '备孕每日提醒：今日叶酸尚未打卡，在下方健康打卡中点一下即可完成';
    }

    // 3. 备孕期精准时机建议（仅备孕模式展示）
    if (settings.mode === TrackingMode.CONCEPTION) {
      if (hasLhPeak) {
        summary.fertilityAdvice = '已检测到 LH 强阳，建议今明两天安排同房，排卵前 1 天~排卵日受孕窗口最佳。';
      } else if (summary.phase === CyclePhase.OVULATION) {
        summary.fertilityAdvice = '今日为预计排卵日，建议今日安排并保持心情舒缓，明日可测晨起体温验证升温。';
      } else if (summary.phase === CyclePhase.FERTILE) {
        summary.fertilityAdvice = summary.daysUntilOvulation >= 2
          ? '已进入易孕窗口，建议隔日安排同房，每日固定时间测排卵试纸捕捉强阳。'
          : '距预计排卵不足 2 天，建议今日或明日安排同房，兼顾活力与命中率。';
      } else if (summary.phase === CyclePhase.FOLLICULAR) {
        summary.fertilityAdvice = '卵泡发育阶段，坚持记录基础体温形成低温基线，临近排卵前 5 天起加测 LH 试纸。';
      } else if (summary.phase === CyclePhase.LUTEAL) {
        summary.fertilityAdvice = summary.dpo >= 12
          ? '已到排卵后第 12 天以上，如体温持续高位可使用晨尿测早孕试纸。'
          : '排卵后黄体支持阶段，注意叶酸与规律作息，避免过度焦虑。';
      } else {
        summary.fertilityAdvice = '';
      }
    } else {
      summary.fertilityAdvice = '';
    }

    // 4. Clue 风格 4 阶段周期节律条（经期/卵泡/排卵窗/黄体）
    CycleEngine.populateCyclePhaseSegments(summary, settings.mode);
  }

  private static buildHabitSummary(logs: DailyLog[], today: string): HabitStatsSummary {
    const start14: string = DateUtil.addDays(today, -13);
    let folicDays: number = 0;
    let waterSum: number = 0;
    let waterDays: number = 0;
    let latestWeight: number = 0;
    let latestWeightDate: string = '';

    for (let i = 0; i < logs.length; i++) {
      const log: DailyLog = logs[i];
      if (DateUtil.compareDates(log.date, start14) >= 0 && DateUtil.compareDates(log.date, today) <= 0) {
        if (log.folicAcidTaken) {
          folicDays++;
        }
        if (log.waterCups > 0) {
          waterSum += log.waterCups;
          waterDays++;
        }
      }
      if (log.weightKg >= 30.0 && log.weightKg <= 150.0) {
        if (latestWeightDate.length === 0 || DateUtil.compareDates(log.date, latestWeightDate) >= 0) {
          latestWeightDate = log.date;
          latestWeight = log.weightKg;
        }
      }
    }

    const avgWater: number = waterDays > 0 ? Math.round((waterSum / waterDays) * 10) / 10 : 0;
    return new HabitStatsSummary(folicDays, avgWater, latestWeight, waterDays);
  }

  private static buildSymptomTop(
    logs: DailyLog[],
    normalized: PeriodRecord[],
    settings: UserSettings
  ): SymptomFrequencyItem[] {
    const countMap: Map<string, number> = new Map<string, number>();
    const phaseMap: Map<string, Map<string, number>> = new Map<string, Map<string, number>>();
    const avgCycle: number = CycleEngine.computeWeightedCycleLength(normalized, settings.defaultCycleLength);
    const lutealLen: number = CycleEngine.clamp(settings.lutealPhaseLength, 11, 16);

    for (let i = 0; i < logs.length; i++) {
      const log: DailyLog = logs[i];
      const syms: string[] = log.symptoms;
      if (syms.length === 0) {
        continue;
      }
      const phaseName: string = CycleEngine.classifyDatePhase(log.date, normalized, avgCycle, lutealLen);
      const seenDaySyms: Set<string> = new Set<string>();
      for (let j = 0; j < syms.length; j++) {
        const code: string = syms[j];
        if (seenDaySyms.has(code)) {
          continue;
        }
        seenDaySyms.add(code);
        const prev: number | undefined = countMap.get(code);
        countMap.set(code, prev !== undefined ? prev + 1 : 1);

        if (phaseName.length > 0) {
          let pm: Map<string, number> | undefined = phaseMap.get(code);
          if (pm === undefined) {
            pm = new Map<string, number>();
            phaseMap.set(code, pm);
          }
          const pPrev: number | undefined = pm.get(phaseName);
          pm.set(phaseName, pPrev !== undefined ? pPrev + 1 : 1);
        }
      }
    }

    const items: SymptomFrequencyItem[] = [];
    let maxCount: number = 0;
    countMap.forEach((cnt: number, code: string) => {
      if (cnt > maxCount) {
        maxCount = cnt;
      }
      let label: string = code;
      for (let i = 0; i < SYMPTOM_OPTIONS.length; i++) {
        if (SYMPTOM_OPTIONS[i].code === code) {
          label = SYMPTOM_OPTIONS[i].label;
          break;
        }
      }

      let domPhase: string = '';
      let domCount: number = 0;
      const pm: Map<string, number> | undefined = phaseMap.get(code);
      if (pm !== undefined) {
        pm.forEach((pc: number, pn: string) => {
          if (pc > domCount) {
            domCount = pc;
            domPhase = pn;
          }
        });
      }
      const phasePct: number = cnt > 0 && domCount > 0 ? Math.round((domCount / cnt) * 100) : 0;
      items.push(new SymptomFrequencyItem(code, label, cnt, 0, phasePct >= 50 ? domPhase : '', phasePct >= 50 ? phasePct : 0));
    });

    items.sort((a: SymptomFrequencyItem, b: SymptomFrequencyItem): number => b.count - a.count);
    const top: SymptomFrequencyItem[] = items.length > 5 ? items.slice(0, 5) : items;
    for (let i = 0; i < top.length; i++) {
      top[i].ratioPercent = maxCount > 0 ? Math.round((top[i].count / maxCount) * 100) : 0;
    }
    return top;
  }

  private static buildHealthChecks(stats: CycleStats, totalPeriods: number): HealthCheckItem[] {
    const checks: HealthCheckItem[] = [];

    // 1. 周期长度（医学常见参考 21~35 天）
    if (stats.completedCyclesCount === 0) {
      checks.push(new HealthCheckItem(
        '周期长度',
        `${stats.averageCycleLength} 天（默认）`,
        HealthCheckStatus.INSUFFICIENT,
        '记录至少 2 次经期后自动评估周期长度'
      ));
    } else if (stats.averageCycleLength >= 21 && stats.averageCycleLength <= 35) {
      checks.push(new HealthCheckItem(
        '周期长度',
        `${stats.averageCycleLength} 天`,
        HealthCheckStatus.NORMAL,
        '落在常见参考区间（21~35 天）内，状态良好'
      ));
    } else {
      checks.push(new HealthCheckItem(
        '周期长度',
        `${stats.averageCycleLength} 天`,
        HealthCheckStatus.ATTENTION,
        stats.averageCycleLength < 21 ? '周期偏短（<21 天），建议留意作息与黄体状态' : '周期偏长（>35 天），建议持续观察排卵节奏'
      ));
    }

    // 2. 经期持续天数（医学常见参考 3~7 天）
    if (totalPeriods === 0) {
      checks.push(new HealthCheckItem(
        '经期时长',
        `${stats.averagePeriodLength} 天（默认）`,
        HealthCheckStatus.INSUFFICIENT,
        '记录经期起止后自动评估行经天数'
      ));
    } else if (stats.averagePeriodLength >= 3 && stats.averagePeriodLength <= 7) {
      checks.push(new HealthCheckItem(
        '经期时长',
        `${stats.averagePeriodLength} 天`,
        HealthCheckStatus.NORMAL,
        '落在常见参考区间（3~7 天）内，表现平稳'
      ));
    } else {
      checks.push(new HealthCheckItem(
        '经期时长',
        `${stats.averagePeriodLength} 天`,
        HealthCheckStatus.ATTENTION,
        stats.averagePeriodLength < 3 ? '行经偏短（<3 天），可关注经量变化与休息' : '行经偏长（>7 天），建议记录每日流量便于复查'
      ));
    }

    // 3. 周期波动差值（FIGO 参考：最长-最短 <= 7~9 天较稳定）
    if (stats.completedCyclesCount < 2) {
      checks.push(new HealthCheckItem(
        '周期波动',
        '待累计',
        HealthCheckStatus.INSUFFICIENT,
        '累计 2 个完整周期后计算最长与最短差值'
      ));
    } else {
      const span: number = stats.longestCycle - stats.shortestCycle;
      if (span <= 7) {
        checks.push(new HealthCheckItem(
          '周期波动',
          `差 ${span} 天`,
          HealthCheckStatus.NORMAL,
          `周期波动小（${stats.shortestCycle}~${stats.longestCycle} 天），节律很稳定`
        ));
      } else {
        checks.push(new HealthCheckItem(
          '周期波动',
          `差 ${span} 天`,
          HealthCheckStatus.ATTENTION,
          `周期跨度偏大（${stats.shortestCycle}~${stats.longestCycle} 天），建议配合基础体温锁定排卵`
        ));
      }
    }

    // 4. 近 14 天健康习惯（饮水/叶酸打卡）
    const h: HabitStatsSummary = stats.habits;
    if (h.waterDaysLogged === 0 && h.folicDaysLast14 === 0) {
      checks.push(new HealthCheckItem(
        '日常养护',
        '暂未打卡',
        HealthCheckStatus.INSUFFICIENT,
        '在「今日」轻点饮水或叶酸打卡，逐步养成好习惯'
      ));
    } else {
      const goodHabit: boolean = h.avgWaterCups >= 6 || h.folicDaysLast14 >= 7;
      const summaryVal: string = h.folicDaysLast14 > 0
        ? `叶酸 ${h.folicDaysLast14}天 · 日均${h.avgWaterCups > 0 ? h.avgWaterCups : 0}杯`
        : `日均饮水 ${h.avgWaterCups} 杯`;
      checks.push(new HealthCheckItem(
        '日常养护',
        summaryVal,
        goodHabit ? HealthCheckStatus.NORMAL : HealthCheckStatus.ATTENTION,
        goodHabit ? '近期水分与营养打卡很规律，继续保持' : '可适当增加每日温水摄入（目标 8 杯）与规律叶酸补充'
      ));
    }

    return checks;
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
      if (offset >= 0 && offset < maxDays && ((log.bbtTemp >= 35.0 && log.bbtTemp <= 40.0) || log.lhResult !== LhTestResult.NONE || log.intimacy !== IntimacyType.NONE)) {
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

  private static isDateInPeriods(date: string, normalized: PeriodRecord[]): boolean {
    for (let i = 0; i < normalized.length; i++) {
      const p: PeriodRecord = normalized[i];
      if (DateUtil.compareDates(date, p.startDate) >= 0 && DateUtil.compareDates(date, p.endDate) <= 0) {
        return true;
      }
    }
    return false;
  }

  private static classifyDatePhase(
    date: string,
    normalized: PeriodRecord[],
    avgCycle: number,
    lutealLen: number
  ): string {
    if (normalized.length === 0 || !DateUtil.isValidDateString(date)) {
      return '';
    }
    if (CycleEngine.isDateInPeriods(date, normalized)) {
      return '经期';
    }
    let anchor: PeriodRecord | null = null;
    for (let i = normalized.length - 1; i >= 0; i--) {
      if (DateUtil.compareDates(normalized[i].startDate, date) <= 0) {
        anchor = normalized[i];
        break;
      }
    }
    if (anchor === null) {
      return '';
    }
    const dayIdx: number = DateUtil.diffDays(anchor.startDate, date) + 1;
    let ovulDay: number = avgCycle - lutealLen + 1;
    for (let i = 0; i < normalized.length - 1; i++) {
      if (normalized[i].startDate === anchor.startDate) {
        const span: number = DateUtil.diffDays(anchor.startDate, normalized[i + 1].startDate);
        if (span >= MIN_VALID_CYCLE && span <= MAX_VALID_CYCLE) {
          ovulDay = span - lutealLen + 1;
        }
        break;
      }
    }
    if (dayIdx >= ovulDay - 5 && dayIdx <= ovulDay + 1) {
      return '排卵窗';
    }
    if (dayIdx > ovulDay + 1) {
      return '黄体期';
    }
    return '卵泡期';
  }

  private static populateCyclePhaseSegments(summary: CycleSummary, mode: TrackingMode): void {
    if (summary.phase === CyclePhase.EMPTY) {
      summary.phaseSegments = [];
      return;
    }
    const cycleLen: number = Math.max(20, summary.cycleLength);
    const pEnd: number = CycleEngine.clamp(summary.periodLength, 2, Math.min(10, cycleLen - 10));
    const fallbackOvul: number = Math.max(pEnd + 2, cycleLen - 13);
    const ovulDay: number = summary.ovulationCycleDay > pEnd
      ? Math.min(cycleLen - 1, summary.ovulationCycleDay)
      : fallbackOvul;
    const fStart: number = Math.max(pEnd + 1, ovulDay - 5);
    const fEnd: number = Math.min(cycleLen - 1, ovulDay + 1);
    const folDays: number = Math.max(0, fStart - pEnd - 1);
    const fertDays: number = Math.max(1, fEnd - fStart + 1);
    const lutealDays: number = Math.max(1, cycleLen - fEnd);

    let currentKey: string = 'luteal';
    if (summary.phase === CyclePhase.PERIOD) {
      currentKey = 'period';
    } else if (summary.phase === CyclePhase.FOLLICULAR) {
      currentKey = folDays > 0 ? 'follicular' : 'fertile';
    } else if (summary.phase === CyclePhase.FERTILE || summary.phase === CyclePhase.OVULATION) {
      currentKey = 'fertile';
    } else {
      currentKey = 'luteal';
    }

    const segs: CyclePhaseBarItem[] = [];
    segs.push(new CyclePhaseBarItem(
      'period',
      '经期',
      `D1~D${pEnd}`,
      pEnd,
      'coral',
      '能量偏低 · 气血缓行',
      '腰腹保暖、补充铁质与温水，避免熬夜与剧烈运动。',
      currentKey === 'period'
    ));
    if (folDays > 0) {
      segs.push(new CyclePhaseBarItem(
        'follicular',
        '卵泡期',
        `D${pEnd + 1}~D${fStart - 1}`,
        folDays,
        'stone',
        '精力回升 · 情绪轻盈',
        mode === TrackingMode.CONCEPTION
          ? '雌激素逐步升高，适合记录晨起体温建立低温基线。'
          : '新陈代谢加快，适合专注规划与轻中等强度运动。',
        currentKey === 'follicular'
      ));
    }
    segs.push(new CyclePhaseBarItem(
      'fertile',
      '排卵窗',
      `D${fStart}~D${fEnd}`,
      fertDays,
      'sage',
      '活力高峰 · 专注敏锐',
      mode === TrackingMode.CONCEPTION
        ? '黄金受孕窗口（含排卵前 5 天至排卵后 1 天），建议结合 LH 试纸与隔日安排。'
        : '分泌物可能呈清亮拉丝状；若无备孕计划请注意防护。',
      currentKey === 'fertile'
    ));
    segs.push(new CyclePhaseBarItem(
      'luteal',
      '黄体期',
      `D${fEnd + 1}~D${cycleLen}`,
      lutealDays,
      'amber',
      '代谢放缓 · 易敏感疲劳',
      mode === TrackingMode.CONCEPTION
        ? '孕酮升高带来体温高位，注意叶酸与放松心态，避免过早反复测早孕。'
        : '经前可能出现胸胀、水肿或情绪波动，清淡少盐并早睡更舒服。',
      currentKey === 'luteal'
    ));
    summary.phaseSegments = segs;
  }

  private static populatePregnancyPhaseSegments(summary: CycleSummary): void {
    const w: number = summary.gestationWeeks;
    const currentKey: string = w < 13 ? 't1' : (w < 28 ? 't2' : 't3');
    summary.phaseSegments = [
      new CyclePhaseBarItem(
        't1',
        '孕早期',
        '1~12 周',
        12,
        'amber',
        '胚胎成形 · 注重安稳',
        '每日规律补充叶酸，少食多餐缓解孕吐，孕 11~13 周预约 NT 与建档。',
        currentKey === 't1'
      ),
      new CyclePhaseBarItem(
        't2',
        '孕中期',
        '13~27 周',
        15,
        'sage',
        '舒适稳定 · 胎宝快长',
        '均衡补充钙铁与优质蛋白，留意孕 20~24 周系统排畸 B 超及糖耐量检查。',
        currentKey === 't2'
      ),
      new CyclePhaseBarItem(
        't3',
        '孕晚期',
        '28~40 周',
        13,
        'coral',
        '临近迎接 · 密切守护',
        '定时数胎动、左侧卧位缓解腰背压力，提前准备待产包并按时产检监护。',
        currentKey === 't3'
      )
    ];
  }

  private static computeDeviations(
    stats: CycleStats,
    normalized: PeriodRecord[],
    logs: DailyLog[],
    settings: UserSettings,
    today: string
  ): CycleDeviationItem[] {
    const list: CycleDeviationItem[] = [];
    if (settings.mode === TrackingMode.PREGNANCY) {
      return list;
    }
    const occurred: PeriodRecord[] = CycleEngine.filterOccurredPeriods(normalized, today);
    if (occurred.length === 0) {
      return list;
    }

    const recentStartIdx: number = occurred.length > 6 ? occurred.length - 6 : 0;
    let prolongedCount: number = 0;
    let shortCycleCount: number = 0;
    let longCycleCount: number = 0;
    let shortLutealCount: number = 0;
    const validRecentCycles: number[] = [];

    for (let i = recentStartIdx; i < occurred.length; i++) {
      const p: PeriodRecord = occurred[i];
      const pLen: number = DateUtil.diffDays(p.startDate, p.endDate) + 1;
      if (pLen > 7) {
        prolongedCount++;
      }
      if (i + 1 < occurred.length) {
        const nextP: PeriodRecord = occurred[i + 1];
        const gap: number = DateUtil.diffDays(p.startDate, nextP.startDate);
        if (gap >= MIN_VALID_CYCLE && gap <= MAX_VALID_CYCLE) {
          validRecentCycles.push(gap);
          if (gap < 21) {
            shortCycleCount++;
          } else if (gap > 35) {
            longCycleCount++;
          }
          const cPts: BbtPoint[] = CycleEngine.collectCycleBbtPoints(p.startDate, gap, logs);
          const shift: BbtShiftResult = CycleEngine.detectBbtShift(cPts);
          if (shift.detected) {
            const actualLuteal: number = DateUtil.diffDays(shift.shiftDate, nextP.startDate);
            if (actualLuteal >= 5 && actualLuteal < 10) {
              shortLutealCount++;
            }
          }
        }
      }
    }

    if (prolongedCount > 0) {
      list.push(new CycleDeviationItem(
        'prolonged_period',
        '经期偏长',
        HealthCheckStatus.ATTENTION,
        `近 ${occurred.length - recentStartIdx} 段中有 ${prolongedCount} 段持续超过 7 天，建议留意经量与乏力情况。`,
        '参考范围 3~7 天'
      ));
    }
    if (shortCycleCount > 0) {
      list.push(new CycleDeviationItem(
        'short_cycle',
        '周期偏短',
        HealthCheckStatus.ATTENTION,
        `近期出现 ${shortCycleCount} 次不足 21 天的短周期，可能受压力、作息或黄体功能影响。`,
        '参考范围 21~35 天'
      ));
    }
    if (longCycleCount > 0) {
      list.push(new CycleDeviationItem(
        'long_cycle',
        '周期偏长',
        HealthCheckStatus.ATTENTION,
        `近期出现 ${longCycleCount} 次超过 35 天的长周期，若连续出现建议携带报告线下咨询。`,
        '参考范围 21~35 天'
      ));
    }
    if (validRecentCycles.length >= 2) {
      let minC: number = validRecentCycles[0];
      let maxC: number = validRecentCycles[0];
      for (let i = 1; i < validRecentCycles.length; i++) {
        if (validRecentCycles[i] < minC) {
          minC = validRecentCycles[i];
        }
        if (validRecentCycles[i] > maxC) {
          maxC = validRecentCycles[i];
        }
      }
      if (maxC - minC >= 8) {
        list.push(new CycleDeviationItem(
          'irregular_range',
          '周期波动较大',
          HealthCheckStatus.ATTENTION,
          `近 ${validRecentCycles.length} 个完整周期最短 ${minC} 天、最长 ${maxC} 天（差值 ${maxC - minC} 天）。`,
          '参考差值 ≤7 天'
        ));
      }
    }
    if (stats.spottingDaysLast90 > 0) {
      list.push(new CycleDeviationItem(
        'intermenstrual_spotting',
        '非经期出血记录',
        HealthCheckStatus.ATTENTION,
        `近 90 天有 ${stats.spottingDaysLast90} 天在已记录经期外标注了经量或血色，可能为排卵期少量出血或经期尾声漏标。`,
        '请结合实际核对'
      ));
    }
    if (shortLutealCount > 0) {
      list.push(new CycleDeviationItem(
        'short_luteal',
        '黄体期偏短提示',
        HealthCheckStatus.ATTENTION,
        `依据双相升温推算，有 ${shortLutealCount} 个完整周期升温至下次经期不足 10 天（备孕期可留意黄体支持）。`,
        '参考通常 11~16 天'
      ));
    }
    return list;
  }

  /**
   * 生成适合妇科/生殖科就诊沟通的纯离线文本摘要报告（参考 Flo / Apple 健康报告结构）
   */
  static buildMedicalSummaryReport(
    periods: PeriodRecord[],
    logs: DailyLog[],
    settings: UserSettings,
    today: string
  ): string {
    const normalized: PeriodRecord[] = CycleEngine.normalizePeriods(periods);
    const stats: CycleStats = CycleEngine.computeStats(normalized, logs, settings, today);
    const summary: CycleSummary = CycleEngine.computeTodaySummary(normalized, logs, settings, today);
    const modeName: string = settings.mode === TrackingMode.CONCEPTION
      ? '科学备孕'
      : (settings.mode === TrackingMode.PREGNANCY ? '好孕守护' : '经期守护');

    const lines: string[] = [];
    lines.push('【素月 PureMoon · 个人周期健康摘要报告】');
    lines.push(`生成日期：${today}`);
    lines.push(`当前模式：${modeName}`);
    lines.push(`记录范围：${stats.earliestRecordDate.length > 0 ? stats.earliestRecordDate + ' 至 ' + today : '暂无记录'}（${normalized.length} 段经期 / ${stats.totalLoggedDays} 天日志）`);
    lines.push('');

    lines.push('一、核心周期指标');
    if (settings.mode === TrackingMode.PREGNANCY) {
      const lmpShow: string = DateUtil.isValidDateString(settings.pregnancyLmpDate)
        ? settings.pregnancyLmpDate
        : (normalized.length > 0 ? CycleEngine.findAnchorPeriod(normalized, today).startDate : '未设置');
      lines.push(`- 末次经期（LMP）：${lmpShow}`);
      lines.push(`- 当前孕周：孕 ${summary.gestationWeeks} 周 + ${summary.gestationDaysRemainder} 天（${summary.trimesterLabel}）`);
      lines.push(`- 预计预产期：${summary.dueDate}`);
    } else {
      lines.push(`- 平均周期长度：${stats.averageCycleLength} 天（默认设定 ${settings.defaultCycleLength} 天）`);
      lines.push(`- 周期波动范围：${stats.shortestCycle > 0 ? stats.shortestCycle + '~' + stats.longestCycle + ' 天' : '记录不足 2 个完整周期'}`);
      lines.push(`- 平均经期持续：${stats.averagePeriodLength} 天（参考 3~7 天）`);
      lines.push(`- 周期规律评估：${stats.regularityLabel}${stats.regularityScore > 0 ? '（节律分 ' + stats.regularityScore + '/100）' : ''}`);
      lines.push(`- 末次经期开始：${normalized.length > 0 ? CycleEngine.findAnchorPeriod(normalized, today).startDate : '暂无'}`);
      if (summary.nextPeriodDate.length > 0) {
        lines.push(`- 预计下次经期：${summary.nextPeriodDate}`);
      }
      if (summary.nextOvulationDate.length > 0) {
        const calTag: string = summary.calibratedByLh
          ? '（LH 强阳校准）'
          : (summary.calibratedByBbt ? '（BBT 升温校准）' : '（周期推算）');
        lines.push(`- 本周期预计排卵：${summary.nextOvulationDate}${calTag}`);
      }
      if (stats.bbtCoverline > 0) {
        lines.push(`- 双相体温覆盖线：${stats.bbtCoverline.toFixed(2)}℃（升温日 ${stats.bbtShiftDate}）`);
      }
    }
    lines.push('');

    lines.push('二、节律偏移与重点筛查（非诊断参考）');
    if (stats.deviations.length === 0) {
      lines.push('- 近期记录中未检测到明显周期长度、经期过长或非经期出血偏移。');
    } else {
      for (let i = 0; i < stats.deviations.length; i++) {
        lines.push(`- ${stats.deviations[i].title}：${stats.deviations[i].detail}`);
      }
    }
    lines.push('');

    lines.push('三、近 90 天经血与体感统计');
    lines.push(`- 痛经记录天数：${stats.painDaysLast90} 天`);
    lines.push(`- 非经期出血记录：${stats.spottingDaysLast90} 天`);
    lines.push(`- 经血观察摘要：${stats.bloodDaysLogged > 0 ? stats.recentBloodSummary : '暂未记录经血颜色/性状'}`);
    if (stats.symptomTop.length > 0) {
      const symStrs: string[] = [];
      for (let i = 0; i < stats.symptomTop.length; i++) {
        const item: SymptomFrequencyItem = stats.symptomTop[i];
        const phaseNote: string = item.dominantPhase.length > 0 ? `，多见于${item.dominantPhase} ${item.phaseRatioPercent}%` : '';
        symStrs.push(`${item.label}（${item.count}次${phaseNote}）`);
      }
      lines.push(`- 高频体感 Top 5：${symStrs.join('、')}`);
    } else {
      lines.push('- 高频体感 Top 5：暂无记录');
    }
    lines.push('');

    lines.push('四、近 14 天习惯摘要');
    lines.push(`- 叶酸打卡：${stats.habits.folicDaysLast14} / 14 天`);
    lines.push(`- 日均饮水：${stats.habits.waterDaysLogged > 0 ? stats.habits.avgWaterCups + ' 杯（已记 ' + stats.habits.waterDaysLogged + ' 天）' : '暂无记录'}`);
    lines.push(`- 最新体重：${stats.habits.latestWeightKg >= 30.0 ? stats.habits.latestWeightKg.toFixed(1) + ' kg' : '暂无记录'}`);
    lines.push('');

    lines.push('五、近期经期起止明细（最多展示 6 段）');
    if (stats.history.length === 0) {
      lines.push('- 暂无经期记录');
    } else {
      const showCount: number = Math.min(6, stats.history.length);
      for (let i = 0; i < showCount; i++) {
        const h: CycleHistoryItem = stats.history[i];
        const cText: string = h.cycleLength > 0 ? `周期 ${h.cycleLength} 天` : '当前周期';
        lines.push(`- ${h.startDate} 至 ${h.endDate}（经期 ${h.periodLength} 天，${cText}）`);
      }
    }
    lines.push('');
    lines.push('免责声明：以上内容仅依据本机记录自动汇总，用于个人就诊沟通参考，不构成任何医疗诊断或避孕依据。');
    return lines.join('\n');
  }

  /**
   * 导出兼容 Excel/WPS 的 UTF-8 BOM CSV 明细表（含防公式注入转义）
   */
  static buildCsvExport(periods: PeriodRecord[], logs: DailyLog[]): string {
    const normalized: PeriodRecord[] = CycleEngine.normalizePeriods(periods);
    const logMap: Map<string, DailyLog> = new Map<string, DailyLog>();
    const dateSet: Set<string> = new Set<string>();

    for (let i = 0; i < logs.length; i++) {
      if (DateUtil.isValidDateString(logs[i].date)) {
        logMap.set(logs[i].date, logs[i]);
        dateSet.add(logs[i].date);
      }
    }
    for (let i = 0; i < normalized.length; i++) {
      const p: PeriodRecord = normalized[i];
      const span: number = Math.min(400, Math.max(0, DateUtil.diffDays(p.startDate, p.endDate)));
      for (let d = 0; d <= span; d++) {
        dateSet.add(DateUtil.addDays(p.startDate, d));
      }
    }

    const dates: string[] = [];
    dateSet.forEach((d: string) => {
      dates.push(d);
    });
    dates.sort((a: string, b: string): number => DateUtil.compareDates(a, b));

    const rows: string[] = [];
    rows.push('日期,是否经期,经量,痛经,经血颜色,经血性状,基础体温(℃),排卵试纸,宫颈黏液,同房记录,饮水(杯),叶酸打卡,体重(kg),情绪,体感症状,备注');

    for (let i = 0; i < dates.length; i++) {
      const d: string = dates[i];
      const inPeriod: boolean = CycleEngine.isDateInPeriods(d, normalized);
      const log: DailyLog | undefined = logMap.get(d);
      const cells: string[] = [
        d,
        inPeriod ? '是' : '否',
        log !== undefined ? LogLabelHelper.flowLabel(log.flowLevel) : '',
        log !== undefined ? LogLabelHelper.painLabel(log.painLevel) : '',
        log !== undefined ? BloodMetaHelper.colorLabel(log.bloodColor) : '',
        log !== undefined ? BloodMetaHelper.textureLabel(log.bloodTexture) : '',
        log !== undefined && log.bbtTemp >= 35.0 ? log.bbtTemp.toFixed(2) : '',
        log !== undefined ? LogLabelHelper.lhLabel(log.lhResult, false) : '',
        log !== undefined ? LogLabelHelper.mucusLabel(log.mucus) : '',
        log !== undefined ? LogLabelHelper.intimacyLabel(log.intimacy) : '',
        log !== undefined && log.waterCups > 0 ? String(log.waterCups) : '',
        log !== undefined && log.folicAcidTaken ? '已服' : '',
        log !== undefined && log.weightKg >= 30.0 ? log.weightKg.toFixed(1) : '',
        log !== undefined ? LogLabelHelper.moodLabel(log.mood) : '',
        log !== undefined ? LogLabelHelper.symptomNames(log.symptoms) : '',
        log !== undefined ? log.note.replace(/\r?\n/g, ' ') : ''
      ];
      const escaped: string[] = [];
      for (let c = 0; c < cells.length; c++) {
        escaped.push(CycleEngine.escapeCsvCell(cells[c]));
      }
      rows.push(escaped.join(','));
    }

    return '\uFEFF' + rows.join('\n');
  }

  private static escapeCsvCell(raw: string): string {
    let val: string = raw;
    if (val.length > 0) {
      const first: string = val.charAt(0);
      if (first === '=' || first === '+' || first === '-' || first === '@' || first === '\t' || first === '\r') {
        val = "'" + val;
      }
    }
    if (val.indexOf(',') >= 0 || val.indexOf('"') >= 0 || val.indexOf('\n') >= 0 || val.indexOf('\r') >= 0) {
      return '"' + val.replace(/"/g, '""') + '"';
    }
    return val;
  }

  /**
   * 基于近 6 段有效历史周期间隔（15~90 天）估算预测浮动区间（±1~±7 天）；
   * 历史间隔不足 2 个时返回 0（不虚构置信区间）。
   */
  static computePredictionSpreadDays(periods: PeriodRecord[], today: string): number {
    const normalized: PeriodRecord[] = CycleEngine.normalizePeriods(periods);
    const occurred: PeriodRecord[] = CycleEngine.filterOccurredPeriods(normalized, today);
    const lengths: number[] = [];
    for (let i = 1; i < occurred.length; i++) {
      const gap: number = DateUtil.diffDays(occurred[i - 1].startDate, occurred[i].startDate);
      if (gap >= 15 && gap <= 90) {
        lengths.push(gap);
      }
    }
    if (lengths.length < 2) {
      return 0;
    }
    const startIdx: number = Math.max(0, lengths.length - 6);
    let minLen: number = lengths[startIdx];
    let maxLen: number = lengths[startIdx];
    for (let i = startIdx + 1; i < lengths.length; i++) {
      if (lengths[i] < minLen) {
        minLen = lengths[i];
      }
      if (lengths[i] > maxLen) {
        maxLen = lengths[i];
      }
    }
    const halfSpread: number = Math.ceil((maxLen - minLen) / 2);
    return CycleEngine.clamp(halfSpread, 1, 7);
  }

  /**
   * 生成简洁的未来周期日程摘要文本（纯本地剪贴板分享，支持隐私脱敏）
   */
  static buildUpcomingScheduleText(
    predictions: PredictedCycle[],
    spreadDays: number,
    masked: boolean,
    showFertile: boolean = true
  ): string {
    if (predictions.length === 0) {
      return '';
    }
    const lines: string[] = [];
    lines.push(masked ? '【素月节律提醒】' : '【素月周期提醒】');
    const spreadSuffix: string = spreadDays > 0 ? `（约 ±${spreadDays} 天）` : '';
    const count: number = Math.min(3, predictions.length);
    for (let i = 0; i < count; i++) {
      const p: PredictedCycle = predictions[i];
      const rangeStr: string = `${DateUtil.formatShortChinese(p.periodStart)}–${DateUtil.formatShortChinese(p.periodEnd)}`;
      if (masked) {
        lines.push(`${i + 1}. 暖休窗口：${rangeStr}${spreadSuffix}`);
      } else if (showFertile) {
        const fertStr: string = `${DateUtil.formatShortChinese(p.fertileStart)}–${DateUtil.formatShortChinese(p.fertileEnd)}`;
        lines.push(`${i + 1}. 预计经期 ${rangeStr}${spreadSuffix} · 易孕窗 ${fertStr}`);
      } else {
        lines.push(`${i + 1}. 预计经期 ${rangeStr}${spreadSuffix}`);
      }
    }
    lines.push('仅供参考，请以实际身体状态为准。');
    return lines.join('\n');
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
