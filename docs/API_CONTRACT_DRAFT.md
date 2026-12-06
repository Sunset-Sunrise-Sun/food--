# API 契约草案（V1.0，待字段级冻结）

> 本文定义 V1.0 必须支持的 API 能力和建议路径。路径、字段名、认证、分页、错误码和 JSON 结构仍须在前后端联调前共同冻结；本文不代表接口已实现。

## 1. 认证与用户

| 方法 | 路径示例 | 功能 |
|---|---|---|
| POST | /api/auth/wechat | 微信登录，使用 wx.login() code 换取服务端会话 |
| GET | /api/me | 获取当前用户资料 |

## 2. 菜品、餐厅与搜索

| 方法 | 路径示例 | 功能 | 主要数据 |
|---|---|---|---|
| GET | /api/dishes?channel=recommend | 每次请求随机抽取一批有效菜品作为候选，再按综合评分降序返回 | dish、restaurant、dish_rating |
| GET | /api/dishes?channel=nearby | 附近频道菜品列表，默认按所属餐厅到东南门固定点的直线距离排序 | dish、restaurant |
| GET | /api/dishes?channel=latest | 最新频道菜品列表 | dish |
| GET | /api/dishes?channel=cheap | 平价频道菜品列表 | dish |
| GET | /api/restaurants?sort=distance | 默认按东南门固定 GCJ-02 点（113.959910, 22.799534）排序的餐厅列表 | restaurant |
| GET | /api/restaurants/{id} | 餐厅详情及菜品列表 | restaurant、dish、category |
| GET | /api/dishes/{id} | 菜品详情及所属餐厅 | dish、restaurant、category |
| GET | /api/search?q=... | 菜品、餐厅、分类搜索 | dish、restaurant、category |
| POST | /api/dishes/{id}/rating | 提交或更新菜品评分 | dish_rating |

默认距离排序由后端使用东南门固定参考点（GCJ-02 经度 113.959910、纬度 22.799534）计算。餐厅列表和菜品详情应返回 GCJ-02 latitude、longitude。附近频道菜品按其所属餐厅距离排序；若前端切换为当前位置排序，须基于完整有效餐厅坐标集合在本地重排对应餐厅及菜品。用户主动切换当前位置排序时，前端调用 wx.getLocation({ type: 'gcj02' }) 一次性获取用户位置，在本地对完整有效餐厅坐标集合计算 Haversine 直线距离并排序。用户坐标不得出现在后端请求中，不得保存或持续跟踪。拒绝授权或定位失败时保留固定点排序。

导航由小程序前端调用 wx.openLocation()，后端只提供餐厅名称、地址和 GCJ-02 经纬度，不提供实时路线服务。

## 3. 收藏

| 方法 | 路径示例 | 功能 | 关系表 |
|---|---|---|---|
| POST | /api/restaurants/{id}/favorite | 收藏餐厅 | favorite |
| DELETE | /api/restaurants/{id}/favorite | 取消收藏餐厅 | favorite |
| POST | /api/dishes/{id}/favorite | 收藏菜品 | dish_favorite |
| DELETE | /api/dishes/{id}/favorite | 取消收藏菜品 | dish_favorite |
| POST | /api/notes/{id}/favorite | 收藏笔记 | note_favorite |
| DELETE | /api/notes/{id}/favorite | 取消收藏笔记 | note_favorite |
| GET | /api/me/favorites?type=restaurant | 查看收藏餐厅 | favorite |
| GET | /api/me/favorites?type=dish | 查看收藏菜品 | dish_favorite |
| GET | /api/me/favorites?type=note | 查看收藏笔记 | note_favorite |

每类收藏均必须防止重复记录，取消收藏应幂等。笔记收藏数不公开展示。

## 4. 餐厅和菜品投稿

| 方法 | 路径示例 | 功能 |
|---|---|---|
| POST | /api/submissions/restaurants | 新餐厅投稿，不要求用户提供坐标 |
| POST | /api/submissions/dishes | 向已有正式餐厅投稿菜品 |
| GET | /api/me/submissions | 查看个人投稿，前端以合并入口分别展示餐厅投稿和菜品投稿 |
| GET | /api/admin/submissions | 管理员待审核投稿列表 |
| POST | /api/admin/submissions/restaurants/{id}/approve | 管理员补充 GCJ-02 坐标并通过餐厅投稿 |
| POST | /api/admin/submissions/restaurants/{id}/reject | 驳回餐厅投稿 |
| POST | /api/admin/submissions/dishes/{id}/approve | 通过菜品投稿 |
| POST | /api/admin/submissions/dishes/{id}/reject | 驳回菜品投稿 |
| PATCH | /api/admin/restaurants/{id} | 修改/下架/重新上架餐厅 |
| PATCH | /api/admin/dishes/{id} | 修改/下架/重新上架菜品 |

新餐厅投稿请求不要求 latitude、longitude。管理员在微信小程序地图中搜索店名并选择正确门店，返回的 GCJ-02 坐标经核对后提交。后端校验坐标有效且非空，在同一事务中更新投稿审核信息并创建正式 restaurant 记录。地图 POI 搜索没有 GPS accuracy，location_accuracy_m 留空。

新菜品投稿必须指向已存在的正式餐厅。通过审核时，在同一事务中创建正式 dish 记录并更新投稿状态。

## 5. 社区笔记

| 方法 | 路径示例 | 功能 |
|---|---|---|
| POST | /api/notes | 发布笔记，状态初始化为 pending |
| GET | /api/notes | 发现页笔记列表，只返回 approved 且未删除的笔记 |
| GET | /api/notes/{id} | 获取审核通过且未删除的笔记详情 |
| GET | /api/me/notes | 查看本人笔记及审核状态、驳回原因或下架状态 |
| DELETE | /api/notes/{id} | 删除本人笔记 |
| POST | /api/notes/{id}/like | 点赞笔记 |
| DELETE | /api/notes/{id}/like | 取消点赞 |
| GET | /api/admin/notes?status=pending | 管理员查看待审核笔记 |
| POST | /api/admin/notes/{id}/approve | 审核通过笔记 |
| POST | /api/admin/notes/{id}/reject | 驳回笔记并填写原因 |
| POST | /api/admin/notes/{id}/offline | 下架已发布笔记 |

笔记发布请求只包含独立标题、正文和 0～9 张图片，不包含 restaurant_id、dish_id 或 topics。V1.0 不提供笔记编辑接口。用户只能删除自己的笔记。笔记只有审核通过后才能出现在发现列表和公开详情中。

点赞接口必须保证同一用户对同一笔记最多一条关系。发现列表和详情公开返回点赞数量；收藏数量不公开。V1.0 不提供评论接口或“我点赞的笔记”列表。

## 6. 图片上传

| 方法 | 路径示例 | 功能 |
|---|---|---|
| POST | /api/uploads/images | 上传图片，返回后端相对路径或可访问 URL |

- 餐厅和菜品投稿各上传一张图片。
- 笔记可以上传 0～9 张图片，并按用户选择顺序保存。
- 后端校验真实文件格式、大小和可解码性；文件使用 UUID 命名并保存在 uploads/。
- 数据库保存相对路径；笔记图片路径和顺序保存在 community_note_image。
- 具体大小上限、压缩策略和部署域名待部署前确认。

## 7. 管理端鉴权

- 所有 /api/admin/* 接口必须在后端校验管理员身份。
- 普通用户不能通过伪造前端状态或直接请求接口执行审核、下架和正式数据修改。
- 用户只能删除自己的笔记；不能修改已发布笔记或删除他人笔记。

## 8. 统一待冻结项

- 微信登录会话令牌、有效期和刷新方式。
- 请求/响应 JSON 字段、命名和空值语义。
- 分页参数和排序参数。
- 初始评分权重 w0（具体数值待确认）。
- 推荐频道候选集数量、抽样范围和同分次级排序规则（具体规则待确认）。
- 图片上传接口的 multipart 字段、响应字段和错误处理。
- 统一错误码和 HTTP 状态码。
- 管理员账号初始化和角色变更流程。
