# 运行架构和部署

[构建与运行](../README.md#构建与运行) · [测试与排查](testing.md)

## 模块边界

从仓库根目录运行 `npm ci`。npm workspaces 将各包链接到 `@niumaverse/` 命名空间。引擎、游戏和四个应用共用根锁文件。原有的离线建模工具在各自目录保留独立依赖。

- `apps/frontend` 管理大厅、人物编辑、背包、设置和切换游戏的生命周期。
- `apps/desktop` 管理窗口、沙箱桥接、旧存档导入和后端进程。默认通过 Electron Utility Process 运行本机服务。
- `apps/backend` 提供一套服务核心。内置模式接收 IPC 消息，独立模式通过 WebSocket 接收消息。模拟 Worker 使用同一套命令和结算代码。
- `apps/shared` 定义协议和数据类型。它不依赖 Node.js、Electron 或浏览器。
- `packages/engine` 放跨游戏引擎代码。场景入口接收物理、光照和雷达设置。无渲染环境通过 `packages/engine/compute/bindings/spatial.js` 使用计算核心。
- `packages` 共用人物、玩法、UI 和网络实现。大厅、换装和游戏中的人物使用相同模型与装扮记录。
- `games/<id>` 按游戏收拢代码。客户端通过 `manifest.ts` 延迟加载 `client/`，无界面配置与规则位于 `shared/`，需要服务端判定的玩法放在 `server/`。各游戏独立导入公共包。注册入口分别是 [客户端](../games/registry.ts) 和 [服务端](../games/server.ts)。
- `content` 按类型管理资源。服务端构建从原始场景提取碰撞数据，运行时无需加载渲染网格、角色贴图或参考素材。

## 资源目录

| 目录 | 内容 |
| --- | --- |
| [models](../content/models/)、[rigs](../content/rigs/) | 模型、角色骨骼、姿势和动作 |
| [scenes](../content/scenes/)、[terrain](../content/terrain/)、[maps](../content/maps/) | 场景、地形区块和地图图片 |
| [textures](../content/textures/)、[icons](../content/icons/)、[covers](../content/covers/)、[fonts](../content/fonts/) | 贴图、图标、游戏封面和字体 |
| [tables](../content/tables/)、[rules](../content/rules/) | 运行时数据表和打包时导入的规则配置 |
| [references](../content/references/)、[licenses](../content/licenses/) | 美术参考、[场景机位](../content/references/landscapes/views.json)、[生成提示词](../content/references/landscapes/生成提示词.md)和授权说明 |

原始素材和离线建模数据放入对应类型的 `source/` 子目录。个人 VRM 等本机原件保存在 `content/models/source/local/`，由 Git 忽略。[构建脚本](../tools/content.mjs) 只复制运行需要的类型到 `build/web/data/`，跳过所有 `source/`、参考图和备用字体。规则配置随代码打包。修改资源请编辑 `content/` 下的文件，再重新构建。

《雾港九区》从 `district.fog` 加载灯牌、悬浮机和列车。城堡的离线制作步骤见[湖畔城堡](../tools/estate_threejs/README.md)。《钢铁峡谷》通过 `node tools/tank.mjs` 导出隼影坦克模型，地图与服务端使用同一份掩体坐标。

《我的空间》的地形、建筑和植被来自 `content/terrain/` 中的 `survey.gzdata`、`structures.gzdata` 和 `grove.gzdata`。委托与居民配置分别见 [visits.json](../content/rules/visits.json) 和 [residents.json](../content/tables/residents.json)。

## 计算和存档

Zig 源码位于 `packages/engine/compute/zig/`。运行 `npm run build:wasm` 输出 `build/wasm/engine.wasm`。网页和服务端复制同一份字节码。桌面包内置服务直接读取本地网页的 WASM 和地形，两个运行环境的内存相互隔离。客户端的人物变形可在 Web Worker 批量处理，运行环境无法启动 Worker 时在当前线程调用同一 WASM。

独立服务默认创建一个模拟 Worker。每个 Worker 单独实例化 WASM 并按需加载 Rapier 静态碰撞和地形。会话按连接分配给固定的 Worker，任务以每秒 30 次的节奏处理。运行 `npm run test:performance` 会验证怪物、宝箱和采集点的范围查询结果，并测量查询和高度采样耗时。

六款游戏都有服务端会话、边界和静态碰撞查询。服务端负责《我的空间》野外采集点的距离、物资、数量与冷却，以及《保卫萝莉》的金币、建塔、波次和敌人结算。采集记录使用 SQLite 原子写入。角色、背包和大部分游戏进度仍存在客户端。联机战斗、载具和任务的部分状态由房主处理，目前的服务没有统一账号认证和完整的移动防作弊。建议先在可信环境使用。

## 启动方式

| 模式 | 操作 |
| --- | --- |
| 本机桌面 | Windows x64 执行 `npm run build:desktop`，双击 `启动.bat`。单人模式通过 IPC 通信。 |
| 本机网页 | 执行 `npm run dev:web`，访问 [本机网页](http://127.0.0.1:4173/)。 |
| 静态网页 | 发布 `npm run build:web` 生成的 `build/web/`。没有同源服务时使用单人规则。 |
| 服务端 | 执行 `npm run build:server`，将整个 `build/server/` 复制到带有 Node.js 26 的机器，执行 `node server.cjs`。 |
| 服务端兼网页 | 将 `web/` 和 `server/` 并排放置，执行 `node server/server.cjs --web`。 |

内置服务的采集记录位于 Electron 用户数据目录下的 `single-player.sqlite`。独立服务默认保存在用户主目录的 `.niumaverse/server.sqlite`。升级程序时保留数据库和用户数据目录。

## 静态网页

将 `build/web/` 的内容按原目录结构部署到 HTTPS 站点。`.wasm` 使用 `application/wasm`。客户端自行解压 `.fog`、`.stage`、`.rig` 和 `.gzdata`，请保留原始字节，避免手动添加 `Content-Encoding: gzip`。本机预览请通过 HTTP 访问，直接打开 HTML 会受到本地资源访问限制。

## 独立服务配置

| 环境变量 | 用途 |
| --- | --- |
| `HOST`、`PORT` | 默认 `127.0.0.1`、`4173`。 |
| `PUBLIC_ORIGIN` | 在线模式允许的浏览器源，如 `https://game.example.com`。填写源地址，省略末尾斜杠。监听非回环地址时必须显式配置。 |
| `WEB_ROOT` | 可选的静态网页根目录，指向前端构建目录。 |
| `NIUMA_WORKERS` | 模拟线程数，默认 1，范围 1 到 16。按 CPU 和可用内存压测后调整。 |
| `NIUMA_DB` | 独立服务 SQLite 路径，放在公开目录之外。 |
| `NIUMA_SERVER` | 桌面客户端的远程服务源。填写 HTTPS 地址或本机 HTTP 地址。未设置时启动内置服务。 |

独立服务的 `/healthz` 提供运行状态，`/local-room` 提供 WebSocket。部署到独立域名时，在网页同源的反向代理中转发这两个路径，并开启 WebSocket 升级。面向远程玩家的服务使用 HTTPS 和 WSS。只发布 `build/web/` 作为静态资源，后端代码、数据库和开发资料不能作为静态目录发布。

在线模式下创建的房间使用 `room#` 开头的邀请口令。双方连接相同服务，进入同一游戏后按 N 创建或加入房间。局域网模式继续使用原来的 IP、端口和房间码。《我的空间》支持多人，其余游戏保持单人。

Windows 本机测试在线模式时，在一个 PowerShell 窗口执行以下命令。

```powershell
$env:PUBLIC_ORIGIN = "http://127.0.0.1:4173"
node build/server/server.cjs --web
```

另一个窗口启动桌面客户端。

```powershell
$env:NIUMA_SERVER = "http://127.0.0.1:4173"
& "./build/desktop/windows-x64/牛马宇宙.exe"
```

退出后使用新的 PowerShell 窗口启动即可恢复默认内置服务。

## 容器部署

可选的容器镜像使用已构建的独立服务。在仓库根目录执行 `docker build -f deploy/server.Dockerfile -t niumaverse-server build/server`。运行时提供 `PUBLIC_ORIGIN`，将持久化卷挂载到 `/var/lib/niumaverse`，仅向反向代理开放 4173 端口。
