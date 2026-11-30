# 拾光（als）

拾光 + 念生 双域 Flutter 客户端。按 `docs/status-and-roadmap.md` §6 蓝图实现，当前进度：**M0 地基、M1 拾光 MVP、M2 念生 MVP 全部落地；M3 的「公开内容闭环」已完成**（公开广场记忆/文章双 Tab、公开记忆详情、公开文章阅读、凝聚发布后直达文章），M3 其余项与 M4（移动端）未开工。

## 怎么跑

```bash
# 后端（8080，需先启动）
cd backend && mvn spring-boot:run

# Flutter（Windows 桌面需要 VS C++ 工具链；Web 开箱即用）
cd apps/als
flutter pub get
flutter run -d chrome          # Web（后端 CORS 已放行 localhost/127.0.0.1 任意端口）
flutter run -d windows         # 桌面（本机未装 VS 时不可用）

# 指向其他后端
flutter run --dart-define=ALS_BASE_URL=https://your-server.com
```

平台优先级：**Windows/Web 优先 → Android → iOS**（与 roadmap 一致）。本机如无 Visual Studio，用 `-d chrome`。

## 结构

```
lib/
├── core/
│   ├── config/app_config.dart        # baseUrl（dart-define 可覆盖）、超时
│   ├── network/api_client.dart       # Result 解包 / 401·403 判定 / X-Sealed-Token / 图片 URL 拼接
│   ├── network/api_exception.dart
│   ├── storage/token_store.dart      # shared_preferences；M4 移动端换 secure_storage
│   ├── theme/app_theme.dart          # 纸金主题（浅色唯一模式，规范见 docs/design/theme.md）
│   └── utils/                        # labels（隐私/状态/情绪映射）、feedback（统一提示）
├── data/
│   ├── models/                       # 与后端 VO 一比一（json.dart 含 PageResult 解析）
│   └── services/                     # auth / memory / public / idea（接口契约唯一出处）
├── state/
│   ├── auth_state.dart               # 登录态：掉线自动登出（ApiClient 回调驱动）
│   └── pin_state.dart                # 封存 PIN：解锁令牌持久化、改 PIN 即吊销
└── presentation/
    ├── shell/app_shell.dart          # 宽屏 NavigationRail / 窄屏 NavigationBar
    ├── auth/                         # 登录 / 注册
    ├── shiguang/                     # 时光轴、碎念、详情、那年今日、情绪、公开广场（记忆/文章双 Tab）、PIN 门
    │   ├── public_square_page.dart   # 公开广场壳：记忆 / 文章两个只读 Tab
    │   ├── public_memory_detail_page.dart
    │   ├── public_article_detail_page.dart
    │   └── widgets/html_content.dart # 文章正文 HTML → Flutter（标题/段落/列表/引用/代码/图片）
    ├── niansheng/                    # 六态看板、拖拽迁移、详情（历史 + AI 分析质疑）
    ├── profile/                      # 我的（账号 / PIN / 退出）
    └── widgets/states.dart           # 共享空态/错误态（两域不互引，共享只放这里）
```

状态管理 `provider + ChangeNotifier`；网络 `http`；无 dio、无重量级框架。

## 关键约定（改代码前先读）

1. **登录失效判定**：业务错误也是 HTTP 200 + `code!=200`，只提示不清登录态；body `code==401` 或 HTTP 401/403 非 JSON（Security 默认拒绝）→ 清 token 回登录页。全部收口在 `ApiClient`。
2. **照片**：受控照片 URL 一律 `/api/memory/photo/{id}`，`Image.network` 加不了 header → 拼 `?token=<JWT>`（封存再加 `&sealedToken=`），见 `ApiClient.resolveImageUrl`；历史 picui 公网 URL（storage=2）原样展示不强加 token。
3. **封存 PIN**：进封存记忆前 `ensureSealUnlocked` → 查 `/pin/status`（`unlocked` 依赖请求头带令牌）→ 弹 PIN 输入；令牌 5 分钟滑动过期由服务端管理，改 PIN 后本地立即清理；连错 5 次锁 30 分钟（业务 423）。
4. **公开二次确认**：隐私设 0（公开）前必弹「会立即发布到博客公开列表」，与 Web 管理端一致。
5. **念生迁移**：合法性只信每个想法自带的 `allowedTargets`（状态机表驱动），客户端不写死边；拖拽只允许拖入允许列，后端 409 时回弹并提示。
6. **AI 降级可视**：`degraded=1` 显示警告条 + 原始文本，绝不当作失败空白；429 限流直接提示后端 message。
7. **对话留白**：不自动追问；只发照片可存档（`chat/img`）；首次发送若后端要求验证码（业务 400），自动拉图形验证码弹窗重试。
8. **两域隔离**：`presentation/shiguang` 与 `presentation/niansheng` 不互相引用，共享只放 `core` / `data` / `presentation/widgets`。

## 打包

```bash
# 后端 JAR（产物 backend/target/blog-backend-1.0.0.jar）
cd backend && mvn -DskipTests package

# Android APK（产物 build/app/outputs/flutter-apk/app-release.apk）
# 指向生产后端（2026-11-01 起的正式包都这么打）：
cd apps/als && flutter build apk --release --dart-define=ALS_BASE_URL=https://api.qisont.art
# 本地后端调试包（默认 localhost:8080，不用 dart-define）：
flutter build apk --release
# 更小的安装包（按 ABI 拆分，单包约 1/3 体积）
flutter build apk --release --split-per-abi --dart-define=ALS_BASE_URL=https://api.qisont.art
```

本机 Android 构建已做两处国内网络适配（2026-11-01 实测，改动都在 `apps/als/android/`）：
1. `gradle-wrapper.properties`：Gradle 发行版走腾讯镜像（services.gradle.org 直连失败）；
2. `settings.gradle.kts`（pluginManagement）+ 根 `build.gradle.kts`（allprojects）：Aliyun maven 镜像优先
   —— Flutter 插件子工程（file_selector_android 等）依赖项目级仓库，settings 管不到。
3. `gradle.properties` 加了 `kotlin.incremental=false`：Kotlin 2.4.0 + Gradle 9.3.1 在 Windows 上
   增量缓存关闭失败（Could not close incremental caches），关闭增量编译绕过。
4. `android/app/src/main/AndroidManifest.xml` 手动加了 `android.permission.INTERNET`——
   Flutter 模板只在 debug/profile 清单里有它，release 包缺了会所有请求 SocketException
   （表现就是「无法连接服务器」，2026-11-01 手机实测踩坑）。

## 测试

```bash
flutter analyze   # 0 issues
flutter test      # 32 个用例：ApiClient 解包/401/403/sealed头/图片URL、模型解析、AuthState、壳/页面加载冒烟、公开记忆/文章读面
```

## 已知边界

- Windows 原生构建需自装 Visual Studio 2022（含 "Desktop development with C++"）；Web 已构建验证。
- 碎念「公开」开关在输入框上直接切换；设公开同样会立即投影到博客（输入时已可见提示）。
- 碎念框左侧的照片按钮 = 照片记忆入口：选图 → 本地压缩（1600px/JPEG85，对齐 Android 参考）→ `POST /memory/create` → 直进对话页（聚焦输入框）。
- 对话对齐原 Android ChatFragment（archive/android-memory）：验证码前置弹窗（图片可点击刷新）+ 10 分钟本地免验证窗口 + 打字机效果 + 「拾光正在输入…」+ 凝聚并发布一键。
- 封存数量占位来自解锁后本人列表计数（后端无专用计数端点）。
- 公开文章正文走轻量 HTML 渲染（标题/段落/列表/引用/代码/图片）；表格等复杂标签降级为纯文本，不引 WebView。
- token 存 shared_preferences（桌面/Web 可接受）；Android/iOS 阶段必须换 `flutter_secure_storage`（M4）。
