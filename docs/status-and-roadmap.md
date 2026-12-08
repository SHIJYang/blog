# 项目计划书 · 拾光 / 念生

> **2026-12-07 更新（后端选型定稿）**：`backend/`（Java 21 + Spring Boot）**已淘汰，后续不再修改**，仅作存档参考。后端唯一实现是 `next-web/`（Next.js Route Handlers + Drizzle）。本文下文若提到“后端 / `Memory*Service` / `@Scheduled`”等旧实现，请按 `next-web/src/server/services/` 的对应实现理解，不要再去改 `backend/`。

> 更新：2026-12-07 ｜ 适用对象：接下来要写 Flutter 客户端的自己（含三个月后接手的人）
> 结论先说：**后端唯一实现是 next-web（Route Handlers + Drizzle，本地 3000）；Flutter 客户端 `apps/als`（单 App 双域）已完成 M0 地基 + M1 拾光 + M2 念生 + M3 公开内容闭环，以及三级沉淀视觉、年度报告、阶段性状态聚合、念生关系图谱、记忆↔文章双向联动；Android 已出正式签名包（1.0.2，`art.qisont.niansheng`）。下一阶段：M3 剩余动效/离线 → M4 移动端加固。**

---

## 1. 现在的真实状态（2026-12-07 实测）

| 项 | 状态 | 证据 |
|---|---|---|
| 后端实现 | ✅ | `next-web`（Next.js Route Handlers + Drizzle），本地 `npm run dev` → 3000，生产 `https://api.qisont.art` |
| 数据库 | ✅ | PostgreSQL 17 + pgvector（Supabase）；`next-web/src/server/db/schema.ts` 只做表映射，未维护迁移目录 |
| 接口规模 | ✅ | `next-web/src/app/api/**`：memory / idea / article / public / admin / auth 等 catch-all 路由 |
| 鉴权边界 | ✅ | App 内所有人（含管理员）只看本人记忆与想法（不传 `scope=all`）；前端管理端 ADMIN 通过 `scope=all` 可查看全站列表/详情/照片（封存除外）；写操作始终只允许本人，情绪归并也只作用于自己 |
| 封存 PIN | ✅ | 5 次错误锁 30 分钟（423）、5 分钟滑动令牌、改 PIN 吊销旧令牌（`memory/pin.ts`） |
| 记忆投影 | ✅ | `privacy=0` 即建/更新文章；改回 1/2 立即下架；人工编辑后只标 `needsReview`（`memory/projection.ts`） |
| 公开读面 | ✅ | `/api/public/memories/page`、`/{id}` 不暴露 `userId`；非公开详情 404 |
| 照片受控 | ✅ | 新照片落本地 + `/api/memory/photo/{id}`：匿名 403、本人 token 200 |
| 念生后端 | ✅ | 六态看板、非法迁移 409、迁移流水、AI 分析降级落库、Prompt 版本化 |
| Web 管理端 | ✅ 构建通过 | 记忆页 PIN/隐私确认/封存、文章页"待合并"、念生看板；浏览器人工验收待做 |
| 旧库数据迁移 | ✅ | MySQL 8.0.40 → Supabase PG，见 §4 |
| Flutter M0 地基 | ✅ | 壳/主题/登录注册/TokenStore/ApiClient（401 自动登出、403 只提示） |
| Flutter M1 拾光 | ✅ | 时光轴/开启对话（文字首句自动入对话）/照片记忆/详情对话（打字机·凝聚）/编辑/隐私/闪光点/那年今日/情绪/公开广场/我的(PIN) |
| Flutter M2 念生 | ✅ | 六列看板/拖拽迁移/详情(迁移·历史·AI 分析质疑·degraded 可视) |
| Flutter M3 | ✅ 主体完成 | 公开内容闭环、三级沉淀视觉、年度报告、阶段性状态聚合、念生关系图谱、记忆↔文章双向联动；情绪粒子、离线缓存、合并页未开工 |
| Android 打包 | ✅ | `app-release.apk`（`art.qisont.niansheng`，versionName 1.0.2，正式签名）；minSdk/targetSdk 走 Flutter 默认 |
| AI 供应商可用性 | ⚠️ 未复验 | 需真实账号登录后 `/idea/{id}/analyze` 返回 `degraded=0` |
| 自动化测试 | ⚠️ 部分 | Flutter 10 个测试文件、50+ 用例；next-web 与 frontend 仍无自动化测试 |

---

## 2. 这一版做完了什么

### 2.1 隐私从"字段"变成"可执行的规则"（D2 / D11 / D14）
- 封存(2)：本人也需 PIN；列表/搜索默认排除，详情/对话/照片需解锁令牌；AI 永不召回。
- 私密(1)：仅本人；管理员可运维查看但不能越封存。
- 公开(0)：注册用户可读，同时进入博客公开列表。
- 统一收口在 `MemoryVisibilityService`，业务代码不再手写 `privacy` 条件。
- 审计：`memory_access_log` 记录解锁成功/失败、封存查看、隐私变更。

### 2.2 记忆与文章变成"源与投影"（D12 / D13）
- `MemoryProjectionService`：`privacy=0` 立即投影为 `status=1` 文章（幂等锚点 `source_memory_id`）；改回私密/封存立即下架（`status=0`）。
- 改记忆 → 比对 `source_rev` 重投影；文章被人工编辑过（`manual_edited=1`）→ 只置 `needs_review=1`，不覆盖。
- Web 写文章页保存即标记 `manual_edited`。

### 2.3 拾光补齐"公开出口"与"轻记录"
- 首页「写一句，开启和拾光的对话…」：`POST /api/memory/chat/start` 创建文字记忆（`kind=2`、`status=1`、标题由 AI 生成），第一句由 `/chat/send` 记为对话首条消息并推进到「对话中」；对话期 `finish_time` 为空，时光轴按 `create_time` 落位。
- `POST /api/memory/fragment`：纯文本「一次成念」（`status=3` + `finish_time`），Vue 端仍在使用，行为保持不变。
- `GET /api/memory/timeline`、`/on-this-day`：按 `finish_time` 年月聚合 / 那年今日。
- `GET /api/public/memories/page`、`/{id}`：公开记忆读面，作者只出昵称/头像。

### 2.4 念生域（从 0 到可用后端 + 管理页）
- 六态字典 + `idea_transition_rule` 表驱动；非法迁移 409；`idea_transition` 可完整回放。
- AI 分析 / 质疑：严格 JSON 输出；解析失败或供应商不可用 → `degraded=1` 留痕，不覆盖原文。
- Prompt 治理：`ai_prompt` 按 scene 版本化，唯一激活；启动时幂等补默认。
- 闪光点一键升级为想法（留 `source_insight_id`）。
- Web 管理端：六列看板、拖拽迁移、历史时间线、分析抽屉、Prompt 版本管理。

### 2.5 工程收敛
- 后端/前端都不再依赖 `.env` / example 文件：配置只在 `application.yml`、`vite.config.js`、`request.js`。
- `docker-compose.yml` 仅作本地 PG 备选；默认连 Supabase 会话池（直连 `db.<ref>.supabase.co` 只有 AAAA，本机实测 TLS 反复 reset）。
- `application.yml` 明文连接串与 JWT secret：单机自用可以接受，**对外部署前必须换环境变量或加密**。

---

## 3. 架构与边界（写 Flutter 前先记住）

```
apps/als (Flutter 客户端) ─┐
frontend (Vue 管理端) ─────┼─→ next-web (Next.js Route Handlers, /api/**) ─→ PostgreSQL 17 + pgvector
apps/addtoblog (旧)  ──────┘                                              └─→ Agnes / DeepSeek（对话）、SiliconFlow bge-m3（向量）
```

- **唯一后端**：`next-web`；本地 3000，生产 `https://api.qisont.art`。`backend/`（Spring Boot）已淘汰，只读不改。
- **认证**：自签 JWT（7 天），`Authorization: Bearer`；封存解锁令牌走 `X-Sealed-Token`（5 分钟滑动）。
- **接口契约**：`current` / `size` 分页、统一 `Result{code,message,data}`、业务错误也返回 HTTP 200（401 才是登录失效）。
- **照片**：新照片 URL 形如 `/api/memory/photo/{id}`，客户端必须带 `?token=<JWT>`（图片组件加不了 header）；历史 picui 公网 URL 原样返回。
- **不做**：实时同步（D10，不上 WS/SSE）、导出、推送、线上部署编排（D16）。

---

## 4. 数据现状（旧 MySQL 已迁入 Supabase）

旧库 `mysql7.sqlpub.com:3312/blog_sjy` 保持只读，未做任何写操作。迁入结果：

| 表 | 条数 | 处理说明 |
|---|---|---|
| sys_user | 2 | 旧 `admin` 与旧 `user`（施景阳）按邮箱命中并入现有 `admin`；`lizihan` 新建；已删除账号 `testxm` 跳过 |
| blog_article | 17 | 12 公开 + 5 软删；作者映射到新账号 |
| blog_category / blog_tag | 2 / 1 | id 保持 |
| blog_article_category / tag | 5 / 1 | 旧库孤儿关系（指向不存在的文章/标签）已跳过 |
| blog_comment | 3 | 归属文章均存在 |
| blog_config | 7 | 含 3 个密钥，已标 `is_secret=1` |
| ai_provider | 2 | Agnes Key 已恢复（模型 `agnes-2.5-flash` 沿用旧值）；DeepSeek 保持 |
| memory_note | 14 | 逗号串 → `text[]`；`kind` 按封面有无判定；id 保持 |
| memory_message | 32 | 旧库 49 条，17 条挂在早已删除的记忆上，跳过 |
| memory_embedding | 9 | `vector_json` → `vector(1024)`，全部 1024 维；按唯一键归一 |
| memory_insight | 32 | 向量 + 文本全迁，id 保持 |
| memory_emotion | 30 | `count` 列已废弃，只留 `aliases text[]` |
| memory_user_stat | 1 | 两条旧统计合并到同一账号，`total_memory` 按实际笔记重算 |
| memory_photo | 13 | 历史 picui 封面补为 `storage=2`，后续相册可用 |

一致性收尾：3 条曾发布过公开文章的记忆（28/31/38）已设为 `privacy=0`，文章回填 `source_memory_id` 且 `manual_edited=1`（不覆盖旧文）；对应向量隐私快照同步为 0。

---

## 5. 已知缺口（按"会不会真出事"排序）

### P0 · 仍待处理

| 缺口 | 现状 | 验收 |
|---|---|---|
| **前端硬编码 AI Key** | `frontend/src/components/AiEditor.vue` 仍有真实 `sk-` 密钥，会进入前端产物 | 改为后端代理，并轮换该 Key |
| **AI 供应商可用性未复验** | 需真实账号登录后 `/idea/{id}/analyze` 返回 `degraded=0` | Flutter 念生 AI 抽屉可视 degraded |

### P1 · 功能缺口

- **5 分钟撤回窗口未做**（R2）：现在只有二次确认，公开后靠手动改回私密。
- **`needsReview` 没有合并页**：Web 只显示"待合并"标签，没有"对比记忆版 / 文章版并合并"的界面。
- **相册能力空转**：`memory_photo` 有数据，但三端都没有相册/按时间归集页面。
- **情绪呼吸粒子、离线读缓存未做**（M3 剩余）。
- **旧库下线未执行**：验证 30 天无回滚需求后再停。

### P2 · 小瑕疵

- 「公文映私念」无唯一键，只能做 10 分钟内同标题 best-effort 幂等。
- 年度/阶段聚合依赖多次查询，数据量大时依赖 6h 缓存兜底。

---

## 6. Flutter 蓝图（本轮新建，一个 App 两个 Tab）

### 6.1 工程与依赖

```
apps/als/
├── lib/
│   ├── core/
│   │   ├── config/app_config.dart        # baseUrl（debug 3000 / release 生产）、超时、开关
│   │   ├── network/api_client.dart       # JWT / X-Sealed-Token / Result 解包 / 错误映射
│   │   ├── theme/app_theme.dart          # 参照 docs/design/theme.md 的 token
│   │   └── storage/token_store.dart       # MVP: shared_preferences；移动端换 secure_storage
│   ├── data/
│   │   ├── services/                     # auth / memory / idea / public
│   │   ├── models/                       # 按 backend VO 一比一建
│   │   └── repositories/
│   ├── domain/entities/
│   └── presentation/
│       ├── shell/app_shell.dart          # 桌面: NavigationRail；移动: NavigationBar
│       ├── auth/                         # 登录 / 注册
│       ├── shiguang/                     # 时光轴、碎念、详情、对话、PIN、情绪
│       └── niansheng/                    # 六态看板、卡片、迁移、AI 抽屉
└── test/
```

- 状态管理：`provider` + `ChangeNotifier`（与 `addtoblog` 的分层习惯一致，不引入更重的方案）。
- 网络：`http`（不引 dio，够用）；统一拦截：`code==200` 取 `data`，`code==401` 清 token，其余弹错误。
- 存储：桌面/Web 先用 `shared_preferences`；Android 阶段换 `flutter_secure_storage`。
- 平台：**Windows 桌面 + Web 优先**，Android 次之，iOS 最后。

### 6.2 两个 Tab 的职责

| Tab | 页面 | 依赖接口 |
|---|---|---|
| 拾光 | 时光轴 / 那年今日 / 碎念快速输入 / 记忆详情 / 对话 / 凝聚 / 编辑 / 隐私与 PIN / 情绪统计 / 公开记忆浏览 | `/api/memory/**`、`/api/public/memories/**`、`/api/memory/photo/{id}` |
| 念生 | 六态看板 / 新建编辑 / 拖拽迁移 / 迁移历史 / AI 分析·质疑 / 闪光点升级 | `/api/idea/**` |
| 我的 | 账号信息 / 封存 PIN 设置 / 退出 | `/api/memory/pin/**`、`/api/auth/**` |

### 6.3 关键实现约定

1. **照片**：`Image.network(url + '?token=' + jwt)`；`storage=2` 的历史 URL 不强加 token。
2. **封存**：详情/对话前先查 `/pin/status`；未解锁弹 PIN；令牌只存内存 + `shared_preferences` 二选一（跨页保持），改 PIN 后立即清。
3. **公开二次确认**：设为 `privacy=0` 前必须弹"会立即发布到博客公开列表"，与 Web 一致。
4. **拖拽迁移**：先查 `allowedTargets` 再允许拖入；后端 409 时回弹并提示原因。
5. **降级展示**：AI 返回 `degraded=1` 时显示提示 + 原始文本，不当作失败。
6. **留白**：对话不自动追问；用户只发照片可只存档。

---

## 7. 分阶段计划（以 Flutter 为主线）

> 进度（2026-11-02）：**M0 / M1 / M2 已完成**，M3 的「公开内容闭环」已完成（`PublicSquarePage` 双 Tab、公开记忆详情、公开文章列表/阅读、凝聚发布后 SnackBar 直达文章）；M3 其余项与 M4 未开工。工程落在 `apps/als`（蓝图里的 `apps/shiguang` 更名，结构与本节一致）。M1/M2 验收表里"数据与 Web 管理端一致 / 接口行为"类条目待真实账号人工过一遍，交互与契约已由 32 个 Flutter 测试覆盖。

### M0 · 地基（✅ 2026-11-01）
| 交付 | 验收 |
|---|---|
| 后端 CORS（`SecurityConfig` + application.yml 配置） | ✅ 预检 200 + ACAO、跨源 POST 带 ACAO、非白名单 403、`X-Sealed-Token` 在允许头列表 |
| ~~`flutter create apps/shiguang --platforms=windows,web,android,ios`~~ → `apps/als`（windows,web,android；iOS 未生成） | Web 构建通过；Windows 本机缺 VS C++ 工具链，装 VS 后可用 |
| App 壳 + 主题 + 双 Tab + 我的 + 登录注册 + Token 存储 | ✅ 壳冒烟测试通过；重启恢复登录由 TokenStore 单测覆盖 |
| `api_client` 统一解包与错误映射 | ✅ 401/403 掉线自动登出、409/403 业务只提示（单测覆盖） |

### M1 · 拾光 MVP（✅，待真实账号人工验收）
| 交付 | 验收 |
|---|---|
| 时光轴（年月分组）+ 那年今日 | 接口契约对齐 `memory/query.ts`；对话中记忆按 `create_time` 落位 |
| 开启对话（首页写一句 < 3 秒开聊） | 单输入框 + Enter 开聊；标题 AI 生成；首句自动作为对话第一条消息 |
| 记忆详情：对话 / 凝聚 / 编辑 / 废弃 | 对话无验证码；召回提示展示 relatedMemories |
| 隐私切换 + PIN 门 + 封存占位 | 公开二次确认弹窗；封存前检查 hasPin；pin/status 带解锁头判定 unlocked |
| 照片鉴权加载 + 情绪分布 | AuthedImage 统一拼 token；情绪条形图 |
| 公开记忆浏览（只读） | 免登录可看；分页加载更多 |

### M2 · 念生 MVP（✅ 2026-11-01，待真实账号人工验收）
| 交付 | 验收 |
|---|---|
| 六列看板（桌面横向、移动纵向） | 列由 `/idea/board` 驱动，非客户端写死 |
| 新建 / 编辑 / 删除 / 优先级 | `IdeaSaveDto` 全字段（content/tags/priority） |
| 拖拽迁移 + 历史时间线 | DragTarget 只收 `allowedTargets`；409 回弹提示；迁移前可选填 reason |
| AI 分析 / 质疑抽屉 | 四分区展示 claims/assumptions/risks/questions；`degraded=1` 警告条 + 原文 |
| 闪光点升级为想法 | 详情页一键升级，成功提示落点状态 |

### M3 · 体验与整合
- ✅ 三级沉淀视觉（记忆卡片/详情徽章 + 凝聚后扩散动画）。
- ✅ 年度报告（「我的」入口：记忆/对话/情绪 + 公开文章/阅读量 + 念生六态，公私双轴）。
- ✅ 阶段性状态聚合（首页阶段卡，30 天分 4 段，服务端 6h 缓存）。
- ✅ 关系图谱（念生看板入口：`idea_relation` 边 + 共享标签兜底）。
- ✅ 记忆→博客草稿（详情页「转为博客草稿」，落 `blog_article` status=0）。
- ✅ 文章→私密记忆（公开文章详情页「收进拾光」，本人文章）。
- ⏳ 情绪呼吸粒子、留白对话动效；离线读缓存（D10：只读不写）；图片本地缓存。
- ⏳ Web 管理端补"待合并"合并页；AiEditor 改走后端代理，清掉硬编码 Key。

### M4 · 移动端
- ✅ Android 正式签名包（`art.qisont.niansheng`，versionName 1.0.2）。
- ⏳ `flutter_secure_storage`、`FLAG_SECURE`、返回手势、相册权限。
- ⏳ iOS（未生成工程）：同等隐私门 + 生物识别降级到 PIN。
- ⏳ 桌面 / Web 回归；移动端弱网与断线重试。

> 每个 M 结束都要有一次可回归的验收（见上表），不把"能点开"当完成。

---

## 8. 怎么跑

```bash
# 后端（唯一实现，默认 3000，需 next-web/.env.local 提供 DATABASE_URL / JWT_SECRET）
cd next-web
npm install && npm run dev

# Web 管理端（vite 代理固定指向 localhost:3000）
cd frontend
npm install && npm run dev

# Flutter（工程在 apps/als）
cd apps/als
flutter pub get
flutter run -d chrome      # Web（后端 CORS 已放行本机任意端口）
flutter run -d windows     # 桌面（需 VS C++ 工具链）
# 指向其他后端：flutter run --dart-define=ALS_BASE_URL=https://...
```

数据库表结构以 `next-web/src/server/db/schema.ts` 的映射为唯一代码侧真源（只读映射，不改表）；`docs/legacy/schema-baseline.mysql.sql` 仅作历史结构参考。

---

## 9. 红线约定（动代码前先读）

1. **不改表结构**：next-web 只做 Drizzle 映射，没有迁移目录；需要新字段先定方案再加迁移，不要手改库。
2. **向量列不进普通 insert**：一律走 `server/services/memory/vector.ts` 的 `storeEmbedding` / 专用 SQL。
3. **隐私条件只走 `server/services/memory/` 的统一查询**：业务代码不要手写 `privacy` 过滤。
4. **投影只走 `server/services/memory/projection.ts`**：不要别处直接 insert/update `blog_article` 做发布。
5. **念生状态迁移只走六态规则**：合法性由 `idea_transition_rule` 表决定，不在代码里写死边。
6. **不在请求期做重活**：聚合类（年度/阶段）走缓存；自动凝聚用惰性扫描（`auto-condense.ts`）。
7. **密钥不进前端**：前端不得出现 `sk-`；AI Key 只放后端配置或后台配置表。
8. **照片新数据必须受控**：不得再把新私密照片传公网图床；历史 `storage=2` 是既定事实，不回滚。
9. **记忆与念生默认只对本人开放**：App 不传 `scope=all`，管理员在 App 里也只看到自己的；仅前端管理端的 ADMIN 可用 `scope=all` 跨用户查看（封存仍限本人 PIN），不得据此放开写权限。

---

## 10. 风险与开放问题

| # | 风险 | 影响 | 缓解 |
|---|---|---|---|
| 1 | Flutter Web 的 CORS / 图片跨源 | M0 卡住 | 先做后端 CORS，再开 Web |
| 2 | 一个 App 两个域容易耦合 | 后期难拆 | `presentation/shiguang` 与 `niansheng` 不互引，共享层只放 core / data |
| 3 | 照片 URL 带 JWT | token 可能进日志 | 短期接受；后续改短时签名 URL |
| 4 | 零自动化测试 | 每次改动靠手点 | 先补后端越权矩阵 + Flutter widget 冒烟 |
| 5 | AI 输出不稳定 | 分析页空白 | `degraded=1` 必须可视，不能让用户以为坏了 |
| 6 | 桌面 Web 先行、移动端后补 | 安全能力（安全存储/截屏保护）延后 | M4 前不在移动端存任何敏感 token 明文 |

**待确认（不阻塞 M0）**：
- 单 App 的产品名与图标（暂用「拾光」）。
- 是否保留"公开记忆"在客户端浏览（当前接口已就绪，默认做只读页）。
- 是否要把 `addtoblog` 合并进新 App（暂不合并，保持独立）。

---

## 附 · 关键文件地图

```
next-web/src/server/db/schema.ts                表映射（只读，无迁移目录）
next-web/src/server/services/memory/
  projection.ts                                 记忆→文章投影（D12/D13）
  pin.ts                                        封存 PIN / 令牌 / 锁定 + 隐私过滤
  query.ts                                      列表/详情/时光轴 VO（含三级沉淀等级）
  annual.ts                                     年度报告聚合
  phase.ts                                      阶段性状态聚合（6h 缓存）
  bridge.ts                                     记忆→博客草稿 / 文章→私密记忆
  core.ts                                       对话 / 凝聚 / 首句开聊
  auto-condense.ts                              惰性自动凝聚
next-web/src/server/services/idea.ts            念生看板 / 迁移 / AI / 关系图谱
next-web/src/app/api/memory/[[...segments]]/route.ts
next-web/src/app/api/idea/[[...segments]]/route.ts
frontend/src/views/admin/memory/index.vue       记忆管理（PIN/封存/隐私）
frontend/src/views/admin/articles/index.vue     文章管理（待合并）
frontend/src/views/admin/ideas/index.vue        念生看板
apps/als/lib/presentation/shiguang/             拾光（时光轴/对话/详情/公开广场）
apps/als/lib/presentation/niansheng/            念生（看板/详情/关系图谱）
apps/als/lib/presentation/profile/annual_report_page.dart
docs/product/shiguang-product-spec.md           拾光产品定位（保留）
docs/design/theme.md                            视觉约定（纸金 · 浅色，全仓统一）
docs/design/insight-flow.md                     闪光点全景（提炼时机/召回/升级想法）
```
