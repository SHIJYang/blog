# addtoblog · Markdown 发布器

把本地 Markdown 文件拖进窗口，确认标题/摘要/发布状态后一键发布到博客后台。

界面是扁平的：没有卡片、没有步骤条、没有说明性文案堆叠，只保留内容与操作。

## 运行

```bash
flutter pub get
flutter run -d windows      # 仅支持 Windows 桌面端
flutter test                # 单元 + 布局测试
flutter build windows       # 产物在 build/windows/x64/runner/Release
```

窗口是无边框小窗：启动时 380×240，随阶段切换到登录 420×400、投放 420×300、
编辑 1120×780、完成 400×330；默认置顶，关闭按钮收进系统托盘（托盘不可用时
退化为直接退出）。

工程只保留 `windows/` 平台目录，`android / ios / linux / macos / web` 模板
已删除；`dist/` 是本机打包产物，不入库。

## 目录结构

```
lib/
├── app.dart                  # MaterialApp：主题、首页装配
├── app_dependencies.dart     # 依赖装配（ApiClient / 仓库 / 本地存储）
├── core/
│   ├── constants/            # 接口地址、应用信息、文件限制
│   ├── theme/                # app_theme（明暗主题）+ app_tokens（间距/圆角/断点）
│   ├── utils/file_parser.dart
│   └── window/               # app_window（无边框窗口/置顶/托盘）+ app_tray
├── data/
│   ├── local/                # 登录信息本地存储（shared_preferences）
│   ├── models/               # 请求体与接口返回
│   ├── repositories/         # 认证、文章、封面图
│   └── services/             # HTTP 客户端与接口调用
├── domain/entities/          # Article / AuthSession
└── presentation/
    ├── components/           # 纯 UI：自绘标题栏、账号、阶段标题、拖拽区、封面图、预览、错误条…
    ├── panels/               # 阶段面板：登录 / 选择文件 / 编辑发布 / 完成
    ├── pages/                # 页面外壳：标题栏 + 分隔线 + 内容
    └── providers/            # 页面状态机
```

前端"纯组件式"约定：

- `presentation/components/` 里的组件只接收数据和回调，不读仓储、不发请求；
- `presentation/panels/` 里每个阶段面板同样只接数据 + 回调，便于测试与复用；
- `pages/` 只负责组合：标题栏 + 分隔线 + 阶段标题 + 内容；
- 所有间距、圆角、断点统一取自 `core/theme/app_tokens.dart`。

## 布局规则

页面结构固定为四层，自上而下：自绘标题栏（应用名 + 账号 + 置顶/最小化/关闭）
→ 细分隔线 → 阶段标题 → 内容。没有卡片外框、阴影、步骤条和底部说明条。

| 宽度 | 行为 |
| --- | --- |
| ≥ 860px | 编辑面板左右分栏：左表单 400px，右实时预览 |
| < 860px | 单栏 + 「编辑 / 预览」文字标签切换 |
| < 560px | 页面内边距收紧 |
| 登录 / 完成 | 标题与内容整体垂直居中，宽度收窄到 420px |

滚动只发生在内容区：预览区 `MarkdownWidget` 自带滚动，外层不再套
`SingleChildScrollView`（否则会出现"垂直视图高度无界"的布局异常）。

## 窗口与托盘

- 启动时隐藏原生标题栏（`TitleBarStyle.hidden`），由 `AppTitleBar` 自绘，
  支持拖动窗口、置顶图钉、最小化、关闭；
- 窗口默认置顶，最小尺寸 360×240，支持圆角；每次阶段切换后按上述尺寸居中；
- 关闭按钮不退出进程，改为隐藏到托盘；托盘左键/「显示主窗口」唤回，
  「退出」才真正结束；
- 托盘图标来自 `assets/app_icon.png`（`pubspec.yaml` 中唯一打包资源）；
- 托盘初始化失败时不标记可用，关闭按钮退化为直接退出，避免窗口"藏丢"。

## 文件拖放（Windows）

`desktop_drop` 在 Windows 上调用 `RegisterDragDrop` 时既不初始化 OLE、也不设置
`*pdwEffect`，资源管理器因此认为该窗口不接受拖放：没有复制光标，松手也不会
投递 `Drop`。这里做了两处修正：

- runner 自带 `IDropTarget`（`windows/runner/file_drop_target.*`）：启动时若窗口
  已被插件注册则先 `RevokeDragDrop` 再换成自己的实现，明确返回
  `DROPEFFECT_COPY`，并按 `entered / updated / exited / performOperation`
  转发给 Dart；
- Dart 侧 `DropArea` 直接订阅底层拖放事件（`addRawDropEventListener`），不再依赖
  插件内部「进入事件必须先按坐标命中边界」的状态机，松手即处理。

`main.cpp` 里同时补了 `OleInitialize`（只调用 `CoInitializeEx` 不足以启用 OLE
拖放），并在 `CMakeLists.txt` 链接 `ole32.lib`。

## 封面图上传

编辑页表单在「摘要」下方多了一块封面图区：拖入图片或点击选择 → 立即上传 →
把后端返回的地址写进请求体的 `coverImage`。

- 接口：`POST /api/upload/image?isPrivate=0`，`multipart/form-data`，文件字段名 `file`
  （路径与查询参数集中在 `ApiConstants.uploadImage` / `uploadImageQuery`）；
- 返回 `{ code: 200, message: "操作成功", data: { url, thumbnail_url } }`，取 `url`
  作为 `coverImage`；`thumbnail_url` 仅作兜底，同时兼容 `data` 直接是字符串；
- 选择阶段先做本地校验：仅 `jpg / jpeg / png / webp / gif / bmp`，单张 ≤ 5 MB；
- 上传中「发布文章」会拦住并提示，避免发出空 `coverImage`；
- 后端若返回相对路径（如 `/uploads/a.png`），预览时用 `ApiConstants.baseUrl`
  补全，提交仍用后端原值；
- 点「移除」后请求体里不再带 `coverImage`（`ArticleSaveRequest` 对空值直接省略）。

## 登录信息保存在本机

- 登录成功后 token / 用户名 / 角色写入 `shared_preferences`
  （Windows 位于 `%APPDATA%\com.example\flutter_application_1\shared_preferences.json`）；
- 下次启动自动恢复会话，直接进入「选择文件」，不需要重新登录；
- 登录页「保持登录」开关关闭时：只记用户名、不落盘 token；
- 退出登录清除 token，但保留用户名用于下次预填；
- 登录失效（业务码 `401`，或管理接口 `403` + 空响应体）时自动清掉本地会话回到
  登录页，**已解析的草稿保留**，重新登录后直接回到编辑页继续发布；
- **密码只用于登录请求，任何情况下都不会被存储**。

若需要更高安全级别，可把 `AuthLocalStore` 换成 `flutter_secure_storage` 实现，
其余代码无需改动。

## 打包

```bash
flutter build windows --release
# 产物目录：build/windows/x64/runner/Release/
```

版本号在 `pubspec.yaml`（`1.0.0`）与 `core/constants/app_constants.dart`
（`v1.0.0`）各存一份，改动时保持一致。分发用的压缩包放在 `dist/`，
例如 `dist/addtoblog-windows-v1.0.0.zip`，该目录不入库。
