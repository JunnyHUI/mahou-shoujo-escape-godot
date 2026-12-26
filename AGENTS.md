# 重制版界面约定

优先用控件、图标、刻线和状态变化传达玩法。界面已经表达的信息省去重复说明，文字留给必要的名称、操作和反馈。

状态和阈值优先用颜色搭配形状、位置或纹理表达。精确数值按需在悬停或键盘、手柄聚焦时显示。

## 房间规则

房间规则只写在 `factory/rooms.json`，代码经 `factory/rooms.gd` 查询，产品脚本不直接写房间名。改完用 Godot 无头运行 `--script res://tools/verify_rooms.gd`，退出码 0 为通过。

## 法术数据

每个法术自己的数据与说明只写在它自己的 `player/*_spell.tres`，说明里的数字写成 `{字段名}`；技能各级的说明在 `player/skills.gd`，随技能等级变化的法术提示在 `player/talent_build.gd` 的 `spell_hint()`，同时讲到几个法术的说明在 `factory/guide_catalog.gd` 与 `factory/guide_help.gd`；名册在 `player/talent_build.gd`。存档记的是法术 `id`，发布后不得改名。改完用 Godot 无头运行 `--script res://tools/verify_spells.gd`，退出码 0 且日志无 ERROR 为通过。

## 翻译维护

日常新增或修改内容时只维护中文原文。准备正式发布时，再按本次发布版本统一核对 `contrib/l10n/` 下的英日词表，补译新增文案、修订改动文案，检查占位符和界面显示。日常双版本打包不触发翻译更新。

## 双版本交付

版本号由用户指定。日常更新和打包保留现有版本名与内部版本号，不自动递增。

每次更新共用一份源码，运行 `pwsh -File ./build-both.ps1` 同步交付 `build/基地白盒.exe` 和 `build/发布版/逃出地下工厂.exe`。引擎路径可用 `-Godot` 指定。新增调试和作弊功能必须通过 `factory/build_mode.gd` 的 `allows_tools()` 限制，发布版不提供入口。两个版本分别使用自己的存档。

用户已授权在测试通过后正常关闭 `build/基地白盒.exe` 的试玩窗口，待进程退出再覆盖。交付前检查 `build/`，清理本次打包产生的临时副本。
