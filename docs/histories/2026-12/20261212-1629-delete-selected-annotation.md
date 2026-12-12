## [2026-12-12 16:29] | 修复选中截图标注后无法删除的问题

### 执行环境

- Codex，GPT-6，macOS / Swift 6.4.2

### 用户诉求

> 截图后画了箭头等图形，选中后按删除键无法删除。
> 将修复提交、推送并发布补丁版本。

### 改动与原因

快速标注窗口原先没有处理删除键，独立编辑器只识别普通 Delete。两处现在都支持 Delete 和向前删除（Fn+Delete）。快速标注复用会话快照，删除前记录状态，只移除当前选中的对象并清除选择，撤销时同时恢复对象和选择。无选中项时不新增撤销记录，编辑文字期间由输入控件处理删除。

本次补丁版本为 v0.2.2。同步更新应用版本、功能发布记录和 GitHub Release 说明，正式安装包及 Sparkle 更新源由标签推送触发的发布工作流生成。

### 验证

- `scripts/test-macos-quick-markup-controls.sh` 新增 AppKit 回归测试。先画箭头和矩形，重新选中箭头后发送 Delete，修改前在保留矩形的断言处复现问题。另覆盖无选中项、撤销/重做、向前删除和文字输入。
- `scripts/test-macos-basic-annotations.sh` 和 `scripts/test-macos-arrow-rendering.sh` 验证原有标注交互与渲染。
- 本地临时 AppKit 测试验证独立编辑器中两种删除键和撤销。

### 关键文件

- `apps/macos/HeySnap/Sources/Features/Capture/AreaSelectionController.swift`
- `apps/macos/HeySnap/Sources/Features/Editor/ScreenshotEditorWindowController.swift`
- `apps/macos/HeySnap/Tests/QuickMarkupDeletionTests.swift`
- `scripts/test-macos-quick-markup-controls.sh`
- `docs/FRONTEND.md`、`docs/ARCHITECTURE.md`
- `apps/macos/HeySnap/Resources/Info.plist`
- `docs/releases/feature-release-notes.md`、`docs/releases/v0.2.2.md`
