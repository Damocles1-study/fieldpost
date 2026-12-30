# 寄景的 Android 预览版

[下载 APK](https://github.com/Damocles1-study/fieldpost/releases/download/v1.0.1-preview.1/Fieldpost-Android-preview.apk) · [版本与校验](https://github.com/Damocles1-study/fieldpost/releases/tag/v1.0.1-preview.1) · [网页版](https://damocles1-study.github.io/fieldpost/)

这是 Android WebView 应用，原生部分使用 Java，网页、画作、目录和字形均从应用内部读取。`Desk.java` 限定本地资源，`Letters.java` 负责向系统文件选择器交接备份与导出文件。

支持条件为 Android 8.0 起、可用的近期 WebView 和文件选择器，目标 API 36。公开预览版使用独立包名 `studio.borrowedlight.fieldpost.preview` 和临时测试签名。请在允许测试安装的设备上核对校验值后按系统提示操作。遇到系统策略限制时可用网页版。请保留旧版和备份，此包不保证能够覆盖安装。

## 已经检查的范围

构建时复查 97 份馆藏资源的哈希、ZIP 对齐及 APK v2 与 v3 签名。用桌面 Chrome 直接读取 APK 内的网页和资源，在 1280 × 800、800 × 1280 和 390 × 844 三种触控视口里翻页、叠看、裁邮票、试写并重新打开信匣。该检查未运行 Android 框架，不能据此判断设备安装、原生文件选择、分享、横竖屏切换或后台恢复是否正常。

## 本地构建

需要 Python 3.12、JDK 17 或兼容版本，Android SDK Platform 36、Build Tools 36.0.0，并设置 `ANDROID_HOME`。从仓库根目录运行，使用自己保管的专用签名目录。首次生成要选一个尚不存在、位于仓库外的目录。

```sh
python3 -B Android/Tools/recover.py --verify
python3 -B Android/Tools/build.py --signing ../my-fieldpost-signing --init-key
```

脚本生成 `Android/Build/寄景.apk`。之后复用该目录时省去 `--init-key` 并用 `--out` 指定新的 APK 文件名。妥善保管签名文件，不要把它们加入仓库。应用资源由三端共享，详见[馆藏索引](../docs/credits.md)。
