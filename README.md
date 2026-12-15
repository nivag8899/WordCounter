# 字数统计 (WordCounter)

一款精致、原生的 macOS 状态栏每日输入字数统计仪表盘，基于 SwiftUI 与 AppKit 打造——常驻菜单栏、无 Dock 图标、极低占用、纯本地运行。

<p align="center">
  <img src="docs/preview-light.png" alt="浅色主面板" width="290" />
  &nbsp;&nbsp;
  <img src="docs/preview-dark.png" alt="深色主面板（目标达成）" width="290" />
</p>

<p align="center">
  <img src="docs/preview-heatmap.png" alt="5 周输入热力图" width="290" />
  &nbsp;&nbsp;
  <img src="docs/preview-share-card.png" alt="一键生成每日码字战报" width="290" />
</p>

## 核心亮点

- **状态栏动态进度环**：菜单栏图标支持实时绘制圆形目标进度环（或切换经典图标 / 极简数字），右键弹出快捷菜单，一眼感知今日进度。
- **每日目标与连续打卡**：Apple Fitness 风格流光目标环、连续输入天数（Streak）与实时打字速度（字/分），达成目标自动切换翡翠流光态。
- **统一三合一洞察卡片（紧凑不臃肿）**：
  - **应用**：自动识别当前前台应用与原生图标，支持 **今日 / 近 7 天** 排行与占比进度条。
  - **趋势**：支持 **近 7 天柱状图（含日均虚线）** 与 **5 周 GitHub 风格输入热力图** 自由切换。
  - **时段**：**24 小时输入节律波形图**，自动标出你的全天巅峰心流时段。
- **一键复制每日码字战报**：点击顶部分享图标，自动将 2x Retina 精排海报卡片写入剪贴板，直接粘贴分享至微信、飞书、X 或笔记。
- **4 套精选主题配色与独立设置页**：内置极光紫蓝、翡翠青绿、落日珊瑚、石墨极简 4 套深浅色自适应主题，设置项收纳至二级面板，主界面清爽克制。
- **中英文混合精准统计 & 数据导出**：中文输入法优先通过辅助功能读取真实上屏增量（不支持 AX 的终端自动回退全拼/简拼/双拼估算）；支持导出 UTF-8 CSV 历史数据；明确跳过密码框，纯本地零联网。

## 安装与运行

### 直接下载（推荐）

前往 [GitHub Releases](https://github.com/nivag8899/WordCounter/releases/latest) 下载 Universal 通用安装包（原生支持 Apple Silicon 与 Intel Mac，需 macOS 13.0+）：

1. 下载 `WordCounter-1.1.0-macOS-universal.dmg`（或 `.zip`）。
2. 双击打开 DMG，将 `WordCounter.app` 拖入 `Applications` 文件夹并启动。
3. **首次打开提示处理**：由于本项目为开源自签名应用（未经过 Apple Developer 公证），首次从浏览器下载打开时如果提示“无法验证开发者”或“已损坏”，请在终端执行一次以下命令清除隔离属性后重新打开：

```bash
xattr -cr /Applications/WordCounter.app
open /Applications/WordCounter.app
```

### 从源码编译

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

1. 点击顶部状态栏上的 **`未授权`** 图标，或点击弹出面板中的 **“前往开启权限”**。
2. 在 **系统设置 → 隐私与安全性 → 辅助功能**（部分系统版本显示为 **Device Control and Data Access**）中开启 **`WordCounter.app`**。
3. **版本升级 / 重新编译提示**：本地编译应用使用 ad-hoc 签名，macOS 会将权限绑定到旧版本的签名哈希。如果覆盖安装了新版，请先在权限列表中选中 `WordCounter.app` 点击左下角 `-` 删除旧记录，再点击 `+` 重新添加 `/Applications/WordCounter.app`。

## 运行单元测试

```bash
swiftc -swift-version 5 -target arm64-apple-macosx13.0 \
  Sources/Theme.swift \
  Sources/PinyinEstimator.swift \
  Sources/TextDeltaAnalyzer.swift \
  Sources/StatsStore.swift \
  Tests/run_tests.swift \
  -framework Foundation -framework AppKit -framework SwiftUI \
  -o /tmp/wc_tests && /tmp/wc_tests && rm -f /tmp/wc_tests
```

## License

[MIT](LICENSE)
