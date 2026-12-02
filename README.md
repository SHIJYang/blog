# Blog · 单仓多端

个人内容系统，一个仓库、一条 `main`、多端共存：博客（公开创作）＋ 拾光（私密生活记录）＋ 念生（想法状态机）。

| 目录 | 是什么 | 技术栈 | 状态 |
|---|---|---|---|
| `frontend/` | **公开创作端**（博客前台 + 管理后台） | Vue 3.5 · Vite 8 · Element Plus · Pinia | 在跑 |
| `backend/` | **统一底座**（博客 + 拾光 + 念生 同一个 Spring Boot 服务） | Java 21 · Spring Boot 4.0.6 · MyBatis-Plus · PostgreSQL 17 | 在跑（本地 PG / 生产 Supabase PG） |
| `next-web/` | **新后端实验**（Route Handlers 重写，接口契约与旧后端一致） | Next.js 16.4 · TypeScript 5 · Drizzle ORM · zod | 并行演进，未替换旧后端 |
| `apps/als/` | **拾光 / 念生 客户端**（单 App 双域，Android + Web + Windows） | Flutter | M0~M2 完成，M3 部分 |
| `apps/addtoblog/` | **Markdown 发布器**（桌面端，拖文件发博客） | Flutter | 可用，独立演进 |
| `archive/android-memory/` | 旧 Android 客户端（已下线，仅存档参考） | Kotlin + ViewBinding | **只读，不改** |

```
docs/                        架构与调研文档（先看这里）
├── status-and-roadmap.md              ← 现在到哪了、接下来做什么（含实测证据与验收标准）
├── upgrade-research-report.md        升级调研与实施方案（决策 D1~D16、风险、路线）
├── product/shiguang-product-spec.md  拾光碎念产品定位（原 frontend/kaifa.txt）
├── design/linear-style.md            视觉风格约定（原 frontend/DESIGN_LINEAR.md）
├── design/theme.md · insight-flow.md 主题令牌 / 闪光点流程
└── legacy/                           历史产物（旧 OpenAPI 快照、MySQL 16 表基线）
```

---

## 三个空间的关系

```
        公开创作                      私密生活
   ┌──────────────┐            ┌───────────────────────┐
   │  博客 article │◄───投影────│  拾光 memory_note      │  privacy 0/1/2
   │  （公开可读）  │            │  情绪 / 时光轴 / 照片   │
   └──────────────┘            └───────────────────────┘
                                        ▲ 升级为想法
                                 ┌───────────────────────┐
                                 │  念生 idea（六态状态机） │
                                 │  AI 分析 / 质疑         │
                                 └───────────────────────┘
```

**隐私模型（核心约束，读代码前必须知道）**

| privacy | 含义 | 谁能看 | AI 能否召回 |
|---|---|---|---|
| `0` 公开 | 立即可见，**同时投影为博客文章** | 任何人（含未登录） | 能 |
| `1` 私密 | 仅本人 | 本人 | 能（温和关联） |
| `2` 封存 | **连本人也要输全局 PIN 才可见** | 本人 + PIN 解锁令牌 | **永不** |

> 封存照片同样受控：新写入的私密图片必须走 `GET /api/memory/photo/{id}`，不允许直传公网图床。
> 历史图片已在图床公开，接受既成事实（决策 D5）。

---

## 本地启动

依赖产物（`node_modules`、`.next`、`dist`、`build`、`.dart_tool`）不入库，首次运行先自行安装。

```bash
# 1) 后端（需 JDK 21；连接与密钥在 application.yml，Flyway 启动时建表）
cd backend
# IDEA 里运行 BlogApplication（默认 8080，直连 Supabase PG17）
# 想改用本地库：docker compose up -d，并把 datasource.url 换成 jdbc:postgresql://localhost:5432/blog

# 2) 前端（vite 代理固定指向本机 8080，无 .env 文件）
cd frontend
npm install
npm run dev

# 3) 新后端实验（可选，需 next-web/.env.local 提供 DATABASE_URL / JWT_SECRET）
cd next-web
npm install
npm run dev

# 4) 客户端 / 发布器（可选，需 Flutter SDK）
cd apps/als && flutter pub get && flutter run -d windows   # 或 -d chrome / Android
cd apps/addtoblog && flutter pub get && flutter run -d windows
```

## 仓库约定

- 产物与依赖一律不入库，根目录 `.gitignore` 是唯一忽略清单（子目录不再各自维护规则）；本地密钥（`.env.local`、`application-local*.yml`、签名文件）**绝不提交**。
- `main` 是唯一主干；`next-web/` 与 `backend/` 并存期间，任何接口改动需双向同步，契约以 `docs/legacy/api-2026-08.openapi.json` 为基线。
- `archive/` 只读；改历史代码请开分支，不要就地改存档。
