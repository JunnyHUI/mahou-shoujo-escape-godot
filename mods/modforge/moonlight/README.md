# 月光工坊

月光工坊通过 [EscapeModBridge v1](../../../contrib/modforge/README.md) 加载和管理本地模组。编辑器和 Windows 白盒版默认关闭工坊。正式版和安卓版不含工坊。

## 启用内置工坊

在标题页进入「社区模组」，启用「月光工坊」并重启。按 F10，点击「打开模组目录」放入模组。模组存放在 `user://moonlight/mods`，工坊配置和模组数据在 `user://moonlight/data`。关闭后重启生效，保留已安装的模组。

## 使用外部入口（优先于内置工坊）

在项目根目录打开 PowerShell。已有白盒版时，运行下面两行。

~~~powershell
$entry = (Resolve-Path .\mods\modforge\moonlight\entry.gd).Path
& '.\build\基地白盒.exe' -- "--modforge=$entry"
~~~

使用 Godot 编辑器运行已导入的项目时，将第二行换成下面的命令。请将 $Godot 指向本机的 Godot 4.7.2 编辑器。

~~~powershell
& $Godot --path . -- "--modforge=$entry"
~~~

入口会读取同目录的四个配套脚本。移动框架时请一起复制。首次启动后，框架在入口旁创建 mods 和 data。游戏存档仍由当前版本的游戏管理。

## 管理模组

模组与游戏拥有相同的文件、网络和进程权限。只把信任的包放入 mods。启动时框架会自动执行其中已启用的兼容模组。

1. 将 .mfmod 或 .zip 文件放入 mods。按 F10 或点击标题和暂停菜单中的“月光工坊”，选择“重新扫描”。单击入口可打开面板，拖动可调整位置。
2. 在“已安装”中上移或下移模组。重新扫描或重启后，框架按保存的顺序加载，新模组排在已有模组之后。遇到重复编号时，框架只保留按文件名排序遇到的第一项，并列出跳过项。
3. “禁用”会停止模组并保存状态。“重载”会重新读取单个包。“卸载”需确认，删除独立包后仍保留配置。合集中的单项只能禁用，移除合集请在游戏关闭后移走原压缩包。
4. 按 F3 切换管理、市场和模组添加的页面，按 F10 或 Esc 关闭面板。

Godot 在当前进程内无法卸载已经挂载的 PCK 资源包。更改此类模组的版本、启用状态或加载顺序后，请重启游戏。

data/config.json 记录加载顺序、禁用项和市场地址。配置损坏时框架暂停加载。可在退出游戏后修复或备份并移走该文件。重新生成配置后禁用列表会清空，请先移走不希望运行的包。data/plugins 保存模组写入的数据，data/cache 保存解包缓存，data/layout.cfg 保存按钮位置。

## 模组市场

框架不会在启动时请求市场。已有兼容的市场服务时，在“模组市场”中填写地址并点击“获取目录”。默认地址指向本机的 8899 端口。请只使用可信服务，远端优先使用 HTTPS。摘要校验用于核对下载内容，不能证明模组来源可信。

服务需支持 GET /api/mods，返回 mods 数组，其中每项含 id、version 和 sha256 字符串。点击“安装”后，框架请求 GET /api/mods/{id}/download?version={version}，核对 SHA-256、包编号和版本后写入 mods。重新扫描或重启后才会执行该包。

## 编写模组

将 mod.json 和入口脚本放在 ZIP 根目录，或放在同一个顶层目录内。也可以将多个独立包放进一层合集。每包最多 2,048 个条目，压缩前后均不得超过 64 MiB。使用 UTF-8 文件名、普通存储或 Deflate 压缩，不要加密或添加压缩包注释。

~~~json
{
  "api": 1,
  "id": "example",
  "name": "示例",
  "version": "1",
  "entry": "main.gd"
}
~~~

编号最多 64 个字符，可用英文字母、数字、连字符和下划线，忽略大小写。入口脚本需要支持无参实例化。以下脚本会在启用时打印一条消息。

~~~gdscript
extends Node

func mod_init(api):
    api.log("示例已启动")
    return true
~~~

- mod_init(api) 返回 false 表示启动失败。可实现无参 mod_shutdown()，在禁用、重载或卸载时清理自行创建的节点和信号。
- api.active 表示当前实例是否有效。api.log 和 api.notify 分别写入日志和面板提示。api.add_tab(title, builder) 将页面容器传给构建函数。
- api.player() 和 api.body() 从原生桥接接口获取当局对象。切换场景后应重新获取。api.host.get_parent() 返回桥接节点，api.online() 返回当前联机节点或空值。
- api.save_json(key, value) 和 api.load_json(key) 读写模组数据。键名使用与模组编号相同的字符规则。api.cache_dir() 返回当前包的解包目录。
- 在清单中填写 pck 字符串或 pcks 数组，框架会在调用 mod_init 前挂载所列资源。也可在初始化时调用 api.load_pck("assets.pck", false) 手动挂载。只有清单声明 pck_replace 为 true 时才允许请求覆盖。api.mounted_pcks() 可查询当前模组已挂载的资源。

## 离线测试

在项目根目录使用 PowerShell 7 运行以下命令。测试脚本会在临时目录建一个独立 Godot 工程，使用自制模组和模拟桥接节点，输出测试目录与检查结果。市场测试直接使用本地构造的响应数据，不发起网络请求。

~~~powershell
pwsh -File .\mods\modforge\moonlight\tests\run.ps1 -Godot $Godot
~~~

集成检查时，可将上面的示例打包后放入单独的测试副本，按启动步骤核对 F10、禁用、重新扫描和重启状态。再去掉启动参数并关闭内置工坊，确认游戏不会加载示例。

代码来源和授权范围见 [NOTICE.md](NOTICE.md)。
