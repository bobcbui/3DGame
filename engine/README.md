# 多游戏共享引擎

Godot 负责场景树、输入、UI、骨骼、物理与渲染。Zig 通过 GDExtension 加速距离场采样和提面、顶点变形、衣物贴合、地形批处理和高斯排序。共享代码放在 `engine/` 和 `scripts/`，每款游戏在 `games/<id>/` 内提供自己的地图、资产配方和玩法。共享层不预加载具体游戏。

## 从资产用途选择表示

由 [ModelRecipe](geometry/model_recipe.gd) 声明用途，[ModelPipeline](geometry/model_pipeline.gd) 按用途创建节点。配方可以作为 Godot Resource 保存为 `.tres`，也可以在脚本中创建。

| 用途 | 首选表示 | 与游戏逻辑的关系 |
| --- | --- | --- |
| 地形、建筑主体、洞穴、岩石 | SDF | 距离场提取为 Mesh。静态实心场景可用同一三角面构建碰撞，单值地表可以直接三角化 |
| 人物、车辆、武器和交互物 | Mesh 或 PackedScene | 保留蒙皮、Morph Target、动画、枢轴和场景脚本。由对象自己的物理节点处理移动 |
| 实景扫描、远景建筑、复杂景观和静态装饰 | 3DGS | 只生成视觉层。可行走表面、遮挡碰撞和交互由独立的地形或 Mesh 表达 |

一座建筑可以拆成 SDF 墙体、可开合的 Mesh 门、远处的 3DGS 天际线。已有角色、地图和预烘焙资产继续工作。缺失扫描、采样预算超限或没有提取出曲面时，`spawn` 先尝试 `recipe.mesh`，再尝试 `recipe.scene`，均不可用时返回 `null`。需要保留骨骼或脚本的物体只设置 `scene`。扫描替换只用于纯视觉对象。

## 新增游戏

1. 在 `games/<id>/` 放入入口场景和 `game.tres`。卡片使用 [GameEntry](../scripts/game_entry.gd)，指定标题、说明、按钮文字、封面和同目录内的场景路径。`button_name` 同时是玩家收藏与最近游玩记录的键，需要唯一且保持稳定。[GameRegistry](../scripts/game_registry.gd) 自动读取卡片，按 `lobby_order` 升序排列，同序按目录名排序。保留的旧游戏用 `listed = false` 隐藏。封面与加载图共用卡片资源，进入游戏才读取对应场景。
2. 入口继承 [GameSession](../scripts/game_session.gd)。每局都有独立的 `models` 和 `characters`。把它们传给地图或地区生成器，避免每个区块创建一份缓存。直接继承时，在内容就绪后设置 `initial_content_built` 并发出 `initial_content_ready`，退出时发出 `exit_requested`。
3. 需要默认行走、相机和角色的游戏可以继承 [Exploration](../scripts/exploration.gd)，覆盖 `_create_world()`、`_spawn_position()` 等钩子。基类会完成加载与角色创建。可参考 [我的空间](../games/princess/princess_session.gd) 的分段加载。

### 用一块高度场生成地面和洞道

以下示例可放在继承 `exploration.gd` 的入口脚本中。所有长度以米为单位，Y 轴向上。

```gdscript
extends "res://scripts/exploration.gd"

func _create_world() -> Node3D:
    var world := Node3D.new()
    var heights := PackedFloat32Array([.20, .45, .12, .08, .15, .02])
    var land := Models.Terrain.field(heights, Vector2i(3, 2), 8.0, Vector3(-8, 0, -4))
    var tunnel := {"op":"segment", "start":Vector3(-9, -2, 0),
        "end":Vector3(9, -2, 0), "radius":1.4}
    var recipe := Models.Recipe.new()
    recipe.kind = Models.Recipe.Kind.TERRAIN
    recipe.field = {"op":"difference", "children":[land, tunnel]}
    recipe.bounds = AABB(Vector3(-8, -4, -4), Vector3(16, 5, 8))
    recipe.step = .25
    recipe.solid = true
    recipe.material = Models.Surfaces.pbr(Color("#a5b887"))
    models.spawn(world, "Hillside", recipe)
    return world
```

- [TerrainField](geometry/terrain_field.gd) 按行保存高度，X 方向连续，原点在首个采样点。相邻区块使用同一世界坐标采样边缘。地面、碰撞、水深和地图共用同一条三角形对角线。`y - h(x,z)` 表示竖直有符号距离，斜坡上不能直接用作球面追踪步长。
- 大范围无悬挑的地表直接使用高度网格。只在洞穴、切口等局部提取三维曲面。同一位置只保留一份通行碰撞。现有庄园洞穴仍使用原有洞壳和地板、洞顶、侧壁数据。
- `models.resolve(field, bounds, step, fallback)` 可单独取得网格。默认每局最多缓存 32 个成功生成的几何结果，按写入顺序淘汰。几何创建后按只读使用，颜色材质实例可以分别设置。采样步长限制为 0.00075 至 2 米，常规体积每轴最多 512 个样本，总计最多 800 万个样本。大场景应拆成区块。

### 人物与材质

- [人物工厂](character/character_factory.gd) 从版本化 DNA、旧角色档案或默认档案构造角色。`characters.spawn(parent, data)` 可创建独立角色。大厅档案、物品所有权和各游戏进度保持分离。
- 两种角色都使用带骨骼的 Mesh，保留 Morph Target 和表情 BlendShape。新探索游戏默认开启 `detailed_characters`。原有低开销游戏显式沿用基础骨骼版本。混合角色通过 [CurveSweep](geometry/curve_sweep.gd) 扫掠发束截面，结合局部距离场贴合。
- [Surfaces](rendering/surfaces.gd) 提供 `pbr()`、顶点色 `painted()` 和着色器参数 `npr()`。使用独立材质实例，避免不同玩家或不同游戏互相改色。

### 接入 3DGS 远景

在 [潮汐礁台](../games/princess/estate_coast.gd) 的 `_distant_arch` 中，配方将远处海拱设为 `COMPLEX_LANDSCAPE`。与 `games/princess/assets/atlas_coast_sea_arch.glb` 同名的 `.splat` 或 `.ply` 会被优先读取。没有有效扫描时沿用原 GLB 和材质。主景、栏杆和洞口各自保留原有逻辑。

- `recipe.scan_path` 可显式指定一个文件。留空时按 `scene` 的文件名依次查找 `.splat`、`.ply`。扫描与原场景需要共用本地原点、轴向和比例。导出预设包含这两种文件。
- 单个文件上限为 65,536 个高斯点。`.splat` 使用 32 字节记录，依次为位置、三轴尺度、RGBA 和无符号字节四元数 wxyz。`.ply` 支持小端二进制、单个 vertex 元素、float 属性，读取位置、`f_dc_0..2`、`opacity`、`scale_0..2`、`rot_0..3`。高阶球谐系数不参与着色。
- [GaussianView](gaussian/gaussian_view.gd) 用 MultiMesh 与着色器投影各向异性高斯，在视轴改变时按块内深度排序。跨块透明交叠没有全局排序。扫描本身不生成碰撞或动态光照。当前仓库没有配套实景扫描，验证使用测试生成的已知样本。

## 构建和验证

以下命令从项目根目录运行。Windows x64 原生库使用 Godot 4.7.2 和 Zig 0.17.1 构建，脚本接受两者的绝对路径。仓库包含编译好的 DLL。仅在重建时需要 Zig，示例优先使用本机 `build/engine-tools` 中的编译器，也可将 `$zig` 改为自己的安装路径。保留现有 `MorphClothKernel` ABI 名称。[能力检查](native/zig_kernel.gd) 按方法检测可用性，距离场、顶点变形和排序保留 GDScript 路径。

```powershell
$godot = 'C:\Code\godotengine\Godot_v4.7.2-stable_win64.exe'
$zig = if (Test-Path -LiteralPath './build/engine-tools/ziglang/zig.exe') {
    (Resolve-Path -LiteralPath './build/engine-tools/ziglang/zig.exe').Path
} else {
    (Get-Command zig.exe -ErrorAction Stop).Source
}
& ./native/cloth/build.ps1 -Zig $zig -Godot $godot
& $godot --headless --path . --script res://tests/game_runtime_checks.gd
& $godot --headless --path . --script res://tests/model_pipeline_checks.gd
& $godot --headless --path . --script res://tests/sdf_native_checks.gd
& $godot --headless --path . --script res://tests/hybrid_game_checks.gd
& $godot --headless --path . --script res://tests/estate_cave_checks.gd --fixed-fps 60
& $godot --windowed --rendering-method gl_compatibility --path . --script res://tests/gaussian_checks.gd
```

最后一项需要图形设备才能验证椭圆投影、前后透明顺序、实物遮挡及原有远景材质。无窗口模式只检查数据和排序。确认输出包含每个脚本的通过标记，并检查错误日志。
