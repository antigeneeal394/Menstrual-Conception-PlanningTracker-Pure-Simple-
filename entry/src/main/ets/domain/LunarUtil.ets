import { DateUtil } from './DateUtil';

/**
 * 纯离线中国农历日期工具（GB/T 33661-2017 北京时间 UTC+8，1970-02-06 ~ 2050-12-31）
 * 采用紧凑年度位掩码查表：
 *   - bit 0..3: 闰月月份（0 表示无闰月）
 *   - bit 4..15: 十二月至正月大小月标记（bit 15=正月, ..., bit 4=腊月；1=30天, 0=29天）
 *   - bit 16: 闰月大小月标记（1=30天, 0=29天）
 */
const BASE_LUNAR_YEAR: number = 1970;
const BASE_UTC_DAY: number = 36; // 1970-02-06 距 1970-01-01 整数天

const LUNAR_INFO: number[] = [
  0x096d0, 0x04dd5, 0x04ad0, 0x0a4d0, 0x0d4d4, 0x0d250, 0x0d558, 0x0b540, 0x0b6a0,
  0x195a6, 0x095b0, 0x049b0, 0x0a974, 0x0a4b0, 0x0b27a, 0x06a50, 0x06d40, 0x0af46,
  0x0ab60, 0x09570, 0x04af5, 0x04970, 0x064b0, 0x074a3, 0x0ea50, 0x06b58, 0x05ac0,
  0x0ab60, 0x096d5, 0x092e0, 0x0c960, 0x0d954, 0x0d4a0, 0x0da50, 0x07552, 0x056a0,
  0x0abb7, 0x025d0, 0x092d0, 0x0cab5, 0x0a950, 0x0b4a0, 0x0baa4, 0x0ad50, 0x055d9,
  0x04ba0, 0x0a5b0, 0x15176, 0x052b0, 0x0a930, 0x07954, 0x06aa0, 0x0ad50, 0x05b52,
  0x04b60, 0x0a6e6, 0x0a4e0, 0x0d260, 0x0ea65, 0x0d530, 0x05aa0, 0x076a3, 0x096d0,
  0x04afb, 0x04ad0, 0x0a4d0, 0x1d0b6, 0x0d250, 0x0d520, 0x0dd45, 0x0b5a0, 0x056d0,
  0x055b2, 0x049b0, 0x0a577, 0x0a4b0, 0x0aa50, 0x1b255, 0x06d20, 0x0ada0, 0x14b63
];

const LUNAR_MONTH_NAMES: string[] = [
  '', '正月', '二月', '三月', '四月', '五月', '六月',
  '七月', '八月', '九月', '十月', '冬月', '腊月'
];

const LUNAR_DAY_NAMES: string[] = [
  '', '初一', '初二', '初三', '初四', '初五', '初六', '初七', '初八', '初九', '初十',
  '十一', '十二', '十三', '十四', '十五', '十六', '十七', '十八', '十九', '二十',
  '廿一', '廿二', '廿三', '廿四', '廿五', '廿六', '廿七', '廿八', '廿九', '三十'
];

export class LunarDate {
  year: number;
  month: number;
  day: number;
  isLeap: boolean;

  constructor(year: number, month: number, day: number, isLeap: boolean) {
    this.year = year;
    this.month = month;
    this.day = day;
    this.isLeap = isLeap;
  }
}

export class LunarUtil {
  private static leapMonthOfYear(year: number): number {
    return LUNAR_INFO[year - BASE_LUNAR_YEAR] & 0x0f;
  }

  private static leapDaysOfYear(year: number): number {
    if (LunarUtil.leapMonthOfYear(year) === 0) {
      return 0;
    }
    return (LUNAR_INFO[year - BASE_LUNAR_YEAR] & 0x10000) !== 0 ? 30 : 29;
  }

  private static monthDays(year: number, month: number): number {
    return (LUNAR_INFO[year - BASE_LUNAR_YEAR] & (1 << (16 - month))) !== 0 ? 30 : 29;
  }

  private static yearDays(year: number): number {
    const info: number = LUNAR_INFO[year - BASE_LUNAR_YEAR];
    let total: number = 0;
    for (let m = 1; m <= 12; m++) {
      total += (info & (1 << (16 - m))) !== 0 ? 30 : 29;
    }
    if ((info & 0x0f) !== 0) {
      total += (info & 0x10000) !== 0 ? 30 : 29;
    }
    return total;
  }

  static fromSolarDate(dateStr: string): LunarDate | null {
    if (!DateUtil.isValidDateString(dateStr)) {
      return null;
    }
    let offset: number = DateUtil.toUtcDayNumber(dateStr) - BASE_UTC_DAY;
    if (offset < 0) {
      return null;
    }
    const maxYear: number = BASE_LUNAR_YEAR + LUNAR_INFO.length - 1;
    for (let y = BASE_LUNAR_YEAR; y <= maxYear; y++) {
      const yDays: number = LunarUtil.yearDays(y);
      if (offset < yDays) {
        const leap: number = LunarUtil.leapMonthOfYear(y);
        let rem: number = offset;
        for (let m = 1; m <= 12; m++) {
          const md: number = LunarUtil.monthDays(y, m);
          if (rem < md) {
            return new LunarDate(y, m, rem + 1, false);
          }
          rem -= md;
          if (m === leap) {
            const ld: number = LunarUtil.leapDaysOfYear(y);
            if (rem < ld) {
              return new LunarDate(y, m, rem + 1, true);
            }
            rem -= ld;
          }
        }
        return null;
      }
      offset -= yDays;
    }
    return null;
  }

  /**
   * 格式化为简洁农历短文本，例如「冬月二十」「正月初一」「闰六月初三」；超出表范围返回空串。
   */
  static formatShort(dateStr: string): string {
    const lunar: LunarDate | null = LunarUtil.fromSolarDate(dateStr);
    if (lunar === null) {
      return '';
    }
    const prefix: string = lunar.isLeap ? '闰' : '';
    const monthName: string = (lunar.month >= 1 && lunar.month <= 12) ? LUNAR_MONTH_NAMES[lunar.month] : '';
    const dayName: string = (lunar.day >= 1 && lunar.day <= 30) ? LUNAR_DAY_NAMES[lunar.day] : '';
    if (monthName.length === 0 || dayName.length === 0) {
      return '';
    }
    return `${prefix}${monthName}${dayName}`;
  }
}
