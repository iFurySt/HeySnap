## [2026-12-23 20:48] | 关闭最后一张贴图时保留前台应用

### 执行环境

- Codex，GPT-6，macOS / Swift

### 用户诉求

> 关闭最后一张 Pin 贴图时不要带出 HeySnap 界面。提交、推送并发布小版本。

### 改动与原因

原贴图允许成为主窗口，点击时可能激活 HeySnap。将控制器移到 Capture，改用非激活 NSPanel，允许接收键盘事件但不成为主窗口，失焦时保持可见。只从 windowWillClose 移除控制器，避免重复回调。应用版本更新到 v0.2.5，构建号 15。

### 验证

- AppKit 测试保留一个后台普通窗口，依次点击关闭两张贴图，再分别用 Esc 和 ⌘W 关闭单张贴图，检查后台窗口未获得键盘焦点、应用未激活且每张贴图只回调一次。
- HeySnapCore 6 个套件共 38 项测试通过。
- 本地应用签名和 DMG 校验通过。开发机缺少 Sparkle 私钥，正式更新源由标签发布流程签名。

### 关键文件

- `apps/macos/HeySnap/Sources/App/AppMain.swift`
- `apps/macos/HeySnap/Sources/Features/Capture/PinnedScreenshotWindowController.swift`
- `apps/macos/HeySnap/Tests/PinTests.swift`、`scripts/test-macos-pin.sh`
- `apps/macos/HeySnap/Resources/Info.plist`、`docs/ARCHITECTURE.md`、`docs/FRONTEND.md`、`docs/releases/v0.2.5.md`、`docs/releases/feature-release-notes.md`
