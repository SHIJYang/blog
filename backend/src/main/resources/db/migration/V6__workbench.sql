-- ============================================================
-- V6 · 工作台（GitHub 开源项目下载配置）
-- ------------------------------------------------------------
-- 公开前台「工作台」展示管理员精选的 GitHub 开源项目，
-- 提供 Release 资产与源码包（zip / tar.gz）下载。
-- 项目元信息、最新 Release 与已选资产缓存于本表，
-- 前台访问时对超过 24h 未同步的项目后台静默刷新。
-- ============================================================

CREATE TABLE IF NOT EXISTS workbench_project (
  id                    bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  repo                  varchar(200) NOT NULL,                 -- owner/repo（小写）
  name                  varchar(100) NOT NULL,                 -- 展示名称
  description           text,
  category              varchar(50),
  tags                  text[]       NOT NULL DEFAULT '{}'::text[],
  branch                varchar(100) NOT NULL DEFAULT 'main',  -- 源码包所在分支
  include_source        smallint     NOT NULL DEFAULT 1,       -- 是否提供源码包
  asset_mode            varchar(16)  NOT NULL DEFAULT 'all',   -- all=全部资产 / selected=指定资产
  assets                jsonb        NOT NULL DEFAULT '[]'::jsonb, -- 已选 Release 资产快照
  featured              smallint     NOT NULL DEFAULT 0,
  sort                  integer      NOT NULL DEFAULT 0,
  status                smallint     NOT NULL DEFAULT 1,       -- 1=启用 0=停用
  download_count        integer      NOT NULL DEFAULT 0,
  release_tag           varchar(100),
  release_name          varchar(200),
  release_published_at  timestamptz,
  release_url           varchar(500),
  repo_meta             jsonb        NOT NULL DEFAULT '{}'::jsonb, -- stars/language/license/avatar 等缓存
  synced_at             timestamptz,                           -- 最近一次成功同步时间
  sync_attempt_at       timestamptz,                           -- 最近一次尝试同步时间（失败退避）
  sync_error            varchar(500),                          -- 最近一次同步失败原因 / 需确认提示
  is_deleted            smallint     NOT NULL DEFAULT 0,
  create_time           timestamptz  NOT NULL DEFAULT now(),
  update_time           timestamptz  NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX IF NOT EXISTS uk_workbench_project_repo
  ON workbench_project (repo)
  WHERE is_deleted = 0;

CREATE INDEX IF NOT EXISTS idx_workbench_project_public
  ON workbench_project (status, is_deleted, featured DESC, sort);

COMMENT ON TABLE workbench_project IS '工作台：精选 GitHub 开源项目下载配置';
COMMENT ON COLUMN workbench_project.repo IS 'GitHub 仓库 owner/repo（统一小写）';
COMMENT ON COLUMN workbench_project.asset_mode IS 'all=自动包含全部 Release 资产；selected=仅指定资产';
COMMENT ON COLUMN workbench_project.assets IS '已选 Release 资产数组：{id,name,size,contentType,downloadUrl}';
COMMENT ON COLUMN workbench_project.sync_error IS '最近一次同步失败原因或需管理员确认的提示';
