# 主题规范 · 纸金（Paper & Gold）v2.0.0

> 生成：2026-11-01 ｜ **取代 `linear-style.md`（紫色暗色稿，未在任何项目实际生效）**
> 来源：对 `frontend/` 实际渲染样式的逐文件提取（见文末「出处」）。
> 适用：**本仓库所有项目** —— frontend（Vue 博客/管理端）、apps/als（Flutter 拾光客户端）、apps/addtoblog、后续一切新端。
> 一句话：**米白纸感底、暗金点缀、衬线标题、等宽元数据、极简编辑部风。**

---

## 1. 色板

### 1.1 中性色（纸感）

| Token | 值 | 用途 |
|---|---|---|
| `--bg` | `#f8f6f1` | 页面底色（米白，暖） |
| `--bg-elevated` | `#ffffff` | 卡片 / 弹层 |
| `--surface` | `#f4f0e7` | 浅米黄面（卡片次级、输入底、图表轨道） |
| `--surface-hover` | `#efeade` | surface 悬停 |
| `--text-primary` | `#232019` | 正文（暖黑） |
| `--text-secondary` | `#6b675f` | 次级文字 / ghost 按钮 |
| `--text-muted` | `#a29d92` | 占位、时间戳、禁用 |
| `--border` | `#e9e6e0` | 卡片/输入描边 |
| `--border-subtle` | `#f1eee8` | 分隔线 |

### 1.2 品牌色（金）

| Token | 值 | 用途 |
|---|---|---|
| `--accent` | `#b8860b` | 主强调：链接、选中、标签、进度条（暗金，浅底上对比度佳） |
| `--accent-strong` | `#8a6109` | 强调文字（软金底上的正文级对比） |
| `--accent-soft` | `rgba(184,134,11,0.08)` / 实色 `#f5efe0` | 软金底（chip、选中态、hover 环内衬） |
| `--accent-medium` | `rgba(184,134,11,0.24)` | 描边 / 渐变起点 |
| `--ink`（CTA） | `#111`（登录按钮实测） | **主动作按钮**：纯黑方角，白字 |

> 分工：**按钮主动作用墨色（黑）**，**金色负责品牌强调**（选中、标签、高亮、进度）——不拿金色当主按钮底色。

### 1.3 语义色

| Token | 值 | 说明 |
|---|---|---|
| success | `#22c55e`（浅底可加深为 `#16a34a`） | 成功 / 公开 |
| danger | `#e53e3e`（登录页实测）/ `#ef4444` | 错误、危险动作 |
| warning | `#d97706` | 进行中、注意 |
| info | `#64748b` | 中性提示（纸金体系下用灰蓝，不用亮蓝） |

### 1.4 玻璃拟态（浮动元素）

`rgba(255,255,255,0.78)` + `blur(10px)` + 细描边 —— 用于悬浮返回、顶栏等（blog 页 `.float-back` 实测）。

### 1.5 选择与滚动条

- 文字选区：**金底墨字**（`::selection { background: var(--accent); color: var(--bg) }` 的浅色版）
- 滚动条：**4px 极细**，thumb `#a29d92`，hover `#6b675f`，轨道透明

---

## 2. 字体

| 角色 | 字族 | 用途 |
|---|---|---|
| display（标题） | `'Playfair Display'（斜体个别场景）`, `'Georgia'`, `'Noto Serif SC'`, serif | 大标题、文章题、Hero（`letter-spacing: -0.02~-0.03em`） |
| body（正文阅读） | `'Source Serif 4'`, `'Noto Serif SC'`, Georgia, serif | 日记正文、文章内容（衬线阅读感） |
| UI / 表单 | `-apple-system, 'Segoe UI', sans-serif` | 控件文字、表单 label |
| meta（元数据） | `'JetBrains Mono'`, `'Fira Code'`, monospace | 时间戳、编号、目录、按钮小字（常配 `letter-spacing: 0.04em`） |

表单 label 的编辑部写法：`0.7rem / 500 / uppercase / letter-spacing 0.08em / #232019`。

---

## 3. 几何

- **圆角**：`xs 4 / sm 6 / md 10 / lg 14~16`（卡片 10，弹层 14~16，chip/小件 4~6）
- **间距**：沿用 4px 基准（4/8/16/24/32/48）
- **内容宽度**：阅读列 720px；容器 1120px
- **阴影**：一律暖金调，不用冷黑
  - 常规：`0 12px 40px rgba(120,90,20,0.12)`
  - 卡片 hover：`0 0 0 1px var(--accent) + 0 16px 40px rgba(120,90,20,0.12)`（金色描边环）
- **动效**：0.2~0.4s，`cubic-bezier(0.22,1,0.36,1)`（入场位移+淡入）；阅读进度条 2px 金色渐变

---

## 4. 组件形态（从源码提炼）

### 按钮
- **Primary（CTA）**：`#111` 实底、白字、**方角（或 ≤4px）**、`14px / 500 / uppercase / letter-spacing 0.08em`；hover `#333` + 字距放宽到 `0.15em`；disabled 50%。（登录页实测）
- **Secondary**：透明底 + `1px var(--border)` 描边 + `--text-secondary`；hover 金描边 + 软金底。
- **Ghost / 文字链接**：`--accent-strong` 金字，hover 降透明度。

### 输入框（编辑部风）
**下划线式**：无边框、仅 `border-bottom 1px #232019`、透明底、`1.1rem` 字号；placeholder `#a29d92`；聚焦不变色或转金。错误信息居中红字 0.8rem。

### 卡片
白底（`--bg-elevated`）、`1px --border`、圆角 10、内边距 16~24；hover 金描边环 + 暖阴影上浮。分类 chip：**实底金 + 白字**（图片左上角）；标签 chip：**软金底 + 暗金字**。

### 导航
- 博客前台风：浮动玻璃顶栏（居中、滚动隐藏）。
- 管理台（Element Plus 浅色默认）：白侧栏 200px + 白顶栏 60px + `--el-fill-color-blank` 内容区。**管理台为功能性浅色，不强加金色**；金色只出现在选中态与强调文字。

### 登录/注册页（编辑部范式，跨端统一）
居中 400px 列：`3.5rem` 衬线大标题（墨色）→ 40px 细分隔线（scaleX 入场）→ 下划线表单（字段间 28px，逐项入场）→ 黑色方角 CTA → 底部灰字切换链接。错误红字居中。移动端标题 2.5rem。

---

## 5. 深浅模式

**只有浅色**（纸感即品牌）。`global.scss` 里的暗色变量是**未引入的死代码，不得参照**。夜间模式如未来要做，须以本文档色板为基推导，而不是恢复那套紫色/纯黑。

---

## 6. 出处（提取自这些真实渲染文件）

- 色板：`frontend/src/views/home/blog/index.vue`（浅色主题变量块，注释注明"与 blog.vue / BlogListCard 同一套色板"）
- 卡片形态：`frontend/src/components/bloglistcard.vue`（`--card-accent #b8860b`、hover 金环、mono 元数据）
- 登录范式：`frontend/src/views/login/index.vue`（下划线输入、#111 CTA、衬线大标题）
- 文章头/目录：`frontend/src/components/article/ArticleHeader.vue`、`TableOfContents.vue`（display 衬线 + mono meta + accent-soft chip）
- 玻璃浮动：`blog/index.vue` `.float-back`（白 78% + blur10）
- 管理台：`frontend/src/views/admin/Layout.vue`（Element Plus 浅色默认）
- 字体引入：`frontend/src/views/home/right/home.vue`（Playfair Display）
- ~~`frontend/src/styles/global.scss`~~：旧稿为**未被引入的死代码**；2026-11-01 已按本文档重写并在 `main.js` 引入（token 收拢到 `:root`，与 `.article-view` 局部定义同值），App.vue 的补丁 reset 已移除

## 7. 各端落点

| 项目 | 落点 |
|---|---|
| frontend | ✅ `global.scss` 已重写为本文档实现并在 `main.js` 引入（2026-11-01，首页/文章/登录页实测无破坏） |
| apps/als（Flutter） | `lib/core/theme/app_theme.dart` 按本文档重写（浅色唯一模式） |
| apps/addtoblog | 后续改造时对齐本文档 |
| backend / 文档 | 无 UI，不适用 |
