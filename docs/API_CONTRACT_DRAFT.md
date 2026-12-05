# API 契约草案（未冻结）

> 本文只列出页面与后端能力的对应关系。路径、字段、认证、分页、错误码和返回 JSON 必须在前后端联调前共同冻结；本草案不代表接口已实现。

| 方法 | 路径示例 | 功能 | 主要数据 |
|---|---|---|---|
| GET | /api/dishes?sort=score | 首页菜品推荐 | dish、restaurant、dish_rating |
| GET | /api/restaurants?sort=distance | 餐厅列表/距离排序 | restaurant |
| GET | /api/restaurants/{id} | 餐厅详情及菜品列表 | restaurant、dish、category |
| GET | /api/search?q=... | 菜品、餐厅、分类搜索 | dish、restaurant、category |
| POST | /api/dishes/{id}/rating | 提交或更新菜品评分 | dish_rating |
| POST | /api/restaurants/{id}/favorite | 收藏餐厅 | favorite |
| DELETE | /api/restaurants/{id}/favorite | 取消收藏 | favorite |
| POST | /api/submissions/restaurants | 新餐厅投稿 | restaurant_submission |
| POST | /api/submissions/dishes | 新菜品投稿 | dish_submission |
| GET | /api/me/submissions | 查看个人投稿 | 两类投稿表 |
| GET | /api/admin/submissions | 管理员待审核列表 | 两类投稿表 |
| POST | /api/admin/submissions/restaurants/{id}/approve | 接收管理员选定的 WGS-84 坐标并审核通过餐厅投稿 | restaurant_submission、restaurant |
| POST | /api/admin/submissions/restaurants/{id}/reject | 驳回餐厅投稿 | restaurant_submission |
| POST | /api/admin/submissions/dishes/{id}/approve | 审核通过菜品投稿 | dish_submission、dish |
| POST | /api/admin/submissions/dishes/{id}/reject | 驳回菜品投稿 | dish_submission |
| PATCH | /api/admin/restaurants/{id} | 修改/下架餐厅 | restaurant |
| PATCH | /api/admin/dishes/{id} | 修改/下架菜品 | dish |

## 餐厅位置字段约定（草案）

餐厅详情和列表接口返回的 latitude、longitude 统一解释为 WGS-84 十进制度数。可同时返回：

- location_source：坐标来源。
- location_accuracy_m：采集工具报告的水平精度半径，单位米；可空。
- location_note：入口、商场楼层等备注；可空。

默认餐厅列表按后端配置的校区固定 WGS-84 参考点计算距离并升序返回。列表/详情接口必须返回餐厅 WGS-84 latitude、longitude，供前端在当前位置模式本地计算。

用户主动切换「按当前位置排序」时，前端调用 `wx.getLocation({ type: 'wgs84' })` 一次性获取位置，在本地对完整有效餐厅集合计算 Haversine 直线距离并排序；用户坐标不得出现在任何后端请求中，也不得保存或持续跟踪。拒绝授权或定位失败时保留校区中心排序。若接口分页，前端须取得完整集合后再排序。

新餐厅投稿请求不要求 latitude、longitude。管理员审核时通过地图搜索店名并选择正确门店；若使用 `wx.chooseLocation`，返回 GCJ-02，须转换为 WGS-84 后再提交。管理员点击审核通过时，在请求体中提交 WGS-84 `latitude`、`longitude` 和 `location_source=admin_map_poi_search`；后端校验坐标有效且非空，在同一事务中补入投稿记录并创建正式 restaurant 记录。地图 POI 搜索没有 GPS accuracy，`location_accuracy_m` 留空。

前端调用微信 MapContext.openMapApp() 前，必须依据真机验证结果处理坐标兼容性。不得未经验证就把 WGS-84 坐标直接传给地图调用接口并宣称一定准确。

## 需要共同冻结

- 微信登录、会话令牌及管理员鉴权方式。
- 请求/响应 JSON 字段、命名和空值语义。
- 分页参数和排序参数。
- 初始评分权重及评分修改策略。
- 图片上传接口、图片 URL 和错误处理。
- 地图导航由前端调用小程序原生能力；后端提供餐厅经纬度和必要地址信息。
- 管理员地图搜索/选点的坐标适配位置（前端或后端）、转换实现及审核请求字段。
- WGS-84 到目标地图坐标系的适配策略和真机验收结果。
- 统一错误码和 HTTP 状态码。
