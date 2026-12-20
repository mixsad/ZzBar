# ZzBar

macOS 菜单栏一枚环形图标，把 **Wi‑Fi、音量、电池**（可选 CPU / 内存）三件套合并进同一个槽位，点开是和系统材质一致的下拉面板。

<p>
  <a href="https://github.com/mixsad/ZzBar/releases/download/v1.6.8/ZzBar-1.6.8-AppleSilicon.zip"><img src="https://img.shields.io/badge/Apple%20Silicon-1.6.8-Black?style=for-the-badge&logo=apple&logoColor=white" alt="下载 Apple Silicon 版"></a>
  <a href="https://github.com/mixsad/ZzBar/releases/download/v1.6.8/ZzBar-1.6.8-Intel.zip"><img src="https://img.shields.io/badge/Intel-1.6.8-0068B5?style=for-the-badge&logo=intel&logoColor=white" alt="下载 Intel 版"></a>
</p>

**macOS 14+** · arm64 / x86_64 两个独立包 · ad-hoc 签名

---

## 图标是什么

22 pt 环形图标靠**位置**而不是颜色塞下五组信息，在菜单栏上第一眼就能读到状态：

| 位置 | 含义 |
| --- | --- |
| 顶部缺口里的数字 | 电量（`76`、`15`），充电照常显示 |
| 环的颜色 | 白 = 放电，绿 = 充电/已插电，红 = ≤20%，黄 = 低电量模式 |
| 环的填充弧 | 电量百分比，从左上角（0%）沿左侧向下经底部走到右上角（100%） |
| 环内 | Wi‑Fi 弧线：3 / 2 / 1 条 = 强 / 中 / 弱，斜杠 = 未连或关闭 |
| 环底四点 | 音量 0–4 档 |
| 环右侧双竖条 | **可选**：左 CPU、右内存，从底部往上填充 |

![图标状态（深色菜单栏）](docs/assets/icons-dark.png)
![图标状态（浅色菜单栏）](docs/assets/icons-light.png)

图标默认**大号**（22 pt 画布 × 菜单栏高度自适应：macOS 26+ 约 30.8 pt，老系统约 26.4 pt）。设置页关掉 `大图标` 回标准 22 pt。

### 耳机提示动画

默认输出切到耳机（蓝牙 / AirPods / 有线）时，环内 Wi‑Fi 让位，蓝色耳机 0.24 s 展开、保持到 2.36 s、2.5 s 恢复原状。启动时第一次绑定不算「插入」，不会平白播一次。

![耳机动画（深色）](docs/assets/cue-dark.png)
![耳机动画（浅色）](docs/assets/cue-light.png)

---

## 点开是面板

挂在菜单栏图标正下方，不跟随鼠标飘。自上而下三行指标 → 无线局域网 / 电池 / 音量 → 自定义 / 退出：

![面板](docs/assets/panel.png)

### 指标行

- **内存 / 存储**：标题 + 右对齐百分比 + 蓝色进度条 + 灰色"已用 X / Y"说明
- **处理器**：只有标题 + 百分比 + 进度条（没有说明文案）
- 只在面板打开时采样，2 s 一次

### 无线局域网

跳系统 Wi‑Fi 面板，而是拉起一块同款材质的 Wi‑Fi 菜单：

![Wi-Fi 菜单](docs/assets/wifi-menu.png)

- 顶部开关 + 个人热点 + 已知网络 + 其他网络
- 点网络直接连，加密网络就地弹密码框
- 扫描时标题旁有转圈，连上写回主面板和状态栏图标
- SSID 读取受定位权限管辖，拒绝时面板给跳转入口

### 音量

直接在面板里拖滑杆或静音，作用于系统音频设备。

### 设置页

点底部 `自定义` 收起：电量数字、处理器与内存、大图标、耳机提示动画、动效、登录时启动，外加 `⌃⌥Z` 提示与版本号：

![设置页](docs/assets/panel-settings.png)

---

## 底板材质

| 系统 | 材质 |
| --- | --- |
| macOS 26+ | **Liquid Glass**（`NSGlassEffectView`）——壁纸在背后模糊透出，和系统 Wi‑Fi 菜单同材质；深色叠深色 tint 保证白字可读，浅色叠 8% 白色 tint 让文字有稳定对比度 |
| macOS 14 / 15 | 自动退回 `NSVisualEffectView` popover 模糊材质 |

禁止用 SwiftUI `.shadow` 包裹玻璃（会触发离屏栅格化导致玻璃变成不透明矩形），窗口阴影交给 `NSWindow.hasShadow` + 圆角裁切。

---

## 特性

| 能力 | 说明 |
| --- | --- |
| 单槽位合并 | 一个 `NSStatusItem` 画完三组信息，点开即面板 |
| 事件驱动 | CoreWLAN 事件、CoreAudio 属性监听、IOPS 电源通知；空闲零轮询 |
| 指标按需采样 | CPU / 内存 / 磁盘只在面板打开时采样 |
| 原生控制 | 开关 Wi‑Fi、拖音量、静音直接作用于系统 |
| Wi‑Fi 菜单 | 复刻系统菜单：扫描、开关、连接、密码输入、跳系统设置 |
| Liquid Glass | macOS 26+ 玻璃底板，壁纸与窗口在背后模糊透出 |
| 浅色 / 深色 | 所有颜色动态适配（`NSColor` appearance callback），浅色玻璃 8% tint 保证文字对比度 |
| 全局热键 | `⌃⌥Z` 呼出面板，菜单栏挤不进去时的兜底 |
| 单实例 | 启动踢掉同 bundle 其它副本，避免抢 `NSStatusItem`、污染功耗采样 |
| 登录启动 | `SMAppService`，没有 LaunchAgent 残留 |
| 可测 | 采集层与渲染层解耦，24 个单元测试覆盖阈值、格式化、耳机时间轴与网络排序 |

### 实测占用

Apple Silicon · macOS 27，release 构建，`ps` 差分 45–60 s 采样：

| 场景 | CPU | 内存 |
| --- | --- | --- |
| 空闲（面板关闭） | ~0.10% | ~21 MB |
| 面板打开静止 | 0.1–0.3% | ~22 MB |

---

## 安装

两个独立发布包，解压后把对应 `.app` 拖进「应用程序」：

| 包 | 架构 | 适用机器 |
| --- | --- | --- |
| `ZzBar-1.6.8-AppleSilicon.zip` | arm64 | Apple Silicon（M1/M2/M3/M4…） |
| `ZzBar-1.6.8-Intel.zip` | x86_64 | Intel Mac |

首次打开若被 Gatekeeper 拦住（ad-hoc 签名），右键 `.app` →「打开」确认一次。

从源码构建：

```bash
make test       # 单元测试
make app        # 本机架构 -> dist/ZzBar.app
make pair       # 一次产出两个 zip
make run        # 打包并启动
```

启动后按 `⌃⌥Z` 立刻弹出面板。菜单栏排满时 macOS 会折叠条目进溢出区，`⌃⌥Z` 仍然有效。

---

## 让它真的省出空间

否则系统 Wi‑Fi / 声音 / 电池还各占一个坑，ZzBar 只是又加了一个图标：

1. **系统设置 › 控制中心**
2. 把 **Wi‑Fi**、**声音**、**电池** 的「在菜单栏中显示」关掉
3. 由 ZzBar 接管三项，通常省出 60–90 pt

---

## 工程结构

```
Sources/
  ZzBarCore/            纯逻辑，可单测，不碰 AppKit
    Model/              BarSnapshot、MetricsState、HeadphoneCue
    Services/           SystemMonitor、WiFiMonitor、VolumeMonitor、BatteryMonitor
    Format/             DisplayFormat：百分比、容量、剩余时间等文案
  ZzBar/                AppKit + SwiftUI 外壳
    App/                AppDelegate、IconExporter
    Status/             StatusItemController、BarImageRenderer（环形图标绘制）
    Panel/              PanelController、PanelRootView、Theme、WiFiPopupController
    Settings/           Preferences、LaunchAtLogin
Tests/ZzBarCoreTests/   24 个用例
```

---

## 许可

MIT，见 [LICENSE](LICENSE)。
