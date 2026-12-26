## [2026-12-26 16:02] | 框选截图识别 Finder 快速查看窗口

### 执行环境

Codex，GPT-6，macOS / Swift、AppKit、ScreenCaptureKit。

### 用户诉求

> Finder 中按空格预览图片或文件后，截图悬停应自动框选预览窗口。

### 改动与原因

- 实测 Finder 在前台时将快速查看窗口放在浮动层。原来的普通层过滤跳过该窗口，导致悬停和单击命中背后的文件夹。
- 在共享窗口枚举中保留 Finder 的可见浮动层窗口。沿用系统前后顺序、透明度、最小尺寸和排除列表检查。通过进程的 bundle identifier 识别 Finder，不读取文件名来判断类型，也不需要辅助功能权限。
- 快速标注的冻结快照和实时截图共用这条规则。其他应用的浮动面板仍然不参与命中。

### 关键文件

- `packages/HeySnapCore/Sources/HeySnapCore/Capture/WindowEnumerator.swift`
- `packages/HeySnapCore/Tests/HeySnapCoreTests/WindowEnumeratorTests.swift`
- `docs/ARCHITECTURE.md`

### 验证

- 回归测试覆盖无标题浮窗与背后窗口的命中顺序、浮窗之外的位置、其他应用面板、系统层级、透明动画窗口和排除名单。
- 在 Finder 中分别用空格预览 PNG 和 TXT。通过实际截图会话检查标题栏、中心和右下区域的悬停，确认单击实时窗口捕获与快速标注冻结裁切的范围一致。
- 核心包 Debug 测试通过。Release 开启 HEYSNAP_TEST_LIVE_CAPTURE 后 40 项全部通过。本地构建、签名验证、安装和重启完成。
