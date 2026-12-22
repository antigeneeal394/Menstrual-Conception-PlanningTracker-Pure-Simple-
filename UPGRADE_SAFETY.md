# 素月 PureMoon — 版本升级零丢数据工程规范（HarmonyOS NEXT）

本文件记录确保用户在任意版本覆盖安装、热更新或跨机恢复时 **绝不丢失历史记录与个人设置** 的强制架构约束。所有红线均已写入自动化测试守卫 `scripts/run-tests.mjs`。

## 1. 不可变应用身份与发版红线（发布新版本必查）

HarmonyOS 系统依据包名与签名身份维护应用沙箱（`/data/storage/el2/base/`）及 HUKS 硬件加密密钥。每次发版必须严格遵守：

1. **包名永久冻结**：`AppScope/app.json5` 中的 `bundleName` 必须永久保持 `com.puremoon.cycletracker`，禁止修改。
2. **签名证书一致**：上架华为应用市场（AppGallery Connect）或真机覆盖安装时，必须使用同一套发布证书与 `appIdentifier`；更换签名将导致系统拒绝覆盖安装，只能卸载重装从而丢失本地沙箱数据。
3. **`versionCode` 单调递增**：每次发布递增 `AppScope/app.json5` 中的 `versionCode`（如 `1000000 -> 1000100 -> 1010000`），同步更新 `versionName`。
4. **禁止切换为免安装元服务**：`entry/src/main/module.json5` 中的 `installationFree` 永久保持 `false`。

## 2. 数据库与偏好存储冻结约束

1. **库名与加密配置永久不变**（定义于 `SchemaMigrationPlan.ets`）：
   - `PERMANENT_DB_NAME = 'puremoon_cycle_v1.db'`
   - `PERMANENT_PREFS_NAME = 'puremoon_settings_v1'`
   - `RelationalStore` 固定 `securityLevel: SecurityLevel.S2` 且 `encrypt: true`
   - 任何版本修改上述任一项都会导致旧库无法解密或成为孤立文件。
2. **只增不删的版本化迁移**：
   - 每次数据库结构变更时，递增 `CURRENT_DB_SCHEMA_VERSION` 并在 `SchemaMigrationPlan.ets` 的 `ALL_MIGRATION_STEPS` 末尾追加连续步骤（`vN -> vN+1`）。
   - 仅允许 `CREATE TABLE IF NOT EXISTS`、经 `PRAGMA table_info` 判重后的 `ALTER TABLE ... ADD COLUMN`、`CREATE INDEX IF NOT EXISTS` 及无损数据回填。
   - 严禁在迁移逻辑中出现 `DROP TABLE`、`TRUNCATE`、`DELETE FROM`、`relationalStore.deleteRdbStore`、`prefs.clear()` 或 `preferences.deletePreferences`。
3. **升级前双重快照与异常自愈**：
   - `CycleDatabase` 在检测到历史用户表需跨版本升级时，先调用鸿蒙原生 `db.backup('puremoon_pre_upgrade.db')`，随后按步骤开启单步事务迁移并递增 `db.version`。
   - `AppRepository` 与 `UpgradeSafetyService` 在应用 EL2 私有沙箱内以原子写（`tmp + fsync + rename`）维护本机可移植安全快照（剥离 PIN 哈希/盐值）；数据库若意外损坏优先尝试 `db.restore`，若意外为空则自动从本机安全快照无损自愈（用户主动点击「清空全部本地记录」时会同步清除快照）。
4. **前向与降级兼容**：
   - 若旧版本误覆盖安装到高版本数据库（`db.version > CURRENT_DB_SCHEMA_VERSION`），`CycleDatabase` 自动进入只读兼容跳过迁移模式，绝不重置用户表。
   - 所有 `ResultSet` 字段读取统一经 `isColumnNull` 判空并附安全默认值；`SettingsStore` 所有读取均做类型校验与范围钳制。
   - 历史版本导出的离线 JSON 备份经 `BackupCodec.migrateRawShapeToLatest` 向上无损兼容。
