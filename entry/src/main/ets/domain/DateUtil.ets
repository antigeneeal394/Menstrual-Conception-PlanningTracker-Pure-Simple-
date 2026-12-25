/**
 * 纯日历日期工具（YYYY-MM-DD）
 * 所有日期差值计算均基于 Date.UTC 整数天，避免夏令时与时区偏移误差。
 */

export class DateParts {
  year: number;
  month: number; // 1..12
  day: number;   // 1..31

  constructor(year: number, month: number, day: number) {
    this.year = year;
    this.month = month;
    this.day = day;
  }
}

export class YearMonth {
  year: number;
  month: number; // 1..12

  constructor(year: number, month: number) {
    this.year = year;
    this.month = month;
  }
}

const MS_PER_DAY: number = 86400000;

export class DateUtil {
  static pad2(n: number): string {
    return n < 10 ? `0${n}` : `${n}`;
  }

  static isLeapYear(year: number): boolean {
    return (year % 4 === 0 && year % 100 !== 0) || (year % 400 === 0);
  }

  static daysInMonth(year: number, month: number): number {
    switch (month) {
      case 1:
      case 3:
      case 5:
      case 7:
      case 8:
      case 10:
      case 12:
        return 31;
      case 4:
      case 6:
      case 9:
      case 11:
        return 30;
      case 2:
        return DateUtil.isLeapYear(year) ? 29 : 28;
      default:
        return 30;
    }
  }

  static isValidDateString(dateStr: string): boolean {
    if (dateStr.length !== 10 || dateStr.charAt(4) !== '-' || dateStr.charAt(7) !== '-') {
      return false;
    }
    const yStr: string = dateStr.substring(0, 4);
    const mStr: string = dateStr.substring(5, 7);
    const dStr: string = dateStr.substring(8, 10);
    if (!DateUtil.isAllDigits(yStr) || !DateUtil.isAllDigits(mStr) || !DateUtil.isAllDigits(dStr)) {
      return false;
    }
    const year: number = Number(yStr);
    const month: number = Number(mStr);
    const day: number = Number(dStr);
    if (year < 1970 || year > 2150 || month < 1 || month > 12) {
      return false;
    }
    const maxDay: number = DateUtil.daysInMonth(year, month);
    return day >= 1 && day <= maxDay;
  }

  private static isAllDigits(s: string): boolean {
    if (s.length === 0) {
      return false;
    }
    for (let i = 0; i < s.length; i++) {
      const code: number = s.charCodeAt(i);
      if (code < 48 || code > 57) {
        return false;
      }
    }
    return true;
  }

  static parseDateParts(dateStr: string): DateParts {
    const year: number = Number(dateStr.substring(0, 4));
    const month: number = Number(dateStr.substring(5, 7));
    const day: number = Number(dateStr.substring(8, 10));
    return new DateParts(year, month, day);
  }

  static formatDateParts(year: number, month: number, day: number): string {
    return `${year}-${DateUtil.pad2(month)}-${DateUtil.pad2(day)}`;
  }

  static todayString(): string {
    const now: Date = new Date();
    return DateUtil.formatDateParts(now.getFullYear(), now.getMonth() + 1, now.getDate());
  }

  static toUtcDayNumber(dateStr: string): number {
    const p: DateParts = DateUtil.parseDateParts(dateStr);
    return Math.floor(Date.UTC(p.year, p.month - 1, p.day) / MS_PER_DAY);
  }

  static fromUtcDayNumber(dayNum: number): string {
    const d: Date = new Date(dayNum * MS_PER_DAY);
    return DateUtil.formatDateParts(d.getUTCFullYear(), d.getUTCMonth() + 1, d.getUTCDate());
  }

  static addDays(dateStr: string, delta: number): string {
    return DateUtil.fromUtcDayNumber(DateUtil.toUtcDayNumber(dateStr) + delta);
  }

  static diffDays(fromDate: string, toDate: string): number {
    return DateUtil.toUtcDayNumber(toDate) - DateUtil.toUtcDayNumber(fromDate);
  }

  static compareDates(a: string, b: string): number {
    if (a < b) {
      return -1;
    }
    if (a > b) {
      return 1;
    }
    return 0;
  }

  /**
   * 返回星期索引：0=周一, 1=周二, ..., 6=周日（符合国内日历习惯）
   */
  static weekdayMondayFirst(dateStr: string): number {
    const p: DateParts = DateUtil.parseDateParts(dateStr);
    const sunFirst: number = new Date(Date.UTC(p.year, p.month - 1, p.day)).getUTCDay();
    return (sunFirst + 6) % 7;
  }

  static weekdayLabel(dateStr: string): string {
    if (!DateUtil.isValidDateString(dateStr)) {
      return '';
    }
    const labels: string[] = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    return labels[DateUtil.weekdayMondayFirst(dateStr)];
  }

  static formatShortChinese(dateStr: string): string {
    if (!DateUtil.isValidDateString(dateStr)) {
      return '--';
    }
    const p: DateParts = DateUtil.parseDateParts(dateStr);
    return `${p.month}月${p.day}日`;
  }

  static formatFullChinese(dateStr: string): string {
    if (!DateUtil.isValidDateString(dateStr)) {
      return '--';
    }
    const p: DateParts = DateUtil.parseDateParts(dateStr);
    return `${p.year}年${p.month}月${p.day}日`;
  }

  static formatMonthTitle(year: number, month: number): string {
    return `${year}年${month}月`;
  }

  static shiftMonth(year: number, month: number, deltaMonths: number): YearMonth {
    const total: number = (year * 12 + (month - 1)) + deltaMonths;
    const nextYear: number = Math.floor(total / 12);
    const nextMonth: number = ((total % 12) + 12) % 12 + 1;
    return new YearMonth(nextYear, nextMonth);
  }
}
