# ★本地化 Localization（ModForge 外部插件）

逃出地上工厂 · 界面文字运行时覆盖插件。**英文 + 日文**，可随时切回中文（= 取消覆盖）。

- id：`gfactory_l10n` · 版本 `1.0.0` · 作者 巧琳 · API 1 · 入口 `main.gd`
- 面板位置：`F10` 开月光工坊 → `F3` 翻到「★本地化 Localization」（第 10 格）
- **不抢任何功能键**：除面板自带的 F10 / F3 外没有热键，所有交互都在插件页里。

## 它做什么

1. **语言选择**：页面顶部三颗按钮 `中文` / `English` / `日本語`。切换是**立即生效**的，不用重启。
2. **运行时覆盖**：`set_process(true)`，每 **0.25 秒**扫一次界面。
   - 从 `get_tree().root` 递归遍历（深度上限 12），**跳过 `LineEdit` / `TextEdit` 整棵子树**，**不改节点名字**。
   - 处理 `Label` / `Button` / `CheckBox` / `LinkButton` / `RichTextLabel` 的 `text`，以及 `OptionButton` / `PopupMenu` 的每一项文字。
   - **整串精确匹配**查词表：命中才替换；已是目标语言、或词表里没有 → 原样不动。
   - 只处理**含中日文字符**的串（纯数字 / 英文 / 路径一律跳过）。
   - 记住原文：`node.set_meta("l10n_zh", 原中文)`；换语言时先用记住的原中文还原再套新语言，
     所以来回切换不会出现「英文被再翻译一次」。
3. **未翻译自报**：扫到**含中文但词表里没有**的可见文字 → 去重收集计数（同时记一个示例节点类型）。
   点「导出未翻译清单」写 `user://l10n_missing.tsv`，三列 `zh<TAB>出现次数<TAB>示例节点类型`。
   这个清单**只在本机**，不会进发布包。
4. **日文字形自检行**：页面底部固定一行 20 号字：
   `あいうえお アイウエオ 漢字 日本語 拘束 警戒度 Alert Level`
   用来确认游戏自带字体有没有日文字形。**看方块就是缺字形**，此时需要自带字体（本插件不做字体）。
5. **重新扫描界面**：立刻再扫一遍，不用等 0.25 秒的周期。

状态行显示：`语言 · 词表条数 · 本轮替换处数 · 累计替换处数 · 未翻译条数`。

## 词表

- `zh-en.tsv` / `zh-ja.tsv`：各 2158 条 + 表头，UTF-8 无 BOM，三列 `zh<TAB>译文<TAB>note`。
  中文列与游戏原文**逐字符一致**，所以能做精确匹配。两文件的中文集合完全相同。
- 读法：插件运行时用 `api.cache_dir() + "zh-en.tsv"` 读**本包内**的文件
  （加载器会把包内文件解到 `user://modforge/cache/gfactory_l10n/files/`）。

## 怎么用（打包 / 验证）

```
# 打包（必须用 .NET；Compress-Archive 不认 .mfmod 扩展名）
Add-Type -AssemblyName System.IO.Compression.FileSystem
[System.IO.Compression.ZipFile]::CreateFromDirectory($SRC, $DST, [System.IO.Compression.CompressionLevel]::NoCompression, $false)
# ZIP 根目录要有 mod.json / main.gd / README.md / zh-en.tsv / zh-ja.tsv
```

放进 `<游戏目录>\mods\`，F10 → F3 到本页即可。

## 已知边界 / 注意

- **只替换整串**：带 `%d` / `%s` 参数的模板串，或者 `[color=…]中文[/color]` 这类带 bbcode 的富文本，
  都不会命中（整串对不上），会进「未翻译清单」—— 这些本来也就是没翻的。
- **会翻译月光工坊面板自己的文字**（它就是界面的一部分）。本插件**自己的页**打了 `l10n_skip` 标记，
  永远不被翻译，所以三颗语言按钮和自检行在任何语言下都保持原样。
- **有风险的副作用**：如果游戏内部用 `node.text == "某个中文"` 来做判断，文字被换掉后逻辑可能失效。
  目前实测标题界面 / 面板没有这种判断，但请知情。
- 未做：字体内嵌、语言持久化（重启回中文）、词表热更新、日文假名注音。
