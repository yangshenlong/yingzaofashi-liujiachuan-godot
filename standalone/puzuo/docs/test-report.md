# 测试报告（v0.0.4）

日期：2026-12-28。分支 `feature/mobile-v0.0.4`，基于远端 `d548367`（v0.0.3，榫卯与承昂构造修订）。

## 先说清楚测了什么、没测什么

| 类别 | 状态 | 说明 |
| --- | --- | --- |
| 实机测试 | **未做** | 手边没有 Android 手机、平板、iPhone 或 iPad，也没有连接任何设备。交付的 arm64 安装包没有在任何设备上运行过。 |
| 模拟器测试 | **已做** | Android 14（API 34）x86_64 模拟器，WHPX 硬件加速，无窗口运行，用 `adb` 注入真实的触摸、滑动与按键事件。手机规格（Pixel 6：1080×2400，420 dpi，短边约 65 mm）与平板规格（Pixel Tablet：2560×1600，320 dpi，短边约 127 mm）各一台。iOS 没有模拟器（需要 macOS）。 |
| 自动化测试（合成事件） | **已做，全部通过** | 在 Windows 桌面窗口中运行真实的应用，由脚本注入合成的鼠标、键盘、触摸事件，走与真人操作完全相同的输入路径。覆盖双指手势等模拟器发不出的输入。 |
| 构建与包校验 | **已做** | Windows 可执行文件、Android 调试包与 Release 测试包、AAB、iOS Xcode 工程均已产出并校验。 |
| 运行截图 | **已做** | 见 `screenshots/`。`phone_*`、`phoneL_*`、`tablet_*` 是桌面窗口模拟手机、平板尺寸与像素密度的运行画面；`emulator_*` 是模拟器上 `adb screencap` 的真实系统截图。**都不是实机截图**。 |

凡是依赖真实硬件的结论——帧率、发热、耗电、真实手指的舒适度、各厂商系统与旧版 Android 的表现、刘海与系统手势的实际表现、iOS 上的一切——**本报告都没有数据**，列在 [known-issues.md](known-issues.md) 里待实机确认。

## 环境

| 项 | 值 |
| --- | --- |
| 操作系统 | Windows 10.0.26300 x64 |
| 显卡 | NVIDIA GeForce RTX 3060 Laptop GPU，OpenGL 3.3 兼容渲染；模拟器借用同一块显卡（`-gpu host`） |
| 引擎 | Godot 4.8 stable `4.8.stable.official.6b1d9928d` |
| 导出模板 | 官方 4.8 stable，SHA512 `1a9f1180…69f7e307`（与官方清单核对一致） |
| JDK | 17 |
| Android SDK | build-tools 35.0.0 与 36.1.0、platforms android-36、platform-tools、cmdline-tools、NDK 29.0.14206865、CMake 3.22.1 |
| Gradle | 8.14.5 分发包（官方 SHA256 核对一致）、Android Gradle Plugin 8.13.2 |
| 模拟器 | Android Emulator 37.3.10，系统镜像 `system-images;android-34;default;x86_64` |
| 屏幕 | 1920×1080，96 dpi |

## 结果

### 自动化测试

| 测试 | 布局 | 窗口 / 模拟密度 | 结果 |
| --- | --- | --- | --- |
| `tools/input_test.gd` 鼠标键盘回归 | Windows 桌面 | 1280×800 | `QA_END count=3391 failed=0`；`MOUSE_DONE checks=931 failures=0`；`JOINTS_OK study=5 pick_points=7 placement_actions=48`；`ANGLE_CASES 12 FIT_EVENTS 588` |
| `tools/touch_test.gd` 触摸专项 | 手机 | 1280×576，强制 236 dpi，短边约 62 mm | `TOUCH_DONE profile=phone fits=46 checks=1308 failures=0` |
| `tools/touch_test.gd` 触摸专项 | 平板 | 1600×960，强制 152 dpi，短边约 160 mm | `TOUCH_DONE profile=tablet fits=46 checks=1218 failures=0` |
| `tools/touch_test.gd` 触摸专项 | 大屏手机（20:9） | 1440×648，强制 236 dpi | `TOUCH_DONE profile=phone fits=46 checks=1308 failures=0` |
| 文案缺字审计（含在触摸测试内） | 三者 | — | `TEXT_AUDIT missing=0` |

**桌面端零回归**：把远端 `d548367`（v0.0.3）原样解包，运行它自带的 `input_test.gd`，得到 `JOINTS_OK study=5 pick_points=7 placement_actions=48`、`MOUSE_DONE 931/0`、`ANGLE_CASES 12 FIT_EVENTS 588`、`QA_END 3391/0`——与本分支的四项计数**完全一致**。

第四套是大屏手机配置（窗口 1440×648），检查数与第一套手机相同，用来确认讲解卡在更宽的屏幕上落到侧剖窗右侧、不压模型。

### 模拟器测试

两台模拟器各安装一个 x86_64 的调试包（从同一工程导出，仅用于模拟器；交付包是 arm64）。先手动用 `adb` 逐步驱动并逐步截图，确认每个操作的坐标与效果；随后把同样的步骤写进 `tools/emulator_test.ps1`，脚本在每一步后核对四件事：进程存活、画面为横屏、画面在该变化的步骤里确实变了（截图哈希不同）、logcat 里没有 Godot 错误或崩溃。最终一轮：`EMULATOR profiles=2 checks=51 failures=0 retries=0`，手机规格 12 步、平板规格 6 步，截图在 `build/emulator/`。下表是两种规格合计覆盖到的操作：

| 步骤 | 手机规格 | 平板规格 |
| --- | --- | --- |
| 安装、启动，Godot 以 OpenGL ES 3.1 兼容模式初始化 | 通过 | 通过 |
| 首页渲染完整，中文字形齐全，版本号 v0.0.4 | 通过 | 通过 |
| 版面识别 | 手机版面（抽屉式构件盘、隐藏把手） | 平板版面（桌面式同屏，底部提示为触摸文案） |
| 启动后自动横屏 | 通过：设备竖屏启动，应用进入后 `mDisplayRotation=ROTATION_90`，界面避开左侧挖孔 | 设备本身横屏，`ROTATION_0` |
| 翻转感应器 | 通过：`ROTATION_90 → ROTATION_270`，Activity 未重建，界面在新方向下重新排布并避让右侧挖孔；转回 `ROTATION_90` 后继续操作正常 | 不适用（面板本身横屏） |
| 点「开始绘图」进入第一步 | 通过 | 通过 |
| 进入第二步，九种构件卡片带缩略图 | 通过 | 通过 |
| 拖放：压槽枋从卡片拖到正心顶层落位环 | 通过，计数 01/14，卡片打勾，讲解卡与侧剖图同步 | 未测拖放 |
| 点选落位：点卡片，再点标记 | 未测 | 通过，计数 01/14，右侧讲解更新 |
| 单指拖动画板旋转三维视角 | 通过 | 未测 |
| 长按卡片打开「构件说明」 | 通过 | 未测 |
| 返回键逐层退出：关说明页 → 清除选中 → 弹出「返回首页」确认 | 通过 | 未测 |
| 收起抽屉后画板占满宽度 | 通过 | 不适用 |
| logcat 中的 Godot 错误与崩溃 | 无 | 无 |

模拟器上**没有**测到的：双指手势（`adb` 一次只能发一根手指）、双击、应用切后台、屏幕旋转过程中正在拖动、帧率（`dumpsys SurfaceFlinger --latency` 在该模拟器上没有返回帧时间戳）。另有一项待查的观察：开机后约 5 秒内就安装并启动时，手机规格上 Godot 有两次没能启动（`!_start_success`），等 25 秒后启动则三轮全部一次成功，详见 [known-issues.md](known-issues.md) 第 4 条。

## 验收项逐条对照

下表左列是任务书第八节的验收要求，右列是对应的检查方式与结果。“通过”指自动化测试通过；最后一列注明模拟器是否也覆盖。

| 验收要求 | 检查方式 | 结果 | 模拟器 |
| --- | --- | --- | --- |
| 五个阶段可以完整通关 | 每种布局各用触摸事件从头走到“绘图完成”，再撤销、重练、返回首页 | 通过 | 只走了前两步 |
| 49 件构件均能正确放置 | 46 件由 `finish_stage()` 用触摸放置，3 件在专项用例中放置；每件核对落在瞄准的槽位上 | 通过 | 1 件 |
| 十四件横向构件跨层乱序放置 | 第贰步自顶层向下放置，先放橑檐枋再放泥道栱 | 通过 | — |
| 华头子承托下昂、下昂直接承托外二跳枓 | 远端 v0.0.3 自带的 `JOINTS_OK study=5 pick_points=7 placement_actions=48`，计数与基线一致；触摸专项的 `study_check` 核对榫卯局部随选件切换 | 通过 | — |
| 任意旋转角度下均可识别正确落点 | 每个阶段先单指旋转到不同角度（含俯仰）再放置；落位前后相机的方位、俯仰、缩放、平移均不变 | 通过 | — |
| 双指操作不会误触发构件吸附 | 有构件选中时做双指缩放与平移；拖动途中按下第二根手指。两种情况下历史记录都不变，选中保留 | 通过 | 未覆盖 |
| 手指不会持续遮挡目标位置 | 拖动时判定点、吸附环与三维预览到指尖的距离不小于 11 mm（设计值 13 mm），每次拖放都核对；像素级检查落位环、悬停色与提示框 | 通过 | 拖放时按 13 mm 换算手指终点，一次成功 |
| 三维装配与二维侧剖图保持同步 | 侧剖图每次绘制都直接读取已放置集合；放大图纸可在任意阶段打开 | 通过 | 落位后侧剖图同步出现断面 |
| 撤销后正确恢复构件和图纸状态 | 撤销后构件隐藏、已放置集合减少、剖断线恢复细线；盖斗板撤销后完成态解除 | 通过 | — |
| 盖斗板未正确吸附时不会提前加粗剖断线 | 把盖斗板拖到错误位置：不落位、不完成、线宽不变；放对后才加粗 | 通过 | — |
| 手机和平板界面不存在严重遮挡、裁切或文字重叠 | `layout_check()` 与 `cards_check()`：所有控件在屏幕内；控件不小于最小触摸尺寸；画板、三维区不被构件盘或把手遮挡；卡片两两不重叠、不压按钮，缩略图有木色像素。在首页、每一步、窗口缩小后各查一遍 | 通过（手机、平板、大屏手机） | 肉眼核对截图 |
| Windows 原有功能保持正常 | 远端自带的鼠标回归，未修改该测试文件；与远端基线四项计数一致 | 通过 | — |
| 触摸事件不被模拟成鼠标重复触发 | 核对项目设置 `emulate_mouse_from_touch=false` 与系统手势模拟关闭；每次落位后确认鼠标专用状态未被触碰 | 通过 | — |
| 反向横屏可用 | 代码检查与引擎源码核对；运行时调用 `screen_set_orientation` | 通过 | 通过（Android 14） |

## 触摸专项还覆盖了

- **手势**：单指旋转、双指缩放（缩放中心跟随两指中点）、双指平移、双击空白恢复侧视、点选构件查看讲解、按住半秒打开构件说明。
- **异常路径**：放错位置的温和提示与保留选中；拖出画板；触摸被取消；拖动途中第二根手指按下；应用切到后台时拖动被取消、恢复后不产生落位。
- **两种放置方式**：拖放与“点卡片再点落位”，在每一步交替使用。
- **吸附反馈**：吸附时预览材质为青绿色（`278d76`）。
- **榫卯局部**：第四步的五处构造特写随选件、卡片与说明页切换，像素签名随换图变化，相机与历史记录不受影响。
- **手机专属**：构件盘抽屉收起后画板变宽；侧剖窗放大、收起、拖动；选中左侧底层构件时侧剖窗自动让开；讲解卡落在侧剖窗右侧。
- **返回键**：有选中时清除选中；新一轮练习中回到首页。
- **窗口尺寸变化**：把窗口缩小到 78%×82% 再还原，布局检查均通过。
- **配置**：横屏设置、触摸不模拟为鼠标、关闭系统平移缩放手势。

## 构建与校验

| 产物 | 大小 | 校验 |
| --- | --- | --- |
| `windows/Yingzao-Puzuo-v0.0.4-Windows-x64.exe` | 106.6 MB | 文件版本 `0.0.4.0`，PCK 已内嵌，构建前鼠标回归通过 |
| `android/Yingzao-Puzuo-v0.0.4-arm-debug.apk` | 57.6 MB | `apksigner verify` 通过（v2、v3），调试证书，带 debuggable 标记；包内含两种 ABI 的引擎库、榫卯数据与脚本 |
| `android/Yingzao-Puzuo-v0.0.4-arm-release.apk` | 53.4 MB | 同上，无 debuggable 标记 |
| `android/Yingzao-Puzuo-v0.0.4-release.aab` | 53.4 MB | `jarsigner -verify` 通过，调试证书；解包核对 `base/`、`assetPackInstallTime/` 内容完整 |
| `ios/Xcode/Yingzao-Puzuo-v0_0_4/` | 362 MB | `ios_project_fix.py` 14 项全部通过；不入库，由脚本生成 |

APK 的包信息（`aapt dump badging`）：包名 `com.yangshenlong.yingzao.puzuo`，versionName 0.0.4，versionCode 4，minSdk 24，targetSdk 36，原生库 arm64-v8a 与 armeabi-v7a，支持 small/normal/large/xlarge 四种屏幕，应用名“宋式补间铺作”，**未申请任何权限**。清单里 `screenOrientation=0`（固定横屏），运行时由应用切换为随感应器横屏，见 [known-issues.md](known-issues.md) 第 2 条。

AAB 的清单经 protobuf 解析核对：同样的包名、版本、SDK 级别，`screenOrientation` 也是 0。

SHA256：

```
62db3f95142f63381a8422adfa1766e6302c16daab53c2e4dd87054349fcce3d  windows/Yingzao-Puzuo-v0.0.4-Windows-x64.exe
d365ad0f03cb8e27536bb231cad188adb77553a603d86b30906a0e73d6001378  android/Yingzao-Puzuo-v0.0.4-arm-debug.apk
694a91fd0819228a832c1d0c245a89f10ae3a6af2a766780fd3c766c21f64da5  android/Yingzao-Puzuo-v0.0.4-arm-release.apk
a14a1c3acee1ed0a499935c12514332f4bf15e9951677426c64cd4ddab6bd167  android/Yingzao-Puzuo-v0.0.4-release.aab
```

没有产出、也没有伪造的：IPA、iOS 运行记录、实机截图或录屏、arm64 设备上的任何运行。

## 截图

`screenshots/` 共 65 张，均为 960 像素宽的 JPEG。

- `phone_*`（18 张）、`phoneL_*`（18 张）、`tablet_*`（16 张）：触摸测试在桌面窗口里自动截取，再由 `tools/docs_shots.ps1` 缩小。`*_04b_dragging` 是拖动中的画面，可以看到青绿色的三维预览吸附在落点与“松手落位”提示；`*_03b_window_clears` 是侧剖窗为落点让位；`*_14_study` 是第四步的榫卯局部；`*_10_complete` 是完成态。
- `mouse_complete.jpg`：Windows 鼠标流程的完成态。
- `emulator_phone_*`（8 张）、`emulator_tablet_*`（4 张）：模拟器上 `adb screencap` 的截图。手机：首页、第二步、拖放后、自由视角、反向横屏、构件说明、返回首页确认、抽屉收起。平板：首页、第二步、点选卡片、点选落位。

## 复现

```powershell
$godot = 'C:/Godot/Godot_v4.8-stable_win64_console.exe'
$p = 'C:/path/to/standalone/puzuo'          # --script 需要绝对路径，相对路径会被当成工程内资源
& $godot --path "$p/project" --resolution 1280x800  --script "$p/tools/input_test.gd" --quit-after 720
& $godot --path "$p/project" --resolution 1280x576  --script "$p/tools/touch_test.gd" --quit-after 6000 -- --puzuo-profile=phone  --puzuo-dpi=236
& $godot --path "$p/project" --resolution 1600x960  --script "$p/tools/touch_test.gd" --quit-after 6000 -- --puzuo-profile=tablet --puzuo-dpi=152
& $godot --path "$p/project" --resolution 1440x648  --script "$p/tools/touch_test.gd" --quit-after 6000 -- --puzuo-profile=phone  --puzuo-dpi=236
```

退出码非 0 表示有失败项，失败项同时以 `CHECK FAILED:` 输出。设置环境变量 `PUZUO_QA_DIR` 与 `PUZUO_QA_TAG` 可让触摸测试把截图存到指定目录，再用 `tools/docs_shots.ps1 -From <目录>` 转成文档图片。

`tools/build_mobile.ps1` 会按顺序运行前三套测试，再导出安装包。模拟器测试：

```powershell
./tools/emulator_test.ps1 -Godot $godot                     # 手机与平板两种规格
./tools/emulator_test.ps1 -Godot $godot -Profile Phone -SkipBuild
```

需要 Windows Hypervisor Platform（`emulator -accel-check` 报告可用），以及 SDK 包 `emulator`、`system-images;android-34;default;x86_64`。脚本结束时输出 `EMULATOR profiles=N checks=N failures=N retries=N`（retries 是首次启动失败后重试的次数），截图在 `build/emulator/`。本版最终一轮为 `profiles=2 checks=51 failures=0 retries=0`。
