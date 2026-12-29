# 已知问题与后续优化建议（v0.0.4）

按“教学准确性 ＞ 触控交互体验 ＞ 运行稳定性 ＞ 视觉表现 ＞ 工程扩展性”的顺序排列。

## 已知问题

### 1. 没有做过实机测试

这是最重要的一条。本版的移动端验证由三层组成：Windows 桌面窗口里的合成触摸事件测试、Android 14 x86_64 模拟器上的实际运行、以及导出包的静态校验。**没有任何一款真实的 Android 手机、平板、iPhone 或 iPad 运行过本应用**。以下事项只有在真机上才能确认：

- 帧率、发热与耗电。模拟器用的是宿主机的显卡（RTX 3060），它的帧率没有参考价值，本版也没有在模拟器上测得帧率。
- 交付的 APK 只含 arm64-v8a 与 armeabi-v7a 两种架构，而模拟器跑的是另建的 x86_64 测试包（同一份游戏数据，不同架构的引擎库）。**arm64 版本没有在任何设备上运行过。**
- 真实手指的操作手感：13 mm 的拖动错开距离、约 3 mm 的判定死区、半秒的长按阈值是否合适。
- 各厂商系统（MIUI、HarmonyOS、ColorOS 等）与 Android 7–13 上的表现；模拟器只有 Android 14。
- 刘海、挖孔、圆角与系统手势区域的真实避让。模拟器的 Pixel 6 规格带有挖孔模拟，界面确实避开了它，但真机的挖孔形状与手势区域各不相同。
- 系统返回手势（屏幕边缘内滑）与应用内旋转手势是否冲突。
- 应用切到后台再回来时的重绘、拖动取消。
- iOS 的一切：没有 iOS 模拟器（需要 macOS），也没有 iPhone / iPad。

### 2. 屏幕方向：运行时切换已在 Android 模拟器验证，真机与 iOS 未验证

`project.godot` 写的是 `handheld/orientation=4`（随感应器横屏），但 Godot 在桌面上启动时会把这项设置改写成当前屏幕的方向，所以从 Windows 导出的包里存的是 0（固定横屏）：APK 与 AAB 的清单、iOS 的 `Info.plist`、打进包里的 `project.binary` 三处都是 0。这是引擎行为，见 [build.md](build.md#屏幕方向)。

对应的处理与验证状态：

| 处理 | 验证状态 |
| --- | --- |
| `lesson.gd` 在 Android 与 iOS 上启动时调用 `DisplayServer.screen_set_orientation(SCREEN_SENSOR_LANDSCAPE)` | **Android 14 模拟器已验证**：设备为竖屏，应用启动即横屏；翻转感应器后显示从 `ROTATION_90` 转到 `ROTATION_270`，Activity 未重建，界面重新排布并避让另一侧的挖孔。真机与其他 Android 版本未验证；**iOS 未验证** |
| `tools/ios_project_fix.py` 把 plist 改成两个横屏方向 | iOS 只允许 plist 里列出的方向，没有这一步运行时请求不会生效。脚本输出已核对；未在 iOS 上运行 |

如果在真机上只能朝一个方向横屏，问题就在这里。

### 3. iOS（v0.0.5）：已编译并产出未签名真机 `.ipa`，但尚未在模拟器或真机运行过

相比 v0.0.4 已完成的部分：

- 已在 macOS（Apple M2，Xcode 27.3，`iPhoneOS27.3.sdk`，Godot `4.8.stable`）上验证 `tools/build_ios.sh --ipa` 全流程，通过 `IOS_PROJECT OK`（18 项）、Xcode `** BUILD SUCCEEDED **`（含 `-validate-for-store`）与 `IOS_IPA OK`（20 项）。
- 已新增 `tools/make_ios_icon.py` 生成满底不透明 1024×1024 RGB 图标（`project/assets/ios_icon_1024.png`），并改用 Godot 4.8 实际读取的 `icons/icon_1024x1024` 预设键。
- 已将 `application/min_ios_version` 对齐至 `15.0`，补充 `ITSAppUsesNonExemptEncryption = false`，并在 `ios_project_fix.py` 中自动移除空的 `NSCameraUsageDescription`、`NSMicrophoneUsageDescription`、`NSPhotoLibraryUsageDescription` 权限键。
- 已产出未签名真机 `arm64` 安装包 `Yingzao-Puzuo-v0.0.5-iOS-arm64-unsigned.ipa`（可用 AltStore / SideStore / Sideloadly / TrollStore 侧载）。

仍然存在 / 未验证的部分：

- **iOS 模拟器无法使用官方 Godot 4.8.stable 模板链接**：官方 `ios.zip` 中 `libgodot.a` 的模拟器切片仅含 `x86_64`，而 `AccessKit.xcframework` 的模拟器切片仅含 `arm64`（详见 [test-report.md](test-report.md#ios-模拟器切片检查记录失败原因)）。
- **未在真实 iPhone 或 iPad 上运行过**：包括启动渲染（`gl_compatibility` / `wood.gdshader`）、帧率、发热、双向横屏翻转、刘海/灵动岛与底部手势条安全区避让，以及 iOS 上 `DisplayServer.screen_get_dpi()` 的物理毫米换算是否准确（特别是 iPad）。
- **未做苹果正式签名 / 上架**：仓库中 Team ID 仍为空（构建脚本临时写入占位值），Bundle ID 仍沿用 `com.yangshenlong.yingzao.puzuo`。如需上 TestFlight / App Store，需配置付费开发者账号并替换为自有 Bundle ID 后在 Xcode 中 Archive。

### 4. 模拟器刚开机就拉起时，Godot 有一次没能启动

在 `sys.boot_completed=1` 之后约 5 秒内安装并启动，手机规格的模拟器上两次出现了 Godot 启动失败：logcat 记录 `ERROR: Condition "!_start_success" is true`（`main/main.cpp` 的 cleanup），进程随即退出，回到桌面；同一台机器上稍后再次启动正常。平板规格没有出现。开机后等 25 秒再启动，三轮都一次成功。

这更像模拟器自身的问题（系统还在收尾、图形栈未就绪），但本版没有查到确切原因，也不知道真机上冷启动或开机自启时是否会出现类似情况。`tools/emulator_test.ps1` 为此在开机后等待 25 秒，启动后轮询进程，失败则隔 10 秒重试一次并保存那次的完整日志，重试次数写进结果行。真机上如果遇到启动闪退或黑屏，先往这个方向查。

### 5. 模拟器没有覆盖到的交互

`adb` 的输入命令一次只能发出一根手指，所以以下手势只在桌面合成事件测试里验证过，没有在 Android 系统上跑过：双指缩放、双指平移、拖动途中按下第二根手指、双击回侧视、拖动侧剖窗上沿、双指手势不会误放置。此外没有测：应用切到后台再回来、屏幕旋转过程中正在拖动、系统分屏与悬浮窗。

### 6. 最小尺寸手机上的几处拥挤

在短边约 62 mm 的屏幕上（对应 6.1 英寸左右的手机，是测试模拟的最小尺寸）：

- **讲解卡会盖住模型的下部**。画板高约 46 mm，模型高约 28 mm，讲解卡高约 15 mm。本版让讲解卡优先落在侧剖窗右侧的空格里，屏幕够宽时不再压模型；放不下时仍在画板下沿，遮住最下面一两层的标记。点空白处或选下一件构件时卡片消失，此时也不需要看那些标记。
- **构件盘卡片高约 6.2 mm**，低于 8 mm 的推荐触摸尺寸。第二阶段的 9 种构件要在抽屉里排 5 行，这是能放下的最小高度。好在卡片有 20 mm 宽，横向很容易点中。在 6.7 英寸的屏幕上约 7.5 mm。
- **列名（里二跳、里一跳……）字号约 2.3 mm**。三个字要挤进 8 mm 宽的列距里。它们是辅助标注，第一步有专门的轴线讲解，但阅读起来偏小。

### 7. AAB 构建对网络有要求

Gradle 的分发包从 `services.gradle.org` 下载，实际跳转到 GitHub；本机 GitHub 不通，所以第一次构建失败。`-Mirror` 参数把分发包换成腾讯云镜像并钉住官方 SHA256，把 Maven 仓库换成阿里云镜像，已完整跑通。Godot 不会从 `repo.godotengine.org` 下载任何东西，之前版本文档里这一说法有误，已更正。

### 8. 字体是子集，新文案可能出现空方框

三个内嵌字体分别有 567、566、507 个字形，覆盖 Windows 版与本版新增的全部文案。触摸测试内置缺字审计，改文案后跑测试就能发现。需要补字时用 `tools/build_fonts.py` 从 OFL 源字体重建子集，可变字体按记录的字重实例化，与 v0.0.3 已有的字形逐点一致（源文件 SHA256 写在脚本开头）。本版比 v0.0.3 多了六个字：“连”（“连点两下”）、“栔”（“栔 6 分”），以及帮助页新句子里的“待”“旁”“要”“；”。重建之后要重新导入工程，审计才会读到新子集，见 [build.md](build.md#文案与字体)。

### 9. Windows 版的变化

首页的版本号从 `v0.0.3` 变为 `v0.0.4`，改为读取 `project.godot` 的 `config/version`。导出预设补上了 `include_filter`（`assets/*.txt,assets/joinery.json`），v0.0.3 的预设里这一项是空的。另有两处可见的改动都是更正：建筑史用字“契”改为“栔”（第一步图示、右栏说明与尺寸标注，连同 README），以及“取消选择”的说明写得与实际操作相符。

除此之外 Windows 版的布局与行为没有变化：远端 v0.0.3 原样解包运行其鼠标回归，四项计数与本分支完全一致（见 [test-report.md](test-report.md)）。本分支此前的提交里有过一处回归——第一步尺寸标注每帧叠画五遍——只存在于未合并的提交中，没有进入任何发布版本，现已修复，写法与远端一致。

## 后续优化建议

**稳定性与验证**

1. 在真实设备上完成验收，优先 Android 中低端手机（arm64）、Android 平板、iPhone（含刘海屏）、iPad 各一台。记录帧率与发热。
2. 在 macOS 上用 Xcode 打开生成的工程，完成一次真机运行；核对 pbxproj、图标、方向切换。
3. 在持续集成里加 Android 模拟器任务（本机已验证 WHPX 可用、29 秒启动），至少跑通安装、启动与截图。
4. 补一套能发多点触控的模拟器测试脚本（`sendevent` 或 Android 的 Uiautomator/Instrumentation），把双指手势搬到 Android 系统上验证。

**触控交互**

5. 根据实机手感调整三个常数：`lesson.gd` 中 `aim()` 的错开距离（13 mm）、`device.gd` 中 `slop()` 的判定死区（3 mm）、`touch.gd` 中 `HOLD_MS` 的长按时长（450 ms）。
6. 平板目前沿用桌面版面，按钮的绘制尺寸没有为触摸放大，只是把可点区域扩到 8 mm。可以给平板单独放大按钮与字号。
7. 构件盘在构件种类更多时需要能滚动。本关最多 9 种，两列五行刚好放得下，新的教学关卡很可能超出。
8. 列名可以改成引线标注，或只在第一步和轴线开启时显示，以缓解手机上的字号问题。
9. 放错位置或拖出画板后，警告条会替换“已选”条，而警告条上没有取消按钮。这时只能重新拖卡片，或按返回键清除选中。可以在警告条右侧也放一个 ×。

**视觉表现**

10. 讲解卡可以在出现时把相机轻轻上移几毫米，避免盖住模型；要确保这只在阅读讲解时发生，不影响落位时的视角。
11. 准备一套移动端应用图标（Android 自适应图标与 iOS 的 1024×1024 图标），目前沿用的是印章 SVG 生成的默认图标。
12. 许可页的文本框是 Godot 默认的灰色样式，与纸面配色不协调，手机上尤其显眼。桌面版也是如此。可以给它换成与弹窗一致的底色与边距。

**工程扩展**

13. 把 `device.gd` 的识别阈值（短边 100 mm 区分手机与平板）在更多设备上核对，特别是 8 英寸小平板和折叠屏。
14. 如果后续要加新的教学关卡，`pattern.gd` 的数据结构、`lesson.gd` 的 `place()` 与 `plan.needed()` 已经是按关抽象的，新关卡只需要提供同样的数据并沿用这两个入口。
15. 正式发布前：换成自己的包名与发布证书，用 `-Targets AAB` 产出商店包，iOS 换 Team ID 与 Bundle ID 后在 Xcode 里 Archive。
16. `MODEL.md` 的教学边界一段写作“全部暗契”，与“草栿”并列。若本意是宋式的“暗栔”，应与界面用字统一为“栔”；该文件沿用远端原文，本版没有改动，请建筑史方面确认。
