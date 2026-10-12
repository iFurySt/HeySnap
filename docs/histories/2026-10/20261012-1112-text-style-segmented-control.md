## [2026-10-12 11:12] | Task: 优化框选文本样式切换

### 🤖 Execution Context

- **Agent ID**: `/root`
- **Base Model**: GPT-6
- **Runtime**: Codex desktop

### 📥 User Query

> 优化框选后 Filled / Normal 切换的 UIUX。

### 🛠 Changes Overview

**Scope:** quick markup 文本属性条。

- 两个独立矩形按钮改为统一的双段选择器，铺满属性条首行内边距，采用共用中性灰轨道。
- 选中段采用适配系统外观的底色、细描边、轻阴影和较深字重；未选中段使用次级文字及轻微 hover 反馈。
- Normal 显示普通 T，Filled 显示带底色的 T，保留现有标签和点击切换行为。
- 提取轻量 `QuickMarkupTextStyleRenderer`；渲染、点击和 hover 共用布局矩形。
- 同步架构文档，更新原有命中边界断言并增加两种选择状态的渲染预览。

### 🧠 Design Intent (Why)

通过一个完整分段按钮表达互斥样式，减少零散底色，清楚区分选中、可选和悬停状态，保持与现有属性条的尺寸及圆角一致。

### 📁 Files Modified

- `apps/macos/HeySnap/Sources/Features/Capture/QuickMarkupPropertyBarLayout.swift`
- `apps/macos/HeySnap/Sources/Features/Capture/AreaSelectionController.swift`
- `apps/macos/HeySnap/Tests/QuickMarkupPropertyBarLayoutTests.swift`
- `apps/macos/HeySnap/Tests/BasicAnnotationTests.swift`
- `docs/ARCHITECTURE.md`

### Validation

- `scripts/test-macos-quick-markup-controls.sh`、`scripts/test-macos-basic-annotations.sh` 通过。
- 查看两种选中状态及 hover 渲染预览，图标/文本居中、选中段边距一致。
- 完整应用构建与 Developer ID 签名、安装严格签名校验通过；已重启安装的应用。
- `git diff --check` 通过。
