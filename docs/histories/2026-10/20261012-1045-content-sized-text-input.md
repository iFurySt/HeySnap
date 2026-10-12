## [2026-10-12 10:45] | Task: 文本框按内容扩展并保持左对齐

### 🤖 Execution Context

- **Agent ID**: `/root`
- **Base Model**: GPT-6
- **Runtime**: Codex desktop

### 📥 User Query

> 文本默认 Filled，支持切换 Normal；输入时向右自适应宽度，即使超出页面。仅回车换行，框的宽高跟随文本；结束编辑后不要变成居中对齐。

### 🛠 Changes Overview

**Scope:** macOS Editor、quick markup 共享文本输入与绘制。

- 共用左对齐段落样式，编辑和导出保持一致；空文本光标也位于左侧内边距。
- 宽度按最长显式文本行计算，去掉 96 点最小宽度及图片边界限制；回车后立即计入末尾空行，删除后收缩。
- 固定视觉左上角；Editor 使用顶左坐标，quick markup 使用底左坐标，后者增长高度时保持顶边不动。
- 文本容器宽高不追踪视图，禁用 NSTextView 自动改变视图尺寸，由共享几何控制，保留中文输入、Esc 和 Command+Enter。
- 两处默认 Filled；旧 Editor 偏好一次性迁移为 Filled/白色文字，之后继续持久化用户选择的 Normal/Filled，保留其他偏好。
- 同步架构和质量文档，扩展基本标注回归。

### 🧠 Design Intent (Why)

文本框是内容的背景，不承担自动排版宽度。将换行交给用户，并统一测量、输入和静态绘制，避免编辑结束时位置和对齐跳变。超出图片的内容允许继续输入，导出依旧使用图片范围。

### 📁 Files Modified

- `apps/macos/HeySnap/Sources/Features/Annotations/AnnotationTextRenderer.swift`
- `apps/macos/HeySnap/Sources/Features/Annotations/AnnotationInlineTextView.swift`
- `apps/macos/HeySnap/Sources/Features/Capture/AreaSelectionController.swift`
- `apps/macos/HeySnap/Sources/Features/Editor/ScreenshotEditorWindowController.swift`
- `apps/macos/HeySnap/Tests/BasicAnnotationTests.swift`
- `docs/ARCHITECTURE.md`
- `docs/QUALITY_SCORE.md`

### Validation

- `scripts/test-macos-basic-annotations.sh` 通过：实际 TextKit 长行无自动换行、Return 插入换行、末尾空行高度、最长行宽度、删除收缩、越界及两种坐标下左上角稳定；原形状/直线/文字样式/Retina 回归通过。
- 检查生成的 1x 渲染预览，Normal/Filled、多行均左对齐。
- 完整应用构建与 Developer ID 签名通过，安装并重启应用，安装包严格签名校验通过。
- `git diff --check` 通过。中文输入法及完整鼠标交互仍需用户实际体验。

### 后续细节：编辑状态鼠标指针

- 用户补充要求双击编辑后使用 I 形光标，点击旁边退出后，悬停文字恢复四方向移动指针。
- 共享输入控件全部使用 I 形 cursor rect；保留边缘事件转交画布的移动功能。
- quick markup 的光标命中先识别正在编辑的文字，避免父画布 mouseMoved/鼠标松开覆盖 I 形指针。
- Editor 根据编辑状态注册文字光标区域，进入/退出时失效刷新 cursor rect，未选中文字也显示移动指针。
- 新增真实 quick markup 会话的输入、点击外部退出、双击重新进入三阶段光标回归，与既有 OCR 回归一起执行。

- 验证结果：基本标注回归、quick markup 三阶段光标切换及原 OCR 回归均通过；完整应用构建、Developer ID 签名与安装校验通过，已重新启动安装的应用。

### 后续细节：单击直接定位输入光标

- 用户希望新增文本的点击处就是光标所在位置，并上下垂直居中，而非框的左上角。
- 共享文本几何用左内边距和首行光标半高反算初始文本框；Editor 与 quick markup 适配各自坐标方向并按 Retina 比例缩放。
- 只改变单击创建文本的位置；拖拽创建的定位、后续内容自适应与固定左上角行为保持一致。
- 基本标注回归增加两种坐标、1x/2x 的点击与光标中心重合检查，以及输入后的锚点稳定检查。

- 验证结果：基本标注回归通过；完整应用构建、Developer ID 签名和安装校验通过，已安装并重启应用。

### v0.2.1 发布准备

- 用户确认文本体验后要求增加小版本并提交推送；版本从 0.2.0 升至 0.2.1，本地 bundle build 从 6 升至 7，CI 继续使用 workflow run number。
- 新增 `docs/releases/v0.2.1.md`，同步功能发布记录，汇总文本输入、定位、指针和分段样式切换。
- `swift test --package-path packages/HeySnapCore -c release`：37 项测试通过。未优化 debug 模式的长时间拼接测试改用与产品相同的 release 优化执行。
- 最新 quick markup 光标/OCR 回归通过，基本标注和属性条回归此前已通过且用户已确认实际体验。
- 本地 0.2.1 Developer ID DMG 构建、checksum、bundle 版本和严格签名校验通过；本地无 Sparkle 私钥，更新源签名交由已配置 CI secrets 的发布流水线执行。
