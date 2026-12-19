import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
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

const LOG_DOMAIN: number = 0x1024;
const LOG_TAG: string = 'PureMoonDB';
const DB_NAME: string = 'puremoon_cycle_v1.db';

const TABLE_PERIODS: string = 'period_records';
const TABLE_LOGS: string = 'daily_logs';
const TABLE_FORMS: string = 'widget_forms';

const SQL_CREATE_PERIODS: string =
  'CREATE TABLE IF NOT EXISTS period_records (' +
  'id TEXT PRIMARY KEY, ' +
  'start_date TEXT NOT NULL, ' +
  'end_date TEXT NOT NULL, ' +
  'is_confirmed_end INTEGER NOT NULL DEFAULT 1, ' +
  'note TEXT DEFAULT "")';

const SQL_CREATE_LOGS: string =
  'CREATE TABLE IF NOT EXISTS daily_logs (' +
  'date TEXT PRIMARY KEY, ' +
  'flow_level INTEGER NOT NULL DEFAULT 0, ' +
  'pain_level INTEGER NOT NULL DEFAULT 0, ' +
  'symptoms TEXT DEFAULT "[]", ' +
  'mood TEXT DEFAULT "", ' +
  'intimacy TEXT DEFAULT "none", ' +
  'bbt_temp REAL NOT NULL DEFAULT 0, ' +
  'lh_result TEXT DEFAULT "none", ' +
  'mucus TEXT DEFAULT "none", ' +
  'note TEXT DEFAULT "", ' +
  'updated_at INTEGER NOT NULL DEFAULT 0, ' +
  'water_cups INTEGER NOT NULL DEFAULT 0, ' +
  'folic_acid INTEGER NOT NULL DEFAULT 0, ' +
  'weight_kg REAL NOT NULL DEFAULT 0, ' +
  'blood_color TEXT DEFAULT "none", ' +
  'blood_texture TEXT DEFAULT "none")';

const SQL_CREATE_FORMS: string =
  'CREATE TABLE IF NOT EXISTS widget_forms (' +
  'form_id TEXT PRIMARY KEY, ' +
  'dimension TEXT DEFAULT "2*2", ' +
  'created_at INTEGER NOT NULL DEFAULT 0)';

/**
 * 本地离线加密 SQLite 数据库（HarmonyOS RelationalStore，SecurityLevel S2 + encrypt: true）
 */
export class CycleDatabase {
  private store: relationalStore.RdbStore | null = null;
  private initPromise: Promise<void> | null = null;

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

  private async openAndMigrate(context: common.Context): Promise<void> {
    const config: relationalStore.StoreConfig = {
      name: DB_NAME,
      securityLevel: relationalStore.SecurityLevel.S2,
      encrypt: true
    };
    const db: relationalStore.RdbStore = await relationalStore.getRdbStore(context, config);
    await db.executeSql(SQL_CREATE_PERIODS);
    await db.executeSql(SQL_CREATE_LOGS);
    await db.executeSql(SQL_CREATE_FORMS);
    await this.safeAddColumn(db, 'ALTER TABLE daily_logs ADD COLUMN water_cups INTEGER NOT NULL DEFAULT 0');
    await this.safeAddColumn(db, 'ALTER TABLE daily_logs ADD COLUMN folic_acid INTEGER NOT NULL DEFAULT 0');
    await this.safeAddColumn(db, 'ALTER TABLE daily_logs ADD COLUMN weight_kg REAL NOT NULL DEFAULT 0');
    await this.safeAddColumn(db, 'ALTER TABLE daily_logs ADD COLUMN blood_color TEXT DEFAULT "none"');
    await this.safeAddColumn(db, 'ALTER TABLE daily_logs ADD COLUMN blood_texture TEXT DEFAULT "none"');
    this.store = db;
    hilog.info(LOG_DOMAIN, LOG_TAG, 'Encrypted RDB store initialized successfully.');
  }

  private async safeAddColumn(db: relationalStore.RdbStore, sql: string): Promise<void> {
    try {
      await db.executeSql(sql);
    } catch (_err) {
      // Column already exists on fresh or already-migrated databases
    }
  }

  private requireStore(): relationalStore.RdbStore {
    if (this.store === null) {
      throw new Error('CycleDatabase is not initialized.');
    }
    return this.store;
  }

  async loadAllPeriods(): Promise<PeriodRecord[]> {
    const db: relationalStore.RdbStore = this.requireStore();
    const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_PERIODS);
    predicates.orderByAsc('start_date');
    const resultSet: relationalStore.ResultSet = await db.query(predicates);
    const list: PeriodRecord[] = [];
    try {
      while (resultSet.goToNextRow()) {
        const id: string = resultSet.getString(resultSet.getColumnIndex('id'));
        const startDate: string = resultSet.getString(resultSet.getColumnIndex('start_date'));
        const endDate: string = resultSet.getString(resultSet.getColumnIndex('end_date'));
        const confirmed: boolean = resultSet.getLong(resultSet.getColumnIndex('is_confirmed_end')) === 1;
        const note: string = resultSet.getString(resultSet.getColumnIndex('note'));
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
        const bucket: relationalStore.ValuesBucket = {
          'id': p.id,
          'start_date': p.startDate,
          'end_date': p.endDate,
          'is_confirmed_end': p.isConfirmedEnd ? 1 : 0,
          'note': p.note
        };
        await db.insert(TABLE_PERIODS, bucket);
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
        const date: string = resultSet.getString(resultSet.getColumnIndex('date'));
        const flowLevel: number = resultSet.getLong(resultSet.getColumnIndex('flow_level'));
        const painLevel: number = resultSet.getLong(resultSet.getColumnIndex('pain_level'));
        const symptomsRaw: string = resultSet.getString(resultSet.getColumnIndex('symptoms'));
        const mood: string = resultSet.getString(resultSet.getColumnIndex('mood'));
        const intimacyRaw: string = resultSet.getString(resultSet.getColumnIndex('intimacy'));
        const bbtTemp: number = resultSet.getDouble(resultSet.getColumnIndex('bbt_temp'));
        const lhRaw: string = resultSet.getString(resultSet.getColumnIndex('lh_result'));
        const mucusRaw: string = resultSet.getString(resultSet.getColumnIndex('mucus'));
        const note: string = resultSet.getString(resultSet.getColumnIndex('note'));
        const updatedAt: number = resultSet.getLong(resultSet.getColumnIndex('updated_at'));
        const waterIdx: number = resultSet.getColumnIndex('water_cups');
        const folicIdx: number = resultSet.getColumnIndex('folic_acid');
        const weightIdx: number = resultSet.getColumnIndex('weight_kg');
        const bloodColorIdx: number = resultSet.getColumnIndex('blood_color');
        const bloodTextureIdx: number = resultSet.getColumnIndex('blood_texture');
        const waterCups: number = waterIdx >= 0 ? resultSet.getLong(waterIdx) : 0;
        const folicAcid: boolean = folicIdx >= 0 ? resultSet.getLong(folicIdx) === 1 : false;
        const weightKg: number = weightIdx >= 0 ? resultSet.getDouble(weightIdx) : 0;
        const bloodColorRaw: string = bloodColorIdx >= 0 ? resultSet.getString(bloodColorIdx) : 'none';
        const bloodTextureRaw: string = bloodTextureIdx >= 0 ? resultSet.getString(bloodTextureIdx) : 'none';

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
        const bucket: relationalStore.ValuesBucket = {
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
        await db.insert(TABLE_LOGS, bucket);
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
        const bucket: relationalStore.ValuesBucket = {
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
        await db.insert(TABLE_LOGS, bucket);
      }
      db.commit();
    } catch (err) {
      db.rollBack();
      hilog.error(LOG_DOMAIN, LOG_TAG, 'replaceAllDailyLogs failed: %{public}s', JSON.stringify(err));
      throw new Error('Failed to save daily logs');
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
        ids.push(resultSet.getString(resultSet.getColumnIndex('form_id')));
      }
    } finally {
      resultSet.close();
    }
    return ids;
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
