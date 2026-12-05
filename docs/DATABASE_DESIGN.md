# 数据库设计说明（V1.1 草案）

> 目标数据库最低要求：MySQL 8.0.16+（精确版本和部署方式仍待最终确认）。本 DDL 使用 CHECK 约束；MySQL 8.0.16 起才会执行这些约束。餐厅原始经纬度统一采用 WGS-84。未决事项不得擅自写死。

## 1. 设计原则

- 围绕第一版已确认业务设计，尽量做减法。
- 正式数据与用户投稿分开存储。
- 菜品为推荐与评分对象，餐厅为菜品归属主体。
- 使用外键、唯一约束和事务维护完整性。
- 正式餐厅和菜品通过状态字段逻辑下架。
- 图片文件存储于后端文件目录，数据库只保存相对路径。
- 初始数据采集编号与数据库自增主键分离：import_code 用于采集和导入，restaurant_id/dish_id 用于业务关联。
- 餐厅经纬度及校区固定参考坐标统一采用 WGS-84；地图服务需要其他坐标系时，必须通过明确的转换适配层处理，不得混存。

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

- restaurant_id：数据库自增主键。
- import_code：初始数据采集编号，例如 R0001；可空唯一。初始导入数据必须填写，用户投稿转正式数据时允许为 NULL。
- name、address：餐厅名称和详细地址。
- latitude、longitude：WGS-84 十进制度数，分别为纬度和经度。
- location_source：位置来源，例如 team_location_helper_current、team_location_helper_nearby_pick、admin_map_poi_search、admin_verified。
- location_accuracy_m：仅记录采集工具明确提供的现场定位水平精度，单位米；可空。地图 POI 搜索或手动选点未提供精度时留空，不将地图点位误差当作 GPS accuracy。
- location_note：入口、商场楼层、店铺号等位置备注。
- description：餐厅介绍。
- cover_image_path：单张封面图相对路径。
- status（active/offline）、created_by、updated_by 和时间戳。

### dish

- dish_id：数据库自增主键。
- import_code：初始数据采集编号，例如 D0001；可空唯一。初始导入数据必须填写，用户投稿转正式数据时允许为 NULL。
- restaurant_id：所属正式餐厅外键。
- category_id：唯一主要分类外键。
- dish_name、description、price、image_path、initial_score、status、created_by、updated_by 和时间戳。
- initial_score 范围为 1～5，可空。

### favorite

user_id、restaurant_id 组成联合主键，另有 created_at。防止同一用户重复收藏同一家餐厅。

### dish_rating

rating_id 主键；user_id、dish_id 外键；score、created_at、updated_at。当前草案建议 UNIQUE(user_id,dish_id)，即每位用户对每道菜保留一条有效评分；是否允许修改仍待确认。score 范围为 1～5。

### restaurant_submission

保存投稿人、餐厅名称/地址、可空的 WGS-84 经纬度、可选 location_source、location_accuracy_m、location_note、介绍、cover_image_path、状态、审核人、审核意见、审核时间，以及通过后关联的正式餐厅 ID。用户投稿时不要求提供坐标；管理员审核时通过地图搜索店名并选择正确门店，转换为 WGS-84 后补入投稿记录。正式 restaurant.latitude/longitude 仍为 NOT NULL，坐标未补齐或无效时不得审核通过。地图 POI 搜索没有 GPS accuracy，location_accuracy_m 留空。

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
- import_code 对正式餐厅和菜品分别唯一且允许 NULL；MySQL 唯一索引允许多条 NULL。
- 正式数据优先逻辑下架，避免破坏评分、收藏和投稿关联。

## 5. 综合评分

设初始评分为 S0，初始评分权重为 w0，用户评分为 r1...rn：

    S = (w0 * S0 + sum(ri)) / (w0 + n)

- 初始评分权重 w0 必须由后端配置。
- 初始评分和用户评分范围均为 1～5。
- 如果没有初始评分但有用户评分，可按用户评分平均值计算。
- 如果两者都没有，综合评分为空。
- 初始评分权重、半分规则、用户修改评分规则仍待确认。
- 首页同分时按评分人数、再按稳定 ID 排序属于建议，需在 API 契约冻结时确认。

## 6. 首页查询规则

- 查询正式 dish，不展示投稿表中的待审数据。
- 只显示 dish.status=active 且所属 restaurant.status=active 的菜品。
- 按综合评分降序。

## 7. 地理位置与距离计算

### 7.1 坐标存储与采集
- restaurant.latitude / restaurant.longitude 保存 WGS-84 十进制度数，正式餐厅坐标必填。
- restaurant_submission.latitude / longitude 按 WGS-84 解释，但允许在用户投稿待审核阶段为 NULL；管理员补齐并校验后才能审核通过。
- 团队初始采集使用微信小程序「经纬度查询定位助手」。按现有截图，该工具可获取当前位置，并可选择当前位置附近约 50 米内的热门位置；不假定其支持搜索任意餐厅 POI。采集时复制明确标注的 WGS-84 坐标。
- 管理员审核新餐厅时，在地图中搜索店名并选择正确门店，核对门店名称、地址和地图标记。若使用微信 `wx.chooseLocation`，返回 GCJ-02 坐标，须在坐标适配层转换为 WGS-84 后再写入投稿记录/正式餐厅表。
- location_source 记录来源，例如 `team_location_helper_current`、`team_location_helper_nearby_pick`、`admin_map_poi_search`、`admin_verified`。
- location_accuracy_m 仅记录工具明确提供的现场定位精度；团队定位助手显示的精度按实际记录。管理员地图 POI 搜索不是 GPS 测量，没有明确 accuracy 时留空。
- location_note 记录入口、商场楼层、店铺号、POI 与实际入口偏差等补充信息。

### 7.2 距离排序
- 默认距离中心是后端配置的中山大学深圳校区固定 WGS-84 参考点；具体位置和坐标待项目负责人确认。
- 默认模式由后端根据校区固定点与餐厅 WGS-84 坐标计算距离并按升序返回。
- 用户可主动切换「按当前位置排序」。前端在用户点击后调用 `wx.getLocation({ type: 'wgs84' })` 一次性获取 WGS-84 位置，使用 Haversine 公式在本地计算到全部有效餐厅的直线距离并排序。
- 用户当前位置不得上传后端、写入数据库或持续跟踪；拒绝授权或定位失败时保留校区中心排序。
- 如果餐厅列表接口分页，当前位置排序必须先取得全部有效餐厅的坐标再本地排序，不能只排序当前页。
- 不设置初始采集半径或运行时距离半径过滤；展示全部有效餐厅。
- Haversine 公式可用地球平均半径约 6371 km 估算球面直线距离，不代表步行路线距离。

### 7.3 地图导航
- 导航继续采用微信小程序原生 `MapContext.openMapApp()` 拉起外部地图 APP。
- 数据库保留 WGS-84 原始坐标；目标地图需要 GCJ-02 或 BD-09 时，在导航适配层显式转换。
- `MapContext.openMapApp()` 对 WGS-84 的处理方式和不同手机/地图 APP 的定位结果必须真机验证，未验证前不得宣称一定准确。
## 8. 初始数据导入编号

- Excel 初始数据包含 restaurants、dishes、categories 三个工作表。
- 餐厅采集编号使用 R0001、R0002……；菜品采集编号使用 D0001、D0002……。
- restaurant.import_code 与 dish.import_code 分别唯一。
- 图片放在独立目录，餐厅图片按 R 编号命名，菜品图片按 D 编号命名；Excel 不填写图片路径。
- 导入 Agent 按 import_code 匹配图片、复制到 uploads，并将最终相对路径写入 cover_image_path/image_path。
- 用户投稿生成的正式记录不要求有 import_code，图片使用后端生成的唯一文件名。

## 9. 审核事务

审核通过时，“创建正式记录”和“更新投稿状态、审核信息、正式记录 ID”必须处于同一个数据库事务中。使用行锁或条件更新避免同一投稿被重复审核通过。任一步失败均回滚。

## 10. 建议索引

- restaurant(name)、restaurant(status)、restaurant(latitude,longitude)、restaurant(import_code) 唯一索引。
- dish(dish_name)、dish(restaurant_id,status)、dish(category_id,status)、dish(import_code) 唯一索引。
- dish_rating(dish_id) 和唯一键 (user_id,dish_id)。
- favorite(restaurant_id)；联合主键支持按用户查收藏。
- 两类投稿使用 (status,created_at)、(user_id,created_at)。
- 普通模糊搜索第一版可先用 LIKE；数据量增大后再评估全文索引。

## 11. 待确认

1. MySQL 最终版本。
2. 初始评分权重 w0、评分小数粒度、用户能否修改评分。
3. 微信登录和用户身份认证。
4. 分类管理权限。
5. 驳回后重提规则。
6. 中山大学深圳校区固定参考点的最终位置和 WGS-84 坐标。
7. `wx.getLocation({ type: 'wgs84' })` 的权限配置、发布要求和真机定位效果。
8. 管理端地图搜索结果的门店匹配、GCJ-02 到 WGS-84 转换和保存流程验收。
9. MapContext.openMapApp() 对 WGS-84 的兼容性及必要的地图坐标适配方案。
10. 图片上传大小、压缩、格式兼容策略。
11. 部署域名、备份频率与保留周期。
