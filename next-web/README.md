# next-web · 博客新后端（Next.js API）

用 Next.js 16 Route Handlers 重写的博客后端，**接口契约与旧 Spring Boot 后端保持一致**，目标是替换公开读与后台 CRUD 的慢链路。

> 状态：**已取代 `../backend`（Spring Boot）。旧后端已淘汰（2026-12-07），只读不改；后续所有后端改动只在本项目进行。**

## 技术选型

| 项 | 选择 | 说明 |
|---|---|---|
| 运行时 | Node.js 24 + Next.js 16.4（App Router / Route Handlers） | Next 16 起 middleware 更名为 `proxy.ts`，本项目已适配 |
| 语言 | TypeScript 5（strict） | |
| 数据访问 | Drizzle ORM + postgres.js | 直连 PostgreSQL，无 ORM 反射开销 |
| 数据库 | Supabase PostgreSQL 17（沿用旧库，不迁移） | `prepare: false` 兼容事务池；非本地强制 SSL |
| 鉴权 | jose（HS256）+ bcryptjs | 与旧后端同一套 JWT 约定，旧 token 可继续使用 |
| 校验 | zod | |
| 富文本清洗 | sanitize-html | 对齐旧后端 Jsoup 白名单 |

## 已覆盖的接口

与旧后端路径、`Result{code,message,data}`、分页字段（`records/total/size/current/pages`）一致。

- 认证：`POST /api/auth/login`、`POST /api/auth/register`
- 公开读：`/api/public/articles[/{id}]`、`/categories`、`/tags`、`/links`、`/configs`、`/comments`（GET/POST）、`POST /api/public/comments/{id}/like`（点赞/取消，返回 `{liked,likes}`）
- 后台：`/api/admin/articles`、`/categories`、`/tags`、`/links`、`/comments`、`/configs`、`/users`
- 上传：`POST /api/upload/image`（PicUI，`strategy_id=8` / `album_id=3353`）
- 健康检查：`GET /`

### 拾光（`/api/memory/**`，沿用旧路径）

- 记忆：`create`、`list`、`search`、`detail`、`stat`、`abandon`、`update`、`privacy`、`fragment`
- 对话：`ai/opening`、`chat/start`（文字开启对话，标题由 AI 生成）、`chat/send`、`chat/img`、`condense`
- 封存：`pin/status`、`pin/set`、`pin/verify`（5 分钟滑动令牌，5 次错误锁 30 分钟）
- 闪光点：`insights`、`insight/add`、`insight/delete`
- 情绪：`emotion/stats`、`emotion/merge`
- 时光：`timeline`、`on-this-day`、`publish`、`publish-status`
- 聚合：`annual?year=`（年度报告）、`phase?days=`（阶段性状态，6h 缓存）
- 记忆↔文章：`to-article`（私密日记 → AI 公开稿草稿）、`article-mine?articleId=`、`from-article`（本人公开文章 → 私密记忆）
- 照片：`GET /api/memory/photo/{id}`（public 匿名可读；private 仅本人/管理员；sealed 需 `sealedToken`）
- 公开读：`/api/public/memories/page`、`/api/public/memories/{id}`

### 念生（`/api/idea/**`）

`states`、`board`、`graph`（关系图谱：`idea_relation` 边 + 共享标签兜底）、`{id}`（GET/PUT/DELETE）、`{id}/move`、`{id}/history`、`{id}/analyze`、`{id}/challenge`、`{id}/analyses`、`from-insight`。

### 工作台（`/api/public/workbench/**`、`/api/admin/workbench/**`）

- 公开：`GET /api/public/workbench`（启用项目、分类、Release 资产与源码包信息，带 30s 缓存；过期项目由 `after()` 后台静默刷新）、`GET /api/public/workbench/download?projectId=&asset=`（白名单校验后下载并累计次数；默认 `downloadMode=redirect` 302 跳转浏览器直连 GitHub / 下载前缀，`downloadMode=proxy` 则服务端流式代理并带 API/codeload/browser 回退）。
- 后台（ADMIN）：`/api/admin/workbench` 分页列表 + 统计、新增/更新/删除、`{id}/sync` 立即同步最新 Release、`github?repo=` 预览仓库与 Release 资产、`settings` 读写 GitHub Token（存 `blog_config` 私有项，脱敏返回）、下载方式（redirect/proxy）与可选下载加速前缀。
- 公开页卡片会按浏览器平台（Windows / macOS / Linux / Android / iOS 及常见架构）自动匹配 Release 资产作为「下载最新版」默认项，并在下载列表中标注「本机」。
- 数据表：`workbench_project`（迁移见 `backend/src/main/resources/db/migration/V6__workbench.sql`）。同步策略：`asset_mode=all` 自动包含全部 Release 资产；`selected` 按已选文件名匹配，新版本无匹配时回退为全部资产并写入 `sync_error` 提示管理员确认。

### AI 治理（仅 ADMIN）

- `/api/admin/ai-provider`：列表（Key 脱敏）、增删改、`{id}/activate`、`{id}/test`
- `/api/admin/ai-prompts`：列表（可按 `scene`）、新增、`{id}/activate`

## 性能优化点（相对旧后端）

1. **消除 N+1**：文章列表固定 5 次批量查询（作者、文章-分类、分类、文章-标签、标签），旧实现一页 10 条要 ~51 次远程往返。
2. **进程内 TTL 缓存**：公开文章列表 30s，分类/标签/友链/配置 60s；后台写操作会主动失效相关缓存。
3. **HTTP 缓存**：公开读响应带 `Cache-Control: public, s-maxage=30, stale-while-revalidate=300`，可再被 CDN/反代缓存。
4. **浏览量**：只对已发布文章执行一次 `views = views + 1`，不再整行覆盖写入。
5. **连接池**：默认 5 连接，`prepare:false`，避免 Supabase 连接被多实例打满。
6. **详情不缓存**：文章详情因浏览量自增固定 `no-store`。
7. **记忆域**：批量装配消息数/作者，避免逐条查询；向量召回走 HNSW 索引，Embedding 不可用时自动降级关键词召回；AI 调用失败一律有兜底文案，不阻断主流程。
8. **自动浓缩**：旧后端 `@Scheduled` 改为「请求触发的惰性扫描」（全局 60s 最多一次、单轮最多 5 条），避免引入常驻调度器。

## 本地运行

```bash
cd next-web
cp .env.example .env.local   # 填入 DATABASE_URL / JWT_SECRET
npm run dev                  # http://localhost:3000
npm run build && npm start   # 生产构建
```

关键环境变量见 `.env.example`：

- `DATABASE_URL`：Supabase 会话池连接串（5432，`sslmode=require`）
- `JWT_SECRET`：与旧后端一致，才能共享 token
- `CORS_ALLOW_ORIGINS`：允许的跨域来源，逗号分隔；留空会回显 Origin（仅建议开发）
- `MEMORY_UPLOAD_DIR`：记忆照片本地受控目录，默认 `./uploads/memory`
- `MEMORY_AI_RATE_LIMIT`：AI 接口单用户每分钟上限，默认 10
- `EMBEDDING_URL` / `EMBEDDING_MODEL`：默认 SiliconFlow `BAAI/bge-m3`，Key 读 `blog_config.siliconflow_api_key`

> AI 题目：当前生效的对话供应商为 DeepSeek 文本模型时，图片标题/描述会自动回退为默认值，不影响记忆创建、对话与凝聚主流程；需要视觉能力请切换到支持多模态的供应商。

## 契约与行为说明

- 业务错误同样返回 **HTTP 200**，用 `body.code` 表达（200/400/401/403/404/500），与旧前端拦截器兼容。
- 未登录/ token 失效返回 `code=401`，无权限返回 `code=403`。
- 文章状态：`0` 草稿、`1` 公开、`2` 私密；公开详情对非 `status=1` 返回 `code=403`。
- 文章保存/更新会做 HTML 白名单清洗；未填摘要时自动截取纯文本前 150 字。
- 后台文章更新会置 `manual_edited=1`，与旧后端的“记忆投影不覆盖人工编辑”约定一致。

## 目录

```
src/
  app/api/...                  路由（与旧后端路径一一对应）
  proxy.ts                     CORS / OPTIONS 预检
  server/db/schema.ts          博客 9 张 + 记忆/念生/AI 16 张表映射（列名对齐 V1 + V2）
  server/db/client.ts          postgres.js 连接池 + Drizzle
  server/http/{result,auth,pagination}.ts
  server/cache.ts              TTL 缓存与公开缓存响应头
  server/services/             文章、评论、站点、上传、后台 CRUD
  server/services/memory/      拾光：创建/对话/凝聚/查询/隐私 PIN/照片/闪光点/向量/统计/投影
  server/services/idea.ts      念生：看板/状态机/AI 分析
  server/services/ai/          供应商、Prompt、Agnes 客户端、图像识别
```

数据库结构的唯一真源仍是 `../backend/src/main/resources/db/migration`，本项目只读不写迁移；`next-web` 不执行任何 DDL。
