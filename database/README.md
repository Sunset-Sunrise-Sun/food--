# 数据库迁移执行说明（V1.0）

## 1. 当前文件分工

- `database/schema.sql`：仓库较早的八表 DDL 草案，不是 2026-12-05 已验收的 Phase 1 实际交付版本；不要拿它重建或覆盖已验收数据库。
- `database/migrations/002_add_community_notes_and_favorites.sql`：在已验收八表数据库上增量新增五张 V1.0 表，不修改原八表。
- `database/validation/verify_002_community_tables.sql`：核验新增表、外键、CHECK、索引及引用列类型。
- `database/validation/test_community_migration_002.sql`：使用事务和临时数据验证 CHECK、唯一键、外键与级联清理，最后回滚测试数据。

## 2. 执行前提

1. 使用此前完成 Phase 1 初始化的中深觅食数据库。
2. MySQL 版本不得低于 8.0.16；此前验收环境为 MySQL 8.0.46。
3. 先备份数据库。
4. 选择正确数据库后执行：

~~~sql
SELECT DATABASE(), VERSION();
~~~

5. 执行迁移脚本最前面的预检查询：
   - `existing_base_table_count` 应为 8。
   - `app_user.user_id` 和 `dish.dish_id` 应为 `bigint unsigned`。
   - 任一项不符合时停止，不要修改原八表来迁就迁移脚本。

## 3. 执行顺序

1. 执行 `002_add_community_notes_and_favorites.sql`。
2. 执行 `verify_002_community_tables.sql`。
3. 核对新增 5 张表、9 个外键、3 个已启用 CHECK，以及所有外键列类型匹配。原八表已验收 18 个外键和 13 个 CHECK；合并后预期共 27 个外键和 16 个 CHECK。
4. 检查五张表的 `SHOW CREATE TABLE` 结果。
5. 如当前账号有 CREATE ROUTINE 权限，运行 `database/validation/test_community_migration_002.sql`，确认返回 PASS；脚本中的临时数据会在事务末尾回滚。
6. 结合原八表，最终业务表应为 13 张。

## 4. 重要说明

- 本迁移只增加五张表，不会重建或改动八张基础表。
- 原八表已有 59/59 项约束测试通过记录；新增五表的结构验证与行为回归脚本已编写，但必须在 MySQL 8.0.46 上运行并保存结果后，才能报告新增测试通过。
- `CREATE TABLE IF NOT EXISTS` 可以避免重复创建，但不会自动修复已经存在的错误表；所以必须执行验证脚本。
- MySQL DDL 会隐式提交，不能把整份建表迁移当作一个可整体回滚的事务。
- 结构验证脚本检查表和约束定义；行为回归脚本覆盖数据库层面的 CHECK、唯一键、外键和物理删除级联，不替代后端 API 权限、审核状态转换和逻辑删除集成测试。
- 笔记图片数由 `sort_order BETWEEN 1 AND 9` 和 `UNIQUE(note_id, sort_order)` 共同限制；后端仍须在事务中校验图片数量和排序。
- 用户删除笔记时采用逻辑删除；后端需在同一业务事务中删除其图片记录、点赞和收藏关系，并处理文件清理重试。
- 用户只能删除自己的笔记；点赞和收藏仅允许对审核通过且未删除的笔记操作；这些权限和状态转换由后端校验。
- 笔记不关联餐厅或菜品，不新增评论、话题或编辑功能。

## 5. 完整安装包待合并项

此前 Phase 1 实际交付的 `outputs/schema.sql`、`outputs/VALIDATION_REPORT.md` 和 `outputs/phase1-database-changes.zip` 未存入当前 GitHub 仓库或当前可访问的文件区。因此本轮不覆盖旧 `database/schema.sql`，而是先提供独立增量迁移。取得原 Phase 1 交付包后，才能把原始八表 DDL 与本迁移合并成可从空库初始化的单一 13 表安装脚本，并对合并文件重新验收。
