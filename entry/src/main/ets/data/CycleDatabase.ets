import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  DailyLog,
  EnumParsers,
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
  private txQueue: Promise<void> = Promise.resolve();

  private runExclusive<T>(task: () => Promise<T>): Promise<T> {
    const result: Promise<T> = this.txQueue.then(task, task);
    this.txQueue = result.then((): void => {}, (): void => {});
    return result;
  }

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

  private safeRollback(db: relationalStore.RdbStore): void {
    try {
      db.rollBack();
    } catch (_err) {
      // ignore rollback error when no transaction is active
    }
  }

  private safeCloseResultSet(rs: relationalStore.ResultSet | null): void {
    if (rs === null) {
      return;
    }
    try {
      rs.close();
    } catch (_err) {
      // ignore close error
    }
  }

  private async openAndMigrate(context: common.Context): Promise<void> {
    const config: relationalStore.StoreConfig = {
      name: PERMANENT_DB_NAME,
      securityLevel: relationalStore.SecurityLevel.S2,
      encrypt: true
    };
    let db: relationalStore.RdbStore;
    try {
      db = await relationalStore.getRdbStore(context, config);
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      throw new Error(err.message !== undefined ? err.message : 'Failed to open encrypted RDB store');
    }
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
    let activeVersion: number = CURRENT_DB_SCHEMA_VERSION;
    try {
      activeVersion = db.version > 0 ? db.version : CURRENT_DB_SCHEMA_VERSION;
    } catch (_verErr) {
      // keep target schema version for logging if getter fails
    }
    hilog.info(
      LOG_DOMAIN,
      LOG_TAG,
      'Encrypted RDB store initialized successfully at schema v%{public}d.',
      activeVersion
    );
  }

  private async runVersionedMigrations(db: relationalStore.RdbStore): Promise<void> {
    let currentVersion: number = 0;
    try {
      currentVersion = db.version;
    } catch (err) {
      hilog.error(LOG_DOMAIN, LOG_TAG, 'Failed to read RDB schema version: %{public}s', JSON.stringify(err));
      throw new Error('Failed to read database schema version');
    }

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

    let inTransaction: boolean = false;
    try {
      db.beginTransaction();
      inTransaction = true;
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
      inTransaction = false;
      try {
        db.version = step.toVersion;
      } catch (verErr) {
        hilog.warn(
          LOG_DOMAIN,
          LOG_TAG,
          'Schema migration v%{public}d -> v%{public}d committed, but updating db.version threw: %{public}s',
          step.fromVersion,
          step.toVersion,
          JSON.stringify(verErr)
        );
      }
      hilog.info(
        LOG_DOMAIN,
        LOG_TAG,
        'Applied schema migration v%{public}d -> v%{public}d (added %{public}d cols).',
        step.fromVersion,
        step.toVersion,
        missingCols.length
      );
    } catch (err) {
      if (inTransaction) {
        this.safeRollback(db);
      }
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
    let rs: relationalStore.ResultSet | null = null;
    try {
      rs = await db.querySql(
        `SELECT name FROM sqlite_master WHERE type='table' AND name IN ('${TABLE_PERIODS}', '${TABLE_LOGS}')`
      );
      return rs.goToFirstRow();
    } catch (_err) {
      return false;
    } finally {
      this.safeCloseResultSet(rs);
    }
  }

  private async listTableColumns(db: relationalStore.RdbStore, tableName: string): Promise<Set<string>> {
    const cols: Set<string> = new Set<string>();
    let rs: relationalStore.ResultSet | null = null;
    try {
      rs = await db.querySql(`PRAGMA table_info(${tableName})`);
      while (rs.goToNextRow()) {
        const nameIdx: number = rs.getColumnIndex('name');
        if (nameIdx >= 0 && !rs.isColumnNull(nameIdx)) {
          cols.add(rs.getString(nameIdx));
        }
      }
      return cols;
    } catch (err) {
      hilog.error(LOG_DOMAIN, LOG_TAG, 'listTableColumns failed for %{public}s: %{public}s', tableName, JSON.stringify(err));
      throw new Error(`Failed to inspect columns of ${tableName}`);
    } finally {
      this.safeCloseResultSet(rs);
    }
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
    try {
      const idx: number = rs.getColumnIndex(column);
      if (idx < 0 || rs.isColumnNull(idx)) {
        return fallback;
      }
      return rs.getString(idx);
    } catch (_err) {
      return fallback;
    }
  }

  private readLong(rs: relationalStore.ResultSet, column: string, fallback: number): number {
    try {
      const idx: number = rs.getColumnIndex(column);
      if (idx < 0 || rs.isColumnNull(idx)) {
        return fallback;
      }
      return rs.getLong(idx);
    } catch (_err) {
      return fallback;
    }
  }

  private readDouble(rs: relationalStore.ResultSet, column: string, fallback: number): number {
    try {
      const idx: number = rs.getColumnIndex(column);
      if (idx < 0 || rs.isColumnNull(idx)) {
        return fallback;
      }
      const val: number = rs.getDouble(idx);
      return Number.isFinite(val) ? val : fallback;
    } catch (_err) {
      return fallback;
    }
  }

  async loadAllPeriods(): Promise<PeriodRecord[]> {
    return this.runExclusive<PeriodRecord[]>(async (): Promise<PeriodRecord[]> => {
      const db: relationalStore.RdbStore = this.requireStore();
      const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_PERIODS);
      predicates.orderByAsc('start_date');
      const list: PeriodRecord[] = [];
      let resultSet: relationalStore.ResultSet | null = null;
      try {
        resultSet = await db.query(predicates);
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
        return list;
      } catch (err) {
        hilog.error(LOG_DOMAIN, LOG_TAG, 'loadAllPeriods failed: %{public}s', JSON.stringify(err));
        throw new Error('Failed to load period records');
      } finally {
        this.safeCloseResultSet(resultSet);
      }
    });
  }

  async replaceAllPeriods(periods: PeriodRecord[]): Promise<void> {
    return this.runExclusive<void>(async (): Promise<void> => {
      const db: relationalStore.RdbStore = this.requireStore();
      let inTransaction: boolean = false;
      try {
        db.beginTransaction();
        inTransaction = true;
        const delPred: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_PERIODS);
        await db.delete(delPred);
        for (let i = 0; i < periods.length; i++) {
          const p: PeriodRecord = periods[i];
          await db.insert(TABLE_PERIODS, this.toPeriodBucket(p));
        }
        db.commit();
        inTransaction = false;
      } catch (err) {
        if (inTransaction) {
          this.safeRollback(db);
        }
        hilog.error(LOG_DOMAIN, LOG_TAG, 'replaceAllPeriods failed: %{public}s', JSON.stringify(err));
        throw new Error('Failed to save period records');
      }
    });
  }

  async loadAllDailyLogs(): Promise<DailyLog[]> {
    return this.runExclusive<DailyLog[]>(async (): Promise<DailyLog[]> => {
      const db: relationalStore.RdbStore = this.requireStore();
      const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_LOGS);
      predicates.orderByAsc('date');
      const list: DailyLog[] = [];
      let resultSet: relationalStore.ResultSet | null = null;
      try {
        resultSet = await db.query(predicates);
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
            EnumParsers.parseIntimacy(intimacyRaw),
            bbtTemp,
            EnumParsers.parseLh(lhRaw),
            EnumParsers.parseMucus(mucusRaw),
            note,
            updatedAt,
            waterCups,
            folicAcid,
            weightKg,
            EnumParsers.parseBloodColor(bloodColorRaw),
            EnumParsers.parseBloodTexture(bloodTextureRaw)
          ));
        }
        return list;
      } catch (err) {
        hilog.error(LOG_DOMAIN, LOG_TAG, 'loadAllDailyLogs failed: %{public}s', JSON.stringify(err));
        throw new Error('Failed to load daily logs');
      } finally {
        this.safeCloseResultSet(resultSet);
      }
    });
  }

  async upsertDailyLog(log: DailyLog): Promise<void> {
    return this.runExclusive<void>(async (): Promise<void> => {
      const db: relationalStore.RdbStore = this.requireStore();
      let inTransaction: boolean = false;
      try {
        db.beginTransaction();
        inTransaction = true;
        const delPred: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_LOGS);
        delPred.equalTo('date', log.date);
        await db.delete(delPred);

        if (log.hasAnyContent()) {
          await db.insert(TABLE_LOGS, this.toDailyLogBucket(log));
        }
        db.commit();
        inTransaction = false;
      } catch (err) {
        if (inTransaction) {
          this.safeRollback(db);
        }
        hilog.error(LOG_DOMAIN, LOG_TAG, 'upsertDailyLog failed: %{public}s', JSON.stringify(err));
        throw new Error('Failed to save daily log');
      }
    });
  }

  /**
   * 单事务原子替换经期与每日日志两张表（导入恢复、系统克隆恢复共用）
   * 若写入中途发生任意异常，自动整库回滚至写入前完整状态，杜绝半覆盖丢数据。
   */
  async replaceAllDataAtomically(periods: PeriodRecord[], logs: DailyLog[]): Promise<void> {
    return this.runExclusive<void>(async (): Promise<void> => {
      const db: relationalStore.RdbStore = this.requireStore();
      let inTransaction: boolean = false;
      try {
        db.beginTransaction();
        inTransaction = true;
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
        inTransaction = false;
      } catch (err) {
        if (inTransaction) {
          this.safeRollback(db);
        }
        hilog.error(LOG_DOMAIN, LOG_TAG, 'replaceAllDataAtomically failed and rolled back: %{public}s', JSON.stringify(err));
        throw new Error('Failed to replace database records atomically');
      }
    });
  }

  async clearAllRecords(): Promise<void> {
    return this.runExclusive<void>(async (): Promise<void> => {
      const db: relationalStore.RdbStore = this.requireStore();
      let inTransaction: boolean = false;
      try {
        db.beginTransaction();
        inTransaction = true;
        await db.delete(new relationalStore.RdbPredicates(TABLE_PERIODS));
        await db.delete(new relationalStore.RdbPredicates(TABLE_LOGS));
        db.commit();
        inTransaction = false;
      } catch (err) {
        if (inTransaction) {
          this.safeRollback(db);
        }
        throw new Error('Failed to clear database records');
      }
    });
  }

  async saveFormId(formId: string, dimension: string): Promise<void> {
    return this.runExclusive<void>(async (): Promise<void> => {
      const db: relationalStore.RdbStore = this.requireStore();
      let inTransaction: boolean = false;
      let existingSet: relationalStore.ResultSet | null = null;
      try {
        db.beginTransaction();
        inTransaction = true;
        let finalDim: string = dimension;
        if (finalDim.length === 0) {
          const queryPred: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_FORMS);
          queryPred.equalTo('form_id', formId);
          existingSet = await db.query(queryPred);
          if (existingSet.goToFirstRow()) {
            finalDim = this.readString(existingSet, 'dimension', '2*2');
          } else {
            finalDim = '2*2';
          }
          this.safeCloseResultSet(existingSet);
          existingSet = null;
        }
        const delPred: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_FORMS);
        delPred.equalTo('form_id', formId);
        await db.delete(delPred);
        const bucket: relationalStore.ValuesBucket = {
          'form_id': formId,
          'dimension': finalDim,
          'created_at': Date.now()
        };
        await db.insert(TABLE_FORMS, bucket);
        db.commit();
        inTransaction = false;
      } catch (err) {
        if (inTransaction) {
          this.safeRollback(db);
        }
        throw new Error('Failed to save widget formId');
      } finally {
        this.safeCloseResultSet(existingSet);
      }
    });
  }

  async removeFormId(formId: string): Promise<void> {
    return this.runExclusive<void>(async (): Promise<void> => {
      const db: relationalStore.RdbStore = this.requireStore();
      try {
        const delPred: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_FORMS);
        delPred.equalTo('form_id', formId);
        await db.delete(delPred);
      } catch (err) {
        hilog.warn(LOG_DOMAIN, LOG_TAG, 'removeFormId failed: %{public}s', JSON.stringify(err));
        throw new Error('Failed to remove widget formId');
      }
    });
  }

  async loadAllFormIds(): Promise<string[]> {
    return this.runExclusive<string[]>(async (): Promise<string[]> => {
      const db: relationalStore.RdbStore = this.requireStore();
      const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_FORMS);
      const ids: string[] = [];
      let resultSet: relationalStore.ResultSet | null = null;
      try {
        resultSet = await db.query(predicates);
        while (resultSet.goToNextRow()) {
          const fid: string = this.readString(resultSet, 'form_id', '');
          if (fid.length > 0) {
            ids.push(fid);
          }
        }
        return ids;
      } catch (err) {
        hilog.error(LOG_DOMAIN, LOG_TAG, 'loadAllFormIds failed: %{public}s', JSON.stringify(err));
        throw new Error('Failed to load widget formIds');
      } finally {
        this.safeCloseResultSet(resultSet);
      }
    });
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
      const parsed: Object = JSON.parse(raw) as Object;
      if (!Array.isArray(parsed)) {
        return [];
      }
      const out: string[] = [];
      for (let i = 0; i < parsed.length; i++) {
        const item: Object = parsed[i] as Object;
        if (typeof item === 'string' && item.length > 0) {
          out.push(item);
        }
      }
      return out;
    } catch (_err) {
      return [];
    }
  }
}
