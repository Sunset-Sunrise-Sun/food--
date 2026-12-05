# 中深觅食 V1.0 数据采集规范

## 1. 目的与范围

本文规定初始餐厅、菜品、分类数据的 Excel 格式、采集编号、图片文件命名、餐厅位置采集和后端导入规则。

本规范用于团队内部初始数据采集，不规定普通用户的位置授权流程。普通用户可主动切换为「按当前位置排序」，具体规则见第 5.5 节；用户当前位置不作为团队初始餐厅坐标采集来源。

## 2. 数据包结构

一个 Excel 文件配合独立图片目录：

~~~text
中深觅食_初始数据/
├── food_data.xlsx
├── README.txt
└── images/
    ├── restaurants/
    │   ├── R0001.jpg
    │   └── R0002.png
    └── dishes/
        ├── D0001.jpg
        └── D0002.webp
~~~

Excel 必须包含三个工作表，表头使用以下英文列名，不得擅自修改：

### restaurants

| 字段 | 必填 | 说明 |
|---|---|---|
| import_code | 是 | 餐厅采集编号，例如 R0001 |
| name | 是 | 餐厅/门店实际名称；不同分店分别记录 |
| address | 是 | 详细地址，尽量包含商场、楼层、店铺号 |
| latitude | 是 | WGS-84 纬度，十进制度数 |
| longitude | 是 | WGS-84 经度，十进制度数 |
| location_source | 建议填写 | 例如 team_location_helper_current、team_location_helper_nearby_pick、admin_map_poi_search、admin_verified |
| location_accuracy_m | 有则填写 | 仅填写工具明确提供的现场定位精度，单位米；地图 POI 搜索没有 GPS accuracy 时留空 |
| location_note | 否 | 实际入口、商场楼层、店铺号等 |
| description | 否 | 简短介绍 |
| source_url | 否 | 来源网页，供内部追溯 |

### dishes

| 字段 | 必填 | 说明 |
|---|---|---|
| import_code | 是 | 菜品采集编号，例如 D0001 |
| restaurant_import_code | 是 | 所属餐厅编号，必须存在于 restaurants.import_code |
| dish_name | 是 | 菜品实际名称 |
| category_name | 是 | 一个主要分类，必须存在于 categories.category_name |
| description | 否 | 菜品介绍 |
| price | 否 | 非负数字，不带货币符号 |
| initial_score | 否 | 初始评分，范围 1～5；无可信来源可留空 |
| source_url | 否 | 来源网页，供内部追溯 |

### categories

| 字段 | 必填 | 说明 |
|---|---|---|
| category_name | 是 | 唯一分类名称 |
| description | 否 | 分类说明 |
| sort_order | 否 | 非负整数，展示顺序 |

空值统一留空，不填写“无”“暂无”等文字。

## 3. 采集编号

- 餐厅编号：R0001、R0002……，全项目唯一且不得重复使用。
- 菜品编号：D0001、D0002……，全项目唯一且不得重复使用。
- import_code 是初始采集编号，不是数据库自动生成的 restaurant_id 或 dish_id。
- restaurant.import_code 和 dish.import_code 分别建立可空唯一约束。
- 初始导入记录必须填写 import_code；用户投稿转为正式数据时允许 import_code 为 NULL。
- 已分配编号不得因 Excel 排序、删行或修改名称而重新分配。

## 4. 图片关联

- 餐厅封面图使用对应餐厅 import_code 命名，例如 R0001.jpg，放在 images/restaurants/。
- 菜品图片使用对应菜品 import_code 命名，例如 D0001.jpg，放在 images/dishes/。
- 一家餐厅一张封面图，一道菜一张展示图。
- Excel 不填写图片路径，也不把图片嵌入工作簿。
- 导入 Agent 根据工作表中的 import_code 自动匹配文件；允许常见图片扩展名，但必须检查实际文件格式和可解码性。
- 缺图可以在采集阶段暂留空，导入报告必须列出；不得静默用其他图片代替。
- 原始 Excel 和图片目录整体保留，作为重新导入、迁移和恢复依据。

## 5. 餐厅位置采集

### 5.1 统一坐标标准

- 初始数据 Excel 和正式 restaurant 表统一使用 WGS-84 十进制度数。
- latitude 表示纬度，longitude 表示经度；数据库字段建议 DECIMAL(10,7)。
- 不得将 GCJ-02 或 BD-09 坐标未经转换直接填入 WGS-84 字段。
- 部分工具复制坐标时按“经度,纬度”排列，Excel 列顺序为 latitude、longitude，录入时必须检查并调整。

### 5.2 团队初始数据采集

团队统一使用微信小程序「经纬度查询定位助手」，不另行开发独立网页或采集服务。

按团队提供的工具截图，该工具支持：
- 获取手机当前位置，并显示高德、腾讯和 WGS-84 等坐标。
- 选择当前位置附近约 50 米内的热门位置。
- 显示本次定位工具报告的精度；精度数值按实际结果记录，不将截图中的 15.00m 视为固定保证。

使用规则：
1. 到餐厅实际入口附近打开定位助手。
2. 优先复制明确标注为 WGS-84 的坐标。
3. 如使用附近位置选择功能，核对地图标记确实对应目标餐厅或最近可通行入口。
4. 将经度、纬度分别填入 longitude、latitude 列，避免顺序颠倒。
5. 记录工具实际提供的 accuracy；工具未提供时留空。
6. 商场内部餐厅如只能定位到最近可通行入口，在 location_note 中记录楼层、店铺号和入口信息。

该工具的附近位置选择范围有限，不将其描述为可以搜索任意餐厅 POI。数据采集同学实际采集并通过校验的餐厅纳入数据，不设置统一采集半径。

### 5.3 用户投稿餐厅的坐标补录

- 用户投稿新餐厅时不需要填写经纬度；restaurant_submission.latitude、longitude 在待审核阶段允许为 NULL。
- 管理员审核时打开地图位置选择界面，搜索餐厅名称，选择正确门店，并核对门店名称、地址和地图标记。
- 若使用微信小程序 `wx.chooseLocation`，其返回的 latitude、longitude 使用 GCJ-02 坐标系；必须在坐标适配层转换为 WGS-84 后再补入投稿记录。
- 地图 POI 搜索得到的是地图点位，不是 GPS 现场定位；没有明确 accuracy 时，location_accuracy_m 留空。
- 如果搜索结果存在同名门店且无法确认分店，或没有可靠匹配结果，暂不通过审核，先补充核验。
- 正式 restaurant 表的 latitude、longitude 仍为 NOT NULL；管理员补齐并校验有效 WGS-84 坐标后才能审核通过。

### 5.4 来源与备注字段

`location_source` 建议值：
- `team_location_helper_current`：团队使用定位助手获取现场当前位置。
- `team_location_helper_nearby_pick`：团队使用定位助手选择附近热门位置。
- `admin_map_poi_search`：管理员在地图中搜索并选择餐厅 POI。
- `admin_verified`：管理员通过其他可靠方式核验或修正。

- `location_accuracy_m` 只填写工具明确报告的现场定位精度（米）；地图 POI 搜索没有 GPS accuracy，留空。
- `location_note` 记录实际入口、商场楼层、店铺号、POI 与实际入口偏差等信息。
- 不要把指南针方向角度当作经纬度，也不要仅凭小数位数判断坐标精度。

### 5.5 距离排序与采集范围

- 默认以中山大学深圳校区固定 WGS-84 参考点计算餐厅距离并升序排序；具体参考点和坐标由项目负责人另行确认。
- 用户可主动切换为当前位置排序：前端调用微信小程序 `wx.getLocation({ type: 'wgs84' })` 一次性获取位置，在本地使用 Haversine 公式计算直线距离并排序。
- 用户当前位置不上传、不保存、不持续跟踪；拒绝授权或定位失败时继续使用校区中心排序。
- 当前位置排序必须覆盖全部有效餐厅；如接口分页，前端先获取完整餐厅坐标集合再排序。
- 不设置初始采集半径或运行时距离半径过滤；展示全部未下架餐厅。
## 6. 地图导航坐标适配

第一版仍采用微信小程序 MapContext.openMapApp() 拉起外部地图 APP。

- 数据库统一存储 WGS-84。
- MapContext.openMapApp() 对 WGS-84 输入的处理方式尚未在本项目真机验证。
- 不得未经测试就假设微信接口会自动识别或转换 WGS-84。
- 验收需覆盖华为/iPhone、百度地图/高德地图（设备可用时）和已知测试坐标。
- 如果目标地图要求 GCJ-02 或 BD-09，必须在明确的地图适配层转换，不得修改数据库内原始 WGS-84 坐标。
- POI UID 不是基本坐标导航的必需条件；但实际入口精度和导航结果必须真机核验。

## 7. 后端导入要求

导入程序至少完成：

1. 检查三个工作表和精确列名。
2. 检查必填字段、编号格式和重复编号。
3. 检查菜品所属餐厅编号是否存在。
4. 检查分类是否存在。
5. 检查评分范围 1～5、价格非负、经纬度范围。
6. 检查 location_source、accuracy 和坐标标准；拒绝未知坐标系或未转换坐标。
7. 根据 import_code 匹配 images/restaurants 和 images/dishes 中的图片。
8. 校验图片文件存在、实际格式和可解码性。
9. 默认 dry-run，只输出检查报告，不写数据库。
10. 正式导入使用事务；失败回滚，重复执行不得产生重复记录。
11. 疑似重复餐厅/菜品只输出报告，由管理员人工判断，不自动合并。
12. 导入完成后核对数据库记录、外键、图片路径和文件存在性。

## 8. 未决事项

- 校区固定参考点的最终位置和 WGS-84 坐标。
- `wx.getLocation({ type: 'wgs84' })` 的权限配置、发布要求及真机定位效果。
- 管理端地图搜索/选点的门店匹配与 GCJ-02 到 WGS-84 转换验收。
- MapContext.openMapApp() 的 WGS-84 真机兼容性。
