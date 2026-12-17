# 湖畔城堡

在本目录执行以下命令会直接更新运行时使用的[城堡模型](../../content/models/lakeside_castle.glb)。

```sh
npm ci
npm run build
```

[castle.mjs](castle.mjs) 按米建模，局部坐标 +Y 向上，+Z 指向湖面。楼梯、楼板开口、拱廊和塔楼的位置取自 [villa_layout.json](../../content/tables/source/villa_layout.json)。保留模型材质名称以便绑定夜间窗灯。

确认生成结果后，从本目录执行以下命令进行测试和构建，再验证城堡入口、楼梯和碰撞。

```powershell
Set-Location ../..
npm.cmd test
npm.cmd run build:desktop
```
