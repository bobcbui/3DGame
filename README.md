# 3DGame

项目外层负责启动、大厅、角色创建、共用角色存档、动作和相机。每款游戏的入口、玩法和专用资源放在各自的目录中。

- games/cultivation/ 收纳萝莉岛的主线、地图、背包、术法及秘境。
- games/shooter/ 收纳射击模式、运输船地图及海面资源。
- games/harbor/ 收纳潮汐港的城市街区、车辆、海岸游泳和拳脚切磋。
- games/runner/ 收纳萝莉快跑的无尽赛道、障碍、金币和跑酷纪录。
- games/racing/ 收纳速度与萝莉的赛道、车辆、漂移竞速和完赛纪录。
- games/defense/ 收纳保卫萝莉的随机机关、三道防线和波次防守。
- games/courier/ 收纳从 super-bro 迁入的超级小妹，包括街区配送、车辆、家书和人生账本。

每款游戏用 game.tscn 作为运行入口，用 game.tres 定义大厅卡片和入口引用。新增游戏时，在外层大厅的 GAMES 列表登记对应的 game.tres。
