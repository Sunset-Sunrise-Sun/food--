# 数据库 ER 图

~~~mermaid
erDiagram
  APP_USER ||--o{ FAVORITE : creates
  RESTAURANT ||--o{ FAVORITE : receives
  APP_USER ||--o{ DISH_RATING : submits
  DISH ||--o{ DISH_RATING : receives
  RESTAURANT ||--o{ DISH : contains
  CATEGORY ||--o{ DISH : classifies
  APP_USER ||--o{ RESTAURANT_SUBMISSION : submits
  APP_USER ||--o{ DISH_SUBMISSION : submits
  APP_USER o|--o{ RESTAURANT_SUBMISSION : reviews
  APP_USER o|--o{ DISH_SUBMISSION : reviews
  RESTAURANT ||--o{ DISH_SUBMISSION : target
  CATEGORY ||--o{ DISH_SUBMISSION : proposed_category
  RESTAURANT_SUBMISSION o|--o| RESTAURANT : approved_as
  DISH_SUBMISSION o|--o| DISH : approved_as
~~~

## 关系说明
- 餐厅与菜品是一对多；每道菜只有一个所属餐厅。
- 分类与菜品是一对多；每道菜只有一个主要分类。
- 用户收藏餐厅通过 favorite 关联表实现多对多。
- 用户评分菜品通过 dish_rating 记录。
- 餐厅投稿和菜品投稿分开审核。
- 新餐厅投稿的 latitude、longitude 在待审核阶段允许为空；管理员通过地图搜索店名补充并转换为 WGS-84 后，才能创建坐标必填的正式 restaurant 记录。
- 投稿通过后关联一条正式记录；审核字段保留在投稿记录中。

> 图为业务关系图。实际外键、唯一约束以 database/schema.sql 为准。
