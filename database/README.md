# 数据库交付与迁移说明（V1.0 GCJ-02）

## 1. 正式文件

- `database/schema_v1.0.sql`：完整 13 表空库安装脚本；保留 Phase 1 原八表结构并整合 V1.0 新增五表，餐厅坐标字段 COMMENT 统一为 GCJ-02。
- `database/migrations/002_add_community_notes_and_favorites.sql`：在已验收的原八表数据库上新增五张社区/收藏表。
- `database/migrations/003_standardize_coordinates_to_gcj02.sql`：将 restaurant、restaurant_submission 的四个经纬度字段 COMMENT 统一为 GCJ-02；不执行坐标数值转换。
- `database/validation/verify_002_community_tables.sql`：核验新增五表的结构、外键、CHECK 和索引。
- `database/validation/test_community_migration_002.sql`：验证新增表的 CHECK、唯一键、外键和级联行为。
- `database/validation/inspect_coordinate_sources.sql`：已有业务库坐标来源只读审查模板；不能单凭字段值或数值范围判断坐标系。
- `database/outputs/VALIDATION_REPORT_V1.0_GCJ02_REVISION.md`：GCJ-02 修订验收摘要；完整执行日志和 SHA-256 保护清单随原始数据库交付包保存。
- `database/templates/generate_food_data_template.py`：生成三工作表初始 Excel 模板，预置 R0001～R0100、D0001～D0100。

`database/schema.sql` 是历史八表草案，不是 V1.0 完整安装入口；不得用它覆盖已验收数据库。

## 2. 验收基线

数据库在独立 MySQL Community Server 8.0.46 环境完成实际验收：

| 项目 | 结果 |
|---|---|
| 完整业务表 | 13 张 |
| 外键 | 27 个 |
| ENFORCED CHECK | 16 个 |
| Phase 1 原测试 | 完整安装、升级后各 59/59 |
| 新增五表 SQL 行为测试 | 两条路径均 PASS |
| 新增五表补充断言 | 两条路径各 26/26 |
| 完整安装与升级结构一致性 | PASS |
| 迁移 003 坐标值变化 | 无；仅修改四个字段 COMMENT |

上述是隔离测试环境结果，不代表现有开发库中的业务坐标来源已经核实。

## 3. 全新空库安装

1. 确认目标 MySQL 版本不低于 8.0.16；当前验收版本为 8.0.46。
2. 确认目标库 `zhongshen_food` 不存在或为空；不得对含有业务数据的库执行空库初始化。
3. 备份任何可能受影响的数据。
4. 在 MySQL 客户端执行：

```sql
SOURCE database/schema_v1.0.sql;
```

5. 执行结构核验：

```sql
SOURCE database/validation/verify_002_community_tables.sql;
```

6. 如账号权限允许，执行新增五表 SQL 行为测试，并保存输出日志。

完整安装脚本只用于空库，不要使用 `mysql --force` 忽略错误。

## 4. 已有八表数据库升级

适用于已经完成 Phase 1、包含原八张基础表且结构与验收版本一致的数据库：

1. 先备份数据库。
2. 选择目标数据库并核对 `SELECT DATABASE(), VERSION();`。
3. 执行 `002_add_community_notes_and_favorites.sql`，新增五张表。
4. 执行 `verify_002_community_tables.sql` 并完成新增五表行为测试。
5. 完成坐标来源审查后，再执行 `003_standardize_coordinates_to_gcj02.sql`，统一四个坐标字段 COMMENT。
6. 再次核对字段定义、COMMENT、外键、CHECK 和索引。

迁移 002 只新增五张表，不修改原八表。迁移 003 只改变四个 COMMENT，不更新坐标值。MySQL DDL 会隐式提交，执行前必须备份。

## 5. GCJ-02 数据语义与来源审查

- restaurant.latitude / longitude 和 restaurant_submission.latitude / longitude 均按 GCJ-02 十进制度数解释。
- 正式餐厅坐标 NOT NULL；餐厅投稿待审核阶段坐标允许 NULL。
- 不得把 WGS-84、BD-09 或来源不明的坐标直接改标签为 GCJ-02。
- 迁移 003 不含坐标数值转换，不包含业务数据 UPDATE。
- 历史 Phase 1 采集规范曾使用不同坐标语义；现有开发库的实际数据来源尚未取得完整 Excel、原始定位输出和管理员选点凭证，当前状态为待核查。
- 部署到已有业务库前，先运行只读审查模板，结合 import_code、location_source、location_note 和原始凭证逐条核实。来源不明时重新采集或取得凭证；确认其他坐标系后另行制定、审核并执行转换方案。不得猜测或自动批量转换。

## 6. 应用层边界

数据库验收不代表以下应用逻辑已实现：

- 管理员身份校验、投稿审核权限和状态转换。
- 用户只能删除自己的笔记；笔记不能由用户编辑。
- 用户删除笔记时逻辑删除主体、清理图片记录/点赞/收藏关系，并对磁盘文件删除失败提供重试。
- 只有审核通过且未删除的笔记公开展示。
- 用户位置仅在主动选择当前位置排序后由小程序本地获取和计算，不上传或保存。
- 初始评分权重 w0 仍由后端配置，具体数值待项目负责人确认。

## 7. 图片与备份

MySQL 只保存图片相对路径；图片文件存放在后端 `uploads/`。MySQL 与 uploads/ 分开备份，并使用可配对恢复的备份批次。不得把真实用户数据、密钥或批量原始美食图片提交到仓库。

## 8. SQL 说明文字修订

完整安装 SQL 的头部曾有一条旧注释将“用户能否修改自己的菜品评分”标记为待确认。该注释已更正为：用户可以修改自己的评分，后端校验评分记录归属。此次只修改 SQL 单行注释，所有可执行 SQL 语句保持逐字不变，不涉及表结构或数据库数据变化；既有 MySQL 8.0.46 验收结果仍对应相同的可执行 SQL。
