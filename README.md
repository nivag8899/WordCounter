![WordCounter，Mac 菜单栏上的今日输入统计与奶家人图鉴](docs/cover.png)

**WordCounter** 在 Mac 菜单栏显示今天写了多少字。中文按字，英文按词。点开数字，看看近一周的起伏、用得最多的应用，以及一天里写得最顺的时段。

[安装](#安装) · [深色模式](docs/preview-dark.png) · [奶家人图鉴](docs/preview-frogs.png) · [今日战报](docs/preview-share-card.png)

## 今天遇见，慢慢集齐

每天写到 **250 字**，小奶蛙就来了。两只相同的自动合成，奶豆、奶蛋、奶鼠、奶猫和奶鱼会中途来访。点一下主角，可以切换今天在场的成员。

**图鉴看累计字数。** 第 500 字点亮小奶蛙，写满 8 万字集齐 11 位。每天约 2,700 字，一个月左右就能集齐。点开图鉴，选中任意一位就能看到还差多少字。

- 午夜重置当天的合成进度。图鉴跨月保留，升级时按已有历史重新计算，旧版解锁记录另存。
- 切到「字符」后，今日统计和合成改按字符计算。图鉴始终按中文字数加英文词数累计。

## 安装

支持 macOS 13 及以上。macOS 26 起使用原生 Liquid Glass，早期系统使用半透明材质。

[下载 DMG](https://github.com/nivag8899/WordCounter/releases/download/v1.1.1/WordCounter-1.1.1-macOS-universal.dmg) · [下载 ZIP](https://github.com/nivag8899/WordCounter/releases/download/v1.1.1/WordCounter-1.1.1-macOS-universal.zip) · [版本说明与校验值](https://github.com/nivag8899/WordCounter/releases/tag/v1.1.1)

两个安装包均支持 Apple Silicon 和 Intel。退出旧版后，将 `WordCounter.app` 拖入「应用程序」并打开。安装包采用临时签名，未经 Apple 公证。

<details>
<summary>从源码安装（需 macOS 26 SDK）</summary>

```bash
git clone https://github.com/nivag8899/WordCounter.git
cd WordCounter
./build.sh
open /Applications/WordCounter.app || open ~/Applications/WordCounter.app
```

</details>

首次启动，点菜单栏的「未授权」，在「系统设置 → 隐私与安全性 → 辅助功能」中开启 WordCounter。若更新后仍显示「未授权」，请移除旧条目并重新添加安装好的应用。左键看统计，右键可复制战报或导出 CSV。

## 数据留在 Mac 上

应用在本机处理键盘事件和输入法上屏变化，无法读取上屏增量时会用拼音估算。统计文件保留日期、时段、应用名称、计数和设置，不保存输入原文。战报和 CSV 包含应用名称，分享前记得看一眼。

`~/Library/Application Support/WordCounter/stats.json`

<details>
<summary>编译、测试与打包</summary>

```bash
./build.sh --build-only       # 只生成 build/WordCounter.app，不替换已安装版本
./Scripts/test.sh             # 统计、图鉴、旧版迁移与原图校验
./Scripts/previews.sh         # 用模拟数据生成 build/previews/
./Scripts/package_release.sh  # Apple Silicon + Intel 通用安装包
```

默认运行 `./build.sh` 会停止并替换已有的 WordCounter，优先安装到 `/Applications`，没有写入权限时安装到 `~/Applications`。本地构建使用临时签名，更新后可能需要重新授予辅助功能权限。

</details>

[代码采用 MIT 许可](LICENSE) · [11 张角色原图来自奶蛙官网的「奶氏家族」](https://milkyfrog.com/#family)，图片权利归各自权利人所有。
