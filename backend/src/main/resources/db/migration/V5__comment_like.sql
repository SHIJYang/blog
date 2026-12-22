-- ============================================================
-- V5 · 评论点赞（同一访客对同一条评论只计一次，可取消）
-- ------------------------------------------------------------
-- 新增 blog_comment_like 表：
--   visitor_key = u:<userId>（登录用户）或 ip:<ip>（游客）
--   点赞数由 COUNT 实时统计，不冗余计数列，避免并发下计数不一致。
-- 只做加法，不改既有表结构。
-- ============================================================

CREATE TABLE IF NOT EXISTS blog_comment_like (
  id          bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  comment_id  bigint       NOT NULL,
  visitor_key varchar(100) NOT NULL,
  create_time timestamptz  NOT NULL DEFAULT now(),
  CONSTRAINT uk_comment_like_visitor UNIQUE (comment_id, visitor_key)
);

CREATE INDEX IF NOT EXISTS idx_comment_like_comment
  ON blog_comment_like (comment_id);

COMMENT ON TABLE  blog_comment_like IS '评论点赞记录（按访客去重，可取消）';
COMMENT ON COLUMN blog_comment_like.visitor_key IS '点赞访客键：u:<userId> 或 ip:<ip>';
