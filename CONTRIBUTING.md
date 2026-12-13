# 参与开发

## 先跑起来

```bash
swift --version        # 需要 Swift 6 工具链
make test              # 20 个用例，应该全绿
make dev               # 杀掉旧进程、重新打包并启动
```

## 代码约定

- **分层不能破**：`ZzBarCore` 不 import AppKit/SwiftUI。凡是能和 UI 分开的逻辑（阈值、文案、合并策略），都放进 Core 并补测试。
- **UI 层只读快照**：视图不要直接调 `CWWiFiClient` / CoreAudio；通过 `PanelActions` 发意图，由监控器写回快照。
- **不引入第三方依赖**。这是菜单栏常驻进程，依赖体积和审计成本都要算进去。
- 格式化：`make format`（配置见 `.swift-format`），提交前跑 `make lint`。
- 提交信息用 `type(scope): subject`，type 取 `feat / fix / refactor / docs / test / build / perf`。

## 加一个新的监控器

1. `ZzBarCore/Model` 增加状态结构体，并挂到 `BarSnapshot`
2. `ZzBarCore/Services` 写 `XxxMonitor`，接口对齐现有的三个（`start/stop/refresh + onChange`）
3. `SystemMonitor` 里合并，注意走 `EventCoalescer`
4. `BarImageRenderer` 加绘制、`PanelRootView` 加卡片
5. 补单测：阈值边界、格式化文案

## 加动画 / 改动画

先读 [docs/02-动效规范.md](docs/02-动效规范.md)，新动画必须满足：

- 时长在 0.12–0.55 s
- 面板不可见时不运行
- 尊重「减弱动态效果」与 `zzbar.animationsEnabled`
- 不触发 SwiftUI 重新布局

## 性能红线

提交前确认：

- `grep -rn "Timer\|repeatForever\|TimelineView" Sources/` 只命中面板定时器
- 空闲 60 s 的平均 CPU < 0.5%（`bash scripts/energy_probe.sh`）
- 没有在 `draw` / `body` 里做磁盘或 IORegistry 访问

## 提 PR

- 一个 PR 一件事，附上「怎么验证」的命令或截图
- 涉及 UI 的改动附 `docs/assets/` 更新后的截图
- 改了行为的，同步更新 README / CHANGELOG / 对应 docs
