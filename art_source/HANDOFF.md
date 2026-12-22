# 地下工厂像素场景试画

本地分支 `codex/hd2d-factory`。对照点 `568f007` 保留分支创建时主工程的实际内容，包含当时尚未提交的工作。两个 Windows 版本共用现有俯视地图。地图生成、碰撞、门的运动、视野和拾取仍由原系统处理。

## 画面

- `art_source/draw_foundry.cjs` 读取 `layout.json` 内的尺寸，按像素绘制 89 张 PNG，输出到 `pixel_top/foundry/`。配色、灯具、器械和物件均在脚本中定义。运行游戏无须安装 Node。
- `pixel_top/floor.gd` 依照墙的连接方向取转角图。试画时去掉了密集的管线和风栅。蓝灰墙板与碰撞等宽，短墙不装灯，长墙只装一盏。门牌沿用原来的位置和字形。
- `pixel_top/stage.gd`、`pixel_top/door_art.gd`、`factory.gd`、`search_fixture.gd` 接入场景道具、门、柜体、床和桌面。把手和柜门保留各自的运动节点。
- `pixel_top/foundry_lights.gd` 负责灯光、设备区地面标线和家具投影。静态投影绘制在墙板下方，凳子的投影跟随凳子。两份着色器 `foundry_floor.gdshader` 和 `foundry_air.gdshader` 使用世界坐标，分别绘制地面天光和浮尘。
- 这是二维实机场景试画。角色、敌人、界面、掉落物、特殊交互提示、独立查看模型沿用原版。没有新增三维场景或更改视角。

## 复现

在工作树根目录使用 Node 22.11 和 Godot 4.7.2。PowerShell 中令 `$engine` 指向 Godot 控制台程序。仅修改贴图时需要重新生成和导入。对照脚本使用单独的用户目录，隐藏界面并截取游玩区域。为避开测试台、陷阱和工作台，三个房间在固定种子下有取景偏移。

```powershell
node art_source/draw_foundry.cjs
& $engine --headless --path . --import
$out = Join-Path $env:TEMP ("foundry-" + [guid]::NewGuid().ToString("N"))
New-Item -Path $out -ItemType Directory | Out-Null
$oldAppData = $env:APPDATA
try {
    $env:APPDATA = $out
    & $engine --path . --rendering-method gl_compatibility --resolution 1440x900 --fixed-fps 60 --script ./art_source/preview_foundry.gd -- $out
} finally {
    $env:APPDATA = $oldAppData
}
```

在输出目录参数后加 `debug` 可查看调试场景。要核对导出包，从空目录使用 `--main-pack` 指向对应的 exe，省略 `--path .`，脚本改用绝对路径。

## 验证记录

- 独立目录重绘 89 张 PNG，逐份校验与提交的素材一致。
- `tools/verify_random_map.gd` 检查 240 个种子、10 张运行中的地图、四向出口和角落。另运行 `verify_patrol_doors`、`verify_map_grid`、`verify_map_landmarks`、`verify_table_storage`、`verify_field_layout`。首次巡逻检查在帧上限处退出，改用 `--fixed-fps 60 --quit-after 30000` 得到 26 次穿门、零失败。其余五项均通过。
- `pwsh -NoProfile -File ./build-both.ps1` 已导出并验证两个 Windows 包。使用打包资源分别取景，覆盖 16 个房间和环廊。种子 1269317439 下，发布包与原版截图对应的房间范围、人物坐标、相机参数一致。截图脚本移动角色取景，通行验证另由地图和门测试完成。
- 这次检查限于 Windows。尚未在安卓设备上核对光效和性能。
