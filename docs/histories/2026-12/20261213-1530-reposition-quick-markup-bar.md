## [2026-12-13 15:30] | 移动和缩放截图选区时重新定位快速标注工具条

### 执行环境

- Codex，GPT-6，macOS / Swift 6.4.2

### 用户诉求

> 框选完成后再次调整选区大小或位置，工具条可能挡住选区。希望每次调整都重新计算工具条位置。

### 改动与原因

移动选区时原逻辑保留了已有工具条位置，缩放时只刷新了选区。首次框选、移动和缩放现在都按屏幕边界约束选区，再根据实际选区实时定位工具条。选区未变化时保留用户手动拖动的位置。

已展开的属性条也参与空间计算。优先让两条一起放在选区下方或上方，空间不足时优先让主工具条避开选区。属性条的绘制和鼠标命中共用同一套坐标。选区接近全屏、上下都无法容纳主工具条时，保留原有的选区内放置方式。

本次改动与同日的另一项快速标注修复合并发布为 v0.2.3，更新应用版本、构建号及发布说明。

### 验证

- `scripts/test-macos-quick-markup-controls.sh` 修改前在移动选区后、松开鼠标前复现工具条停留在原位。修改后验证手动拖动工具条、连续移动选区、展开属性条、拖动下边缘缩放时切换到上方，以及在新位置点击工具和连续绘制。
- `scripts/test-macos-scrolling-capture.sh` 与 `scripts/test-macos-capture-snapshot.sh` 通过，覆盖滚动截图工具条操作、定格底图和多屏裁切。

### 关键文件

- `apps/macos/HeySnap/Sources/Features/Capture/AreaSelectionController.swift`
- `apps/macos/HeySnap/Tests/QuickMarkupDeletionTests.swift`
- `docs/FRONTEND.md`、`docs/ARCHITECTURE.md`、`docs/releases/feature-release-notes.md`
- `apps/macos/HeySnap/Resources/Info.plist`、`docs/releases/v0.2.3.md`
