## [2026-12-13 15:24] | 快速标注支持连续绘制图形

### 执行环境

- Codex，GPT-6，macOS / Swift 6.4.2

### 用户诉求

> 截图后画完箭头等图形就能接着画下一个，需要编辑时再主动选中。

### 改动与原因

快速标注原先在松手时自动选中新图形，下一次从空白处按下鼠标只会取消选择，导致整次拖动失效。现在仅新建文字时自动选中并进入输入状态，其他工具保留绘图状态。点击已有箭头的锚点时立即刷新选中反馈。独立编辑器行为保持不变。

本次改动与同日的另一项快速标注修复合并发布为 v0.2.3，更新应用版本、构建号及发布说明。

### 验证

- `scripts/test-macos-quick-markup-controls.sh` 在修改前复现连续拖动两次只生成一个箭头。修改后，箭头、直线、矩形、椭圆、高亮和马赛克的连续绘制及撤销、重做均通过。另验证无选择时按 Delete、选中箭头调整中点、删除及文字编辑。
- `scripts/test-macos-arrow-rendering.sh` 和 `scripts/test-macos-basic-annotations.sh` 通过。

### 关键文件

- `apps/macos/HeySnap/Sources/Features/Capture/AreaSelectionController.swift`
- `apps/macos/HeySnap/Tests/QuickMarkupDeletionTests.swift`
- `docs/FRONTEND.md`、`docs/ARCHITECTURE.md`、`docs/releases/feature-release-notes.md`
- `apps/macos/HeySnap/Resources/Info.plist`、`docs/releases/v0.2.3.md`
