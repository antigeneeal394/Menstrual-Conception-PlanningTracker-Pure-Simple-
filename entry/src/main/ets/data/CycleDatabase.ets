import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  BloodColor,
  BloodTexture,
  DailyLog,
  IntimacyType,
  LhTestResult,
  MucusType,
  PeriodRecord
} from '../model/CycleModels';
import {
  ColumnMigrationSpec,
  CURRENT_DB_SCHEMA_VERSION,
  PERMANENT_DB_NAME,
  PRE_UPGRADE_RDB_BACKUP_NAME,
  SchemaMigrationPlan,
  SchemaMigrationStep,
  SQL_CREATE_MIGRATIONS,
  TABLE_FORMS,
  TABLE_LOGS,
  TABLE_MIGRATIONS,
  TABLE_PERIODS
} from '../domain/SchemaMigrationPlan';

const LOG_DOMAIN: number = 0x1024;
const LOG_TAG: string = 'PureMoonDB';
const ERR_RDB_CORRUPTED: number = 14800011;

/**
 * 本地离线加密 SQLite 数据库（HarmonyOS RelationalStore，SecurityLevel S2 + encrypt: true）
 *
 * 版本升级零丢数据保证：
 * 1. 永久固定库名（puremoon_cycle_v1.db）、安全等级（S2）与加密开关（encrypt: true）。
 * 2. 基于 RdbStore.version + PRAGMA table_info 的事务级有序增量迁移，升级前自动执行 db.backup 原生备份。
 * 3. 永不调用 deleteRdbStore 或 DROP TABLE；低版本打开高版本库时非破坏性兼容读取。
 * 4. 所有 ResultSet 列读取均做 isColumnNull 判空，兼容任意历史版本迁移后的 NULL 单元格。
 */
export class CycleDatabase {
  private store: relationalStore.RdbStore | null = null;
  private initPromise: Promise<void> | null = null;
  private activeSchemaVersion: number = CURRENT_DB_SCHEMA_VERSION;
  private upgradedOnLaunch: boolean = false;

  async init(context: common.Context): Promise<void> {
    if (this.store !== null) {
      return;
    }
    if (this.initPromise !== null) {
      await this.initPromise;
      return;
    }
    this.initPromise = this.openAndMigrate(context);
    try {
      await this.initPromise;
    } finally {
      this.initPromise = null;
    }
  }

  getSchemaVersion(): number {
    return this.activeSchemaVersion;
  }

  didUpgradeOnLaunch(): boolean {
    return this.upgradedOnLaunch;
  }

  private async openAndMigrate(context: common.Context): Promise<void> {
    const config: relationalStore.StoreConfig = {
      name: PERMANENT_DB_NAME,
      securityLevel: relationalStore.SecurityLevel.S2,
      encrypt: true
    };
    const db: relationalStore.RdbStore = await relationalStore.getRdbStore(context, config);
    try {
      await this.runVersionedMigrations(db);
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      if (err.code === ERR_RDB_CORRUPTED) {
        hilog.error(LOG_DOMAIN, LOG_TAG, 'RDB corruption detected (14800011), attempting native pre-upgrade restore.');
        const restored: boolean = await this.tryRestoreFromNativeBackup(db);
        if (restored) {
          await this.runVersionedMigrations(db);
        } else {
          throw new Error('Encrypted database corrupted and native backup unavailable');
        }
      } else {
        throw new Error(err.message !== undefined ? err.message : 'Database migration failed');
      }
    }
    this.store = db;
    this.activeSchemaVersion = db.version > 0 ? db.version : CURRENT_DB_SCHEMA_VERSION;
    hilog.info(
      LOG_DOMAIN,
      LOG_TAG,
      'Encrypted RDB store initialized successfully at schema v%{public}d.',
      this.activeSchemaVersion
    );
  }

  private async runVersionedMigrations(db: relationalStore.RdbStore): Promise<void> {
    const currentVersion: number = db.version;

    // 降级保护：高版本库被旧版打开时绝不删表重建，保持非破坏性兼容读取
    if (SchemaMigrationPlan.isDowngrade(currentVersion, CURRENT_DB_SCHEMA_VERSION)) {
      hilog.warn(
        LOG_DOMAIN,
        LOG_TAG,
        'Database schema v%{public}d is newer than app target v%{public}d; keeping non-destructive read mode.',
        currentVersion,
        CURRENT_DB_SCHEMA_VERSION
      );
      return;
    }

    const steps: SchemaMigrationStep[] = SchemaMigrationPlan.computeSteps(currentVersion, CURRENT_DB_SCHEMA_VERSION);
    if (steps.length === 0) {
      return;
    }

    // 仅当存在历史用户表时，在执行任何版本迁移前先做一次原生加密库热备
    const hadUserTables: boolean = await this.hasExistingUserTables(db);
    if (hadUserTables) {
      await this.tryCreatePreUpgradeBackup(db);
      this.upgradedOnLaunch = true;
    }

    for (let i = 0; i < steps.length; i++) {
      const step: SchemaMigrationStep = steps[i];
      await this.applySingleMigrationStep(db, step);
    }
  }

  private async applySingleMigrationStep(db: relationalStore.RdbStore, step: SchemaMigrationStep): Promise<void> {
    // 先读取待迁移表的现有列集合，确保 ALTER TABLE 100% 幂等且不依赖吞错
    const existingColsByTable: Map<string, Set<string>> = new Map<string, Set<string>>();
    for (let i = 0; i < step.addColumns.length; i++) {
      const tbl: string = step.addColumns[i].table;
      if (!existingColsByTable.has(tbl)) {
        existingColsByTable.set(tbl, await this.listTableColumns(db, tbl));
      }
    }
    const missingCols: ColumnMigrationSpec[] = SchemaMigrationPlan.filterMissingColumns(step, existingColsByTable);

    db.beginTransaction();
    try {
      for (let i = 0; i < step.createTableSqls.length; i++) {
        await db.executeSql(step.createTableSqls[i]);
      }
      for (let i = 0; i < missingCols.length; i++) {
        await db.executeSql(missingCols[i].alterSql);
      }
      for (let i = 0; i < step.postSqls.length; i++) {
        await db.executeSql(step.postSqls[i]);
      }
      await db.executeSql(SQL_CREATE_MIGRATIONS);
      const migrationRow: relationalStore.ValuesBucket = {
        'version': step.toVersion,
        'description': step.description,
        'applied_at': Date.now()
      };
      const delPrev: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_MIGRATIONS);
      delPrev.equalTo('version', step.toVersion);
      await db.delete(delPrev);
      await db.insert(TABLE_MIGRATIONS, migrationRow);
      db.commit();
      db.version = step.toVersion;
      hilog.info(
        LOG_DOMAIN,
        LOG_TAG,
        'Applied schema migration v%{public}d -> v%{public}d (added %{public}d cols).',
        step.fromVersion,
        step.toVersion,
        missingCols.length
      );
    } catch (err) {
      db.rollBack();
      hilog.error(
        LOG_DOMAIN,
        LOG_TAG,
        'Schema migration v%{public}d -> v%{public}d rolled back: %{public}s',
        step.fromVersion,
        step.toVersion,
        JSON.stringify(err)
      );
      throw new Error(`Schema migration v${step.fromVersion}->v${step.toVersion} failed`);
    }
  }

  private async hasExistingUserTables(db: relationalStore.RdbStore): Promise<boolean> {
    try {
      const rs: relationalStore.ResultSet = await db.querySql(
        `SELECT name FROM sqlite_master WHERE type='table' AND name IN ('${TABLE_PERIODS}', '${TABLE_LOGS}')`
      );
      try {
        return rs.goToFirstRow();
      } finally {
        rs.close();
      }
    } catch (_err) {
      return false;
    }
  }

  private async listTableColumns(db: relationalStore.RdbStore, tableName: string): Promise<Set<string>> {
    const cols: Set<string> = new Set<string>();
    const rs: relationalStore.ResultSet = await db.querySql(`PRAGMA table_info(${tableName})`);
    try {
      while (rs.goToNextRow()) {
        const nameIdx: number = rs.getColumnIndex('name');
        if (nameIdx >= 0 && !rs.isColumnNull(nameIdx)) {
          cols.add(rs.getString(nameIdx));
        }
      }
    } finally {
      rs.close();
    }
    return cols;
  }

  private async tryCreatePreUpgradeBackup(db: relationalStore.RdbStore): Promise<void> {
    try {
      await db.backup(PRE_UPGRADE_RDB_BACKUP_NAME);
      hilog.info(LOG_DOMAIN, LOG_TAG, 'Created native pre-upgrade RDB backup: %{public}s', PRE_UPGRADE_RDB_BACKUP_NAME);
    } catch (err) {
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'Pre-upgrade RDB backup skipped: %{public}s', JSON.stringify(err));
    }
  }

  private async tryRestoreFromNativeBackup(db: relationalStore.RdbStore): Promise<boolean> {
    try {
      await db.restore(PRE_UPGRADE_RDB_BACKUP_NAME);
      hilog.info(LOG_DOMAIN, LOG_TAG, 'Restored RDB from native backup: %{public}s', PRE_UPGRADE_RDB_BACKUP_NAME);
      return true;
    } catch (err) {
      hilog.error(LOG_DOMAIN, LOG_TAG, 'Native RDB backup restore failed: %{public}s', JSON.stringify(err));
      return false;
    }
  }

  private requireStore(): relationalStore.RdbStore {
    if (this.store === null) {
      throw new Error('CycleDatabase is not initialized.');
    }
    return this.store;
  }

  private readString(rs: relationalStore.ResultSet, column: string, fallback: string): string {
    const idx: number = rs.getColumnIndex(column);
    if (idx < 0 || rs.isColumnNull(idx)) {
      return fallback;
    }
    return rs.getString(idx);
  }

  private readLong(rs: relationalStore.ResultSet, column: string, fallback: number): number {
    const idx: number = rs.getColumnIndex(column);
    if (idx < 0 || rs.isColumnNull(idx)) {
      return fallback;
    }
    return rs.getLong(idx);
  }

  private readDouble(rs: relationalStore.ResultSet, column: string, fallback: number): number {
    const idx: number = rs.getColumnIndex(column);
    if (idx < 0 || rs.isColumnNull(idx)) {
      return fallback;
    }
    return rs.getDouble(idx);
  }

  async loadAllPeriods(): Promise<PeriodRecord[]> {
    const db: relationalStore.RdbStore = this.requireStore();
    const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_PERIODS);
    predicates.orderByAsc('start_date');
    const resultSet: relationalStore.ResultSet = await db.query(predicates);
    const list: PeriodRecord[] = [];
    try {
      while (resultSet.goToNextRow()) {
        const id: string = this.readString(resultSet, 'id', '');
        const startDate: string = this.readString(resultSet, 'start_date', '');
        const endDate: string = this.readString(resultSet, 'end_date', startDate);
        if (id.length === 0 || startDate.length === 0) {
          continue;
        }
        const confirmed: boolean = this.readLong(resultSet, 'is_confirmed_end', 1) === 1;
        const note: string = this.readString(resultSet, 'note', '');
        list.push(new PeriodRecord(id, startDate, endDate, confirmed, note));
      }
    } finally {
      resultSet.close();
    }
    return list;
  }

  async replaceAllPeriods(periods: PeriodRecord[]): Promise<void> {
    const db: relationalStore.RdbStore = this.requireStore();
    db.beginTransaction();
    try {
      const delPred: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_PERIODS);
      await db.delete(delPred);
      for (let i = 0; i < periods.length; i++) {
        const p: PeriodRecord = periods[i];
        await db.insert(TABLE_PERIODS, this.toPeriodBucket(p));
      }
      db.commit();
    } catch (err) {
      db.rollBack();
      hilog.error(LOG_DOMAIN, LOG_TAG, 'replaceAllPeriods failed: %{public}s', JSON.stringify(err));
      throw new Error('Failed to save period records');
    }
  }

  async loadAllDailyLogs(): Promise<DailyLog[]> {
    const db: relationalStore.RdbStore = this.requireStore();
    const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_LOGS);
    predicates.orderByAsc('date');
    const resultSet: relationalStore.ResultSet = await db.query(predicates);
    const list: DailyLog[] = [];
    try {
      while (resultSet.goToNextRow()) {
        const date: string = this.readString(resultSet, 'date', '');
        if (date.length === 0) {
          continue;
        }
        const flowLevel: number = this.readLong(resultSet, 'flow_level', 0);
        const painLevel: number = this.readLong(resultSet, 'pain_level', 0);
        const symptomsRaw: string = this.readString(resultSet, 'symptoms', '[]');
        const mood: string = this.readString(resultSet, 'mood', '');
        const intimacyRaw: string = this.readString(resultSet, 'intimacy', 'none');
        const bbtTemp: number = this.readDouble(resultSet, 'bbt_temp', 0);
        const lhRaw: string = this.readString(resultSet, 'lh_result', 'none');
        const mucusRaw: string = this.readString(resultSet, 'mucus', 'none');
        const note: string = this.readString(resultSet, 'note', '');
        const updatedAt: number = this.readLong(resultSet, 'updated_at', 0);
        const waterCups: number = this.readLong(resultSet, 'water_cups', 0);
        const folicAcid: boolean = this.readLong(resultSet, 'folic_acid', 0) === 1;
        const weightKg: number = this.readDouble(resultSet, 'weight_kg', 0);
        const bloodColorRaw: string = this.readString(resultSet, 'blood_color', 'none');
        const bloodTextureRaw: string = this.readString(resultSet, 'blood_texture', 'none');

        list.push(new DailyLog(
          date,
          flowLevel,
          painLevel,
          this.parseStringArray(symptomsRaw),
          mood,
          this.parseIntimacy(intimacyRaw),
          bbtTemp,
          this.parseLh(lhRaw),
          this.parseMucus(mucusRaw),
          note,
          updatedAt,
          waterCups,
          folicAcid,
          weightKg,
          this.parseBloodColor(bloodColorRaw),
          this.parseBloodTexture(bloodTextureRaw)
        ));
      }
    } finally {
      resultSet.close();
    }
    return list;
  }

  async upsertDailyLog(log: DailyLog): Promise<void> {
    const db: relationalStore.RdbStore = this.requireStore();
    db.beginTransaction();
    try {
      const delPred: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_LOGS);
      delPred.equalTo('date', log.date);
      await db.delete(delPred);

      if (log.hasAnyContent()) {
        await db.insert(TABLE_LOGS, this.toDailyLogBucket(log));
      }
      db.commit();
    } catch (err) {
      db.rollBack();
      hilog.error(LOG_DOMAIN, LOG_TAG, 'upsertDailyLog failed: %{public}s', JSON.stringify(err));
      throw new Error('Failed to save daily log');
    }
  }

  async replaceAllDailyLogs(logs: DailyLog[]): Promise<void> {
    const db: relationalStore.RdbStore = this.requireStore();
    db.beginTransaction();
    try {
      const delPred: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_LOGS);
      await db.delete(delPred);
      for (let i = 0; i < logs.length; i++) {
        const log: DailyLog = logs[i];
        if (!log.hasAnyContent()) {
          continue;
        }
        await db.insert(TABLE_LOGS, this.toDailyLogBucket(log));
      }
      db.commit();
    } catch (err) {
      db.rollBack();
      hilog.error(LOG_DOMAIN, LOG_TAG, 'replaceAllDailyLogs failed: %{public}s', JSON.stringify(err));
      throw new Error('Failed to save daily logs');
    }
  }

  /**
   * 单事务原子替换经期与每日日志两张表（导入恢复、系统克隆恢复、示例数据载入共用）
   * 若写入中途发生任意异常，自动整库回滚至写入前完整状态，杜绝半覆盖丢数据。
   */
  async replaceAllDataAtomically(periods: PeriodRecord[], logs: DailyLog[]): Promise<void> {
    const db: relationalStore.RdbStore = this.requireStore();
    db.beginTransaction();
    try {
      await db.delete(new relationalStore.RdbPredicates(TABLE_PERIODS));
      for (let i = 0; i < periods.length; i++) {
        await db.insert(TABLE_PERIODS, this.toPeriodBucket(periods[i]));
      }
      await db.delete(new relationalStore.RdbPredicates(TABLE_LOGS));
      for (let i = 0; i < logs.length; i++) {
        if (!logs[i].hasAnyContent()) {
          continue;
        }
        await db.insert(TABLE_LOGS, this.toDailyLogBucket(logs[i]));
      }
      db.commit();
    } catch (err) {
      db.rollBack();
      hilog.error(LOG_DOMAIN, LOG_TAG, 'replaceAllDataAtomically failed and rolled back: %{public}s', JSON.stringify(err));
      throw new Error('Failed to replace database records atomically');
    }
  }

  async clearAllRecords(): Promise<void> {
    const db: relationalStore.RdbStore = this.requireStore();
    db.beginTransaction();
    try {
      await db.delete(new relationalStore.RdbPredicates(TABLE_PERIODS));
      await db.delete(new relationalStore.RdbPredicates(TABLE_LOGS));
      db.commit();
    } catch (err) {
      db.rollBack();
      throw new Error('Failed to clear database records');
    }
  }

  async saveFormId(formId: string, dimension: string): Promise<void> {
    const db: relationalStore.RdbStore = this.requireStore();
    db.beginTransaction();
    try {
      const delPred: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_FORMS);
      delPred.equalTo('form_id', formId);
      await db.delete(delPred);
      const bucket: relationalStore.ValuesBucket = {
        'form_id': formId,
        'dimension': dimension,
        'created_at': Date.now()
      };
      await db.insert(TABLE_FORMS, bucket);
      db.commit();
    } catch (err) {
      db.rollBack();
      throw new Error('Failed to save widget formId');
    }
  }

  async removeFormId(formId: string): Promise<void> {
    const db: relationalStore.RdbStore = this.requireStore();
    const delPred: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_FORMS);
    delPred.equalTo('form_id', formId);
    await db.delete(delPred);
  }

  async loadAllFormIds(): Promise<string[]> {
    const db: relationalStore.RdbStore = this.requireStore();
    const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_FORMS);
    const resultSet: relationalStore.ResultSet = await db.query(predicates);
    const ids: string[] = [];
    try {
      while (resultSet.goToNextRow()) {
        const fid: string = this.readString(resultSet, 'form_id', '');
        if (fid.length > 0) {
          ids.push(fid);
        }
      }
    } finally {
      resultSet.close();
    }
    return ids;
  }

  private toPeriodBucket(p: PeriodRecord): relationalStore.ValuesBucket {
    return {
      'id': p.id,
      'start_date': p.startDate,
      'end_date': p.endDate,
      'is_confirmed_end': p.isConfirmedEnd ? 1 : 0,
      'note': p.note
    };
  }

  private toDailyLogBucket(log: DailyLog): relationalStore.ValuesBucket {
    return {
      'date': log.date,
      'flow_level': log.flowLevel,
      'pain_level': log.painLevel,
      'symptoms': JSON.stringify(log.symptoms),
      'mood': log.mood,
      'intimacy': log.intimacy,
      'bbt_temp': log.bbtTemp,
      'lh_result': log.lhResult,
      'mucus': log.mucus,
      'note': log.note,
      'updated_at': log.updatedAt > 0 ? log.updatedAt : Date.now(),
      'water_cups': log.waterCups,
      'folic_acid': log.folicAcidTaken ? 1 : 0,
      'weight_kg': log.weightKg,
      'blood_color': log.bloodColor,
      'blood_texture': log.bloodTexture
    };
  }

  private parseStringArray(raw: string): string[] {
    try {
      const parsed: string[] = JSON.parse(raw) as string[];
      return Array.isArray(parsed) ? parsed : [];
    } catch (_err) {
      return [];
    }
  }

  private parseIntimacy(raw: string): IntimacyType {
    if (raw === IntimacyType.UNPROTECTED) {
      return IntimacyType.UNPROTECTED;
    }
    if (raw === IntimacyType.PROTECTED) {
      return IntimacyType.PROTECTED;
    }
    return IntimacyType.NONE;
  }

  private parseLh(raw: string): LhTestResult {
    switch (raw) {
      case LhTestResult.NEGATIVE:
        return LhTestResult.NEGATIVE;
      case LhTestResult.WEAK:
        return LhTestResult.WEAK;
      case LhTestResult.POSITIVE:
        return LhTestResult.POSITIVE;
      case LhTestResult.PEAK:
        return LhTestResult.PEAK;
      default:
        return LhTestResult.NONE;
    }
  }

  private parseMucus(raw: string): MucusType {
    switch (raw) {
      case MucusType.DRY:
        return MucusType.DRY;
      case MucusType.STICKY:
        return MucusType.STICKY;
      case MucusType.CREAMY:
        return MucusType.CREAMY;
      case MucusType.EGGWHITE:
        return MucusType.EGGWHITE;
      default:
        return MucusType.NONE;
    }
  }

  private parseBloodColor(raw: string): BloodColor {
    switch (raw) {
      case BloodColor.BRIGHT_RED:
        return BloodColor.BRIGHT_RED;
      case BloodColor.DARK_RED:
        return BloodColor.DARK_RED;
      case BloodColor.LIGHT_PINK:
        return BloodColor.LIGHT_PINK;
      case BloodColor.BROWN:
        return BloodColor.BROWN;
      case BloodColor.DARK_BROWN:
        return BloodColor.DARK_BROWN;
      default:
        return BloodColor.NONE;
    }
  }

  private parseBloodTexture(raw: string): BloodTexture {
    switch (raw) {
      case BloodTexture.WATERY:
        return BloodTexture.WATERY;
      case BloodTexture.NORMAL:
        return BloodTexture.NORMAL;
      case BloodTexture.THICK:
        return BloodTexture.THICK;
      case BloodTexture.SMALL_CLOTS:
        return BloodTexture.SMALL_CLOTS;
      case BloodTexture.LARGE_CLOTS:
        return BloodTexture.LARGE_CLOTS;
      default:
        return BloodTexture.NONE;
    }
  }
}
