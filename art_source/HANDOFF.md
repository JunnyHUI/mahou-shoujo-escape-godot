# 地下工厂像素场景试画

主菜单右上角可切换「原版场景」与「优化场景测试版」，默认使用原版。选择保存在 `display.cfg` 的 `map/foundry`，新局和读档均按当前偏好载入。对照点 `568f007` 保留分支创建时主工程的实际内容，包含当时尚未提交的工作。两个 Windows 版本共用现有俯视地图。地图生成、碰撞、门的运动、视野和拾取仍由原系统处理。

## 画面

- `art_source/draw_foundry.cjs` 读取 `layout.json` 内的尺寸，按像素绘制 90 张 PNG，输出到 `pixel_top/foundry/`。配色、灯具、器械和物件均在脚本中定义。运行游戏无须安装 Node。
- `pixel_top/floor.gd` 依照墙的连接方向取转角图。试画时去掉了密集的管线和风栅。蓝灰墙板与碰撞等宽，短墙不装灯，长墙只装一盏。门牌沿用原来的位置和字形。
- `pixel_top/stage.gd`、`pixel_top/door_art.gd`、`factory.gd`、`search_fixture.gd` 接入场景道具、门、柜体、床和桌面。把手和柜门保留各自的运动节点。
- `pixel_top/foundry_lights.gd` 负责灯光、设备区地面标线和家具投影。静态投影绘制在墙板下方，圆凳和线盘用圆形投影，凳子的投影随坐面一起滑动。两份着色器 `foundry_floor.gdshader` 和 `foundry_air.gdshader` 使用世界坐标，分别绘制地面天光和浮尘。
- 地图沿用二维俯视，物件详情使用可旋转的三维模型。角色、敌人、界面、掉落物和特殊交互提示沿用原版。

## 正俯视细化

对照点 `a14e56b`。圆凳以像素中心采样直径 24 像素的圆形坐面，保留原来的锚点和碰撞尺寸。座面用拼木、内嵌铆钉和窄包边表达材质。取消凳腿、线盘侧缘和桌子正面的抽屉。工具台、缝纫台和阅图桌分别靠台钳、线轴和图纸区分。示波器使用单屏和旋钮，监控室保留三联屏。家具的细节随机数按资源名独立，调整一种道具不会重排其余家具的纹理。

## 箱柜与设备的正俯视

对照点 `b15812a`。电子保险箱沿用 `search_fixture.gd` 的专用顶盖 `pixel_top/storage/electronic-safe.svg`，场景载入时跳过通用箱柜贴图。顶盖的三道黄铜标记与查看模型一致，四格灯条贴近门轨，随开口转向，开箱后由琥珀色变为薄荷绿。键盘保留在查看模型和密码输入界面。普通保险柜的转轮只随柜门绘制。

监控台从上方能看到三联屏的顶边、线缆、键盘和鼠标。档案架按悬挂式文件夹绘制，露出纸边和错开的索引签。工具箱、储物柜、示波器、缝纫机、清洁车与包装箱等按相同视角调整。缩短固定家具的投影，墙体、碰撞和交互位置沿用原设置。

## 挂钩和设备模型

对照点 `caced06`。本轮调整 19 张地图贴图，新增 `thin-hook.png`。挂钩按墙沿或推车边缘的方向旋转，图中底座中心与钩尖相距 8 个像素，对应交互点距安装点的 4 个世界单位。详情图标沿用侧视图。电机试台、装配台和样机台分别用横轴线圈、夹具、测试线区分。

24 件查看模型中，推车和装配台由 `art_source/build_pixel_props.py` 生成，另 20 件由 `art_source/build_room_props.py` 生成。两份脚本直接运行会重建各自整批 GLB，局部调整时可只调用对应的建模函数和 `Model.save`。挂钩和监控台由 `pixel_top/models/fixture_model.gd` 中的 `_hook` 和 `_console` 在运行时构建。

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

在输出目录参数后加 `classic` 可拍摄原版，默认拍摄优化场景测试版。加 `debug` 可查看调试场景。要核对导出包，从空目录使用 `--main-pack` 指向对应的 exe，省略 `--path .`，脚本改用绝对路径。

## 验证记录

- `tools/verify_scene_style.gd` 从标题页点按切换，检查设置持久化、原版与测试版双向读档、调试模式、灯光、贴图与查看模型。原版的 22 份独立模型位于 `pixel_top/models/classic/`，其余共用模型或在实例化时选用对应结构。
- 挂钩和设备调整后，独立目录重新生成的 90 张 PNG 和 22 个 GLB 均与工作树逐份一致。首次运行挂钩测试发现样机台光源坐标类型推断失败，指定为 `Vector2` 后重跑 `verify_hook` 和 `verify_foot_hook`，分别通过 476 项和 57 项检查。`verify_map_landmarks` 通过 84 项，`verify_random_map` 通过 240 组布局、10 张实机地图和角落检查。
- 两个 Windows 版本均通过导出检查，各取景 17 处。发布包与 `caced06` 使用相同种子，8 个挂钩的安装点、朝向、高度和交互点记录一致。发布包的查看窗口分别从俯视和斜视角度渲染了 24 件模型。
- 圆凳调整时在独立目录重绘的 89 张 PNG 与当时工作树一致。圆凳的 24 × 24 像素轮廓与同尺寸圆形碰撞对应，轮廓旋转 90° 后差异从 96 个像素降到 0。
- 圆凳细化时运行 `tools/verify_stool.gd`，坐下、推动、卡门、读档等 58 项检查全部通过。另运行 `verify_table_storage` 和 `verify_random_map`，桌上箱子的开启和取物、240 组布局及 10 张实机地图均通过。
- 箱柜修正时先在 `tools/verify_vaults.gd` 加入专用贴图检查。修正前监控室、档案室共触发 14 次失败，修正后 620 项检查全部通过。另通过 `verify_table_storage` 的桌面箱柜测试与 `verify_stool` 的 58 项检查。
- 早先版本还通过了 `verify_patrol_doors`、`verify_map_grid`、`verify_map_landmarks` 和 `verify_field_layout`。巡逻检查使用 `--fixed-fps 60 --quit-after 30000`。
- `pwsh -NoProfile -File ./build-both.ps1` 已导出并验证两个 Windows 包。使用打包资源分别取景，覆盖 16 个房间和环廊。种子 1269317439 下，本次发布包与上一版截图对应的房间范围、人物坐标、相机参数一致。箱柜修正时另在发布包对两台电子保险箱执行开锁，取样确认每台箱子开箱前后各四格指示灯的颜色。截图脚本移动角色取景，通行验证另由地图和门测试完成。
- 这次检查限于 Windows。尚未在安卓设备上核对光效和性能。
