# 牛马宇宙

六款游戏共用大厅、角色和装扮。桌面版使用 Electron，桌面和网页共用 React 界面、Three.js 场景、Rapier 物理和 Zig 编译的 WebAssembly。渲染优先使用 WebGPU，支持 WebGL 2。

**已有 Windows 桌面包**可直接打开 `build/desktop/windows-x64/牛马宇宙.exe`。在源码目录也可以双击 [启动.bat](启动.bat)。它会优先启动已有的桌面包，修改源码后请重新构建。

[游戏操作](docs/gameplay.md) · [联机](docs/gameplay.md#联机同游) · [存档](docs/gameplay.md#存档与导入) · [架构与部署](docs/architecture.md) · [测试](docs/testing.md) · [问题记录](docs/issues.md)

## 大厅游戏

| 游戏 | 玩法 |
| --- | --- |
| [我的空间](games/princess/) | 探索湖畔城堡和群岛，追踪主线、挑战首领、采集和建造。 |
| [汐港废墟](games/shooter/) | 抵御尸潮、修复城门、救出幸存者后驾车撤离。 |
| [钢铁峡谷](games/tanks/) | 3 对 3 坦克人机对战，侧击敌车或占领风车谷中央据点。 |
| [雾港九区](games/fogharbor/) | 步行探索霓虹街区，观看空轨列车，靠近跑车切换车漆。 |
| [星门遗址](games/stargate/) | 占领控制区，建立防御塔或召唤友方机器人。 |
| [保卫萝莉](games/defense/) | 抽取并升级机关，布置星灯堡的三道防线，抵挡五波进攻。 |

## 构建与运行

本机已验证 Windows x64、Node.js 26.13、npm 11.20 和 Zig 0.17.1。将 Zig 加入 PATH，或把环境变量 `ZIG` 设为编译器完整路径。首次安装需要联网下载依赖和 Electron。

在仓库根目录执行以下命令即可启动[本机网页](http://127.0.0.1:4173/)。

```powershell
npm.cmd ci
npm.cmd run dev:web
```

| 目标 | 命令 | 输出或行为 |
| --- | --- | --- |
| 桌面开发 | `npm run dev:desktop` | 构建并打开 Electron，默认内置后端 |
| 网页版 | `npm run build:web` | `build/web/`，可独立托管为单人版 |
| 独立服务 | `npm run build:server` | `build/server/`，构建后用 `npm run start:server` 启动 |
| Windows 桌面版 | `npm run build:desktop` | 同 `npm run build:all`，同时生成网页、服务和桌面包 |
| 本地预览 | `npm run serve` | 使用已构建的网页和服务，默认监听 127.0.0.1 的 4173 端口 |
| 计算模块 | `npm run build:wasm` | `build/wasm/engine.wasm`，常规构建会自动编译 |
| 自动化测试 | `npm test` | 构建计算模块和服务，执行测试 |

分发桌面版时复制整个 `build/desktop/windows-x64/` 目录。当前是未签名便携版。构建含个人 Studio 角色资产，对外发布前请核对[素材授权](content/licenses/LICENSE.md)。

## 目录

| 位置 | 职责 |
| --- | --- |
| [apps](apps/) | [前端](apps/frontend/)、[后端](apps/backend/)、[桌面端](apps/desktop/)和[共享协议](apps/shared/) |
| [packages](packages/) | [引擎](packages/engine/)、[角色](packages/character/)、[通用玩法](packages/gameplay/)、[网络](packages/networking/)和 [UI](packages/ui/) |
| [games](games/) | 每款游戏的客户端、共享规则和按需提供的服务端逻辑 |
| [content](content/) | 按类型组织的模型、场景、贴图和数据 |
| [tools](tools/) 和 [tests](tests/) | 构建、资源处理、性能测量和验证 |
| [deploy](deploy/) | 独立服务的容器配置 |
