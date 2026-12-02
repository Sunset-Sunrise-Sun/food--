# 数据库设计说明（V1.0 草案）

> 目标数据库：MySQL 8.0（版本仍待最终确认）。未决事项不得擅自写死。

## 1. 设计原则
- 围绕第一版已确认业务设计，尽量做减法。
- 正式数据与用户投稿分开存储。
- 菜品为推荐与评分对象，餐厅为菜品归属主体。
- 使用外键、唯一约束和事务维护完整性。
- 正式餐厅和菜品通过状态字段逻辑下架。
- 图片文件存储于后端文件目录，数据库只保存相对路径。

## 2. 核心数据表（8 张）

| 表 | 用途 |
|---|---|
| app_user | 用户及管理员身份 |
| category | 菜品分类 |
| restaurant | 正式餐厅 |
| dish | 正式菜品 |
| favorite | 用户收藏餐厅的关联表 |
| dish_rating | 用户对菜品的评分 |
| restaurant_submission | 新餐厅投稿及审核 |
| dish_submission | 新菜品投稿及审核 |

## 3. 主要字段
### app_user
user_id 主键；openid 微信身份标识预留且唯一；nickname、avatar_url；role（user/admin）；status。

### category
category_id 主键；category_name 唯一；description、status、sort_order。

### restaurant
restaurant_id 主键；name、address、latitude、longitude、description；cover_image_path 单张封面图相对路径；status（active/offline）；created_by、updated_by 和时间戳。

### dish
dish_id 主键；restaurant_id 所属正式餐厅外键；category_id 唯一主要分类外键；dish_name、description、price；image_path 单张菜品图片相对路径；initial_score 团队导入初始评分；status（active/offline）；created_by、updated_by 和时间戳。

### favorite
user_id、restaurant_id 组成联合主键，另有 created_at。防止同一用户重复收藏同一家餐厅。

### dish_rating
rating_id 主键；user_id、dish_id 外键；score、created_at、updated_at。当前草案建议 UNIQUE(user_id,dish_id)，即每位用户对每道菜保留一条有效评分；是否允许修改评分仍待确认。

### restaurant_submission
保存投稿人、餐厅名称/地址/经纬度/介绍、cover_image_path、状态、审核人、审核意见、审核时间，以及通过后关联的正式餐厅 ID。

### dish_submission
保存投稿人、正式餐厅 ID、分类 ID、菜品名称/介绍/价格、image_path、状态、审核人、审核意见、审核时间，以及通过后关联的正式菜品 ID。

## 4. 关系与完整性
- restaurant 1:N dish：每道菜属于一家餐厅。
- category 1:N dish：每道菜有一个主要分类。
- app_user M:N restaurant：通过 favorite 实现。
- app_user 与 dish_rating 记录用户菜品评分。
- 用户分别与两类投稿表形成 1:N 关系。
- dish_submission 指向已存在的正式餐厅。
- 审核人通过 reviewer_id 关联用户；管理员角色由后端校验。
- 价格不得为负数；经纬度需在合法范围内。
- 正式数据优先逻辑下架，避免破坏评分、收藏和投稿关联。

## 5. 综合评分
设初始评分为 S0，初始评分权重为 w0，用户评分为 r1...rn：

    S = (w0 * S0 + sum(ri)) / (w0 + n)

- 初始评分权重 w0 必须由后端配置。
- 如果没有初始评分但有用户评分，可按用户评分平均值计算。
- 如果两者都没有，综合评分为空。
- 评分范围、初始评分权重、半分规则、修改评分规则均待确认。
- 首页同分时按评分人数、再按稳定 ID 排序属于建议，需在 API 契约冻结时确认。

## 6. 首页查询规则
- 查询正式 dish，不展示投稿表中的待审数据。
- 只显示 dish.status=active 且所属 restaurant.status=active 的菜品。
- 按综合评分降序。

## 7. 距离计算
- 餐厅保存纬度、经度。
- 距离中心是后端配置的中山大学深圳校区固定坐标。
- 不使用用户 GPS。
- 不设置半径过滤；对全部有效餐厅计算距离并排序。
- 可用 Haversine 公式估算球面距离，地球半径约 6371 km。
- 坐标系及地图导航坐标转换必须在采集和联调前核验。

## 8. 审核事务
审核通过时，“创建正式记录”和“更新投稿状态、审核信息、正式记录 ID”必须处于同一个数据库事务中。使用行锁或条件更新避免同一投稿被重复审核通过。任一步失败均回滚。

## 9. 建议索引
- restaurant(name)、restaurant(status)。
- dish(dish_name)、dish(restaurant_id,status)、dish(category_id,status)。
- dish_rating(dish_id) 和唯一键 (user_id,dish_id)。
- favorite(restaurant_id)；联合主键支持按用户查收藏。
- 两类投稿使用 (status,created_at)、(user_id,created_at)。
- 普通模糊搜索第一版可先用 LIKE；数据量增大后再评估全文索引。

## 10. 待确认
1. MySQL 最终版本。
2. 评分范围及初始评分权重。
3. 用户能否修改评分、每人每菜一条评分是否最终确定。
4. 微信登录和用户身份认证。
5. 分类管理权限。
6. 驳回后重提规则。
7. 校区精确坐标和统一坐标系。
8. 图片上传大小、压缩、格式兼容策略。
9. 部署域名、备份频率与保留周期。
