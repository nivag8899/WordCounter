# 字数统计 (WordCounter)

一款克制、原生的 macOS 状态栏每日输入字数统计工具，贴合 macOS Liquid Glass 视觉语言，内置打字「合成大奶蛙」进化池——常驻菜单栏、无 Dock 图标、纯本地运行。

<p align="center">
  <img src="docs/preview-light.png" alt="浅色 Liquid Glass 主面板" width="290" />
  &nbsp;&nbsp;
  <img src="docs/preview-dark.png" alt="深色 Liquid Glass 主面板" width="290" />
</p>

<p align="center">
  <img src="docs/preview-heatmap.png" alt="5 周输入热力图" width="290" />
  &nbsp;&nbsp;
  <img src="docs/preview-share-card.png" alt="每日奶蛙战报卡片" width="290" />
</p>

<p align="center">
  <img src="docs/preview-frogs.png" alt="奶家人全 6 级 3D 进化图鉴" width="596" />
</p>

## 核心亮点

- **Less is More × 原生 Liquid Glass**：去掉冗余标题栏、暂停按钮与“每日目标”伪需求；在 macOS 26+ 原生接入 `GlassEffectContainer` 与 `.glassEffect` 光学折射质感（macOS 13–15 自动回退 `.ultraThinMaterial`）。
- **打字「合成大奶蛙 · 奶家人」3D 进化池**：每敲满 50 字召唤 1 只高清 3D 小奶蛙，相同奶家人自动两两合并进化（小奶蛙 → 奶粉 → 奶鸡 → 大奶蛙 → 奶天使 → 奶神），点击可 Q 弹互动，永久保存图鉴收集。
- **状态栏极简展示**：顶部菜单栏支持 **奶蛙剪影 / 经典图标 / 极简数字** 三种风格，右键快捷菜单支持复制战报与导出 CSV。
- **三合一洞察面板**：
  - **应用**：自动识别当前前台应用与原生图标，支持 **今日 / 近 7 天** 排行与占比进度条。
  - **趋势**：支持 **近 7 天柱状图（含日均虚线）** 与 **5 周 GitHub 风格输入热力图** 自由切换。
  - **时段**：**24 小时输入节律波形图**，自动标出全天巅峰时段。
- **一键复制 4x 超高清每日战报**：点击分享图标直接生成 4x 超高清（1520px 宽，8-bit sRGB）暗色海报写入剪贴板，随手粘贴清晰锐利。
- **中英文混合精准统计 & 数据导出**：中文输入法优先通过辅助功能读取真实上屏增量（不支持 AX 的终端自动回退全拼/简拼/双拼估算）；支持导出 UTF-8 CSV 历史数据；自动跳过密码框，纯本地零联网。

## 安装与运行

### 直接下载

前往 [GitHub Releases](https://github.com/nivag8899/WordCounter/releases) 下载已发布的 Universal 通用安装包（支持 Apple Silicon 与 Intel Mac，需 macOS 13.0+）：

1. 下载 `.dmg`（或 `.zip`）安装包，将 `WordCounter.app` 拖入 `Applications` 文件夹。
2. **首次打开提示处理**：由于本项目为开源自签名应用（未经过 Apple Developer 公证），首次从浏览器下载打开时如果提示“无法验证开发者”或“已损坏”，请在终端执行一次以下命令清除隔离属性后重新打开：

```bash
xattr -cr /Applications/WordCounter.app
open /Applications/WordCounter.app
```

### 从源码编译最新开发版

#### 环境要求

- macOS 13.0 或更高版本
- Xcode Command Line Tools（`xcode-select --install`）

#### 一键编译安装

```bash
git clone https://github.com/nivag8899/WordCounter.git
cd WordCounter
./build.sh
open /Applications/WordCounter.app
```

> 若 `/Applications` 目录无写入权限，脚本会自动安装至 `~/Applications/WordCounter.app`。
> 如需打包 Universal 通用版本（`.dmg` + `.zip` + `SHA256SUMS.txt`），可运行 `./Scripts/package_release.sh`。

## 首次使用权限配置

由于需要跨应用监听键盘事件与读取输入法上屏增量，首次启动后需要授予一次辅助功能权限：

1. 点击顶部状态栏上的 **`未授权`** 图标，或点击弹出面板中的 **“前往开启”**。
2. 在 **系统设置 → 隐私与安全性 → 辅助功能**（部分系统版本显示为 **Device Control and Data Access**）中开启 **`WordCounter.app`**。
3. **版本升级 / 重新编译提示**：本地编译应用使用 ad-hoc 签名，macOS 会将权限绑定到旧版本的签名哈希。如果覆盖安装了新版，请先在权限列表中选中 `WordCounter.app` 点击左下角 `-` 删除旧记录，再点击 `+` 重新添加 `/Applications/WordCounter.app`。

## 运行单元测试

```bash
swiftc -swift-version 5 -target arm64-apple-macosx13.0 \
  Sources/LiquidGlass.swift \
  Sources/FrogSystem.swift \
  Sources/PinyinEstimator.swift \
  Sources/TextDeltaAnalyzer.swift \
  Sources/StatsStore.swift \
  Tests/run_tests.swift \
  -framework Foundation -framework AppKit -framework SwiftUI \
  -o /tmp/wc_tests && /tmp/wc_tests && rm -f /tmp/wc_tests
```

## License

[MIT](LICENSE)
