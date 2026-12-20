# Changelog

本项目遵循 [语义化版本](https://semver.org/lang/zh-CN/)。

## [1.6.8] - 2026-12-21

环形电量弧按实际电量映射，并统一起点方向。

### 修复

- 充电 / 插电时绿色圆环不再铺满整圈，改为按实际电量比例填充
- 电量弧不再按 360° 整圈计算（会被顶部 120° 缺口吃掉一段，导致比例错误、
  左右出现空段），改为沿可见轨道（240°）映射
- 所有状态的电量弧统一从左上角（10 点缺口端，0%）出发，沿左侧向下经底部
  走到右上角（2 点缺口端，100%）

## [1.6.7] - 2026-12-18

修复空闲时占满单核的耗电问题。

### 修复

- 菜单栏图标监听的 `effectiveAppearance` KVO 回调无条件 `force` 重绘：
  给状态栏按钮赋 `image` 会触发 AppKit 重新布局，进而再次触发 KVO，
  形成自激循环，空闲也持续以高帧率重绘图标、占满一个核心。
  现在只在解析后的 `aqua` / `darkAqua` 真正翻转时才重画

## [1.6.6] - 2026-12-17

修复浅色玻璃上小字可读性不足与音量行对齐问题。

### 修复

- 浅色玻璃上浮层的小字（内存/存储已用量、电池剩余时间、sectionLabel、
  频段标签、版本号）对比度不够：浅色玻璃从完全透明改为 8% 白色 tint，
  底下壁纸依然可见但文字有稳定底色；浅色二级/三级文字进一步加深
- 音量行的 Chevron 停在中间、与无线局域网那行不对齐：HStack 缺少 Spacer，
  补上后百分比与 Chevron 被推到最右侧，跟其他行一致

## [1.6.5] - 2026-12-15

修复面板玻璃、Wi‑Fi 弹窗与外观跟随的一批问题。

### 修复

- Wi‑Fi 弹窗点屏幕其他位置无法收起：改为等应用失活后关闭，不再被
  "定位授权未决定"的状态卡住
- 主面板第二次弹出玻璃发灰：在挂载 `NSGlassEffectView` 之前先恢复窗口 `alpha = 1`
- 主面板玻璃不透明且外圈有阴影晕染：去掉会触发离屏栅格化的 SwiftUI `.shadow`，
  改用窗口原生阴影并裁切圆角
- Wi‑Fi 弹窗每次弹出重建玻璃内容、关闭时释放，去掉窗口级 alpha 淡入

### 变更

- 面板、Wi‑Fi 弹窗、密码浮层、滑杆与开关跟随系统浅色/深色；浅色使用系统玻璃原色
  （不再叠白色 tint），深色保留深色着色
- 大号菜单栏图标按菜单栏高度自适应：macOS 26+ 约 30.8 pt，老系统维持 26.4 pt

## [1.6.4] - 2026-12-14

修复深色菜单栏上图标只剩一个绿色环、Wi‑Fi 与音量都看不见的问题。

### 修复

- 菜单栏图标的明暗改为跟随状态栏按钮的 `effectiveAppearance`，不再使用
  `NSApp.effectiveAppearance`：Liquid Glass 菜单栏会随壁纸变深，系统仍是浅色模式时
  旧逻辑会把 Wi‑Fi 弧线、音量四点与电量数字画成黑色，落在深色菜单栏上不可见
- 监听按钮外观变化，主题或壁纸导致菜单栏明暗切换时立即重绘，不再沿用旧配色

## [1.6.3] - 2026-12-14

修复主面板第一次弹出时 Liquid Glass 发灰、像一块不透明矩形的问题。

### 修复

- 玻璃底板不再参与 SwiftUI 的缩放/透明度入场动画，避免 `NSGlassEffectView`
  在第一帧采样到错误的背面；改为内容淡入、玻璃常显
- `PanelController` 等窗口定位到菜单栏之后再挂载 `NSHostingView`，每次弹出重建、
  关闭时释放，避开 macOS 26.2+ 对透明无边框窗口玻璃背面缓存的问题
- 移除窗口级 alpha 淡入，避免玻璃在 `alpha = 0` 时被合成器缓存

### 变更

- 应用显示名、右键菜单与悬停提示统一为 `ZzBar`，移除旧名称引用

## [1.6.2] - 2026-12-13

双架构发布：Apple Silicon 与 Intel 各自独立成包。

### 构建

- `scripts/build_app.sh` 支持 `ARCH=host|arm64|x86_64|universal` 与 `APP_SUFFIX`，
  单架构构建会校验 `lipo -archs`
- 新增 `scripts/build_pair.sh` / `make pair`：一次产出
  `ZzBar-1.6.2-AppleSilicon.zip` 与 `ZzBar-1.6.2-Intel.zip`（项目根目录）
- Intel 版 `--arch x86_64` 交叉编译，`LSMinimumSystemVersion` 仍为 14.0；
  macOS 14/15 上 Liquid Glass 自动退回 `NSVisualEffectView`
- README、`docs/04` 补双架构产物与 Rosetta 冒烟测试说明

## [1.6.1] - 2026-12-13

主面板也换成 Liquid Glass。

### 变更

- `PanelRootView` 的纯色底（`#292929`）换成 `GlassPlate`（13 pt 圆角、tint 0.55），
  和 Wi-Fi 弹窗同一块材质；设置页叠在同一张玻璃上
- 删掉不再使用的 `ZTheme.panelFill`
- `docs/assets/panel.png`、`panel-settings.png` 按玻璃版重拍

## [1.6.0] - 2026-12-13

Wi-Fi 弹窗换成系统的 Liquid Glass 材质。

### 新增

- `GlassPlate`：macOS 26+ 用 `NSGlassEffectView`（regular、16 pt 圆角、深色 tint），
  背后壁纸与窗口模糊透出，和系统点 Wi-Fi 出来的菜单同材质；macOS 14–15 退回
  `NSVisualEffectView` 的 popover 材质
- 弹窗去掉原来的 `#282828` 纯色填充，保留 1 px 高光描边与投影
- `ZZBAR_DEBUG_WIFI_DEMO=1`：截图用演示网络（不走真实扫描，不需要定位授权）

### 验证

- 弹窗静置 10 s CPU 增量 0，phys_footprint 21 MB；截图见 `docs/assets/wifi-menu.png`

## [1.5.4] - 2026-12-13

界面文案全部改成中文。

### 变更

- 面板：`内存` / `存储` / `处理器` / `无线局域网` / `电池` / `自定义` / `退出`，
  说明行改成「已用 20.9 GB / 32 GB」「充电中 · 还有 36 分钟充满」「电池供电 · 剩余 5 小时 20 分钟」
- 设置页：电量数字、处理器与内存、大图标、耳机提示动画、动效、登录时启动；登录项授权提示改成中文
- Wi-Fi 菜单：`无线局域网` / `个人热点` / `已知网络` / `其他网络` / `无线局域网设置…`，
  密码浮层「请输入“xxx”的密码」、`取消` / `加入`、定位提示与按钮也全部中文
- 右键菜单与悬停提示同步中文；`docs/assets` 截图按中文界面重拍

## [1.5.3] - 2026-12-13

菜单栏图标的垂直重心对齐系统图标。

### 调整

- 整枚图形统一上移 1.6 pt（`BarImageRenderer.glyphOffsetY`），不再显得往下坠
- 环内 Wi‑Fi 从 `y = 14.55` 提到环心 `13.85`，落在图标水平中线上
- 文档补充这条几何约束：再上移会被 22 pt 状态项裁掉环底

## [1.5.2] - 2026-12-13

修充电态的图标：不再盖住信息。

### 修复

- 充电时顶部缺口恢复显示电量数字，去掉闪电（绿环已经表示"接着电源"）
- 充电时环内 Wi-Fi 不再压到 45% 透明度，和其它状态一样亮

## [1.5.1] - 2026-12-13

对齐系统 Wi-Fi 菜单的「个人热点」分组。

### 新增

- `WiFiNetworkInfo.isPersonalHotspot` / `bandLabel`：扫描结果带上热点标记和 `5G`/`6G` 频段；
  标记来源是 `CWNetwork` 的私有 `isPersonalHotspot` + 配置里同名热点 profile（`hotspotSSIDs()`）
- 菜单新增 `Personal Hotspot` 段（在 `Known Network` 之上）：灰色圆底链接图标、名称、频段、四格信号，
  已知 / 其他网络分组里不再重复出现热点

### 说明

- 系统菜单里「热点关着也一直显示、带手机电量」的条目由 Continuity / Instant Hotspot 提供，属私有能力，
  第三方 app 拿不到；ZzBar 只在热点真实广播、被扫到时显示该分组

## [1.5.0] - 2026-12-13

点面板里的 Wi-Fi 行，现在弹出的是复刻系统的那块 Wi-Fi 菜单，不再是直接跳"系统设置"。

### 新增

- `WiFiBrowser`（ZzBarCore）：CoreWLAN 主动扫描、开关 Wi-Fi、连接/断开、读取已知网络；
  扫描结果按 SSID 去重只留最强 AP，并按信号排序
- Wi-Fi 弹窗：标题 + 开关、`Known Network`、`Other Networks`（二级列表）、`Wi-Fi Settings…` 四段，
  尺寸、圆角、行高、字号、悬停高亮都对着系统菜单做
- 连接能力：开放网络直接连；未知的加密网络弹密码框（`SecureField`，回车即连，Esc 取消）；
  已知网络先让系统用钥匙串里的密码试一次，失败再问
- `LocationGate`：读取 SSID 名称需要定位授权，第一次打开弹窗时申请一次；
  没授权时菜单里给一条提示 + 跳"定位服务"的按钮
- `PanelActions.showWiFiMenu`：Wi-Fi 行改为拉起弹窗

### 说明

- 弹窗贴在菜单栏下沿、和主面板同一个锚点；点外面 / Esc 关闭
- 扫描只在弹窗打开时进行，关掉就停，不常驻射频扫描（[功耗策略](docs/03-功耗策略.md)）
- 系统菜单里的"个人热点"分组没有做：CoreWLAN 拿不到"这台机器配对的 iPhone"这层信息
- 密码框需要键盘焦点，所以弹窗打开时会短暂激活本 App，关闭后焦点还给原来的 App

## [1.4.2] - 2026-12-13

修状态栏图标"黑字黑底"：深色菜单栏上电量数字、Wi‑Fi 和刻度几乎看不见。

### 修复

- `StatusItemController.renderAppearance()`：菜单栏按钮的 `effectiveAppearance` 是 `vibrantLight / vibrantDark`
  这类材质外观，直接拿去画图会把 `labelColor` 解析成纯黑或纯白。现在统一映射到基础外观
  （`aqua` / `darkAqua`）再渲染，深色栏出白字、浅色栏出黑字
- 缓存键也换成同一个外观名，切换明暗时不会因为键没变而漏重绘
- 顺带确认 26.4 pt 大号图标并没有被状态项裁切，之前看到的"数字被切"其实是黑字贴在黑栏上

### 说明

- 纯绘画层修复，图标几何、配色、面板、动效都没有改动

## [1.4.1] - 2026-12-13

去掉充电时的绿色插头，改用整环绿色表达"插着电"。

### 变更

- `BarImageRenderer`: `fillColor` 改为 `charging || isPluggedIn` 都取 `.systemGreen`，已插电未充电时同样铺绿
- 删除 `powerplug.fill` 分支：插电但没在充电时回到电量数字（`showBatteryNumber` 决定显示与否）
- 低电量模式的黄色判定排除插电状态，避免绿/黄打架
- `--export-icons` 新增 `plugged` 状态预览，`icons-*.png` 变 6 格（常规 / 插电 / 充电 / 低电 / 断网 / 带负载条）

### 说明

- 充电时仍保留闪电，用来区分"正在充"和"插着但没充"；两者环都是绿的
- 插头从未参与点击/菜单逻辑，纯属图标层

## [1.4.0] - 2026-12-13

菜单栏图标可以放大了。

### 新增

- `BarImageRenderer.Configuration.scale`：画的时候仍用 22 pt 逻辑坐标，交给 CG 缩放，几何常量一个没动
- 大号 `1.2×`（26.4 pt），在 32 pt 的刘海菜单栏里顶满；矮菜单栏由系统等比缩到放得下
- 偏好 `zzbar.largerIcon`（默认开）+ 设置页 `Larger icon` 一行，设置页 6 行、`minHeight` 172 → 196
- `--export-icons` 默认按大号导出，`docs/assets/icons-*.png` 同步更新

### 说明

- 图标是矢量重绘而不是放大位图，放大后数字与弧线仍然锐利
- 关掉开关回到 22 pt，和 1.3.x 完全一致

## [1.3.1] - 2026-12-13

面板从「跟着鼠标的浮窗」改成**挂在菜单栏下沿的下拉层**。

### 变更

- `PanelController.attachedFrame(button:)`：卡片顶端固定到菜单栏底部（4 pt 缝），水平优先对齐状态项图标，图标被折叠时贴屏幕右端
- `⌃⌥Z` 不再在鼠标位置弹出，改为与点图标同一位置（屏幕右上角、菜单栏下）
- 展示时不再 `NSApp.activate(ignoringOtherApps:)`，下拉面板不抢当前应用的焦点
- `docs/assets/panel.png` 换成新的贴栏截图

## [1.3.0] - 2026-12-13

按要求**移除刘海网速胶囊**。菜单栏回到「只有一枚环形图标」，扩展态只保留耳机动画。

### 移除

- `NotchSpeedController`、`NotchSpeedPanel`、`NotchBackdropView`、`NotchContentView` 与整个 `Sources/ZzBar/Notch/`
- `NetworkSpeedMonitor`（`getifaddrs` 差分采样）
- `NotchVisibilityTracker`（显示/收起状态机）及其 5 条单测
- `DisplayFormat.speedText` 与单位测试
- 偏好键 `zzbar.showNetworkSpeed` 与设置页第五行「Network speed」
- 右键菜单 `Show network speed`
- 睡眠/锁屏时对刘海浮层的暂停/恢复调用
- `--export-icons` 的 `notch-panel.png` 产物

### 变更

- 设置页从 6 行回到 5 行，`minHeight` 196 → 172
- 版本 1.2.0 → 1.3.0（用户可见功能被去掉，按「不兼容变更之前的小版本」处理）
- 文档同步：README 去掉胶囊两节与其配图，docs/01 只留耳机支线，docs/02 删掉抽屉动效行，docs/03 更新实测表，docs/05 删掉抽屉排查段

### 实测

| 场景 | CPU | 内存 |
| --- | --- | --- |
| 空闲（面板关闭） | 0.10% | 21 MB |
| 面板打开、静止 | 0.1–0.3% | 22 MB |

### 测试

- 20 个用例全绿（`HeadphoneCueTests` 6 条 + 其余 14 条）

## [1.2.0] - 2026-12-13

补上参考稿里出现过、1.1.0 还没做的两个扩展态：**刘海网速胶囊**、**连接耳机 2.5 s 动画**。

### 新增

- **刘海网速胶囊**：屏幕上沿中间下拉一块只有下两角是圆角的黑色抽屉，绿 ↓ 下载 / 蓝 ↑ 上传，单位 `K / M / G`
  - `NetworkSpeedMonitor`：`getifaddrs` 读 `en*` / `pdp_ip*` 的字节计数做差分，`utun` 不参与；计数器回绕按 0 处理
  - `NotchVisibilityTracker`：≥ 120 KB/s 立刻露出，安静 6 次采样且已显示满 4 次才收起（带最短停留，避免阈值附近闪）
  - `NotchSpeedController`：borderless + nonactivating + 点击穿透，`level = mainMenu + 3`，跟随鼠标所在屏幕、贴顶居中，宽度 `max(240, 刘海宽 + 88)`
  - 抽屉画面**不用 SwiftUI**：`NotchContentView` 自绘 `NSAttributedString` + 缓存箭头，字符串不变不重绘
- **耳机 2.5 s 动画**：`HeadphoneCue`（0.24 s 展开、保持到 2.36 s、2.5 s 收完，easeOutCubic + 轻微过冲）；`VolumeMonitor.onHeadphonesConnected` 只在「换成耳机」时触发；`StatusItemController` 用 30 fps 定时器跑完即销毁
- 设置页从 4 行扩到 6 行（新增 `Network speed`、`Headphone cue`），`minHeight` 148 → 196
- 右键菜单新增 `Show network speed`、`Headphone cue`
- `--export-icons` 追加耳机六帧 `bar-cue{004,010,024,120,236,250}-*.png` 与真实尺寸的 `notch-panel.png`
- 调试开关 `ZZBAR_DEBUG_CUE=1`：启动 1 s 后播一次耳机动画

### 变更

- `WiFiMonitor` 事件入口统一走 `requestRefresh()`：普通事件 2 s 合并、链路质量 10 s 一次。`linkQualityDidChange` 在信号抖动时一秒来好几次，每次都跨进程读 `rssi / rate / channel`，是空闲 CPU 的主要来源
- `AppDelegate` 启动时踢掉同 bundle 的其它副本（多开会抢 `NSStatusItem`，还会污染功耗采样）

### 修复

- 抽屉背景不显色：`NSHostingView` 透明 + `layer.backgroundColor` 未就绪 → 改自绘 `NSView.draw(_:)`
- 抽屉被裁在菜单栏下沿：窗口 level 从 `.statusBar + 1` 提到 `mainMenu + 3`
- 抽屉文字不显示：`NSHostingView` 的 frame 取自尚未布局的 `contentLayoutRect`（0 尺寸）→ 先给容器设 frame
- 胶囊在阈值附近闪烁：显示状态机加最短停留 + 更长的安静判定

### 实测

Apple Silicon · macOS 27.2.1，release 构建，`ps -o cputime` 45–60 s 差分（比 `top` 快照稳）：

| 场景 | CPU | 内存 |
| --- | --- | --- |
| 网速胶囊关 | 0.10% | 21 MB |
| 胶囊开、收起 | 0.18% | 21 MB |
| 胶囊开、显示中 | 0.27% | 21 MB |
| 面板打开、静止 | 0.1–0.3% | 22 MB |

把抽屉从 SwiftUI 换成自绘、并把 Wi‑Fi 事件合并之后，「胶囊常显」从 0.6% 量级降到 0.27%。

### 测试

- 新增 `SpeedAndCueTests`（含 `NotchVisibilityTests`）：网速文案单位、耳机时间轴单调性与边界、胶囊显示/收起/最短停留/不抖
- 合计 27 个用例

## [1.1.0] - 2026-12-13

视觉改为环形电量设计：上一版自创的「胶囊 + 三枚符号」全部下线。

### 变更

- 菜单栏图标重画成 22×22 的**环形电量**：环的填充从 7 点顺时针走，顶部缺口放电量数字，环内是 Wi‑Fi 弧线，环底四点是音量档位
- 状态语义对齐参考：充电（绿环 + 闪电 + Wi‑Fi 变暗）、已插电未充电（绿环 + 插头）、≤20%（红环红字）、低电量模式（黄）、无电池（空心环）、Wi‑Fi 断开（斜杠）
- 可选环右侧双竖条：左 CPU、右内存，过高转橙 / 红
- 面板改为行式布局：`Memory` / `Storage` / `CPU` 三行（图标 + 粗体标题 + 右对齐百分比 + 蓝色细进度条 + 灰色说明），接 `Wi-Fi` / `Battery` / `Volume` 三行，底部 `Customize ⌄` 与 `Quit`
- 配色按参考截屏实测：面板 `#292929`、强调蓝 `#0A84FF`、轨道 ≈ 白 28%、主文本 94% 白、辅文本 56% 白
- 面板文案全英文，逐字对齐参考（`20.14 GB of 32 GB used`、`On battery · 5 h 20 min left`、`Plugged in · Not charging`）
- 设置页改成 4 个开关（电量数字 / CPU 与内存 / 动效 / 登录启动）+ `⌃⌥Z` 提示 + 版本号
- 应用显示名统一为 `ZzBar`（bundle 仍为 `ZzBar.app`，`com.innerai.zzbar` 不变）
- `--export-icons` 改为导出 `bar-{idle,charging,low,off,load}-{Aqua,DarkAqua}.png`

### 新增

- `SystemMetricsMonitor`：`host_processor_info` 差分算 CPU、`host_statistics64` 算内存、`attributesOfFileSystem` 算磁盘；**无定时器**，只在面板打开时被 2 s 定时器调用
- `MetricsState` 进入 `BarSnapshot`，参与 `Equatable` 合并
- 面板翻页时窗口跟随收放（主面板 351 pt ↔ 设置页 218 pt），锚定顶边、0.18 s easeOut
- 开发用 `ZZBAR_DEBUG_SETTINGS=1`：启动即展开设置页，方便出文档截图

### 移除

- 胶囊底、悬停展开、`BarStyle` 布局选择、面板里的三张卡片与电池详情卡

### 修复

- `NSHostingView.fittingSize` 会回读当前窗口尺寸，导致设置页留下大片空白——改用没有 frame 的探针视图量理想高度
- 两页同处一个 `ZStack` 时隐藏页仍参与布局，把高度撑到主面板尺寸——改为只渲染当前页

### 实测

Apple Silicon · macOS 27.2.1，30 s 采样：

- 空闲（面板关闭）：CPU 平均 0.04%（0.0–0.3%），内存 24 MB
- 面板打开、静止：CPU 平均 0.01%（2 s 采样 CPU/内存/磁盘），内存 24 MB

## [1.0.0] - 2026-12-13

### 新增

- 单一菜单栏条目，合并 Wi‑Fi 信号、音量、电池电量三组信息
- 两种菜单栏布局：胶囊（带底色与百分比）、仅图标（模板图，随明暗反色）
- 控制面板：Wi‑Fi 开关与频段/信号/速率、音量滑杆与静音、电池环形电量/剩余时间/循环次数/健康度
- 偏好覆盖层：布局切换、电量百分比、悬停展开、界面动效、登录时启动、热键提示
- 右键菜单：打开面板、布局、百分比、动效、登录启动、退出
- `⌃⌥Z` 全局热键，菜单栏条目被折叠时仍可呼出面板
- 登录时启动（`SMAppService`）
- 事件驱动采集：CoreWLAN 事件、CoreAudio 属性监听、IOPS 电源通知；350 ms 合并窗口
- 睡眠/锁屏自动暂停采集，唤醒/解锁后主动刷新
- `--export-icons` 导出菜单栏图标预览（明暗 × 布局 × 充电态）

### 工程

- SwiftPM 双 target：`ZzBarCore`（可测）+ `ZzBar`（AppKit/SwiftUI）
- 15 个单元测试：信号/音量/电量阈值、文案格式化、事件合并
- 文档：架构与数据流、动效规范、功耗策略、构建与发布、排错
- 脚本：`build_app.sh`、`dev_run.sh`、`energy_probe.sh`
- CI：macOS runner 上 `swift build` + `swift test` + 打包校验
