-- 中深觅食迁移 004 最小行为测试
-- 仅用于独立测试库；整个测试在事务中执行并最终 ROLLBACK。
-- 测试密码哈希是占位字符串，绝不可用于真实登录或生产管理员账号。
-- 先 USE zhongshen_food。

SET time_zone = '+00:00';
START TRANSACTION;

INSERT INTO app_user (openid, nickname, role, status)
VALUES (NULL, 'migration-test-admin', 'admin', 'active');

SET @test_admin_user_id = LAST_INSERT_ID();

INSERT INTO admin_credential (
    user_id,
    username,
    password_hash,
    status,
    failed_login_attempts
)
VALUES (
    @test_admin_user_id,
    'migration_test_004',
    'TEST_ONLY_NOT_A_REAL_ARGON2ID_HASH',
    'active',
    0
);

INSERT INTO admin_session (
    token_hash,
    admin_user_id,
    expires_at
)
VALUES (
    UNHEX(SHA2('migration-004-test-token', 256)),
    @test_admin_user_id,
    DATE_ADD(UTC_TIMESTAMP(), INTERVAL 1 HOUR)
);

-- 预期 admin_user_count=1、credential_count=1、session_count=1。
SELECT
    (SELECT COUNT(*)
       FROM app_user
      WHERE user_id = @test_admin_user_id
        AND role = 'admin'
        AND status = 'active') AS admin_user_count,
    (SELECT COUNT(*)
       FROM admin_credential
      WHERE user_id = @test_admin_user_id
        AND username = 'migration_test_004') AS credential_count,
    (SELECT COUNT(*)
       FROM admin_session
      WHERE admin_user_id = @test_admin_user_id
        AND token_hash = UNHEX(SHA2('migration-004-test-token', 256))
        AND revoked_at IS NULL
        AND expires_at > UTC_TIMESTAMP()) AS session_count;

-- 必须回滚测试用户、测试凭据和测试会话。
ROLLBACK;
