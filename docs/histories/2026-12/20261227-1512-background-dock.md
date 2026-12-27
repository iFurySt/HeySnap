## [2026-12-27 15:12] | 关窗后隐藏 Dock 图标并发布 v0.2.7

### 执行环境

Codex，GPT-6，macOS / SwiftUI、AppKit、GitHub Actions。

### 用户诉求

> 关闭窗口后不占用 Dock 位置，保留后台运行。提交、推送并发布小版本。

### 改动与原因

- 只根据设置和编辑器窗口切换应用激活策略。关闭最后一个窗口时切换到后台，保留快捷键和贴图。最小化时仍可从 Dock 返回。
- 后台重新打开与 Settings 命令共用 SwiftUI 窗口标识。设置窗口标题会随侧栏变化，移除了依赖固定标题的聚焦重试。
- 增加独立测试应用，使用单独的 bundle identifier 和测试快捷键，避免占用已安装应用的单实例锁和常用热键。
- 同步版本 0.2.7、构建号 17、窗口约定和发布说明。

### 关键文件

- `apps/macos/HeySnap/Sources/App/AppMain.swift`、`apps/macos/HeySnap/Resources/Info.plist`
- `apps/macos/HeySnap/Tests/DockTests.swift`、`scripts/test-macos-dock.sh`
- `docs/ARCHITECTURE.md`、`docs/FRONTEND.md`、`docs/releases/feature-release-notes.md`、`docs/releases/v0.2.7.md`

### 发布前验证

- 启用实时截图的 Release 模式下，HeySnapCore 的 6 个套件共 40 项测试通过。
- 贴图关闭回归通过。Dock 回归验证了最小化、关窗后保留快捷键注册和贴图、多个编辑器以及系统重新打开时复用进程。调整焦点请求时机后，三轮完整通过，另一次窗口和图标均恢复，但键盘焦点断言未通过。测试只允许显式传入 `--interactive` 在空闲桌面运行。
- 本地初版 DMG 和应用签名验证通过。最后调整焦点后，正式构建、公证和 Sparkle 签名交由标签发布工作流完成。
