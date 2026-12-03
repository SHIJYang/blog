-- ============================================================
-- V4 · 用户系统补齐（登录审计 + 登录失败锁定）
-- ------------------------------------------------------------
-- 背景：用户系统原先只有账密 + 角色，缺登录审计和暴力破解防护。
-- 本次只做加法（全部可空/带默认值），不改动既有列，历史数据无需回填。
-- ============================================================

ALTER TABLE sys_user
  -- 最后登录时间/IP：管理端展示"最近活跃"，也方便排查异常登录
  ADD COLUMN IF NOT EXISTS last_login_time   timestamptz,
  ADD COLUMN IF NOT EXISTS last_login_ip     varchar(64),
  -- 连续登录失败次数与锁定截止时间：与封存 PIN 的失败计数分开，互不影响
  ADD COLUMN IF NOT EXISTS login_failed_count smallint NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS login_locked_until timestamptz;

COMMENT ON COLUMN sys_user.last_login_time IS '最后一次登录成功时间';
COMMENT ON COLUMN sys_user.last_login_ip IS '最后一次登录成功的来源 IP（取 X-Forwarded-For 首个地址）';
COMMENT ON COLUMN sys_user.login_failed_count IS '连续登录失败次数，成功登录后清零';
COMMENT ON COLUMN sys_user.login_locked_until IS '登录锁定截止时间；为空或早于当前时间表示未锁定';
