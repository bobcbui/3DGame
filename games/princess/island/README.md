# 我的空间 · 漂游岛与混合人物

岛屿配方、庭院、植被与居民行为留在本目录。[共享引擎](../../../engine/README.md) 提供距离场提取、曲线、角色、材质与原生扩展。下文的 `hybrid_avatar.gd` 是本岛的角色适配器，`hybrid_rig.gd`、`hybrid_locks.gd`、`hybrid_eyewear.gd`、`sdf_avatar.gd` 和 `portrait_sculpt.res` 位于 `res://engine/character/`。

大厅只保留一个《我的空间》入口，使用 `games/princess/game.tscn`、同一份角色档案、庄园进度和背包。按 M 打开地图，选择「传送至漂游岛」。登岛后地图上可选择「返回湖畔城堡」。再次进入游戏时从最近的安全传送点继续。

## 岛屿地形与草甸

- 漂游岛位于原湖东部，沿用主世界的湖面、天光、昼夜、操作和 HUD。城墙、树木、礁石等从距离场生成。两道城门、三名居民和房间可以用 F 交互。
- `island_terrain.gd` 以 0.25 米间隔采样同一高度场。渲染、碰撞、地图、放置和寻址共享网格与三角形对角线，主世界低精度地形保留在湖底。
- `island_meadow.gd` 沿坡向种植，避开海岸、陡壁、城堡、道路和树石。草尖随风与脚步弯折，远处渐隐到地表配色。主世界的 `estate_meadow.gd` 复用 4 米地形网格和道路避让规则。
- `tests/island_terrain_checks.gd` 检查地形复现、草甸分布和物理射线。`tests/estate_yunlan_checks.gd` 检查地图入口、传送地标、城门高度和禁建范围。
- 用 `Godot --path . --script res://tests/sdf_landscape_review.gd -- yunlan` 在游戏内传送并导出固定机位截图至 `build/`。

## 玩家和城堡居民

- `hybrid_avatar.gd` 接入大厅共用的男女基模、Zig 顶点变形、表情 BlendShape、骨骼、脚部 IK 与换装。玩家读取大厅档案，三名居民使用独立档案。角色以头骨静止高度做比例校准，帽子与马尾不参与身高计算。
- `hybrid_locks.gd` 按变形后面部的包围范围建立椭球距离场，约束曲线发束的截面。局部 SDF 曲面经样条扫掠后挂到头骨。相同配方共享网格，各角色的材质、表情和发梢运动独立。
- `hybrid_rig.gd` 在大厅原有表情与捏脸变形前，按基模名称和绑定顶点校验值加载 `portrait_sculpt.res`。替换面部皮肤，按发型修正刘海的顶点、法线和切线，保留原始眼睛、牙齿、眉毛和骨骼。眼镜由 `hybrid_eyewear.gd` 根据变形后的脸宽、鼻梁与眼睛位置生成。
- `scripts/character_dna.gd` 可在统一档案与带版本的 JSON 参数间转换。用 `DNA.encode(profile, seed)` 导出，`DNA.decode(packet)` 还原。参数保持大厅的 0–100 单位，款式用目录 ID。游戏可接收参数包或旧档案。参数包不授予物品所有权，不会覆盖大厅存档。
- 原生扩展不可用时，网格变形与场采样保留 GDScript 实现。原纯 SDF 角色 `sdf_avatar.gd` 用于独立回归与对照。

## 检查

- `Godot --headless --path . --script res://tests/character_dna_checks.gd` 检查 JSON 重建与版本校验。
- `Godot --headless --path . --script res://tests/hybrid_avatar_checks.gd` 检查男女切换、六种发型、体型、换装、动态发梢、骨骼和网格复用。三角形统计取可见网格节点的最高细节索引数，包含着色器隐藏的原装表面，不包含材质附加渲染遍数。
- `Godot --headless --path . --script res://tests/hybrid_game_checks.gd` 在完整庄园检查玩家档案、双向传送、脚部定位、起跳落地、城门通行、居民交互和技能栏。
- `Godot --path . --script res://tests/sdf_avatar_visual_review.gd` 同机位对照大厅与混合角色。追加 `-- --original` 检查原装，`-- --accessories` 检查眼镜、帽子和背包，或 `-- --pure-sdf` 切换为纯 SDF 对照。对照使用相同的身高目标和场景灯光，不能代替实机运动与穿模检查。

执行 `Godot --headless --path . --script res://tests/sdf_native_checks.gd` 可检查原生扩展返回值，将九组配方（含地形开洞、曲线发束、戴帽裁切和杏仁形眼部）与 GDScript 参考提取器逐顶点比较，并检查局部亚毫米细节采样。输出的小样本耗时不代表游戏帧率或完整人物加载耗时。

操作：WASD 移动，Shift 奔跑，空格跳跃，鼠标移动转动镜头，按住 Alt 显示鼠标，滚轮缩放，F 推开城堡门或与角色交谈。M 地图、L 手记、B 背包、K 术法、F1 帮助，Esc 打开菜单。底部技能栏、装备和战斗功能沿用庄园玩法。

## 更新基模后的面部重建

在项目根目录依次执行以下命令，每一步成功结束后再进行下一步。导出和 Blender 处理的中间数据位于 `build/portrait`。安装后重新运行上面的人物和场景检查。

```powershell
Godot --headless --path . --script res://tests/blender/character_detail/portrait.gd -- --export
& 'C:\Program Files\Blender Foundation\Blender 4.5\blender-launcher.exe' --background --factory-startup --python-exit-code 1 --python tests/blender/character_detail/portrait.py
Godot --headless --path . --script res://tests/blender/character_detail/portrait.gd -- --install
```

## 纯 SDF 对照角色

人物检查：`Godot --headless --path . --script res://tests/sdf_avatar_checks.gd`，覆盖截面连续性、男女生成、非空部件、有限顶点、关节运动、重建和网格复用。

近景细节：脸型参数影响下巴与面颊，男女分别调整下颌比例并共用面部地标。眼窝随连续脸部曲面起伏，眼白、上下眼睑与虹膜在同一个局部坐标系内使用杏仁形距离场裁切；女性保持较大的眼睛，男性眼形更收敛。虹膜保留渐变和高光，眉毛逐渐收尖，嘴唇有独立体积并保持浅笑。耳朵有凹腔与内侧软骨。眼线、眉尾、腮红和唇线由面部着色器贴在曲面上，主角和三位城堡居民各自眨眼。戴帽时所有发束在帽檐下方裁切。换肤色、虹膜色、腮红、雀斑与衣服拼色复用原有几何。

装扮与动作：四种帽形、工装裤侧袋、束脚裤裤脚和浅口鞋鞋带均由距离场生成。上衣和两只袖子组成一个连续的网格，肩肘骨骼带动布面和缝边，袖口跟随手腕。长裤从腰部到脚踝连续生成，膝部权重参与屈腿，牛仔裤的后袋、前侧裁片线与裤缝跟随曲面变形。薄荷夹克按角色原款保留各自的拼色、立领、条纹和贴合衣面的拉链。眼镜圈随眼睛位置、大小和倾角变化。长发佩戴背包时向包体外侧落下。跑步有落脚、推蹬和屈膝收腿姿态，鞋子随脚踝转动，躯干围绕髋部前倾。最低鞋底高度参与髋部定位，让支撑脚保持接地。

贴合检查：`Godot --headless --path . --script res://tests/sdf_avatar_fit_checks.gd`，覆盖男女及最瘦/最丰满体型、四种帽形、长发/背包顶点重叠和三秒连续奔跑的支撑脚高度。该检查验证已测组合，不能代替各装扮和动画机位的视觉检查。
