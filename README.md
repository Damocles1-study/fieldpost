# 寄景 · Fieldpost

**[打开二十四景](https://damocles1-study.github.io/fieldpost/)** · [离线网页](https://github.com/Damocles1-study/fieldpost/releases/download/v1.0.1-preview.1/Fieldpost-Web.zip) · [Mac 预览版](https://github.com/Damocles1-study/fieldpost/releases/download/v1.0.1-preview.1/Fieldpost-Mac-arm64.zip) · [Android 预览版](https://github.com/Damocles1-study/fieldpost/releases/download/v1.0.1-preview.1/Fieldpost-Android-preview.apk) · [版本与校验](https://github.com/Damocles1-study/fieldpost/releases/tag/v1.0.1-preview.1)

看一幅画，挑一小块喜欢的地方做成邮票，写几句想说的话。寄景把 48 件开放馆藏配成 24 组，既可以看画，也可以把画笺存成 PNG 或打印成纸卡。

[![寄景漫游，麦田与柏树和画面右上方的取景邮票](docs/screenshots/wheat.jpg)](https://damocles1-study.github.io/fieldpost/)

在「风过麦田」里，邮票上的柏梢来自右边这幅画。翻一页，看看莫奈和尾形光琳笔下的两座桥。

## 一座桥通向哪里

先把两幅画并排放。莫奈的桥栏连成一道弧，光琳的木桥在画外转了弯。两边可以一起放大，也可以解开联动，分别移到想看的位置。

[![Mac 原生双画对照窗口，日本桥与八桥图屏风](docs/screenshots/compare-mac.png)](https://damocles1-study.github.io/fieldpost/#compare-3)

这是 Mac 原生应用在测试模式下呈现的对看窗口。点图能打开网页里的同一对画。

[![浏览器切换到叠看，拖动分界线比较两幅画的构图](docs/screenshots/bridge.jpg)](https://damocles1-study.github.io/fieldpost/#compare-3)

在[网页对看](https://damocles1-study.github.io/fieldpost/#compare-3)里点「叠看」，拖动中间的分界，看看桥面和水面在画里各占了多少。

## 给一张画笺挑邮票

[![选中小麦局部，调整取景框，右侧同步更新邮票](docs/screenshots/stamp.jpg)](https://damocles1-study.github.io/fieldpost/#cut-1)

[从麦田里裁一枚邮票](https://damocles1-study.github.io/fieldpost/#cut-1)。选一个局部，用方向键微调方框，也可以单独下载那枚邮票。它只是一张图片，没有邮资效力。

[![编辑一张以归棹册为底的示例竖笺，右侧可选竖排字与纸色](docs/screenshots/ink.jpg)](https://damocles1-study.github.io/fieldpost/#write-5)

[在《归棹册》下试写](https://damocles1-study.github.io/fieldpost/#write-5)，选「竖笺」和「竖排」。想打印可以选原大 PDF，或在 A4 纸上带裁切线输出。双面笺的 PNG 将正反面接在一起，原大 PDF 分成两页。

以上四张网页图来自实际浏览器操作，文字为示例。更多作品在[画集](https://damocles1-study.github.io/fieldpost/#gallery)，支持中英文切换、搜索和收藏。

## 选一个版本

| 版本 | 使用与边界 |
| --- | --- |
| [在线试用](https://damocles1-study.github.io/fieldpost/) | 按需载入画作。信匣只在本页暂存，刷新清空。请用示例文字，可导出备份，导入功能留在离线版。 |
| [离线单页](https://github.com/Damocles1-study/fieldpost/releases/download/v1.0.1-preview.1/Fieldpost-Web.zip) | 解压后用近期版本的桌面浏览器打开 `寄景.html`，无需服务器。画作、字体都在文件里。浏览器的本地文件存储规则各有不同，移动文件前先导出。 |
| [Mac](https://github.com/Damocles1-study/fieldpost/releases/download/v1.0.1-preview.1/Fieldpost-Mac-arm64.zip) | Apple 芯片、macOS 15 及以上。原生 SwiftUI 与 AppKit 窗口，独立预览存储。解压后打开应用。仅本机临时签名，未经 Apple 公证。系统阻止时请使用网页版。 |
| [Android](https://github.com/Damocles1-study/fieldpost/releases/download/v1.0.1-preview.1/Fieldpost-Android-preview.apk) | Android 8.0 起，需近期 WebView。独立包名，临时测试签名。文件传递与系统安装仍待真机验证。[构建与限制](Android/README.md) |

寄景不会替你发信。离线版的「设置 → 备份信匣」可生成含信件原文的 JSON。请自行保管，换浏览器、移动应用或清理数据前，先在另一个离线实例里核对备份。预览版不承诺可覆盖旧版或后续原地升级。

## 从源码运行

```sh
git clone https://github.com/Damocles1-study/fieldpost.git
cd fieldpost
python3 -B Tools/recover.py --verify
python3 -B Tools/site.py --check
python3 -m http.server 8000 --bind 127.0.0.1
```

在浏览器打开 `http://127.0.0.1:8000/`。仓库已附静态入口和所需的 97 个画作资源及目录文件。若修改 `Web/` 或 `Assets/`，运行 `python3 -B Tools/site.py` 更新在线版，或 `python3 -B Tools/page.py` 生成 `Build/寄景.html`。两条命令只用 Python 标准库，建议使用 Python 3.12。

在具备 Swift 6 与 macOS 15 SDK 的 Mac 上，用 `python3 -B Tools/build.py` 构建本地应用。下面的测试使用独立浏览器及生成的画笺。保持上方本地服务运行，在项目目录另开终端执行。

```sh
python3 -m venv .venv
.venv/bin/python -m pip install -r requirements-test.txt
.venv/bin/python -B Tests/hosted.py
.venv/bin/python -B Tools/check.py web --touch
```

测试使用本机 Chrome。在 Mac 上把最后一条换成 `.venv/bin/python -B Tools/check.py both --every --touch` 可加跑原生排版、两端信匣交换及窄屏检查。两个时区各交换 50 张测试卡，逐卡对照三处取景矩形。触控测试采用浏览器模拟。

## 取景和排版

画笺上的小邮票、原图方框和导出的图票共用原画坐标，所以换一台设备打开备份后还能找到同一块麦田。[取景](Web/cut.js)、[断行](Web/typeset.js)和[导出](Web/press.js)可以分别阅读。Mac 版的原生实现位于 [Swift](Swift/)，Android 的本机文件交接位于 [Android/src](Android/src/)。

[查阅 48 件作品、馆藏来源与字体许可](docs/credits.md) · [下载源码 ZIP](https://codeload.github.com/Damocles1-study/fieldpost/zip/refs/heads/main)
