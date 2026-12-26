## [2026-12-26 16:45] | 快速标注保留越界窗口的可见选区

### 执行环境

Codex，GPT-6，macOS / Swift、AppKit、ScreenCaptureKit。

### 用户诉求

> 窗口部分伸出屏幕时，截图悬停范围正确，单击后却会回到屏幕内并框入旁边的内容。

### 改动与原因

- 原先仅在绘制时裁剪高亮，单击仍传入完整窗口，移动约束会将选区平移回屏幕。快速标注现在让悬停和单击共用窗口与指针所在屏幕的交集，保留可见位置和尺寸。
- 后续移动仍保持选区大小。手动框选、独立窗口 ID 捕获和窗口背景设置维持原有行为。

### 关键文件

- `apps/macos/HeySnap/Sources/Features/Capture/AreaSelectionController.swift`
- `apps/macos/HeySnap/Sources/Features/Capture/CaptureSnapshotGeometry.swift`
- `apps/macos/HeySnap/Tests/CaptureSnapshotTests.swift`
- `docs/ARCHITECTURE.md`、`docs/FRONTEND.md`

### 验证

- 实测 640 × 440 pt 窗口从右下角越界，可见 330 × 260 pt。修复前单击向左偏移 310 pt，修复后悬停、单击及裁图坐标一致，2× 底图导出 660 × 520 像素。另测左侧、顶部越界及完整窗口。
- 补充错位显示器、负坐标、屏幕交界、空隙以及普通窗口的几何回归测试。
- 快照、快速标注控件、快速标注 OCR、滚动截图四组脚本通过。已构建、安装、验证签名并重启。
