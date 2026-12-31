# 测试报告（v0.0.4）

日期：2026-12-28。分支 `feature/mobile-v0.0.4`，基于远端 `d548367`（v0.0.3，榫卯与承昂构造修订）。

该分支经 PR #1 合并进 `main`（合并提交 `ecf46d2`，标签 `v0.0.4`，预发布）。合并后在标签所在的提交上把四套测试又跑了一遍，结果与下表相同；发布页上的两个安装包也是在这个提交上重新构建并校验的。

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
| `tools/touch_test.gd` 触摸专项 | 手机 | 1280×576，强制 236 dpi，短边约 62 mm | `TOUCH_DONE profile=phone fits=46 checks=1345 failures=0`；`STROKE_INK mean=1.75 line=1.8` |
| `tools/touch_test.gd` 触摸专项 | 平板 | 1600×960，强制 152 dpi，短边约 160 mm | `TOUCH_DONE profile=tablet fits=46 checks=1255 failures=0`；`STROKE_INK mean=1.3 line=1.15` |
| `tools/touch_test.gd` 触摸专项 | 大屏手机（20:9） | 1440×648，强制 236 dpi | `TOUCH_DONE profile=phone fits=46 checks=1345 failures=0`；`STROKE_INK mean=1.8 line=1.8` |
| 文案缺字审计（含在触摸测试内） | 三者 | — | `TEXT_AUDIT missing=0` |

**桌面端零回归**：把远端 `d548367`（v0.0.3）原样解包，运行它自带的 `input_test.gd`，得到 `JOINTS_OK study=5 pick_points=7 placement_actions=48`、`MOUSE_DONE 931/0`、`ANGLE_CASES 12 FIT_EVENTS 588`、`QA_END 3391/0`——与本分支的四项计数**完全一致**。

第四套是大屏手机配置（窗口 1440×648），检查数与第一套手机相同，用来确认讲解卡在更宽的屏幕上落到侧剖窗右侧、不压模型。

### 模拟器测试

两台模拟器各安装一个 x86_64 的调试包（从同一工程导出，仅用于模拟器；交付包是 arm64）。先手动用 `adb` 逐步驱动并逐步截图，确认每个操作的坐标与效果；随后把同样的步骤写进 `tools/emulator_test.ps1`，脚本在每一步后核对四件事：进程存活、画面为横屏、画面在该变化的步骤里确实变了（截图哈希不同）、logcat 里没有 Godot 错误或崩溃。另有两类步骤会多查一件事：手指按住按钮不放的那几秒里截一张图，按钮所在的矩形必须与静止画面有不同的颜色；拖动画板把模型转开之后点「侧视」，画面必须与转动之前逐字节相同。最终一轮：`EMULATOR profiles=2 checks=87 failures=0 retries=0`，手机规格 15 步、平板规格 12 步，截图在 `build/emulator/`。下表是两种规格合计覆盖到的操作：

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
| 单指拖动画板旋转三维视角 | 通过：标题变为“自由视角”，“斜视”高亮；点「侧视」后画面与转动前逐字节相同 | 通过，同上 |
| 长按卡片打开「构件说明」 | 通过 | 未测 |
| 返回键逐层退出：关说明页 → 清除选中 → 弹出「返回首页」确认 | 通过 | 未测 |
| 收起抽屉后画板占满宽度 | 通过 | 不适用 |
| 手指按住顶栏「操作」时按钮变色 | 通过：按住期间的系统截图与静止画面相比，只有该按钮文字所在的区域（x 2223–2313、y 87–132）像素改变，按钮矩形平均色差 12.3 | 通过：按钮矩形平均色差 13.3 |
| 「操作」→「软件与字体许可」→ 上滑 → 关闭 | 通过：标题、关闭图标与「返回画台」完整可见；上滑后文本滚到后文；关闭后的截图与打开前逐字节相同 | 通过，同上 |
| logcat 中的 Godot 错误与崩溃 | 无 | 无 |

模拟器上**没有**测到的：双指手势（`adb` 一次只能发一根手指）、双击、应用切后台、屏幕旋转过程中正在拖动、帧率（`dumpsys SurfaceFlinger --latency` 在该模拟器上没有返回帧时间戳）。另有一项待查的观察：开机后约 5 秒内就安装并启动时，手机规格上 Godot 有两次没能启动（`!_start_success`），等 25 秒后启动则三轮全部一次成功，详见 [known-issues.md](known-issues.md) 第 4 条。

### 评审意见的处理

v0.0.4 提交评审后收到五条问题与两处文字意见。每一条都先对照代码核实，再在触摸专项里加检查、确认它在修复前失败，然后才改代码。结果如下。

| 意见 | 核实出的原因 | 修法 | 验证 |
| --- | --- | --- | --- |
| 手指点按钮、点卡片没有按压反馈 | `lesson.gd` 记录了手指位置，却没有交给绘制层（漏了 `hud.pointer = pointer`），触摸下控件的按压态永远不成立 | `_input()` 同步更新 `hud.pointer`，手指抬起后清空 | 合成事件：按住首页按钮与构件卡片时，控件区域的平均色改变。模拟器：按住「操作」期间的系统截图里只有该按钮的文字变了色 |
| 拖到画板最右侧时预览变绿，松手却报“已移出画板” | 判定点在手指左侧 13 mm 并被夹在画板内，预览按判定点吸附；松手却按**手指**是否在画板内判定 | `aim()` 与松手判定共用同一个条件：手指在画板上，或伸到左右边缘之外不超过 13 mm，才算画板内；更远时判定点为空，预览与吸附一同关闭，不再出现松手才落空的绿色提示 | 合成事件：把标记移到画板右缘，手指伸到画板外松手，落位成功；手指更远时不显示吸附、不落位 |
| 手机上“软件与字体许可”遮住标题和关闭按钮，而且滑不动 | 文本框按安全区铺满了屏幕；`lesson._input()` 把触摸事件全部标为已处理，`TextEdit` 一个也收不到 | 手机版面给出弹窗内的文本区矩形，文本框放在标题之下、按钮之上；手势层新增“滚动”，单指拖动直接滚动文本框 | 合成事件：文本框与两个按钮不相交、起点在标题之下；拖动后滚动条位置改变。模拟器：打开、上滑、关闭后画面与打开前逐字节相同 |
| 第一步尺寸标注重叠画了 5 遍 | 本分支重构 `axes_legend()` 时把 `_dimensions()` 多缩进了一级，落进了 `for` 循环。远端在循环外，这是本分支引入的回归，Windows 版同样受影响 | 移回循环外，与远端一致 | 合成事件：在八个亚像素位置测量“材 15”尺寸线的墨量。单次绘制等于线宽（手机 1.75 / 1.8，平板 1.30 / 1.15）；叠画时是线宽的 1.33–1.5 倍 |
| 平板帮助里误写“右上角撤销” | 平板沿用桌面版面，撤销与重置在画板右下角；只有手机才在右上角 | 平板帮助改为“右下角” | 截图核对，含模拟器系统截图 |
| “契 6 分”应为“栔 6 分” | 宋式用字是“栔” | 界面五处、README 一处改为“栔”；三个字体子集里的两个补入该字 | 缺字审计 `missing=0`；截图核对字形 |

顺带改正的三处，都是上一版自己留下的：

- 帮助页与操作说明写“点空白处可取消选中”。实际上选中**待放构件**后，点画板任意位置都是尝试落位，点到空白会提示“此处不合”并保持选中。改为“点「已选」旁的 × 取消”，操作说明补充返回键也可以。
- 换行规则没有把右引号“」”列入“不能出现在行首”的标点，新文案里它被挤到了下一行开头。已加入（`paper.gd` 的 `para()` 与 `handdesk.gd` 的 `_wrap()`）。
- `tools/build_fonts.py` 保存时重算了字体时间戳，同样的输入两次构建字节不同。改为保留源字体自己的时间戳。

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
| 预览变绿提示“松手落位”时，松手一定能落位 | 把标记移到画板右缘，手指伸到画板外松手：落位成功。手指离画板更远时不显示吸附，松手也不落位 | 通过 | — |
| 手指按在按钮、卡片上有按压反馈 | 按住首页按钮与构件卡片不松手，控件区域的平均色改变；手指位置传到了绘制层 | 通过 | 按住「操作」期间的系统截图里按钮变了色 |
| 长文本（许可页）能用手指滚动，且不遮挡弹窗按钮 | 打开许可页：文本框与关闭图标、返回按钮不相交，起点在标题之下；单指拖动后滚动条位置改变；关闭后回到原画面 | 通过（手机、平板） | 打开、上滑、关闭，画面与打开前逐字节相同 |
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
- **画板边缘**：标记在画板右缘、手指伸出画板时松手仍然落位；手指离画板更远时不显示吸附。
- **按压态**：按住首页按钮与构件卡片时控件变色，手指抬起后清除。
- **许可页**：文本框在弹窗内不压按钮，单指拖动可以滚动，滚动不改变教学状态。
- **尺寸线**：第一步的“材 15”尺寸线每帧只画一次（墨量等于线宽）。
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

SHA256。前两个是 v0.0.4 预发布页上的安装包，在 `ecf46d2` 上构建，发布后从发布页重新下载核对过；后两个产物只在本机，不随发布分发：

```
faf749d150359a237d4bf58744aaa6c8826a7e2ff258e97b03f6583867f82046  windows/Yingzao-Puzuo-v0.0.4-Windows-x64.exe
f0e2ac8f8ecef9a0fc075a0f1ddec616965398fd3a7a3406e653cb3372b1faa1  android/Yingzao-Puzuo-v0.0.4-arm-release.apk
9f6da25701fad875474915c3b7884c8f37c379fd04132452e1232c66197d1a53  android/Yingzao-Puzuo-v0.0.4-arm-debug.apk
36a3ba81124f63b75e0284fa6dd110f8cd29506b78367f9d629068bc3bd2182c  android/Yingzao-Puzuo-v0.0.4-release.aab
```

可执行文件与 AAB 可以逐字节复现，同样的源码两次构建哈希相同。APK 是 zip 包，条目带构建时间，每次构建的哈希都不同，以发布页上的 `SHA256SUMS.txt` 为准。

没有产出、也没有伪造的：IPA、iOS 运行记录、实机截图或录屏、arm64 设备上的任何运行。

## 截图

`screenshots/` 共 77 张，均为 960 像素宽的 JPEG。

- `phone_*`（19 张）、`phoneL_*`（19 张）、`tablet_*`（17 张）：触摸测试在桌面窗口里自动截取，再由 `tools/docs_shots.ps1` 缩小。`*_04b_dragging` 是拖动中的画面，可以看到青绿色的三维预览吸附在落点与“松手落位”提示；`*_03b_window_clears` 是侧剖窗为落点让位；`*_13_help` 是操作说明页；`*_13b_licences` 是许可页，已滚动一段；`*_14_study` 是第四步的榫卯局部；`*_10_complete` 是完成态。
- `mouse_complete.jpg`：Windows 鼠标流程的完成态。
- `emulator_phone_*`（12 张）、`emulator_tablet_*`（9 张）：模拟器上 `adb screencap` 的系统截图。手机：首页、反向横屏、第二步、拖放后、构件说明、返回首页确认、抽屉收起、手指按住「操作」时的按压态、操作说明、许可页、许可页滚动后、拖动后的自由视角。平板：首页、第二步、点选卡片、点选落位、按压态、操作说明、许可页、许可页滚动后、自由视角。

## 复现

```powershell
$godot = 'C:/Godot/Godot_v4.8-stable_win64_console.exe'
$p = 'C:/path/to/standalone/puzuo'          # --script 需要绝对路径，相对路径会被当成工程内资源
& $godot --path "$p/project" --resolution 1280x800  --script "$p/tools/input_test.gd" --quit-after 720
& $godot --path "$p/project" --resolution 1280x576  --script "$p/tools/touch_test.gd" --quit-after 6000 -- --puzuo-profile=phone  --puzuo-dpi=236
& $godot --path "$p/project" --resolution 1600x960  --script "$p/tools/touch_test.gd" --quit-after 6000 -- --puzuo-profile=tablet --puzuo-dpi=152
& $godot --path "$p/project" --resolution 1440x648  --script "$p/tools/touch_test.gd" --quit-after 6000 -- --puzuo-profile=phone  --puzuo-dpi=236
& $godot --path "$p/project" --resolution 1280x576  --script "$p/tools/touch_test.gd" --quit-after 6000 -- --puzuo-profile=phone  --puzuo-dpi=254   # 小屏，短边约 57.6 mm
& $godot --path "$p/project" --resolution 1280x576  --script "$p/tools/touch_test.gd" --quit-after 6000 -- --puzuo-profile=phone  --puzuo-dpi=284   # 更小，短边约 51.5 mm
```

退出码非 0 表示有失败项，失败项同时以 `CHECK FAILED:` 输出。设置环境变量 `PUZUO_QA_DIR` 与 `PUZUO_QA_TAG` 可让触摸测试把截图存到指定目录，再用 `tools/docs_shots.ps1 -From <目录>` 转成文档图片。

`tools/build_mobile.ps1` 会按顺序运行以上五套触摸与鼠标测试（后两套小屏档自 2026-12-31 起加入），再导出安装包。模拟器测试：

```powershell
./tools/emulator_test.ps1 -Godot $godot                     # 手机与平板两种规格
./tools/emulator_test.ps1 -Godot $godot -Profile Phone -SkipBuild
```

需要 Windows Hypervisor Platform（`emulator -accel-check` 报告可用），以及 SDK 包 `emulator`、`system-images;android-34;default;x86_64`。脚本结束时输出 `EMULATOR profiles=N checks=N failures=N retries=N`（retries 是首次启动失败后重试的次数），截图在 `build/emulator/`。本版最终一轮为 `profiles=2 checks=87 failures=0 retries=0`。

---

## v0.0.5 补充：iOS 未签名安装包构建与校验记录（2026-12-29）

本次在 macOS 上补齐了 iOS 图标、合规清单、`min_ios_version=15.0`、空权限键清理以及 `tools/build_ios.sh --ipa` / `tools/ios_project_fix.py --verify-ipa` 流程；**教学逻辑、模型与交互文案未作改动**。

### 先说清楚测了什么、没测什么

| 类别 | 状态 | 说明 |
| --- | --- | --- |
| macOS 自动化测试（合成事件） | **已做，全部通过** | 4 套全部在 Apple M2 / macOS 26.6.2 上通过，`failures=0`，`TEXT_AUDIT missing=0` |
| iOS Xcode 编译与打包校验 | **已做，全部通过** | Xcode 27.3（`iPhoneOS27.3.sdk`）Release `iphoneos` `arm64` 编译通过（含 Xcode `-validate-for-store`），`IOS_PROJECT OK`、`IOS_IPA OK` |
| iOS 模拟器运行测试 | **未做（上游阻塞）** | Godot `4.8.stable` 官方 `ios.zip` 的模拟器切片架构不匹配：`libgodot.a` 仅含 `x86_64`，`AccessKit.xcframework` 仅含 `arm64`，导致 `arm64` 与 `x86_64` 均无法链接模拟器目标 |
| iOS 真机实测 | **未做** | 未在真实的 iPhone 或 iPad 上运行或侧载安装过。帧率、发热、真实手指手感、刘海/灵动岛安全区避让、DPI 毫米比例、双向横屏翻转及 AltStore/Sideloadly 侧载体验均**无数据** |

### macOS 构建环境

| 项 | 值 |
| --- | --- |
| 硬件与系统 | Apple M2（arm64），macOS 26.6.2（Build 25G83） |
| Xcode / SDK | Xcode 27.3（Build 27C47），`iPhoneOS27.3.sdk` |
| 引擎 | Godot 4.8 stable `4.8.stable.official.6b1d9928d`（macOS arm64，SHA512 已核对） |
| 导出模板 | 官方 4.8 stable `Godot_v4.8-stable_export_templates.tpz`（SHA512 已核对） |

### macOS 自动化测试门禁（`build_ios.sh --ipa` 内执行）

| 测试 | 布局 | 窗口 / 模拟密度 | 结果 |
| --- | --- | --- | --- |
| `tools/input_test.gd` 鼠标键盘回归 | macOS 桌面 | 1280×800 | `QA_END count=3391 failed=0 backend=macOS`；`MOUSE_DONE checks=931 failures=0`；`JOINTS_OK study=5 pick_points=7 placement_actions=48`；`ANGLE_CASES 12 FIT_EVENTS 588` |
| `tools/touch_test.gd` 触摸专项 | 手机 | 1280×576，强制 236 dpi | `TOUCH_DONE profile=phone fits=46 checks=1345 failures=0 backend=macOS`；`STROKE_INK mean=1.75 line=1.8 limit=2.15` |
| `tools/touch_test.gd` 触摸专项 | 平板 | 1600×960，强制 152 dpi | `TOUCH_DONE profile=tablet fits=46 checks=1255 failures=0 backend=macOS`；`STROKE_INK mean=1.3 line=1.15 limit=1.5` |
| `tools/touch_test.gd` 触摸专项 | 大屏手机（20:9） | 1440×648，强制 236 dpi | `TOUCH_DONE profile=phone fits=46 checks=1345 failures=0 backend=macOS`；`STROKE_INK mean=1.8 line=1.8 limit=2.15` |
| 文案缺字审计（含在触摸测试内） | 三者 | — | `TEXT_AUDIT missing=0` |

> 注：更早一次与后台 Godot 导出并发运行 `touch_tablet` 时出现过 2 项拖拽帧时机偶发失败；改为串行单独执行以及 `build_ios.sh --ipa` 全流程门禁执行时，4 套均一次 0 失败通过。

### iOS 工程与未签名 `.ipa` 审计

| 产物 | 大小 | 校验 |
| --- | --- | --- |
| `ios/Yingzao-Puzuo-v0.0.5-iOS-arm64-unsigned.ipa` | 26,328,110 字节（25.1 MB） | `IOS_PROJECT OK`（18 项）、Xcode `** BUILD SUCCEEDED **`（含 `builtin-validationUtility -validate-for-store`）、`IOS_IPA OK`（20 项） |

`ios_project_fix.py --verify-ipa` 关键核对结果：

- ZIP 完整性通过，单一顶层包 `Payload/Yingzao-Puzuo-v0_0_5.app/`。
- Mach-O 二进制为 `arm64`，`LC_BUILD_VERSION` 为 `platform 2 (IOS)`、`minos 15.0`。
- `Info.plist`：`UISupportedInterfaceOrientations` 与 `UISupportedInterfaceOrientations~ipad` 均为双横屏（`LandscapeLeft` / `LandscapeRight`）；`UIRequiresFullScreen = True`；`ITSAppUsesNonExemptEncryption = False`；已移除空的 `NSCameraUsageDescription`、`NSMicrophoneUsageDescription`、`NSPhotoLibraryUsageDescription`；`MinimumOSVersion = '15.0'`；`CFBundleIdentifier = com.yangshenlong.yingzao.puzuo`；`CFBundleShortVersionString = 0.0.5`；`CFBundleVersion = 5`。
- 图标与隐私清单：`Icon-1024.png` 为 1024×1024 8-bit RGB（无 Alpha 通道），包内含 `Assets.car` 与 `PrivacyInfo.xcprivacy`。
- 游戏数据：`Yingzao-Puzuo-v0_0_5.pck` 含 `joinery.json`、`OFL-serif.txt`、`joint_study.gdc`、`handdesk.gdc`。

```
9f0e6a5f9a8b2ba92bbeaad3c1a57aca40fdd9153f62d3fd7f0f649e0baa476b  Yingzao-Puzuo-v0.0.5-iOS-arm64-unsigned.ipa
```

### iOS 模拟器切片检查记录（失败原因）

导出 Debug 工程后用 `lipo -info` 检查三个 `.xcframework` 的模拟器切片：

| 框架 | 模拟器切片架构 |
| --- | --- |
| `Yingzao-Puzuo-v0_0_5.xcframework/ios-arm64_x86_64-simulator/libgodot.a` | 仅 `x86_64`（缺 `arm64`） |
| `AccessKit.xcframework/ios-arm64-simulator/libaccesskit.a` | 仅 `arm64`（缺 `x86_64`） |
| `MoltenVK.xcframework/ios-arm64_x86_64-simulator/libMoltenVK.a` | `x86_64` + `arm64` |

`libgodot.a` 与 `libaccesskit.a` 的模拟器切片架构交集为空，导致链接阶段报 `Undefined symbols for architecture x86_64: _accesskit_*`。真机 `ios-arm64` 切片三者均为 `arm64`，因此真机包编译完全正常。

---

## 机型适配修订（2026-12-31）

针对 vivo S20 Pro 真机反馈的“图标串行”。根因、处理与仍然存在的限制见 [known-issues.md](known-issues.md#6-屏幕比设计更小时的版面紧凑版面来自-vivo-s20-pro-的真机反馈)，这里记录测试。

### 先说清楚测了什么、没测什么

| 类别 | 状态 | 说明 |
| --- | --- | --- |
| 实机测试 | **未做** | 用户的 vivo S20 Pro 只运行过 v0.0.4，并提供两张截图作为缺陷证据。修复后的版本没有在任何真机上运行过。 |
| 模拟器测试 | **已做** | 与 v0.0.4 相同的两台模拟器复测，见下。两台模拟器的规格（短边约 65 mm 与 127 mm）都在完整版面一档，不会触发紧凑版面；紧凑版面只有桌面合成事件测试覆盖。 |
| 自动化测试（合成事件） | **已做，全部通过** | 原有四套，加上新增的小屏两档，共六套。 |
| 运行截图 | **已做** | `small_*`（短边约 57.6 mm，与 vivo S20 Pro 上量到的尺寸一致）与 `tiny_*`（约 51.5 mm）是桌面窗口按这两种尺寸与密度模拟出的运行画面；`phone_*`、`phoneL_*`、`tablet_*` 按修订后的版面重拍。**都不是实机截图**。 |

### 先证明测试能看见问题

`paper.button()` 现在会把“图标与文字放不下”的控件记入 `overflow`，触摸测试在每个版面状态下检查它为空，并检查工具条的键两两不相交。把这一测量加进代码、**版面尚未改动**时跑新增的两档：

| 配置 | 短边 | 结果 |
| --- | --- | --- |
| 1280×576，254 dpi | 约 57.6 mm | `checks=1454 failures=31`：工具条“侧视”“斜视”溢出（每个版面状态各记一次）、首页“开始绘图”出屏、“压槽枋”卡片伸出抽屉、完成后卡片压到“下一步”，另有 4 项由测试脚本自身的几何假设引起（见下节）。 |
| 1280×576，284 dpi | 约 51.5 mm | `checks=1470 failures=65`：上述各项加上测试脚本几何假设引起的连锁失败。 |

版面修好后两档全过，原有的四套也都通过。

### 结果

| 测试 | 布局 | 窗口 / 模拟密度 | 结果 |
| --- | --- | --- | --- |
| `tools/input_test.gd` 鼠标键盘回归 | Windows 桌面 | 1280×800 | `QA_END count=3391 failed=0`；`MOUSE_DONE checks=931 failures=0`；`JOINTS_OK study=5 pick_points=7 placement_actions=48`；`ANGLE_CASES 12 FIT_EVENTS 588` |
| `tools/touch_test.gd` 触摸专项 | 手机 | 1280×576，强制 236 dpi，短边约 62 mm | `TOUCH_DONE profile=phone fits=46 checks=1455 failures=0`；`STROKE_INK mean=1.75 line=1.8 limit=2.15` |
| `tools/touch_test.gd` 触摸专项 | 平板 | 1600×960，强制 152 dpi，短边约 160 mm | `TOUCH_DONE profile=tablet fits=46 checks=1352 failures=0`；`STROKE_INK mean=1.3 line=1.15 limit=1.5` |
| `tools/touch_test.gd` 触摸专项 | 大屏手机（20:9） | 1440×648，强制 236 dpi | `TOUCH_DONE profile=phone fits=46 checks=1466 failures=0`；`STROKE_INK mean=1.8 line=1.8 limit=2.15` |
| `tools/touch_test.gd` 触摸专项 | 小屏手机（新增） | 1280×576，强制 254 dpi，短边约 57.6 mm | `TOUCH_DONE profile=phone fits=46 checks=1455 failures=0`；`STROKE_INK mean=1.9 line=1.95 limit=2.35` |
| `tools/touch_test.gd` 触摸专项 | 更小屏（新增） | 1280×576，强制 284 dpi，短边约 51.5 mm | `TOUCH_DONE profile=phone fits=46 checks=1448 failures=0`；`STROKE_INK mean=2.15 line=2.2 limit=2.6` |
| 文案缺字审计（含在触摸测试内） | 全部 | — | `TEXT_AUDIT missing=0` |

与 v0.0.4 相比，手机 1345 → 1455、平板 1255 → 1352、大屏手机 1345 → 1466，多出的检查就是上面说的两项。Windows 鼠标回归的四项计数与 v0.0.3、v0.0.4 完全一致，桌面与平板版面的结构没有变化（抽屉标题区收紧 1.3 mm、卡片最小高度 6.2 → 6.0 mm 是两处与尺寸无关的小改动）。

模拟器复测 `EMULATOR profiles=2 checks=87 failures=0 retries=0`，手机规格 15 步、平板规格 12 步，与 v0.0.4 那一轮完全相同；按住「操作」时的色差也相同（12.3 / 13.3）。模拟器包从修订后的版面导出，但导出发生在版本号改为 0.0.6 之前，所以 `emulator_*` 截图首页仍显示 v0.0.5。

### 测试脚本自身的四处修正

新增的两档暴露出测试脚本里按 62 mm 以上屏幕写死的几何假设，在更小的画板上会误报。四处都改在 `tools/touch_test.gd`，都不是产品缺陷：

1. 双指手势的两指起点取画板正中、相距 30 mm。画板 65 mm 宽时左指正好落在左下角的侧剖图小窗上，手势被当成拖小窗；76 mm 宽时它距小窗只有 0.4 mm，此前通过纯属侥幸。现在先确认两指都落在空白画板上，否则换中心点。
2. 旋转模型的拖动用固定像素（50、44、30、20 px）。3 mm 的判定死区在 51.5 mm 档是 52 px，50 px 的拖动被当成点按。改为按毫米给。
3. “放错位置应拒绝”取四个落位点的中点。小画板上 4.2 mm 的落位圈够得到中点，松手吸附到了最近的空位。改为取第一个不在该构件任何落位圈内的点。
4. `slot_at()` 在没有选中构件时对任何点都返回 -1，原来的“测试点不是落位点”断言因此恒真。改为直接量到各落位圈的距离。

### 发布记录

PR #2（`fix/small-screen-layout`）合并为 `9daeec2`；PR #3 只补了导出预设里的 Windows / iOS 版本字符串，合并为 `881bd58`；标签 `v0.0.6` 打在 `881bd58`。两个安装包都以预发布公开，`make_latest=false`，“最新正式版”仍是 v0.0.3；iOS 仍是 v0.0.5。

| 文件 | 校验 |
| --- | --- |
| `windows/Yingzao-Puzuo-v0.0.6-Windows-x64.exe` | 106,608,712 字节。文件版本 `0.0.6.0`。构建自 `881bd58`，构建时跑了鼠标回归（四项计数与上表相同）。SHA256 `bee5e63292c1f294b0bd2d68548e586b3804822566c317c39e752a5a85ccb202`。 |
| `android/Yingzao-Puzuo-v0.0.6-arm-release.apk` | 53,468,972 字节。`versionCode=6`，`versionName=0.0.6`，包名 `com.yangshenlong.yingzao.puzuo`，minSdk 24，targetSdk 36，arm64-v8a 与 armeabi-v7a。Godot 调试证书签名（`CN=Android Debug`），`apksigner verify` 通过。构建自 `9daeec2`，构建时跑了 `build_mobile.ps1` 的全部五套测试（手机 1455/0、平板 1352/0、小屏 1455/0、更小 1448/0，鼠标回归 3391/0）；`881bd58` 只改了预设里的字符串，Android 段与 `9daeec2` 相同。SHA256 `07e913a8b7348a3049fc4618b573368b7a027bc2ce40833b67b69283da40c610`。 |

**这两个包都没有在任何设备上运行过。** AAB 与 iOS 包没有重建；Windows 可执行文件的版面与行为和 v0.0.4 相同（`desk.gd` 只是改用了 `_forget()`），只有版本号变了。

### 仍然没有数据

修复后在 vivo S20 Pro 或任何真机上的效果；系统“显示大小”各档下应用实际量到的尺寸；其他厂商系统；iOS。桌面模拟的 57.6 mm 是从截图反推的近似值，不是在那台手机上量到的——它之所以可信，是因为按这个尺寸跑出来的画面与真机截图的溢出位置一致。

### 截图

`screenshots/` 新增 `small_*` 19 张（与 `phone_*` 同样的时刻）和 `tiny_*` 6 张（首页、第二步抽屉、第二步完成、第四步、榫卯局部所在步、完成态）；`phone_*`、`phoneL_*`、`tablet_*`、`emulator_*` 按修订后的版面重拍。
