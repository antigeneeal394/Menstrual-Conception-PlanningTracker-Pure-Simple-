/**
 * 素月 PureMoon 持久化存储不可变标识与版本化无损数据库迁移计划（纯 ArkTS，零系统 Kit 依赖）
 *
 * 升级防丢数据红线（永久冻结，后续任意版本均不得修改）：
 * 1. PERMANENT_DB_NAME 永久固定为 'puremoon_cycle_v1.db'（改名将导致旧版用户数据不可见）
 * 2. PERMANENT_PREFS_NAME 永久固定为 'puremoon_settings_v1'（改名将导致旧版设置与隐私锁丢失）
 * 3. 数据库加密属性 encrypt: true 与 SecurityLevel.S2 永久固定（变更将导致旧库无法打开）
 * 4. 所有迁移步骤只允许增量（CREATE TABLE IF NOT EXISTS / 检查列后 ALTER TABLE / CREATE INDEX IF NOT EXISTS），
 *    严禁 DROP TABLE、TRUNCATE 或清空用户数据表。
 */

export const PERMANENT_DB_NAME: string = 'puremoon_cycle_v1.db';
export const PERMANENT_PREFS_NAME: string = 'puremoon_settings_v1';
export const PRE_UPGRADE_RDB_BACKUP_NAME: string = 'puremoon_pre_upgrade.db';

export const CURRENT_DB_SCHEMA_VERSION: number = 3;
export const CURRENT_SETTINGS_SCHEMA_VERSION: number = 2;

export const TABLE_PERIODS: string = 'period_records';
export const TABLE_LOGS: string = 'daily_logs';
export const TABLE_FORMS: string = 'widget_forms';
export const TABLE_MIGRATIONS: string = 'schema_migrations';

export const SQL_CREATE_PERIODS: string =
  'CREATE TABLE IF NOT EXISTS period_records (' +
  'id TEXT PRIMARY KEY, ' +
  'start_date TEXT NOT NULL, ' +
  'end_date TEXT NOT NULL, ' +
  'is_confirmed_end INTEGER NOT NULL DEFAULT 1, ' +
  'note TEXT DEFAULT "")';

export const SQL_CREATE_LOGS: string =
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

export const SQL_CREATE_FORMS: string =
  'CREATE TABLE IF NOT EXISTS widget_forms (' +
  'form_id TEXT PRIMARY KEY, ' +
  'dimension TEXT DEFAULT "2*2", ' +
  'created_at INTEGER NOT NULL DEFAULT 0)';

export const SQL_CREATE_MIGRATIONS: string =
  'CREATE TABLE IF NOT EXISTS schema_migrations (' +
  'version INTEGER PRIMARY KEY, ' +
  'description TEXT NOT NULL, ' +
  'applied_at INTEGER NOT NULL)';

export class ColumnMigrationSpec {
  table: string;
  column: string;
  alterSql: string;

  constructor(table: string, column: string, alterSql: string) {
    this.table = table;
    this.column = column;
    this.alterSql = alterSql;
  }
}

export class SchemaMigrationStep {
  fromVersion: number;
  toVersion: number;
  description: string;
  createTableSqls: string[];
  addColumns: ColumnMigrationSpec[];
  postSqls: string[];

  constructor(
    fromVersion: number,
    toVersion: number,
    description: string,
    createTableSqls: string[],
    addColumns: ColumnMigrationSpec[],
    postSqls: string[]
  ) {
    this.fromVersion = fromVersion;
    this.toVersion = toVersion;
    this.description = description;
    this.createTableSqls = createTableSqls;
    this.addColumns = addColumns;
    this.postSqls = postSqls;
  }
}

const ALL_MIGRATION_STEPS: SchemaMigrationStep[] = [
  new SchemaMigrationStep(
    0,
    1,
    'Initial baseline tables (periods, daily_logs, widget_forms, schema_migrations)',
    [
      SQL_CREATE_PERIODS,
      SQL_CREATE_LOGS,
      SQL_CREATE_FORMS,
      SQL_CREATE_MIGRATIONS
    ],
    [],
    []
  ),
  new SchemaMigrationStep(
    1,
    2,
    'Add daily health habit columns (water_cups, folic_acid, weight_kg)',
    [],
    [
      new ColumnMigrationSpec(
        TABLE_LOGS,
        'water_cups',
        'ALTER TABLE daily_logs ADD COLUMN water_cups INTEGER NOT NULL DEFAULT 0'
      ),
      new ColumnMigrationSpec(
        TABLE_LOGS,
        'folic_acid',
        'ALTER TABLE daily_logs ADD COLUMN folic_acid INTEGER NOT NULL DEFAULT 0'
      ),
      new ColumnMigrationSpec(
        TABLE_LOGS,
        'weight_kg',
        'ALTER TABLE daily_logs ADD COLUMN weight_kg REAL NOT NULL DEFAULT 0'
      )
    ],
    []
  ),
  new SchemaMigrationStep(
    2,
    3,
    'Add menstrual blood observation columns (blood_color, blood_texture) and query indexes',
    [],
    [
      new ColumnMigrationSpec(
        TABLE_LOGS,
        'blood_color',
        'ALTER TABLE daily_logs ADD COLUMN blood_color TEXT DEFAULT "none"'
      ),
      new ColumnMigrationSpec(
        TABLE_LOGS,
        'blood_texture',
        'ALTER TABLE daily_logs ADD COLUMN blood_texture TEXT DEFAULT "none"'
      )
    ],
    [
      'CREATE INDEX IF NOT EXISTS idx_period_start_date ON period_records(start_date)',
      'CREATE INDEX IF NOT EXISTS idx_daily_logs_updated ON daily_logs(updated_at)'
    ]
  )
];

/**
 * 数据库版本化无损迁移规划器
 */
export class SchemaMigrationPlan {
  static getAllSteps(): SchemaMigrationStep[] {
    return ALL_MIGRATION_STEPS.slice();
  }

  static isDowngrade(currentVersion: number, targetVersion: number = CURRENT_DB_SCHEMA_VERSION): boolean {
    return currentVersion > targetVersion;
  }

  /**
   * 计算从 currentVersion 升至 targetVersion 所需执行的有序增量迁移步骤。
   * - currentVersion < targetVersion：按版本递增返回连续迁移链路（兼容 v0 旧库平滑补齐）
   * - currentVersion >= targetVersion：返回空数组，永不破坏高版本数据
   */
  static computeSteps(
    currentVersion: number,
    targetVersion: number = CURRENT_DB_SCHEMA_VERSION
  ): SchemaMigrationStep[] {
    const safeCurrent: number = currentVersion < 0 ? 0 : Math.floor(currentVersion);
    if (safeCurrent >= targetVersion) {
      return [];
    }
    const plan: SchemaMigrationStep[] = [];
    let cursor: number = safeCurrent;
    while (cursor < targetVersion) {
      let matched: SchemaMigrationStep | null = null;
      for (let i = 0; i < ALL_MIGRATION_STEPS.length; i++) {
        if (ALL_MIGRATION_STEPS[i].fromVersion === cursor && ALL_MIGRATION_STEPS[i].toVersion <= targetVersion) {
          matched = ALL_MIGRATION_STEPS[i];
          break;
        }
      }
      if (matched === null) {
        break;
      }
      plan.push(matched);
      cursor = matched.toVersion;
    }
    return plan;
  }

  /**
   * 过滤仅需补齐的列迁移（幂等防重：已在表中的列直接跳过，不依赖异常吞错）
   */
  static filterMissingColumns(
    step: SchemaMigrationStep,
    existingColumnsByTable: Map<string, Set<string>>
  ): ColumnMigrationSpec[] {
    const pending: ColumnMigrationSpec[] = [];
    for (let i = 0; i < step.addColumns.length; i++) {
      const spec: ColumnMigrationSpec = step.addColumns[i];
      const existing: Set<string> | undefined = existingColumnsByTable.get(spec.table);
      if (existing === undefined || !existing.has(spec.column)) {
        pending.push(spec);
      }
    }
    return pending;
  }

  /**
   * 静态安全自检：确保所有迁移步骤连续且不含任何破坏性 DDL/DML 语句
   */
  static validateNoDestructiveSql(): boolean {
    const forbidden: string[] = ['DROP TABLE', 'TRUNCATE', 'DELETE FROM', 'DROP DATABASE'];
    for (let i = 0; i < ALL_MIGRATION_STEPS.length; i++) {
      const step: SchemaMigrationStep = ALL_MIGRATION_STEPS[i];
      if (step.fromVersion !== i || step.toVersion !== i + 1) {
        return false;
      }
      const allSqls: string[] = [];
      for (let j = 0; j < step.createTableSqls.length; j++) {
        allSqls.push(step.createTableSqls[j]);
      }
      for (let j = 0; j < step.addColumns.length; j++) {
        allSqls.push(step.addColumns[j].alterSql);
      }
      for (let j = 0; j < step.postSqls.length; j++) {
        allSqls.push(step.postSqls[j]);
      }
      for (let k = 0; k < allSqls.length; k++) {
        const upper: string = allSqls[k].toUpperCase();
        for (let f = 0; f < forbidden.length; f++) {
          if (upper.indexOf(forbidden[f]) >= 0) {
            return false;
          }
        }
      }
    }
    return ALL_MIGRATION_STEPS.length === CURRENT_DB_SCHEMA_VERSION;
  }
}
