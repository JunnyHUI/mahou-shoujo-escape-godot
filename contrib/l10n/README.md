# 逃出地上工厂 / 逃出地下工厂 — 本地化贡献包（Localization contribution）

这是一个**自包含**的贡献包：把游戏中文串做成**中英**与**中日**对照表，并附带一个可在游戏内切换语言的本地化 mod。
提交给上游仓库 `Nerou2/mahou-shoujo-escape-godot`（GPL-3.0）审阅，由作者决定是否并入下一个版本。

## 内容

| 路径 | 说明 |
| --- | --- |
| `mfmod_l10n/main.gd` | 本地化 mod 主体（Godot/GDScript），在游戏内应用 `zh-en` / `zh-ja` 对照表 |
| `mfmod_l10n/mod.json` | mod 清单 |
| `mfmod_l10n/README.md` | mod 用法 |
| `data/zh-en.tsv` | 中英对照表：`zh<TAB>en<TAB>note`，2158 行，`zh` 与游戏原文逐字符一致 |
| `data/zh-ja.tsv` | 中日对照表：`zh<TAB>ja<TAB>note`，2158 行，同一套 `zh` |
| `data/terms.tsv` | 术语表：`zh<TAB>en<TAB>ja`，112 条，供后续保持一致 |
| `data/strings_0.3.18-online.tsv` | 从 0.3.18 联机版提取的中文原串清单（`count/len/files/source/text`），对照表的匹配基准 |
| `data/_check.txt` | 自检报告：行数、`zh` 列逐行一致性、占位符一致性、输入文件 sha256 |
| `tools/l10n_harvest.py` | 从游戏可执行文件提取中文字符串 |
| `tools/l10n_verify.py` | 独立校验对照表（行数 / `zh` 一致 / 占位符一致） |
| `tools/l10n_font_check*.py` | 检查游戏中文字体对日文假名/汉字的覆盖情况 |

## 对照表约定

- 制表符分隔、UTF-8 **无 BOM**、三列；`zh` 列与 `strings_0.3.18-online.tsv` 的 `text` **逐字符一致**（含全角标点、尾随空格、`%d`/`%s`/`%.1f`），用于精确匹配，因此**不要**对 `zh` 列做任何规范化。
- `%d`/`%s`/`%.1f`/`%%` 等占位符在译文中**原样保留、数量一致**（自检脚本会校验）。
- `note` 列为 `SKIP` 时表示该行不翻译（纯符号、文件过滤器、资源名等），译文列照抄原文。
- 术语采用代码里已有的玩家化口径（口球=Ball Gag/ボールギャグ、单手套=Arm Binder/アームバインダー、全身拘束衣=Straitjacket/拘束服 等），详见 `terms.tsv`。

## 自检结果（`data/_check.txt` 全文）

- 两个表均 2158 数据行 = 输入行数；`zh` 列**逐行与输入 100% 一致（0 处不符）**
- 占位符 multiset 行行一致（EN 0 处、JA 0 处不符）
- UTF-8 无 BOM、全 LF、每行恰好 3 列
- 提取基准文件 sha256：`5c12a9770cdd4e5eeca9d42e1040b3b6bf71d29b8699442542980bf3d12e85f4`

## 说明（给作者）

- 这些译文是**新增的贡献内容**：中文原串本身来自游戏，英文/日文译文由我们撰写。是否采用、采用哪些、术语是否改口径，全部由你决定。
- 我们**没有**把任何解包出来的游戏代码、打包产物（`extracted*/`、`merged_pack*/`）或游戏本体放进这个分支。
- 如果只想要其中一种语言，`data/` 里两个 TSV 互相独立，`mfmod_l10n/main.gd` 里去掉对应语言分支即可。
- 发现可疑译文（术语、占位符顺序、语气）欢迎直接改 TSV；`tools/l10n_verify.py` 可以复跑校验。
