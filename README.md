# 字数统计 (WordCounter)

一款轻量、原生的 macOS 顶部状态栏每日输入字数统计工具，基于 SwiftUI 与 AppKit 构建，常驻菜单栏、无 Dock 图标、纯本地运行。

<p align="center">
  <img src="docs/preview-light.png" alt="浅色模式预览" width="320" />
  &nbsp;&nbsp;&nbsp;&nbsp;
  <img src="docs/preview-dark.png" alt="深色模式预览" width="320" />
</p>

## 主要特性

- **状态栏常驻**：顶部菜单栏实时显示今日输入字数，点击弹出详情面板，无 Dock 图标打扰。
- **中英文混合精准统计**：
  - **中文 / 输入法（IME）**：优先通过 macOS 辅助功能读取输入法最终上屏的真实文字增量（兼容选词与部分提交）；在终端或部分不支持 AX 的应用中自动回退为拼音音节估算，支持 **全拼 / 简拼** 与 **双拼** 切换。
  - **英文 / 符号**：实时统计英文单词数、字母数与击键次数；自动忽略 `Cmd+V` 粘贴与快捷键。
- **按应用统计**：自动识别当前前台应用并读取原生应用图标，支持切换查看 **今日 / 近 7 天** 各应用输入排行与占比。
- **近 7 天趋势图**：柱状图展示近 7 天输入趋势与日均参考线，支持悬停查看每日明细，过零点自动切换新的一天。
- **双口径统计与开机自启**：支持在 **字数（中文按字 + 英文按词）** 与 **字符（中英文及标点总字符）** 之间切换，支持一键配置登录项自启与暂停/继续。
- **纯本地隐私保护**：不联网、不上传，明确跳过密码框（`AXSecureTextField`），也不记录任何输入正文内容，仅保存统计数字于 `~/Library/Application Support/WordCounter/stats.json`。

## 构建与运行

### 环境要求

- macOS 13.0 或更高版本（Apple Silicon；若为 Intel Mac，请将 `build.sh` 中的 `-target arm64-apple-macosx13.0` 调整为 `x86_64-apple-macosx13.0`）
- Xcode Command Line Tools（`xcode-select --install`）

### 一键编译安装

```bash
git clone https://github.com/nivag8899/WordCounter.git
cd WordCounter
./build.sh
open /Applications/WordCounter.app
```

> 若 `/Applications` 目录无写入权限，脚本会自动安装至 `~/Applications/WordCounter.app`。

## 首次使用权限配置

由于需要跨应用监听键盘事件与读取输入法上屏增量，首次启动后需要授予一次辅助功能权限：

1. 点击顶部状态栏上的 **`未授权`** 图标，或点击弹出面板中的 **“前往开启权限”**。
2. 在 **系统设置 → 隐私与安全性 → 辅助功能**（部分系统版本显示为 **Device Control and Data Access**）中开启 **`WordCounter.app`**。
3. **重新编译提示**：本地编译应用使用 ad-hoc 签名，macOS 会将权限绑定到旧版本的签名哈希。如果重新执行了 `./build.sh` 覆盖安装，请先在权限列表中选中 `WordCounter.app` 点击左下角 `-` 删除旧记录，再点击 `+` 重新添加 `/Applications/WordCounter.app`。

## 运行单元测试

```bash
swiftc -swift-version 5 -target arm64-apple-macosx13.0 \
  Sources/PinyinEstimator.swift \
  Sources/TextDeltaAnalyzer.swift \
  Sources/StatsStore.swift \
  Tests/run_tests.swift \
  -framework Foundation -framework AppKit \
  -o /tmp/wc_tests && /tmp/wc_tests && rm -f /tmp/wc_tests
```

## License

[MIT](LICENSE)
