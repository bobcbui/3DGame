# 测试与排查

在[仓库根目录](../README.md#构建与运行)运行命令。网页实机测试使用 Edge，桌面和联机测试使用 Windows x64 桌面包。界面截图保存在 `build/check-three/`。基础检查覆盖进场、移动、地图和返回大厅，长时间运行和完整任务需另行验证。

## 常用命令

| 命令 | 检查内容 |
| --- | --- |
| `npm run typecheck` | TypeScript 类型、未使用的局部变量和参数 |
| `npm test` | 应用依赖边界、资源、物理、角色、玩法规则、存档和隔离部署的服务端 |
| `npm run test:server` | 服务协议、静态碰撞、重连、采集冷却和双 Worker 并发结算 |
| `npm run test:performance` | 用实际野怪、宝箱和采集点核对范围查询结果，测量计数和高度采样时间 |
| `npm run test:web` | 构建网页和服务，使用 WebGL 2 进入六款游戏并检查人物 |
| `npm run test:static` | 在已有网页和服务构建上模拟静态站点，检查《我的空间》和《保卫萝莉》的单人模式 |
| `npm run test:desktop` | 用独立存档启动已打包的桌面程序 |
| `npm run test:lan` | 本机桌面与网页通过局域网模式互联 |
| `npm run test:online` | 桌面和网页连接本机独立服务，验证邀请和钟声接力 |

## 按玩法检查

先运行 `npm run build:all`，然后按需选择下列命令。网页测试仅需要网页和服务构建。用 `--gl` 运行网页，用 `--desktop --fresh` 打开独立桌面测试档。部分场景会写入测试进度，桌面检查请保留 `--fresh`。

```powershell
node tools/smoke.mjs --gl --controls --hud princess
node tools/smoke.mjs --desktop --fresh --garage --courier princess tanks
node tools/smoke-lan.mjs --bells
```

| `tools/smoke.mjs` 参数 | 检查内容 |
| --- | --- |
| `--controls --hud princess` | 改键、面板、暂停、返回大厅 |
| `--cursor princess` | 小剑光标、左右键拖动转向和松开后恢复 |
| `--fitting --bag princess` | 试穿、透明立绘、背包 |
| `--atlas --threats princess` | 传送、白虎连扑与破绽、青龙招式 |
| `--skills --guide --vault --atlas princess` | 技能、伙伴、训练场、图鉴、追踪、副本出入。副本测试注入满级经验 |
| `--home --quarry princess` | 摆件、撤销、伐木、买卖、播种、采建、重载和快捷栏 |
| `--visits princess` | 追踪、领奖、入户拜访和居民对话 |
| `--riding princess` | 马场、骑乘、跳跃、马毯和起点 |
| `--garage --courier princess tanks` | 车馆、坦克开炮和瞄准、装载、托运、退货和取消 |
| `--courses princess` | 路线版本切换、试跑和完赛记录 |
| `--transit princess` | 渡船和索道、双向搭乘与到站 |
| `--bells princess` | 钟架、接力、错靶续练和个人纪录 |
| `--fishing princess` | 两处垂钓、渔获记录与水族缸 |
| `--photos princess` | 三种摄影主题、旧照片导入、重载和书房挂图 |
| `--night princess` | 午夜光照 |

`tools/smoke-lan.mjs` 可单独选择 `--bells` 组队标记与钟声接力、`--courses` 榜单、`--gallery` 时间及陈列同步、`--hunt` 白虎战报与钥匙、`--building` 家园协作。联机测试需要网页、服务与桌面三份构建。

## 数值对照

运行 `node tools/compare-foes.mjs`，用[攻击范围基准](../tests/fixtures/foe-reference.json)检查蓄力、落点、内外半径和狂暴状态。战斗配置见 [combat.json](../content/rules/combat.json)。定位物理或寻路问题时，可对照 [Rapier 控制器](../packages/engine/physics/physics.js) 和 [WASM 绑定](../packages/engine/compute/bindings/spatial.js)。性能测试给出特定查询的耗时，游戏帧率需在同一设备和场景中另外测量。
