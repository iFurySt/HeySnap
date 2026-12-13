## [2026-12-13 15:53] | 保留框选截图中的窗口边框与阴影

### 执行环境

- Codex，GPT-6，macOS / Swift 6.4.2

### 用户诉求

> 框选后，白色浮窗的边框和阴影消失，与实际桌面显示不一致。
> 将修复发布为小版本。

### 改动与原因

在白底上放置白色浮窗复现了问题。当前系统的 `SCScreenshotConfiguration` 默认忽略阴影，连同系统绘制的细边框一起去掉了。当前屏幕、手动框选和快速标注定格底图共用的区域采集配置现在显式保留这些像素。选区大小、鼠标隐藏策略和独立窗口截图的背景选项保持不变。

本次补丁版本为 v0.2.4，构建号 14。同步更新应用版本、功能发布记录和 GitHub Release 说明。正式 DMG 和签名更新源由标签推送触发的发布工作流生成。

### 验证

- 新增按需运行的真实桌面测试 `regionWindowShadow`。修改前边框和阴影采样均为纯白，修改后边框、阴影和白底的亮度依次递增。
- `scripts/test-macos-capture-snapshot.sh` 通过。另用实际采集的测试浮窗验证快速标注裁剪和 PNG 回读，尺寸、细边框与阴影均符合预期。
- 启用真实桌面测试后，HeySnapCore 的 38 项测试全部通过。安装版已通过签名与 Info.plist 校验，重启后框选快捷键注册成功。

### 关键文件

- `packages/HeySnapCore/Sources/HeySnapCore/Capture/ScreenshotService.swift`
- `packages/HeySnapCore/Tests/HeySnapCoreTests/ScreenshotServiceTests.swift`
- `docs/ARCHITECTURE.md`、`docs/FRONTEND.md`、`docs/RELIABILITY.md`
- `apps/macos/HeySnap/Resources/Info.plist`、`docs/releases/feature-release-notes.md`、`docs/releases/v0.2.4.md`
