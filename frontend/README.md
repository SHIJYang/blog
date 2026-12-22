# blog · 前台与管理端（Vue 3 + Vite）

蒜泡水个人博客的前端：纸金编辑部风格（规范见 `docs/design/theme.md`），包含公开站点与管理后台。

## 路由

| 路径 | 说明 |
|---|---|
| `/` | 首页：站名、最新文章、最近文章、栏目索引 |
| `/blog` | 文章目录：分类 / 标签筛选与分页同步到 URL 查询参数 |
| `/article/:id` | 文章详情：阅读进度、目录、代码块复制、评论 |
| `/life` | 拾光碎念：私人记忆与对话（需登录） |
| `/resume` | 简历 |
| `/login` | 登录 / 注册 |
| `/admin/*` | 管理后台（ADMIN / AUTHOR 按角色可见） |
| `/home` | 旧版标签页入口，重定向到 `/` |

## 开发

```sh
npm install
npm run dev      # http://localhost:5173，/api 代理到 http://localhost:3000
npm run build    # 生产构建（terser + gzip 预压缩）
npm run preview  # 本地预览构建产物
```

后端默认指向本机 `next-web`（`http://localhost:3000`）；如需联调远程后端，修改 `vite.config.js` 中的 `apiTarget`。

## 结构

```
src/
  layouts/SiteLayout.vue          公开站点外壳（导航 + 页脚）
  components/site/                站点导航、页脚
  components/article/             文章头、正文排版、目录
  components/comment/             评论区
  components/memory/              拾光记忆（上传、列表、对话、弹窗）
  views/{home,blog,article,life,resume,login,admin}/
  styles/global.scss              纸金主题 token 与基础样式
  utils/request.js                请求封装（401 只在后台跳登录）
  utils/toast.js                  轻量错误提示（公开页不依赖组件库）
public/fonts/                     自托管字体（Newsreader / Instrument Sans，OFL）
```

## 性能约定

- Element Plus 的 JS / CSS 只在管理台与拾光页加载，公开页面首屏不包含组件库。
- `vite.config.js` 使用 `codeSplitting.groups` 显式拆分 `vue-vendor`、`element-plus`、`aieditor`。
- 字体只自托管拉丁子集，中文使用系统宋体 / 苹方回退。
