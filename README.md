# 魔法少女又白给了 · 逃出地下工厂

0.03-fix3 新增魔法弹精通，调整铁男与巡卫的协战规则，修复破门后卡住角色、挣扎误伤铁男和手机蓄力瞄准的问题。编辑器与 Windows 白盒版可接入 [ModForge 开发接口](contrib/modforge/README.md)。正式版关闭外部脚本加载。

Godot 版游戏工程。使用 Godot 4.7.2 打开 `project.godot`，按 F5 运行。

[下载 Windows 正式版和 Android 安装包](https://github.com/Nerou2/mahou-shoujo-escape-godot/releases)

0.03-fix3 沿用 0.03、0.03fix 和 0.03fix2 的成长、天赋和局内存档。只玩过 0.03 存档修订版时沿用该版进度。新玩家从 1 级、12 点天赋开始。

点击标题页的档案名可切换个人档和预设档。预设档从 18 级开始，经验、天赋、录像带、魔法币、仓库和撤离记录独立保存。重启游戏默认进入个人档。

个人档和预设档共用 24 个手动存档位。读取局内存档时，后续收益归入开局时使用的档案。

## 郊狼配对

在标题页或暂停菜单点「郊狼」，选择 DG-LAB App 3.0 或 4.0。逐页确认后，游戏会连接对应的官方服务。请在 90 秒内用 App 扫码。手机上运行游戏时，需要另一台设备扫码。

游戏只显示 App 上报的设备状态和读数，不发送强度或波形指令。关闭面板会保留已完成的配对。点「断开配对」或退出游戏即可清除本次连接，读档不会恢复配对。

## 许可

Copyright (c) 2026 Nerou2。

本项目自有程序源代码、测试和构建脚本采用 [GNU GPL 第 3 版](LICENSE)，仅限此版本（`GPL-3.0-only`）。美术、模型、动画、语音、音乐、音效、字体和剧情文本等内容的使用范围见[素材与第三方内容](ASSET_RIGHTS.md)。

后续发布包中的自有代码沿用此许可。历史版本以发布时随附的许可为准。各版本对应的源码可在 [GitHub Releases](https://github.com/Nerou2/mahou-shoujo-escape-godot/releases) 的 Source code 中下载。

## 本地构建

安装对应版本的 Godot 导出模板，在工程目录用 PowerShell 7 运行以下命令。可通过 `-Godot` 指定 Godot 控制台程序路径。

```powershell
pwsh -File ./build-both.ps1
pwsh -File ./build-android.ps1
```

Windows 脚本会分别验证调试版和正式版，生成 `build/基地白盒.exe` 和 `build/发布版/逃出地下工厂.exe`。两个版本的存档相互独立。

Android 构建需要 Android SDK 和 JDK。脚本使用本机的签名密钥，生成 `build/手机版/逃出地下工厂.apk`。更新已有安装时需要沿用原签名。
