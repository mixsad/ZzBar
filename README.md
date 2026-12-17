# ZzBar

把 **Wi‑Fi、音量、电池**（可选 CPU / 内存）合并进菜单栏的**一枚环形图标**，点开是一块深色圆角面板。

<p>
  <a href="https://github.com/mixsad/ZzBar/releases/download/v1.6.6/ZzBar-1.6.6-AppleSilicon.zip"><img src="https://img.shields.io/badge/%E4%B8%8B%E8%BD%BD-Apple%20Silicon-111111?style=for-the-badge&logo=apple&logoColor=white" alt="下载 Apple Silicon 版"></a>
  <a href="https://github.com/mixsad/ZzBar/releases/download/v1.6.6/ZzBar-1.6.6-Intel.zip"><img src="https://img.shields.io/badge/%E4%B8%8B%E8%BD%BD-Intel%20x86__64-0068B5?style=for-the-badge&logo=intel&logoColor=white" alt="下载 Intel 版"></a>
</p>

macOS 14+ · arm64 / x86_64 两个独立包 · ad-hoc 签名（未公证，首次打开需右键「打开」）。

视觉：环形电量弧 + 顶部电量数字 + 环内 Wi‑Fi + 四点音量档位。项目名与应用显示名统一为 `ZzBar`。

扩展态：**插耳机时 2.5 s 的蓝色耳机动画**。

![面板](docs/assets/panel.png)

深色 / 浅色菜单栏下的五种状态（常规 · 低电量 · 充电 · Wi‑Fi 关闭 · 带 CPU 内存条）：

![图标状态](docs/assets/icons-dark.png)
![图标状态（浅色）](docs/assets/icons-light.png)

---

## 图标怎么读

图标默认按**大号**画（22 pt 画布，macOS 26+ 菜单栏更高时放大到 1.4 倍 = 30.8 pt，老系统维持 1.2 倍 = 26.4 pt），在更高的菜单栏里能顶满；显示器菜单栏更矮时系统会等比缩到放得下为止。觉得太大就在设置页关掉 `Larger icon`，回到 1.0 倍。

一枚 22×22 的图标塞进五组信息，靠位置而不是靠颜色区分：

| 位置 | 含义 |
| --- | --- |
| 环上方缺口 | 电量数字（`76`、`100`、`15`），充电时照样显示数字 |
| 环的颜色 | 白 = 放电，绿 = 正在充电或已插电，红 = ≤20%，黄 = 低电量模式 |
| 环的填充 | 电量百分比，从 7 点方向顺时针走，剩下一段是灰色轨道 |
| 环内 | Wi‑Fi 弧线：3 / 2 / 1 条表示强 / 中 / 弱，斜杠表示未连接或已关闭 |
| 环底四点 | 音量档位 0–4，实心点表示当前档 |
| 环右侧双竖条 | 可选：左 CPU、右内存，从底部往上填充，过高转橙 / 红 |

状态变化（与参考一致）：

- **充电**：整环变绿 + 电量数字，Wi‑Fi 保持正常亮度
- **已插电未充电**：整环变绿、照常显示电量数字（不再画插头）
- **≤ 20%**：环变红，数字同为红
- **低电量模式**：环变黄
- **没有电池的 Mac**：空心环，不显示数字
- **连上耳机**：Wi‑Fi 让位，蓝色耳机 0.24 s 展开、保持到 2.36 s，2.5 s 回到 Wi‑Fi

## 连接耳机

默认输出切到耳机（蓝牙 / AirPods / 有线，按传输类型与名称判断）时，环内的 Wi‑Fi 让位，蓝色耳机按设计稿的六个时间点长出来再收回去，2.5 s 后恢复原状。启动时第一次绑定不算「插入」，不会平白播一次。

![耳机动画（深色）](docs/assets/cue-dark.png)
![耳机动画（浅色）](docs/assets/cue-light.png)

## 面板

面板是**挂在菜单栏下沿的下拉层**，不是跟着鼠标飘的浮窗：点图标时对齐图标展开，图标被挤进溢出区时按 `⌃⌥Z` 会贴着屏幕右上角、从菜单栏底下拉出来，位置和外观完全一致。

自上而下：三行指标（图标 + 粗体标题 + 右对齐百分比 + 蓝色细进度条 + 灰色说明），然后无线局域网 / 电池 / 音量，最后 `自定义` 与 `退出`。文案全部中文：

```
内存      63%   已用 20.14 GB / 32 GB
存储      72%   已用 330.59 GB / 460.43 GB
处理器    54%
──────────────
无线局域网        已连接  ›
电池              76%        电池供电 · 剩余 5 小时 20 分钟
音量  ▬▬▬●▬▬      75%        ›
──────────────
自定义 ⌄                     退出
```

`自定义` 收起成设置页（顶边锚定、跟随内容收放）：电量数字、处理器与内存、大图标、耳机提示动画、动效、登录时启动六行开关，外加 `⌃⌥Z` 提示与版本号。

![设置页](docs/assets/panel-settings.png)

## Wi-Fi 菜单

面板里的 Wi-Fi 行不再跳系统设置，而是拉起一块和系统菜单同款的 Wi-Fi 面板：顶部是标题和开关，下面依次是个人热点、已知网络、其他网络和 `无线局域网设置…`。点网络就能连，加密网络会就地弹密码框。

底板不是纯色：macOS 26 起用系统的 **Liquid Glass**（`NSGlassEffectView`，regular 玻璃 + 深色 tint），背后的壁纸、窗口会模糊透出来，和系统点 Wi-Fi 出来的那块菜单同材质；macOS 14–15 退回 `NSVisualEffectView` 的 popover 材质。

![Wi-Fi 菜单](docs/assets/wifi-menu.png)

- **个人热点**：系统标记为热点的网络（扫到的 iPhone / iPad 热点，或配置里标成热点的同名网络）单独一段，链接图标 + `5G`/`6G` 频段 + 信号条
- **已知网络**：从系统的网络配置里读，连上的那台显示成蓝色圆底
- **其他网络**：二级列表，按信号从强到弱排，带四格信号和锁标
- **状态**：扫描时标题旁有小转圈；连上了会写回主面板和状态栏图标
- **权限**：SSID 名称受定位服务管辖，第一次打开会申请一次授权，拒绝时菜单里直接给跳转入口
- **热点的边界**：系统菜单里「热点关着也一直显示、还带手机电量」的那条是 Continuity / Instant Hotspot，走私有框架，第三方 app 拿不到；这里只能在热点真的在广播、被扫到时显示，电量图标同样没有

## 特性

| 能力 | 说明 |
| --- | --- |
| 单槽位合并 | 一个 `NSStatusItem` 画完三组信息，点开即面板 |
| 事件驱动 | CoreWLAN 事件、CoreAudio 属性监听、IOPS 电源通知；空闲无轮询 |
| 指标按需采样 | CPU / 内存 / 磁盘只在面板打开时采样，2 s 一次 |
| 原生控制 | 开关 Wi‑Fi、拖音量、静音直接作用于系统 |
| Wi‑Fi 菜单 | 复刻系统菜单：扫描、开关、连接、密码输入、跳系统设置 |
| Liquid Glass | 主面板与 Wi-Fi 弹窗底板都用 macOS 26 的 `NSGlassEffectView`，壁纸与窗口在背后模糊透出；低版本退回 popover 材质 |
| 全局热键 | `⌃⌥Z` 呼出面板，菜单栏挤不进去时的兜底 |
| 动效克制 | 面板弹簧转场、数值滚动、进度条过渡，尊重「减弱动态效果」 |
| 耳机动效 | 插入耳机时播放 2.5 s 蓝色动画，波形与设计稿逐帧对齐 |
| 单实例 | 启动时踢掉同 bundle 的其它副本，避免抢 `NSStatusItem`、污染功耗采样 |
| 图标大小 | 标准 22 pt / 大号随菜单栏高度 26.4–30.8 pt，一行开关切换，默认大号 |
| 低占用 | 空闲 0.10% CPU、21 MB 内存（[功耗策略](docs/03-功耗策略.md)） |
| 登录启动 | `SMAppService`，没有 LaunchAgent 残留 |
| 可测 | 采集层与渲染层解耦，24 个单元测试覆盖阈值、格式化、耳机时间轴与网络排序 |

## 快速开始

要求 macOS 14+、Xcode 16+（Swift 6）。

项目根目录已经放好两个独立发布包，解压后把对应的 `.app` 拖进「应用程序」即可：

| 包 | 适用机器 |
| --- | --- |
| `ZzBar-1.6.5-AppleSilicon.zip` | Apple Silicon（M1/M2/M3/M4…） |
| `ZzBar-1.6.5-Intel.zip` | Intel Mac（x86_64） |

两个包都是 ad-hoc 签名（未公证），首次打开若被 Gatekeeper 拦住，右键点解压出来的 `.app` →「打开」确认一次即可。

从源码构建：

```bash
make test    # 单元测试
make app     # 本机架构 -> dist/ZzBar.app
make pair    # 一次产出两个 zip（AppleSilicon / Intel）
make run     # 打包并启动
```

两个包都是同一个版本、同一套功能；Intel 包在 macOS 14/15 上会自动退回 `NSVisualEffectView` 的模糊底板，Liquid Glass 需要 macOS 26+（且该 Intel 机型支持升级到 26）。

启动后按 `⌃⌥Z` 可以立刻看到面板（贴着菜单栏右端展开，不跟随鼠标）。右键图标有：打开面板、显示电量数字、显示 CPU 与内存、耳机动画、动效、登录启动、退出。

调试用环境变量：`ZZBAR_DEBUG_SETTINGS=1` 启动即展开设置页，`ZZBAR_DEBUG_CUE=1` 启动 1 s 后播一次耳机动画，`ZZBAR_DEBUG_WIFI=1` 启动即拉起 Wi-Fi 菜单，`ZZBAR_DEBUG_WIFI_DEMO=1` 再叠一组演示网络（截图用，不走真实扫描）。

> 菜单栏已经排满时，macOS 会把新条目折叠进溢出区，图标可能看不见——`⌃⌥Z` 仍然有效。

## 让它真的省出空间

否则系统三件套还各占一个坑，ZzBar 只是又加了一个图标：

1. 打开 **系统设置 › 控制中心**
2. 把 **Wi‑Fi**、**声音**、**电池** 的「在菜单栏中显示」全部关掉
3. 由 ZzBar 接管这三项，通常能省出 60–90 pt

## 工程结构

```
Sources/
  ZzBarCore/            纯逻辑，可单测，不碰 AppKit
    Model/              BarSnapshot、MetricsState、HeadphoneCue
    Services/           SystemMonitor、WiFiMonitor、VolumeMonitor、BatteryMonitor、SystemMetricsMonitor
    Format/             DisplayFormat：百分比、容量、剩余时间等文案
  ZzBar/                AppKit + SwiftUI 外壳
    App/                AppDelegate、IconExporter（--export-icons）
    Status/             StatusItemController、BarImageRenderer（环形图标绘制）
    Panel/              PanelWindow、PanelController、PanelRootView、Theme、Controls
    Settings/           Preferences、LaunchAtLogin
Tests/ZzBarCoreTests/   20 个用例
```

细节见 [架构与数据流](docs/01-架构与数据流.md)、[动效规范](docs/02-动效规范.md)、[功耗策略](docs/03-功耗策略.md)、[构建与发布](docs/04-构建与发布.md)、[排错](docs/05-排错.md)。

## 实测占用

Apple Silicon · macOS 27.2.1，release 构建，用 `ps` 的累计 CPU 时间做 45–60 s 差分（`bash scripts/energy_probe.sh`，比 `top` 快照稳）：

| 场景 | CPU | 内存 |
| --- | --- | --- |
| 空闲（面板关闭） | 0.10% | 21 MB |
| 面板打开、静止 | 0.1–0.3% | 22 MB |

0.04% 那种数字只有 `top` 快照偶尔能采到；这份表是可复现的口径。

## 已知限制

- 菜单栏图标受系统控制：条目被折叠时无法从代码层面强制显示，只能靠 `⌃⌥Z` 兜底。
- SSID 需要定位权限，未授权时面板显示 `Connected` 而不是网络名。
- 视觉是复刻，不是原版二进制。设计稿只给了「插上耳机」这一面，断开耳机不播动画（没有自创第二个动画）。
- 参考里的「刘海网速胶囊」已按要求移除，菜单栏只保留一个环形图标。

## 许可

MIT，见 [LICENSE](LICENSE)。
