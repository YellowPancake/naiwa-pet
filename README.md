# naiwa-pet · 奶蛙桌宠

从奶蛙博士手里领一颗蛋，在 Mac 桌面上养大它。右键点奶蛙可以喂小鱼、陪玩、聊天、去探险，或翻开它的旅行手帐。

![奶蛙博士和选蛋研究桌](界面实测/奶蛙博士-选择奶蛋.png)

## 下载与运行

在 [GitHub Releases](https://github.com/YellowPancake/naiwa-pet/releases/latest) 下载 Apple Silicon 版 ZIP，解压后打开「奶蛙桌宠.app」。这个版本面向搭载 M 系列芯片的 Mac，最低部署目标为 macOS 14。应用采用本地签名，未经 Apple 公证，也可选择从源码构建。

首次启动时点击博士的对白逐幕推进。把鼠标移到三颗蛋上，它们会用颜文字回应，再点击选择温和、毒舌或沙雕性格。

## 养蛙与旅行

- **成长**　奶蛋 → 奶蝌蚪 → 后腿奶蝌蚪 → 长尾小奶蛙 → 成年奶蛙。
- **探险**　孵化后，饱食达到 80 就能出发。奶蛙会带回明信片，还有机会获得分支碎片。
- **手帐**　查看分支、收集碎片、切换已解锁形象。明信片可按时间排序、按地点整理，点开即可放大。
- **聊天**　在设置中填写兼容的 AI 服务地址、模型和自己的 API Key。密钥保存在 macOS 钥匙串，奶蛋只用颜文字回应。
- **桌面互动**　可以拖动、甩抛或双击奶蛙，在设置里调整大小和置顶状态。

## 从源码构建

在装有 Swift 与 macOS SDK 的 Mac 上运行：

```sh
git clone https://github.com/YellowPancake/naiwa-pet.git
cd naiwa-pet
./build.command
open ./奶蛙桌宠.app
```

应用使用 SwiftUI 和 AppKit。源代码在 `Sources/`，角色、五幕开场插画和手帐素材在 `Assets/`。仓库同时收录角色设定、界面概念稿和实机截图。养成进度保存在本机的 `~/Library/Application Support/MilkFrog/save.json`。
