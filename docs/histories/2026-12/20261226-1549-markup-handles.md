## [2026-12-26 15:49] | 画完即可调整锚点，文字样式改用实样

### 执行环境

Codex，GPT-6，macOS / Swift、AppKit。

### 用户诉求

> 优化 Normal 和 Filled 的表达。新图形松手后立即显示可拖动锚点。直线拖动两端要保持笔直，只通过中间锚点拉弯。

### 改动与原因

- 快速标注完成时选中新图形。优先响应可见锚点，再处理图形移动和空白处绘制。独立编辑器高亮、马赛克增加八点缩放。快速标注调整强度和高亮样式会更新选中对象。
- 两个画布共用直线与箭头的端点规则。按拖动开始时的几何判断，直线重算中点，已有曲线保留控制点。短线重叠命中区取最近锚点。
- 用纯文字与带底色的 Aa 样例直接展示效果。快速标注文字属性栏压成单行，编辑器复用同一对模板并提供悬停说明。

### 关键文件

- `Features/Annotations/AnnotationArrowGeometry.swift`、`Features/Design/TextStylePreview.swift`
- `Features/Capture/AreaSelectionController.swift`、`Features/Capture/QuickMarkupPropertyBarLayout.swift`
- `Features/Editor/EditorAnnotation.swift`、`Features/Editor/ScreenshotEditorWindowController.swift`
- `Tests/QuickMarkupDeletionTests.swift`、`Tests/BasicAnnotationTests.swift`、`Tests/QuickMarkupPropertyBarLayoutTests.swift`
- 以上路径位于 macOS 应用的 Sources 或 Tests 下。验证结果见[执行计划](../../exec-plans/completed/20261226-markup-handles.md)。
