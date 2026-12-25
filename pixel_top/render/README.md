# 工厂光影

主菜单和暂停菜单的「设置 → 画面 → 场景光影」共用同一选项。局内切换立即生效，维持暂停状态和当前地图。设置保存在 display.cfg 的 map/lighting 中，单局存档不保存画质。

| 档位 | 场景渲染高度上限 | 局部光源 | 反射 |
| --- | --- | --- | --- |
| 原版 | 原窗口 | 原版光晕 | 原有贴图 |
| 均衡（移动端默认） | 800 px | 8 | HDR 环境，最近粗糙度层 |
| 精细（桌面默认） | 1440 px | 12 | HDR 环境层间插值，光滑地面追加局部高度追踪 |

## 实现

- pipeline.gd 把同一个场景画布绑定到离屏视口。主视口仍处理原有输入和相机，HUD、菜单、立绘独立成层。退出时解绑画布并恢复可见层。
- relief.gd 用半分辨率绘制墙体、家具轮廓、门板、凳子和可见巡逻单位。地面按 finishes.json 的 12 类材质和原地图铺设顺序写入同一张高度图，区分金属板、瓷砖、木板和织物的反射与漫反射。静态面的 RGB 分别保存高度、金属度、粗糙度。移动面由 R 标记，GB 保存世界位移。角色运动单独传给 resolve.gdshader。
- steel_nr.png 的 RG 保存切线法线扰动，B 保存粗糙度，A 保存表面起伏。贴图在世界坐标中平铺，叠加从颜色边缘和高度变化推导的法线。
- resolve.gdshader 在同一遍着色中计算环境光、GGX 高光、接触阴影、局部反光、雾、辉光和电影色调映射。景深取决于距离角色的平面距离和物体高度。原始颜色来自 2D 画布，几何由轮廓和高度估算，画外物体和背面不会出现在局部反射中。
- 两个历史缓冲交替读写。镜头移动时启用亚像素采样，重投影时按色差衰减历史权重。暂停、切换分辨率、跳帧和大幅位移会停用历史混合。运动模糊按屏幕速度采样，偏移最多 3 像素。
- 局部光源优先选择可见的魔力聚集处和画面内的设备。固定灯具在场景布置后按镜头周边缓存，越过缓存范围重新筛选。玩家共用两个动态光源，按施法与出手、在途弹体、震荡弹和魔法余光的顺序分配。近战击中才照亮接触点，弹体隐藏或离开视野后释放光源。另留两个光源给视野内敌人的攻击预警、命中和停机，亮度随动作计时器变化。原版和无图形窗口的测试跳过离屏视口。

## 素材与复现

warehouse_rgbm.png 由 Sergej Majboroda 的 [Empty Warehouse 01](https://polyhaven.com/a/empty_warehouse_01) 烘焙，来源为 Poly Haven 的 [CC0 素材](https://polyhaven.com/license)。使用 1K Radiance HDR，离线计算五层 GGX 镜面及一层漫反射。游戏直接读取仓库里的纹理。

```sh
godot --headless --path . --script res://tools/bake_foundry.gd -- /path/to/empty_warehouse_01_1k.hdr
godot --headless --path . --import
godot --path . --script res://tools/verify_scene_style.gd
```

定点截图需要图形窗口、已有的输出目录和完整的文件名前缀。末尾参数 0、1、2 对应原版、均衡、精细。脚本使用同一地图种子和模拟步长，生成四个房间的完整画面和场景区域截图，并打印角色坐标与镜头矩阵。

```sh
godot --path . --resolution 1280x576 --fixed-fps 60 --script res://tools/capture_foundry.gd -- /tmp/before 0
godot --path . --resolution 1280x576 --fixed-fps 60 --script res://tools/capture_foundry.gd -- /tmp/after 1
```
