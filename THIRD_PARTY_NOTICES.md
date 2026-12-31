# Third-Party Notices

## DawnUI 组件库（UI 组件移植）

- Required Notice: Copyright 2026 清晨方白晓 (Fang Baixiao in the morning)
- Source: https://mcp.csuyincs.dpdns.org/mcp
- License: PolyForm Noncommercial License 1.0.0
- License text: [docs/licenses/DawnUI-LICENSE.md](docs/licenses/DawnUI-LICENSE.md)
- License URL: https://mcp.csuyincs.dpdns.org/LICENSE.md

本项目在以下位置基于 DawnUI 组件做了本地化移植/改写（Vue 与 Flutter 原生实现，不直接加载远程 HTML）：

- `frontend/src/styles/dawn.scss`
- `frontend/src/components/dawn/DawnButton.vue`
- `frontend/src/components/dawn/DawnLoader.vue`
- `frontend/src/components/dawn/DawnPromptComposer.vue`
- `frontend/src/components/dawn/DawnStreamingAnswer.vue`
- `frontend/src/components/dawn/DawnToolCall.vue`
- `frontend/src/components/dawn/DawnMemoryChips.vue`
- `frontend/src/components/dawn/DawnStarterChips.vue`
- `apps/als/lib/core/theme/app_theme.dart`
- `apps/als/lib/presentation/widgets/dawn/dawn_widgets.dart`

参考的 DawnUI 组件包括：Follow Button、Prompt Composer、Streaming Answer、AI Tool Call、AI Memory Chips、Smart Starters、Newton Dots、Bottom Sheet 等。

> 该许可证仅允许非商业用途；如需商业使用，请先联系 DawnUI 作者获得商业授权。

## Uiverse.io 组件（高收藏作品移植）

以下 Uiverse.io 作品采用 MIT License（https://opensource.org/license/mit），已本地化为纸金/奶油主题：

- Bouncing Balls Loader — mobinkakei/grumpy-turtle-41
  https://uiverse.io/mobinkakei/grumpy-turtle-41
- Material Floating Label Input — alexruix/slippery-snail-18
  https://uiverse.io/alexruix/slippery-snail-18
- Hover-expand Logout Button — vinodjangid07/thin-duck-22
  https://uiverse.io/vinodjangid07/thin-duck-22
- Hover-expand Delete Button — vinodjangid07/smart-emu-83
  https://uiverse.io/vinodjangid07/smart-emu-83
- Hover Text Fill Glow — satyamchaudharydev/quick-chicken-50
  https://uiverse.io/satyamchaudharydev/quick-chicken-50

对应实现位置：

- `frontend/src/components/uiverse/UiverseBouncingDots.vue`
- `frontend/src/components/uiverse/UiverseFloatingInput.vue`
- `frontend/src/components/uiverse/UiverseLogoutButton.vue`
- `frontend/src/components/uiverse/UiverseDeleteButton.vue`
- `frontend/src/components/uiverse/UiverseTextHover.vue`
- `apps/als/lib/presentation/widgets/uiverse/uiverse_widgets.dart`

MIT License 摘要：允许免费使用、复制、修改、合并、发布、分发、再授权及销售，但需在副本中保留版权与许可声明，软件按“原样”提供、不附带担保。

## Matt Pocock Skills（Agent 技能，本地化适配）

- Copyright (c) 2026 Matt Pocock
- Source: https://github.com/mattpocock/skills
- License: MIT License
- License text: [docs/licenses/mattpocock-skills-LICENSE.txt](docs/licenses/mattpocock-skills-LICENSE.txt)
- 本地路径（按需选取，位于 `.agents/skills/`）：
  - `diagnosing-bugs`、`tdd`、`code-review`、`codebase-design`、`research`
  - `setup-matt-pocock-skills`、`grilling`、`grill-me`、`handoff`、`writing-for-agents`
