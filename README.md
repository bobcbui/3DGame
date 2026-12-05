# 小妹宇宙

项目外层负责启动、大厅、角色创建、共用角色存档、动作和相机。每款游戏的入口、玩法和专用资源放在各自的目录中。

- games/cultivation/ 收纳萝莉修仙传，包含萝莉宗新手指引、云岭开放世界、术法、独立秘境和宗门复兴。角色进度沿用原修仙存档。
- games/shooter/ 收纳巨人废墟 PVE、三层废墟地图和共用第一人称持械系统。
- games/harbor/ 收纳潮汐港的城市街区、车辆、海岸游泳和拳脚切磋。
- games/runner/ 收纳萝莉快跑的无尽赛道、障碍、金币和跑酷纪录。
- games/racing/ 收纳速度与萝莉的赛道、车辆、漂移竞速和完赛纪录。
- games/defense/ 收纳保卫萝莉的随机机关、三道防线和波次防守。
- games/courier/ 收纳从 super-bro 迁入的超级小妹，包括街区配送、车辆、家书和人生账本。

每款游戏用 game.tscn 作为运行入口，用 game.tres 定义大厅卡片和入口引用。新增游戏时，在外层大厅的 GAMES 列表登记对应的 game.tres。

## 重新烘焙模型

模型已经随游戏打包。修改造型后，在项目根目录运行以下命令，即可用 Blender 4.5 重建装扮、武器、野怪、载具和场景网格，并校验成品。

```powershell
python tests/blender/rebuild.py --godot "C:\Code\godotengine\Godot_v4.7.2-stable_win64.exe"
```

替换角色底模时，额外传入 `--characters-in "原始 GLB 所在目录"`。目录中需要同时包含 `Victoria_Rubin.glb` 和 `Sendagaya_Shino.glb`。
