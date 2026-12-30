import { common } from '@kit.AbilityKit';
import { pasteboard } from '@kit.BasicServicesKit';
import {
  BloodColor,
  BloodTexture,
  CalendarViewStyle,
  CycleStats,
  CycleSummary,
  DailyLog,
  DayCalendarInfo,
  PeriodRecord,
  PredictedCycle,
  TrackingMode,
  UserSettings,
  WidgetSnapshot
} from '../model/CycleModels';
import { CycleEngine } from '../domain/CycleEngine';
import { DateParts, DateUtil, YearMonth } from '../domain/DateUtil';
import { AppRepository, ImportOutcome } from '../data/AppRepository';
import { BackupExportResult, FileBackupService } from '../data/FileBackupService';
import { BiometricAuthService } from '../service/BiometricAuthService';
import { ThemeRuntimeService } from '../service/ThemeRuntimeService';
import { DailyRecordSheet } from '../components/DailyRecordSheet';
import { DoctorReportSheet } from '../components/DoctorReportSheet';
import { PeriodEditSheet } from '../components/PeriodEditSheet';
import { PinOverlayMode, PrivacyLockOverlay } from '../components/PrivacyLockOverlay';
import { PrivacyStatementSheet } from '../components/PrivacyStatementSheet';
import { TodayTab } from './TodayTab';
import { CalendarTab } from './CalendarTab';
import { InsightsTab } from './InsightsTab';
import { SettingsTab } from './SettingsTab';
import { ThemePalette, ThemeRegistry } from '../theme/AppTheme';

interface TabNavMeta {
  index: number;
  icon: string;
  label: string;
}

const TAB_ITEMS: TabNavMeta[] = [
  { index: 0, icon: '☾', label: '今日' },
  { index: 1, icon: '▦', label: '日历' },
  { index: 2, icon: '∿', label: '趋势' },
  { index: 3, icon: '◎', label: '我的' }
];

/**
 * 素月 PureMoon 主入口页面
 */
@Entry
@Component
struct Index {
  @StorageProp('activeTheme') @Watch('onActiveThemeChanged') theme: ThemePalette = ThemeRegistry.defaultLight();
  @StorageLink('appLocked') @Watch('onAppLockedChanged') appLocked: boolean = false;
  @StorageLink('pendingTab') @Watch('onPendingTabChanged') pendingTab: number = -1;
  @StorageProp('topSafeAreaHeight') topSafeAreaHeight: number = 36;
  @StorageProp('bottomSafeAreaHeight') bottomSafeAreaHeight: number = 16;
  @StorageProp('leftSafeAreaWidth') leftSafeAreaWidth: number = 0;
  @StorageProp('rightSafeAreaWidth') rightSafeAreaWidth: number = 0;

  @State currentTab: number = 0;

  @State today: string = DateUtil.todayString();
  @State calYear: number = 2026;
  @State calMonth: number = 12;
  @State selectedDate: string = '';

  @State settings: UserSettings = new UserSettings();
  @State summary: CycleSummary = new CycleSummary(DateUtil.todayString());
  @State todayLog: DailyLog = new DailyLog(DateUtil.todayString());
  @State selectedLog: DailyLog = new DailyLog(DateUtil.todayString());
  @State calendarCells: DayCalendarInfo[] = [];
  @State stats: CycleStats = new CycleStats();
  @State widgetSnapshot: WidgetSnapshot = new WidgetSnapshot(
    '准备就绪', '记录首次经期', '纯本地离线', '#C47072', '#FAEAE9',
    '经期守护', '本地离线', 0, '点击记录开启预测', false, ''
  );
  @State periodCount: number = 0;
  @State logCount: number = 0;
  @State biometricAvailable: boolean = false;

  // 底部每日记录抽屉状态
  @State showRecordSheet: boolean = false;
  @State sheetDate: string = '';
  @State sheetInitialPeriod: boolean = false;
  @State sheetInitialLog: DailyLog = new DailyLog('');

  // 应用内隐私声明与权限说明抽屉状态
  @State showPrivacySheet: boolean = false;

  // 就诊摘要与 CSV 导出抽屉状态
  @State showReportSheet: boolean = false;
  @State reportText: string = '';
  @State csvText: string = '';

  // 未来 3 个周期预测与浮动区间
  @State upcomingPredictions: PredictedCycle[] = [];
  @State predictionSpreadDays: number = 0;

  // 历史经期区间编辑 / 快捷补记抽屉状态
  @State showPeriodEditSheet: boolean = false;
  @State editingPeriodId: string = '';
  @State editingPeriodStart: string = '';
  @State editingPeriodEnd: string = '';
  @State editingPeriodNote: string = '';

  // PIN 设置/关闭弹窗状态
  @State pinOverlayVisible: boolean = false;
  @State pinOverlayMode: PinOverlayMode = PinOverlayMode.SETUP;

  private repo: AppRepository = AppRepository.getInstance();
  private tabsController: TabsController = new TabsController();
  private dirtyCalendar: boolean = false;
  private dirtyStats: boolean = false;

  onActiveThemeChanged(): void {
    if (this.repo.isInitialized()) {
      this.widgetSnapshot = this.repo.getWidgetSnapshot(this.today, this.theme);
    }
  }

  onAppLockedChanged(): void {
    if (this.appLocked) {
      // 锁屏时立即关闭底部模态抽屉，避免 bindSheet 层级高于页面 Stack 导致隐私泄露
      this.showRecordSheet = false;
      this.showPrivacySheet = false;
      this.showReportSheet = false;
      this.showPeriodEditSheet = false;
      this.pinOverlayVisible = false;
    }
  }

  onBackPress(): boolean {
    // 优先关闭非锁屏浮层/抽屉，不直接退出应用；锁屏态交由系统退回桌面，绝不绕过解锁
    if (this.pinOverlayVisible) {
      this.pinOverlayVisible = false;
      return true;
    }
    if (this.showPeriodEditSheet) {
      this.showPeriodEditSheet = false;
      return true;
    }
    if (this.showReportSheet) {
      this.showReportSheet = false;
      return true;
    }
    if (this.showPrivacySheet) {
      this.showPrivacySheet = false;
      return true;
    }
    if (this.showRecordSheet) {
      this.showRecordSheet = false;
      return true;
    }
    return false;
  }

  async aboutToAppear(): Promise<void> {
    this.today = DateUtil.todayString();
    const parts: DateParts = DateUtil.parseDateParts(this.today);
    this.calYear = parts.year;
    this.calMonth = parts.month;
    this.selectedDate = this.today;
    this.biometricAvailable = BiometricAuthService.isBiometricAvailable();

    try {
      const ctx: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
      if (!this.repo.isInitialized()) {
        await this.repo.init(ctx);
      }

      ThemeRuntimeService.applySettings(ctx, this.repo.getSettings(), ctx.config.colorMode);
      if (this.repo.getSettings().privacyLockEnabled) {
        this.appLocked = true;
      }
      this.refreshViewState();
      this.applyPendingTab();
    } catch (_err) {
      this.showToast('初始化本地存储异常，请重启应用');
    }
  }

  onPageShow(): void {
    this.biometricAvailable = BiometricAuthService.isBiometricAvailable();
    if (this.repo.isInitialized()) {
      const prevToday: string = this.today;
      const latestToday: string = DateUtil.todayString();
      if (latestToday !== prevToday) {
        if (this.selectedDate === prevToday || this.selectedDate.length === 0) {
          this.selectedDate = latestToday;
        }
        const parts: DateParts = DateUtil.parseDateParts(latestToday);
        this.calYear = parts.year;
        this.calMonth = parts.month;
      }
      this.refreshViewState();
    }
  }

  onPendingTabChanged(): void {
    this.applyPendingTab();
  }

  private applyPendingTab(): void {
    if (this.pendingTab >= 0 && this.pendingTab <= 3) {
      const target: number = this.pendingTab;
      this.showRecordSheet = false;
      this.showPrivacySheet = false;
      this.showReportSheet = false;
      this.showPeriodEditSheet = false;
      this.pinOverlayVisible = false;
      this.currentTab = target;
      this.tabsController.changeIndex(target);
      this.flushDirtyForTab(target);
      this.pendingTab = -1;
    }
  }

  private refreshViewState(): void {
    this.today = DateUtil.todayString();
    if (this.selectedDate.length === 0) {
      this.selectedDate = this.today;
    }
    this.settings = this.repo.getSettings();
    this.summary = this.repo.getTodaySummary(this.today);
    this.todayLog = this.repo.getLogForDate(this.today);
    this.selectedLog = this.repo.getLogForDate(this.selectedDate);
    this.calendarCells = this.repo.getMonthCalendar(this.calYear, this.calMonth, this.today);
    this.stats = this.repo.getStats(this.today);
    this.upcomingPredictions = this.repo.getUpcomingPredictions(this.today, 3);
    this.predictionSpreadDays = this.repo.getPredictionSpreadDays(this.today);
    this.widgetSnapshot = this.repo.getWidgetSnapshot(this.today, this.theme);
    this.periodCount = this.repo.getPeriodCount();
    this.logCount = this.repo.getDailyLogCount();
    this.dirtyCalendar = false;
    this.dirtyStats = false;
  }

  private refreshCounts(): void {
    this.periodCount = this.repo.getPeriodCount();
    this.logCount = this.repo.getDailyLogCount();
  }

  private flushDirtyForTab(tabIdx: number): void {
    if (tabIdx === 1 && this.dirtyCalendar) {
      this.calendarCells = this.repo.getMonthCalendar(this.calYear, this.calMonth, this.today);
      this.selectedLog = this.repo.getLogForDate(this.selectedDate);
      this.upcomingPredictions = this.repo.getUpcomingPredictions(this.today, 3);
      this.predictionSpreadDays = this.repo.getPredictionSpreadDays(this.today);
      this.dirtyCalendar = false;
    } else if (tabIdx === 2 && this.dirtyStats) {
      this.stats = this.repo.getStats(this.today);
      this.dirtyStats = false;
    }
  }

  private refreshAfterTodayLogChange(updated: DailyLog, affectsSummary: boolean): void {
    this.todayLog = updated;
    if (this.selectedDate === this.today) {
      this.selectedLog = updated;
    }
    if (affectsSummary) {
      this.summary = this.repo.getTodaySummary(this.today);
    }
    this.dirtyCalendar = true;
    this.dirtyStats = true;
    this.refreshCounts();
  }

  private showToast(message: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({
        message: message,
        duration: 2200
      });
    } catch (_err) {
      // ignore toast error when UI context is transitioning
    }
  }

  private openSheetForDate(date: string): void {
    if (this.appLocked) {
      return;
    }
    this.showPrivacySheet = false;
    this.showReportSheet = false;
    this.showPeriodEditSheet = false;
    this.pinOverlayVisible = false;
    this.sheetDate = date;
    this.sheetInitialPeriod = this.repo.isRecordedPeriodDate(date);
    this.sheetInitialLog = this.repo.getLogForDate(date);
    this.showRecordSheet = true;
  }

  private openPrivacyStatement(): void {
    if (this.appLocked) {
      return;
    }
    this.showRecordSheet = false;
    this.showReportSheet = false;
    this.showPeriodEditSheet = false;
    this.pinOverlayVisible = false;
    this.showPrivacySheet = true;
  }

  private async handlePeriodQuickAction(): Promise<void> {
    try {
      if (this.summary.isInPeriod) {
        await this.repo.endPeriod(this.today);
        this.showToast('已标记今日经期结束，辛苦啦');
      } else {
        await this.repo.startPeriod(this.today);
        this.showToast('已记录经期开始，注意保暖休息');
      }
      this.refreshViewState();
    } catch (_err) {
      this.showToast('保存失败，请稍后重试');
    }
  }

  private async handleSaveDailySheet(isPeriod: boolean, log: DailyLog): Promise<void> {
    try {
      const wasPeriod: boolean = this.repo.isRecordedPeriodDate(log.date);
      if (isPeriod !== wasPeriod) {
        await this.repo.togglePeriodDay(log.date);
      }
      await this.repo.saveDailyLog(log);
      this.showRecordSheet = false;
      this.refreshViewState();
      this.showToast('记录已本地加密保存');
    } catch (_err) {
      this.showToast('保存失败，请稍后重试');
    }
  }

  private async handleSwitchMode(mode: TrackingMode): Promise<void> {
    if (this.settings.mode === mode) {
      return;
    }
    try {
      const next: UserSettings = this.settings.clone();
      next.mode = mode;
      if (mode === TrackingMode.PREGNANCY && next.pregnancyLmpDate.length === 0) {
        const periods: PeriodRecord[] = this.repo.getPeriods();
        let chosenLmp: string = '';
        for (let i = periods.length - 1; i >= 0; i--) {
          if (DateUtil.compareDates(periods[i].startDate, this.today) <= 0) {
            chosenLmp = periods[i].startDate;
            break;
          }
        }
        next.pregnancyLmpDate = chosenLmp.length > 0 ? chosenLmp : DateUtil.addDays(this.today, -42);
      }
      await this.repo.updateSettings(next);
      this.refreshViewState();
      let msg: string = '已切换至经期守护模式';
      if (mode === TrackingMode.CONCEPTION) {
        msg = '已切换至科学备孕模式';
      } else if (mode === TrackingMode.PREGNANCY) {
        msg = '已开启好孕守护模式，祝平安顺遂';
      }
      this.showToast(msg);
    } catch (_err) {
      this.showToast('模式切换失败，请稍后重试');
    }
  }

  private async handleAdjustTodayWater(delta: number): Promise<void> {
    try {
      const updated: DailyLog = await this.repo.adjustWaterCups(this.today, delta);
      this.refreshAfterTodayLogChange(updated, false);
      if (delta > 0 && updated.waterCups === 8) {
        this.showToast('太棒了！今日 8 杯温水目标已达成');
      }
    } catch (_err) {
      this.showToast('保存饮水记录失败，请重试');
    }
  }

  private async handleToggleTodayFolic(): Promise<void> {
    try {
      const updated: DailyLog = await this.repo.toggleFolicAcid(this.today);
      this.refreshAfterTodayLogChange(updated, true);
      this.showToast(updated.folicAcidTaken ? '今日叶酸已打卡' : '已取消今日叶酸打卡');
    } catch (_err) {
      this.showToast('保存叶酸记录失败，请重试');
    }
  }

  private async handleQuickFlowPain(flowLevel: number, painLevel: number): Promise<void> {
    try {
      const updated: DailyLog = await this.repo.quickUpdateFlowPain(this.today, flowLevel, painLevel);
      this.refreshAfterTodayLogChange(updated, false);
      this.showToast('已更新今日经期状态');
    } catch (_err) {
      this.showToast('保存失败，请稍后重试');
    }
  }

  private async handleQuickBlood(bloodColor: BloodColor, bloodTexture: BloodTexture): Promise<void> {
    try {
      const updated: DailyLog = await this.repo.quickUpdateBlood(this.today, bloodColor, bloodTexture);
      this.refreshAfterTodayLogChange(updated, true);
      this.showToast('已更新今日经血记录');
    } catch (_err) {
      this.showToast('保存失败，请稍后重试');
    }
  }

  private async handleUpdateSettings(next: UserSettings): Promise<void> {
    try {
      const ctx: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prev: UserSettings = this.settings;
      const themeChanged: boolean = next.themePalette !== prev.themePalette ||
        next.colorSchemeMode !== prev.colorSchemeMode;
      const cycleAffectingChanged: boolean =
        next.mode !== prev.mode ||
        next.defaultCycleLength !== prev.defaultCycleLength ||
        next.defaultPeriodLength !== prev.defaultPeriodLength ||
        next.lutealPhaseLength !== prev.lutealPhaseLength ||
        next.showFertileInPeriodMode !== prev.showFertileInPeriodMode ||
        next.pregnancyLmpDate !== prev.pregnancyLmpDate;
      const reminderChanged: boolean =
        next.periodReminderDays !== prev.periodReminderDays ||
        next.ovulationReminderEnabled !== prev.ovulationReminderEnabled ||
        next.folicReminderEnabled !== prev.folicReminderEnabled;

      await this.repo.updateSettings(next);
      if (themeChanged) {
        ThemeRuntimeService.applySettings(ctx, this.repo.getSettings(), ctx.config.colorMode);
      }
      if (cycleAffectingChanged) {
        this.refreshViewState();
      } else {
        this.settings = this.repo.getSettings();
        if (reminderChanged) {
          this.summary = this.repo.getTodaySummary(this.today);
        }
        this.widgetSnapshot = this.repo.getWidgetSnapshot(this.today, this.theme);
      }
    } catch (_err) {
      this.showToast('设置保存失败，请稍后重试');
    }
  }

  private shiftCalendarMonth(delta: number): void {
    const ym: YearMonth = DateUtil.shiftMonth(this.calYear, this.calMonth, delta);
    this.calYear = ym.year;
    this.calMonth = ym.month;
    this.calendarCells = this.repo.getMonthCalendar(this.calYear, this.calMonth, this.today);
  }

  private shiftCalendarWeek(deltaWeeks: number): void {
    const baseDate: string = this.selectedDate.length > 0 ? this.selectedDate : this.today;
    const nextDate: string = DateUtil.addDays(baseDate, deltaWeeks * 7);
    this.selectedDate = nextDate;
    const parts: DateParts = DateUtil.parseDateParts(nextDate);
    if (parts.year !== this.calYear || parts.month !== this.calMonth) {
      this.calYear = parts.year;
      this.calMonth = parts.month;
      this.calendarCells = this.repo.getMonthCalendar(this.calYear, this.calMonth, this.today);
    }
    this.selectedLog = this.repo.getLogForDate(this.selectedDate);
  }

  private async handleChangeCalendarStyle(style: CalendarViewStyle): Promise<void> {
    if (this.settings.calendarViewStyle === style) {
      return;
    }
    try {
      if (style === CalendarViewStyle.WEEK_CARDS) {
        const selParts: DateParts = DateUtil.parseDateParts(this.selectedDate.length > 0 ? this.selectedDate : this.today);
        if (selParts.year !== this.calYear || selParts.month !== this.calMonth) {
          const todayParts: DateParts = DateUtil.parseDateParts(this.today);
          if (todayParts.year === this.calYear && todayParts.month === this.calMonth) {
            this.selectedDate = this.today;
          } else {
            this.selectedDate = DateUtil.formatDateParts(this.calYear, this.calMonth, 1);
          }
          this.selectedLog = this.repo.getLogForDate(this.selectedDate);
        }
      }
      const next: UserSettings = this.settings.clone();
      next.calendarViewStyle = style;
      await this.repo.updateSettings(next);
      this.settings = this.repo.getSettings();
    } catch (_err) {
      this.showToast('日历视图切换失败，请重试');
    }
  }

  private jumpCalendarToToday(): void {
    const parts: DateParts = DateUtil.parseDateParts(this.today);
    this.calYear = parts.year;
    this.calMonth = parts.month;
    this.selectedDate = this.today;
    this.calendarCells = this.repo.getMonthCalendar(this.calYear, this.calMonth, this.today);
    this.selectedLog = this.repo.getLogForDate(this.selectedDate);
  }

  private async handleExportBackup(): Promise<void> {
    try {
      const ctx: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const result: BackupExportResult = await this.repo.exportBackup(ctx);
      if (!result.cancelled) {
        this.showToast(result.message);
      }
    } catch (_err) {
      this.showToast('导出备份失败，请稍后重试');
    }
  }

  private async handleImportBackup(): Promise<void> {
    try {
      const ctx: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const outcome: ImportOutcome = await this.repo.importBackup(ctx);
      if (outcome.ok) {
        ThemeRuntimeService.applySettings(ctx, this.repo.getSettings(), ctx.config.colorMode);
        this.refreshViewState();
      }
      if (!outcome.cancelled) {
        this.showToast(outcome.message);
      }
    } catch (_err) {
      this.showToast('导入恢复失败，请检查备份文件');
    }
  }

  private confirmClearAllData(): void {
    if (this.appLocked) {
      return;
    }
    try {
      this.getUIContext().showAlertDialog({
        title: '清空全部本地记录？',
        message: '此操作将永久删除本机所有经期与备孕日志，建议先导出 JSON 备份。',
        autoCancel: true,
        alignment: DialogAlignment.Center,
        primaryButton: {
          value: '取消',
          fontColor: this.theme.inkSecondary,
          action: () => {}
        },
        secondaryButton: {
          value: '确认清空',
          fontColor: this.theme.danger,
          action: () => {
            this.repo.clearAllData().then(() => {
              this.refreshViewState();
              this.showToast('全部本地记录已清空');
            }).catch(() => {
              this.showToast('清空失败，请稍后重试');
            });
          }
        }
      });
    } catch (_err) {
      this.showToast('弹窗打开失败，请稍后重试');
    }
  }

  private confirmDeletePeriod(periodId: string): void {
    if (this.appLocked) {
      return;
    }
    try {
      this.getUIContext().showAlertDialog({
        title: '删除该段经期记录？',
        message: '删除后将自动重新计算周期与排卵预测。',
        autoCancel: true,
        alignment: DialogAlignment.Center,
        primaryButton: {
          value: '取消',
          fontColor: this.theme.inkSecondary,
          action: () => {}
        },
        secondaryButton: {
          value: '删除',
          fontColor: this.theme.danger,
          action: () => {
            this.repo.deletePeriodById(periodId).then(() => {
              this.refreshViewState();
              this.showToast('已删除该段记录');
            }).catch(() => {
              this.showToast('删除失败，请稍后重试');
            });
          }
        }
      });
    } catch (_err) {
      this.showToast('弹窗打开失败，请稍后重试');
    }
  }

  @Builder
  private RecordSheetBuilder() {
    DailyRecordSheet({
      targetDate: this.sheetDate,
      mode: this.settings.mode,
      initialIsPeriod: this.sheetInitialPeriod,
      initialLog: this.sheetInitialLog,
      onSave: (isPeriod: boolean, log: DailyLog) => {
        this.handleSaveDailySheet(isPeriod, log);
      },
      onClose: () => {
        this.showRecordSheet = false;
      }
    })
  }

  private openDoctorReport(): void {
    if (this.appLocked) {
      return;
    }
    this.showRecordSheet = false;
    this.showPrivacySheet = false;
    this.showPeriodEditSheet = false;
    this.pinOverlayVisible = false;
    this.reportText = this.repo.getMedicalSummaryReport(this.today);
    this.csvText = this.repo.getCsvExport();
    this.showReportSheet = true;
  }

  private openPeriodEditor(periodId: string): void {
    if (this.appLocked) {
      return;
    }
    this.showRecordSheet = false;
    this.showPrivacySheet = false;
    this.showReportSheet = false;
    this.pinOverlayVisible = false;
    if (periodId.length > 0) {
      const existing: PeriodRecord | null = this.repo.getPeriodById(periodId);
      if (existing === null) {
        this.showToast('未找到该段经期记录');
        return;
      }
      this.editingPeriodId = existing.id;
      this.editingPeriodStart = existing.startDate;
      this.editingPeriodEnd = existing.endDate;
      this.editingPeriodNote = existing.note;
    } else {
      const safeLen: number = Math.max(1, Math.min(14, this.settings.defaultPeriodLength));
      this.editingPeriodId = '';
      this.editingPeriodStart = DateUtil.addDays(this.today, -(safeLen - 1));
      this.editingPeriodEnd = this.today;
      this.editingPeriodNote = '';
    }
    this.showPeriodEditSheet = true;
  }

  private async handleSavePeriodRange(existingId: string, startDate: string, endDate: string, note: string): Promise<void> {
    try {
      await this.repo.upsertPeriodRange(existingId, startDate, endDate, note);
      this.showPeriodEditSheet = false;
      this.refreshViewState();
      this.showToast(existingId.length > 0 ? '已更新该段经期记录' : '已补记历史经期记录');
    } catch (_err) {
      this.showToast('保存经期区间失败，请检查日期后重试');
    }
  }

  private async handleCopyUpcomingSchedule(): Promise<void> {
    const showFertile: boolean = this.settings.mode === TrackingMode.CONCEPTION ||
      this.settings.showFertileInPeriodMode;
    const text: string = CycleEngine.buildUpcomingScheduleText(
      this.upcomingPredictions,
      this.predictionSpreadDays,
      this.settings.widgetPrivacyMask,
      showFertile
    );
    await this.handleCopyReportText(
      text,
      this.settings.widgetPrivacyMask ? '已复制脱敏后的未来日程提醒' : '已复制未来 3 次周期日程提醒'
    );
  }

  @Builder
  private PeriodEditSheetBuilder() {
    PeriodEditSheet({
      editingId: this.editingPeriodId,
      initialStartDate: this.editingPeriodStart,
      initialEndDate: this.editingPeriodEnd,
      initialNote: this.editingPeriodNote,
      maxDate: this.today,
      defaultPeriodLength: this.settings.defaultPeriodLength,
      onSave: (existingId: string, startDate: string, endDate: string, note: string) => {
        this.handleSavePeriodRange(existingId, startDate, endDate, note);
      },
      onClose: () => {
        this.showPeriodEditSheet = false;
      }
    })
  }

  private async handleCopyReportText(content: string, label: string): Promise<void> {
    if (content.trim().length === 0) {
      this.showToast('暂无可复制的内容');
      return;
    }
    try {
      const data: pasteboard.PasteData = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, content);
      await pasteboard.getSystemPasteboard().setData(data);
      this.showToast(label);
    } catch (_err) {
      this.showToast('复制失败，请长按正文手动选择复制');
    }
  }

  private async handleExportReportFile(content: string, isCsv: boolean): Promise<void> {
    if (content.trim().length === 0) {
      this.showToast('暂无可导出的内容');
      return;
    }
    try {
      const ctx: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const dateTag: string = this.today.replace(/-/g, '');
      const result: BackupExportResult = await FileBackupService.exportTextFile(
        ctx,
        content,
        isCsv ? `PureMoon_Records_${dateTag}.csv` : `PureMoon_Summary_${dateTag}.txt`,
        isCsv ? ['CSV|.csv'] : ['TXT|.txt'],
        isCsv ? 'CSV 明细已导出到本地文件' : '就诊摘要报告已导出到本地文件'
      );
      if (!result.cancelled) {
        this.showToast(result.message);
      }
    } catch (_err) {
      this.showToast('导出失败，请稍后重试');
    }
  }

  @Builder
  private PrivacyStatementSheetBuilder() {
    PrivacyStatementSheet({
      onClose: () => {
        this.showPrivacySheet = false;
      }
    })
  }

  @Builder
  private DoctorReportSheetBuilder() {
    DoctorReportSheet({
      reportText: this.reportText,
      csvText: this.csvText,
      today: this.today,
      onCopyText: (content: string, label: string) => {
        this.handleCopyReportText(content, label);
      },
      onExportReportFile: (content: string, isCsv: boolean) => {
        this.handleExportReportFile(content, isCsv);
      },
      onClose: () => {
        this.showReportSheet = false;
      }
    })
  }

  @Builder
  private TabBarItem(item: TabNavMeta) {
    Column({ space: 3 }) {
      Text(item.icon)
        .fontSize(18)
        .fontColor(this.currentTab === item.index ? this.theme.coral : this.theme.inkMuted)
        .opacity(this.currentTab === item.index ? 1.0 : 0.72)
        .scale({
          x: this.currentTab === item.index ? 1.08 : 1.0,
          y: this.currentTab === item.index ? 1.08 : 1.0
        })
        .animation({ duration: 180, curve: Curve.EaseOut })
        .accessibilityLevel('no')
      Text(item.label)
        .fontSize(11)
        .fontWeight(this.currentTab === item.index ? FontWeight.Bold : FontWeight.Normal)
        .fontColor(this.currentTab === item.index ? this.theme.coralDeep : this.theme.inkMuted)
        .opacity(this.currentTab === item.index ? 1.0 : 0.78)
        .animation({ duration: 180, curve: Curve.EaseOut })
    }
    .width('100%')
    .height(54)
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .accessibilityGroup(true)
    .accessibilityText(item.label)
    .accessibilitySelected(this.currentTab === item.index)
  }

  build() {
    Stack() {
      Column() {
        Tabs({ barPosition: BarPosition.End, index: $$this.currentTab, controller: this.tabsController }) {
          TabContent() {
            TodayTab({
              summary: this.summary,
              todayLog: this.todayLog,
              settings: this.settings,
              onSwitchMode: (mode: TrackingMode) => {
                this.handleSwitchMode(mode);
              },
              onPeriodAction: () => {
                this.handlePeriodQuickAction();
              },
              onOpenTodaySheet: () => {
                this.openSheetForDate(this.today);
              },
              onAdjustWater: (delta: number) => {
                this.handleAdjustTodayWater(delta);
              },
              onToggleFolic: () => {
                this.handleToggleTodayFolic();
              },
              onQuickFlowPain: (flowLevel: number, painLevel: number) => {
                this.handleQuickFlowPain(flowLevel, painLevel);
              },
              onQuickBlood: (bloodColor: BloodColor, bloodTexture: BloodTexture) => {
                this.handleQuickBlood(bloodColor, bloodTexture);
              }
            })
          }.tabBar(this.TabBarItem(TAB_ITEMS[0]))

          TabContent() {
            CalendarTab({
              year: this.calYear,
              month: this.calMonth,
              selectedDate: this.selectedDate,
              cells: this.calendarCells,
              selectedLog: this.selectedLog,
              mode: this.settings.mode,
              showFertile: this.settings.mode === TrackingMode.CONCEPTION || this.settings.showFertileInPeriodMode,
              calendarViewStyle: this.settings.calendarViewStyle,
              upcomingPredictions: this.upcomingPredictions,
              predictionSpreadDays: this.predictionSpreadDays,
              onPrevMonth: () => {
                this.shiftCalendarMonth(-1);
              },
              onNextMonth: () => {
                this.shiftCalendarMonth(1);
              },
              onPrevWeek: () => {
                this.shiftCalendarWeek(-1);
              },
              onNextWeek: () => {
                this.shiftCalendarWeek(1);
              },
              onJumpToday: () => {
                this.jumpCalendarToToday();
              },
              onSelectDate: (date: string) => {
                this.selectedDate = date;
                const p: DateParts = DateUtil.parseDateParts(date);
                if (p.year !== this.calYear || p.month !== this.calMonth) {
                  this.calYear = p.year;
                  this.calMonth = p.month;
                  this.calendarCells = this.repo.getMonthCalendar(this.calYear, this.calMonth, this.today);
                }
                this.selectedLog = this.repo.getLogForDate(this.selectedDate);
              },
              onChangeCalendarStyle: (style: CalendarViewStyle) => {
                this.handleChangeCalendarStyle(style);
              },
              onTogglePeriodOnSelected: () => {
                this.repo.togglePeriodDay(this.selectedDate).then(() => {
                  this.refreshViewState();
                  this.showToast('已更新当日经期标记');
                }).catch(() => {
                  this.showToast('保存失败，请稍后重试');
                });
              },
              onStartPeriodOnSelected: () => {
                const targetDate: string = this.selectedDate;
                const before: string = JSON.stringify(this.repo.getPeriods());
                this.repo.startPeriod(targetDate).then(() => {
                  const changed: boolean = JSON.stringify(this.repo.getPeriods()) !== before;
                  this.refreshViewState();
                  this.showToast(changed
                    ? `已标记 ${DateUtil.formatShortChinese(targetDate)} 经期开始`
                    : '该日期已处于经期记录范围内');
                }).catch(() => {
                  this.showToast('保存失败，请稍后重试');
                });
              },
              onEndPeriodOnSelected: () => {
                const targetDate: string = this.selectedDate;
                const before: string = JSON.stringify(this.repo.getPeriods());
                this.repo.endPeriod(targetDate).then(() => {
                  const changed: boolean = JSON.stringify(this.repo.getPeriods()) !== before;
                  this.refreshViewState();
                  this.showToast(changed
                    ? `已标记 ${DateUtil.formatShortChinese(targetDate)} 经期结束`
                    : '未找到 14 天内可结束的经期开始记录');
                }).catch(() => {
                  this.showToast('保存失败，请稍后重试');
                });
              },
              onOpenSheetForSelected: () => {
                this.openSheetForDate(this.selectedDate);
              },
              onCopyUpcomingSchedule: () => {
                this.handleCopyUpcomingSchedule();
              }
            })
          }.tabBar(this.TabBarItem(TAB_ITEMS[1]))

          TabContent() {
            Column() {
              InsightsTab({
                stats: this.stats,
                mode: this.settings.mode,
                onDeletePeriod: (id: string) => {
                  this.confirmDeletePeriod(id);
                },
                onEditPeriod: (id: string) => {
                  this.openPeriodEditor(id);
                },
                onAddPeriod: () => {
                  this.openPeriodEditor('');
                },
                onOpenDoctorReport: () => {
                  this.openDoctorReport();
                }
              })
            }
            .width('100%')
            .height('100%')
            .bindSheet($$this.showPeriodEditSheet, this.PeriodEditSheetBuilder(), {
              height: SheetSize.LARGE,
              preferType: SheetType.BOTTOM,
              dragBar: true,
              showClose: false,
              backgroundColor: this.theme.bgCanvas,
              onDisappear: () => {
                this.showPeriodEditSheet = false;
              }
            })
          }.tabBar(this.TabBarItem(TAB_ITEMS[2]))

          TabContent() {
            SettingsTab({
              settings: this.settings,
              widgetSnapshot: this.widgetSnapshot,
              biometricAvailable: this.biometricAvailable,
              periodCount: this.periodCount,
              logCount: this.logCount,
              onUpdateSettings: (next: UserSettings) => {
                this.handleUpdateSettings(next);
              },
              onRequestEnablePin: () => {
                if (this.appLocked) {
                  return;
                }
                this.showRecordSheet = false;
                this.showPrivacySheet = false;
                this.showReportSheet = false;
                this.showPeriodEditSheet = false;
                this.pinOverlayMode = PinOverlayMode.SETUP;
                this.pinOverlayVisible = true;
              },
              onRequestDisablePin: () => {
                if (this.appLocked) {
                  return;
                }
                this.showRecordSheet = false;
                this.showPrivacySheet = false;
                this.showReportSheet = false;
                this.showPeriodEditSheet = false;
                this.pinOverlayMode = PinOverlayMode.DISABLE;
                this.pinOverlayVisible = true;
              },
              onExportBackup: () => {
                this.handleExportBackup();
              },
              onImportBackup: () => {
                this.handleImportBackup();
              },
              onRequestClearAll: () => {
                this.confirmClearAllData();
              },
              onOpenPrivacyStatement: () => {
                this.openPrivacyStatement();
              },
              onOpenDoctorReport: () => {
                this.openDoctorReport();
              }
            })
          }.tabBar(this.TabBarItem(TAB_ITEMS[3]))
        }
        .barBackgroundColor(this.theme.bgCard)
        .barHeight(56)
        .barMode(BarMode.Fixed)
        .animationDuration(240)
        .animationMode(AnimationMode.CONTENT_FIRST)
        .scrollable(false)
        .onChange((index: number) => {
          this.currentTab = index;
          this.flushDirtyForTab(index);
        })
        .layoutWeight(1)
        .bindSheet($$this.showReportSheet, this.DoctorReportSheetBuilder(), {
          height: SheetSize.LARGE,
          preferType: SheetType.BOTTOM,
          dragBar: true,
          showClose: false,
          backgroundColor: this.theme.bgCanvas,
          onDisappear: () => {
            this.showReportSheet = false;
          }
        })

        // 底部手势指示条安全区背景与 TabBar 保持同色，避免沉浸式底栏色差割裂
        if (this.bottomSafeAreaHeight > 0) {
          Row()
            .width('100%')
            .height(this.bottomSafeAreaHeight)
            .backgroundColor(this.theme.bgCard)
        }
      }
      .width('100%')
      .height('100%')
      .padding({
        top: this.topSafeAreaHeight,
        left: this.leftSafeAreaWidth,
        right: this.rightSafeAreaWidth
      })
      .backgroundColor(this.theme.bgCanvas)
      .bindSheet($$this.showRecordSheet, this.RecordSheetBuilder(), {
        height: SheetSize.LARGE,
        preferType: SheetType.BOTTOM,
        dragBar: true,
        showClose: false,
        backgroundColor: this.theme.bgCanvas,
        onDisappear: () => {
          this.showRecordSheet = false;
        }
      })

      // 锁屏遮罩（启动/后台返回触发，显式 sibling zIndex 确保始终高于普通页面与设置浮层）
      if (this.appLocked && this.settings.privacyLockEnabled) {
        PrivacyLockOverlay({
          mode: PinOverlayMode.UNLOCK,
          biometricEnabled: this.settings.biometricEnabled,
          onVerifyPin: (pin: string): boolean => this.repo.verifyPin(pin),
          onUnlocked: () => {
            this.appLocked = false;
          }
        })
          .zIndex(120)
      }

      // PIN 设置 / 关闭遮罩
      if (this.pinOverlayVisible) {
        PrivacyLockOverlay({
          mode: this.pinOverlayMode,
          biometricEnabled: false,
          onVerifyPin: (pin: string): boolean => this.repo.verifyPin(pin),
          onPinConfigured: (pin: string) => {
            this.repo.enablePinLock(pin).then(() => {
              this.pinOverlayVisible = false;
              this.refreshViewState();
              this.showToast('应用隐私锁已开启');
            }).catch(() => {
              this.showToast('开启隐私锁失败，请重试');
            });
          },
          onDisableConfirmed: () => {
            this.repo.disablePinLock().then(() => {
              this.pinOverlayVisible = false;
              this.appLocked = false;
              this.refreshViewState();
              this.showToast('应用隐私锁已关闭');
            }).catch(() => {
              this.showToast('关闭隐私锁失败，请重试');
            });
          },
          onCancel: () => {
            this.pinOverlayVisible = false;
          }
        })
          .zIndex(100)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.theme.bgCanvas)
    .bindSheet($$this.showPrivacySheet, this.PrivacyStatementSheetBuilder(), {
      height: SheetSize.LARGE,
      preferType: SheetType.BOTTOM,
      dragBar: true,
      showClose: false,
      backgroundColor: this.theme.bgCanvas,
      onDisappear: () => {
        this.showPrivacySheet = false;
      }
    })
  }
}
