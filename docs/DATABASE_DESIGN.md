# 数据库设计说明（V1.1 草案）

> 目标数据库：MySQL 8.0（版本仍待最终确认）。餐厅原始经纬度统一采用 WGS-84。未决事项不得擅自写死。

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
- location_source：位置来源，例如 third_party_poi_search、third_party_map_pick、third_party_current_location、admin_verified。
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

保存投稿人、餐厅名称/地址/WGS-84 经纬度/介绍、可选 location_source、location_accuracy_m、location_note、cover_image_path、状态、审核人、审核意见、审核时间，以及通过后关联的正式餐厅 ID。投稿数据通过审核后复制到正式 restaurant 记录；采集来源和精度信息可一并保留。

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

- restaurant.latitude / restaurant.longitude 保存 WGS-84 十进制度数。
- restaurant_submission 的经纬度也必须按 WGS-84 解释；若客户端地图选择器返回 GCJ-02 或 BD-09，必须显式转换后再提交，不能直接写入。
- location_accuracy_m 仅保存定位工具明确报告的现场定位精度（米）；该值是工具提供的估计精度，不是绝对误差保证。搜索 POI 或手动地图选点没有明确 accuracy 时留空。
- location_source 记录采集来源；location_note 记录实际入口、商场楼层、店铺号等补充信息。
- 团队初始餐厅坐标采集使用现有手机定位小程序/地图工具，不开发独立手机网页。工具支持搜索已收录 POI、选择正确分店，或在工具地图内手动选取点位；其可选范围受地图数据覆盖限制。
- 采集时优先读取工具明确标注的 WGS-84 坐标。若工具仅提供 GCJ-02 或 BD-09，必须记录原始坐标系并显式转换为 WGS-84 后再入库，禁止混存。
- 搜索 POI 和手动地图选点得到的是地图点位，不等同于设备 GPS 现场定位；不得把 POI 的地图位置精度填写为 location_accuracy_m。
- 距离中心是后端配置的中山大学深圳校区固定 WGS-84 坐标；该精确坐标尚未录入。
- 不使用普通小程序用户 GPS 作为距离基准；团队采集时可按工具能力使用现场定位，但不得改变产品距离中心。
- 不设置半径过滤；对全部有效餐厅计算距离并排序。
- 可用 Haversine 公式估算球面距离，地球半径约 6371 km。
- 导航继续采用微信小程序原生 MapContext.openMapApp() 拉起外部地图 APP；其对 WGS-84 坐标的处理和不同地图 APP 的定位结果必须真机验证。未验证前，不得宣称坐标一定无需转换。
- 地图提供方要求 GCJ-02 或 BD-09 时，在导航适配层转换；不得改变数据库内的 WGS-84 原始坐标。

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
6. 中山大学深圳校区固定 WGS-84 坐标。
7. 现有定位工具的 POI 覆盖范围、同名分店识别和未收录餐厅的补充采集办法。
8. 定位工具的坐标系输出与 WGS-84 转换核验。
9. MapContext.openMapApp() 对 WGS-84 的兼容性及必要的地图坐标适配方案。
10. 图片上传大小、压缩、格式兼容策略。
11. 部署域名、备份频率与保留周期。
