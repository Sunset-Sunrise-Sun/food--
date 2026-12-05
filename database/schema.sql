-- 中深觅食 MySQL 建表草案 V1.1
-- 目标：MySQL 8.0.16+；CHECK 约束从 8.0.16 起才会实际执行，精确版本待确认。
-- 说明：
-- 1. 初始评分和用户评分范围已确认采用 1~5。
-- 2. UNIQUE(user_id, dish_id) 表示每人每道菜一条有效评分，是否允许修改仍待确认。
-- 3. INITIAL_SCORE_WEIGHT 由后端配置提供，不写死在数据库中。
-- 4. 图片仅保存相对路径；文件放在后端 uploads/，不建立图片表。
-- 5. restaurant 与 dish 的 import_code 是初始采集编号，可空唯一；用户投稿记录允许为 NULL。
-- 6. 餐厅经纬度和校区固定参考坐标统一按 WGS-84 解释；地图接口需要其他坐标系时必须显式转换。
-- 7. 团队初始餐厅坐标使用「经纬度查询定位助手」采集；用户投稿不需坐标，管理员地图搜索店名补录，坐标统一为 WGS-84。
-- 8. 默认按校区固定参考点排序；用户可主动切换当前位置排序，用户坐标只在前端本地使用。
-- 9. openid 预留，微信登录和认证流程待确认。

CREATE DATABASE IF NOT EXISTS zhongshen_food
  DEFAULT CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;
USE zhongshen_food;

CREATE TABLE app_user (
  user_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  openid VARCHAR(128) NULL UNIQUE,
  nickname VARCHAR(80) NULL,
  avatar_url VARCHAR(500) NULL,
  role ENUM('user','admin') NOT NULL DEFAULT 'user',
  status ENUM('active','disabled') NOT NULL DEFAULT 'active',
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE category (
  category_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  category_name VARCHAR(50) NOT NULL UNIQUE,
  description VARCHAR(255) NULL,
  status ENUM('active','offline') NOT NULL DEFAULT 'active',
  sort_order INT NOT NULL DEFAULT 0,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE restaurant (
  restaurant_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  import_code VARCHAR(32) NULL UNIQUE,
  name VARCHAR(100) NOT NULL,
  address VARCHAR(255) NOT NULL,
  latitude DECIMAL(10,7) NOT NULL COMMENT 'WGS-84 latitude in decimal degrees',
  longitude DECIMAL(10,7) NOT NULL COMMENT 'WGS-84 longitude in decimal degrees',
  location_source VARCHAR(50) NULL,
  location_accuracy_m DECIMAL(8,2) NULL COMMENT 'Reported horizontal accuracy radius in meters',
  location_note VARCHAR(500) NULL,
  description TEXT NULL,
  cover_image_path VARCHAR(500) NULL,
  status ENUM('active','offline') NOT NULL DEFAULT 'active',
  created_by BIGINT UNSIGNED NULL,
  updated_by BIGINT UNSIGNED NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY idx_restaurant_name (name),
  KEY idx_restaurant_status (status),
  KEY idx_restaurant_lat_lon (latitude, longitude),
  CONSTRAINT fk_restaurant_created_by FOREIGN KEY (created_by) REFERENCES app_user(user_id) ON DELETE SET NULL,
  CONSTRAINT fk_restaurant_updated_by FOREIGN KEY (updated_by) REFERENCES app_user(user_id) ON DELETE SET NULL,
  CONSTRAINT chk_restaurant_lat CHECK (latitude BETWEEN -90 AND 90),
  CONSTRAINT chk_restaurant_lon CHECK (longitude BETWEEN -180 AND 180),
  CONSTRAINT chk_restaurant_accuracy CHECK (location_accuracy_m IS NULL OR location_accuracy_m >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE dish (
  dish_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  import_code VARCHAR(32) NULL UNIQUE,
  restaurant_id BIGINT UNSIGNED NOT NULL,
  category_id INT UNSIGNED NOT NULL,
  dish_name VARCHAR(100) NOT NULL,
  description TEXT NULL,
  price DECIMAL(10,2) NULL,
  image_path VARCHAR(500) NULL,
  initial_score DECIMAL(3,2) NULL,
  status ENUM('active','offline') NOT NULL DEFAULT 'active',
  created_by BIGINT UNSIGNED NULL,
  updated_by BIGINT UNSIGNED NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY idx_dish_name (dish_name),
  KEY idx_dish_restaurant_status (restaurant_id, status),
  KEY idx_dish_category_status (category_id, status),
  CONSTRAINT fk_dish_restaurant FOREIGN KEY (restaurant_id) REFERENCES restaurant(restaurant_id) ON DELETE RESTRICT,
  CONSTRAINT fk_dish_category FOREIGN KEY (category_id) REFERENCES category(category_id) ON DELETE RESTRICT,
  CONSTRAINT fk_dish_created_by FOREIGN KEY (created_by) REFERENCES app_user(user_id) ON DELETE SET NULL,
  CONSTRAINT fk_dish_updated_by FOREIGN KEY (updated_by) REFERENCES app_user(user_id) ON DELETE SET NULL,
  CONSTRAINT chk_dish_price CHECK (price IS NULL OR price >= 0),
  CONSTRAINT chk_dish_initial_score CHECK (initial_score IS NULL OR (initial_score >= 1 AND initial_score <= 5))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE favorite (
  user_id BIGINT UNSIGNED NOT NULL,
  restaurant_id BIGINT UNSIGNED NOT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (user_id, restaurant_id),
  KEY idx_favorite_restaurant (restaurant_id),
  CONSTRAINT fk_favorite_user FOREIGN KEY (user_id) REFERENCES app_user(user_id) ON DELETE RESTRICT,
  CONSTRAINT fk_favorite_restaurant FOREIGN KEY (restaurant_id) REFERENCES restaurant(restaurant_id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE dish_rating (
  rating_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT UNSIGNED NOT NULL,
  dish_id BIGINT UNSIGNED NOT NULL,
  score DECIMAL(3,2) NOT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uk_rating_user_dish (user_id, dish_id),
  KEY idx_rating_dish (dish_id),
  CONSTRAINT fk_rating_user FOREIGN KEY (user_id) REFERENCES app_user(user_id) ON DELETE RESTRICT,
  CONSTRAINT fk_rating_dish FOREIGN KEY (dish_id) REFERENCES dish(dish_id) ON DELETE RESTRICT,
  CONSTRAINT chk_rating_score CHECK (score >= 1 AND score <= 5)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE restaurant_submission (
  submission_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT UNSIGNED NOT NULL,
  name VARCHAR(100) NOT NULL,
  address VARCHAR(255) NOT NULL,
  latitude DECIMAL(10,7) NULL COMMENT 'Optional WGS-84 latitude; admin fills before approval',
  longitude DECIMAL(10,7) NULL COMMENT 'Optional WGS-84 longitude; admin fills before approval',
  location_source VARCHAR(50) NULL COMMENT 'e.g. admin_map_poi_search',
  location_accuracy_m DECIMAL(8,2) NULL COMMENT 'Reported on-site accuracy; NULL for map POI search',
  location_note VARCHAR(500) NULL,
  description TEXT NULL,
  cover_image_path VARCHAR(500) NULL,
  status ENUM('pending','approved','rejected') NOT NULL DEFAULT 'pending',
  reviewer_id BIGINT UNSIGNED NULL,
  review_note VARCHAR(500) NULL,
  reviewed_at DATETIME NULL,
  approved_restaurant_id BIGINT UNSIGNED NULL UNIQUE,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY idx_rest_submit_status_created (status, created_at),
  KEY idx_rest_submit_user (user_id, created_at),
  CONSTRAINT fk_rest_submit_user FOREIGN KEY (user_id) REFERENCES app_user(user_id) ON DELETE RESTRICT,
  CONSTRAINT fk_rest_submit_reviewer FOREIGN KEY (reviewer_id) REFERENCES app_user(user_id) ON DELETE SET NULL,
  CONSTRAINT fk_rest_submit_approved FOREIGN KEY (approved_restaurant_id) REFERENCES restaurant(restaurant_id) ON DELETE RESTRICT,
  CONSTRAINT chk_rest_submit_lat CHECK (latitude IS NULL OR latitude BETWEEN -90 AND 90),
  CONSTRAINT chk_rest_submit_lon CHECK (longitude IS NULL OR longitude BETWEEN -180 AND 180),
  CONSTRAINT chk_rest_submit_coords_pair CHECK ((latitude IS NULL AND longitude IS NULL) OR (latitude IS NOT NULL AND longitude IS NOT NULL)),
  CONSTRAINT chk_rest_submit_accuracy CHECK (location_accuracy_m IS NULL OR location_accuracy_m >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE dish_submission (
  submission_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT UNSIGNED NOT NULL,
  restaurant_id BIGINT UNSIGNED NOT NULL,
  category_id INT UNSIGNED NOT NULL,
  dish_name VARCHAR(100) NOT NULL,
  description TEXT NULL,
  price DECIMAL(10,2) NULL,
  image_path VARCHAR(500) NULL,
  status ENUM('pending','approved','rejected') NOT NULL DEFAULT 'pending',
  reviewer_id BIGINT UNSIGNED NULL,
  review_note VARCHAR(500) NULL,
  reviewed_at DATETIME NULL,
  approved_dish_id BIGINT UNSIGNED NULL UNIQUE,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY idx_dish_submit_status_created (status, created_at),
  KEY idx_dish_submit_user (user_id, created_at),
  KEY idx_dish_submit_restaurant (restaurant_id),
  CONSTRAINT fk_dish_submit_user FOREIGN KEY (user_id) REFERENCES app_user(user_id) ON DELETE RESTRICT,
  CONSTRAINT fk_dish_submit_restaurant FOREIGN KEY (restaurant_id) REFERENCES restaurant(restaurant_id) ON DELETE RESTRICT,
  CONSTRAINT fk_dish_submit_category FOREIGN KEY (category_id) REFERENCES category(category_id) ON DELETE RESTRICT,
  CONSTRAINT fk_dish_submit_reviewer FOREIGN KEY (reviewer_id) REFERENCES app_user(user_id) ON DELETE SET NULL,
  CONSTRAINT fk_dish_submit_approved FOREIGN KEY (approved_dish_id) REFERENCES dish(dish_id) ON DELETE RESTRICT,
  CONSTRAINT chk_dish_submit_price CHECK (price IS NULL OR price >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 开发提醒：
-- 1. 审核通过时正式数据 INSERT 与投稿 UPDATE 必须在同一事务中完成。
-- 2. 审核人是否为 admin、餐厅是否 active 等业务规则由后端校验。
-- 3. 普通用户端只查询 active 餐厅和 active 菜品；餐厅下架时其菜品也不应展示。
-- 4. 默认餐厅距离按固定校区参考点计算；用户主动选择当前位置排序时，仅在前端本地计算，不上传或保存用户坐标。
-- 5. restaurant 正式表坐标必填；restaurant_submission 待审核坐标可空，管理员地图搜索补录并转换为 WGS-84 后才能通过审核。
-- 6. 不设置初始采集半径或运行时距离半径过滤。
