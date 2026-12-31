# 宋式补间铺作 · 三维绘图单关

[下载 v0.0.6 Windows x64 单文件版](https://github.com/yangshenlong/yingzaofashi-liujiachuan-godot/releases/download/v0.0.6/Yingzao-Puzuo-v0.0.6-Windows-x64.exe)　·　[下载 v0.0.6 Android 版](https://github.com/yangshenlong/yingzaofashi-liujiachuan-godot/releases/download/v0.0.6/Yingzao-Puzuo-v0.0.6-arm-release.apk)　·　[下载 v0.0.5 iOS 未签名安装包（侧载）](https://github.com/yangshenlong/yingzaofashi-liujiachuan-godot/releases/download/v0.0.5/Yingzao-Puzuo-v0.0.5-iOS-arm64-unsigned.ipa)　·　[发行说明（v0.0.6）](https://github.com/yangshenlong/yingzaofashi-liujiachuan-godot/releases/tag/v0.0.6)　·　[历史版本 v0.0.3（Windows x64）](https://github.com/yangshenlong/yingzaofashi-liujiachuan-godot/releases/tag/v0.0.3)

双击可执行文件后，点「开始绘图」。本版只开放一个练习，全程离线。所有构件、文字和画面都已嵌入文件。进度只在当前窗口保留，返回首页或退出会清空。

v0.0.6 是**预发布**版本：修正手机版面在小屏上的三处溢出。反馈来自一台 vivo S20 Pro 的真机截图——应用在该机上量到的屏幕只有约 134×60 mm，画板工具条的「侧视」「斜视」串在一起，首页「开始绘图」被屏幕下缘裁掉，抽屉卡片伸出抽屉。现在工具条的键按内容定宽，首页随屏幕缩放，屏幕短边不足约 61 mm 时启用紧凑版面（三列卡片，「下一步」移到抽屉标题行）。教学内容与 v0.0.4 完全一致，Windows 与平板版面的结构不变。**修正后的版本尚未在真机上运行过**，测过什么、没测过什么见[测试报告](docs/test-report.md)，紧凑版面下仍有的限制见[已知问题](docs/known-issues.md)。

v0.0.5 只比 v0.0.4 多了 iOS：macOS Xcode 27.3 编译、1024×1024 不透明 iOS 图标、合规清单与未签名 `arm64` 真机 `.ipa` 安装包。由于 iOS 系统强制要求代码签名，下载 `.ipa` 后需使用 **AltStore / SideStore / Sideloadly**（配合自己的免费 Apple ID 重签，7 天有效）或受支持版本上的 **TrollStore** 侧载安装；**iOS 尚未在真机或模拟器上运行过**。v0.0.6 的安装包只有 Windows 与 Android；iOS 包要在 macOS 上重建才会包含这次修正。安装包、操作方式、构建与测试见下文「移动端」。

## 五步成图

1. **定位轴线**。开场显示完整的侧视定位线。由左到右为里二跳、里一跳、正心、外一跳、外二跳。
2. **栱与枋**。按任意顺序放置十四件平行于正立面的横材。图中自下而上为一、三、五、五个断面。各件沿进深分别定位，断面之间留白。
3. **枓的绘制**。放置一枚栌枓、八枚交互枓、四枚齐心枓和十六枚散枓。两端散枓在侧视时投影重合，可转到斜视辨认，或在同一位置逐枚安放。
4. **栱与昂**。逐件安放华栱、华头子、下昂、耍头和衬枋头，顺序自选。第二道里转华栱与外侧华头子同材，选中任一端都会选中整件。耍头随昂势分成两段，一次落位。右侧局部图随选件更新，不参与判分。
5. **盖斗板**。拖放盖斗板。正确吸附后自动加粗被剖切构件的断面轮廓。可放大侧剖图对照，撤销会恢复原线宽。

## 操作

- 从右侧拖动构件至青色标记处，预览转青后松手。也可以先点选构件，再点落位。完成当前阶段后点「下一步」。
- 拖动空白处或按住右键旋转，滚轮缩放，中键平移。放置时保留当前视角。Home 恢复侧视，方向键旋转，F11 切换全屏。
- 点已装好的构件查看名称、位置与相接关系。Esc 取消当前选取。左下侧剖图可展开、收起，剖切方向固定。
- Ctrl + Z 撤销最近一件。「重置本步」保留之前各步。F1 打开帮助，回车进入已解锁的下一步。

## 图样与教学边界

按手绘图的两处外跳和下昂托枓关系，采用五铺作外单抄单下昂、里转双抄的图解。正心顶层压槽枋依同型图推定。材高十五分，栔高六分，层距二十一分，出跳间距三十分。统一提供足材属于教学简化。详见[构造依据与复核](MODEL.md)。

## 独立开发与验收

独立导入此目录的 `project/project.godot`，使用 Godot 4.8 stable 运行。上一级的 `.gdignore` 防止原工程导入本关。独立应用使用自己的用户目录，不读取旧课件、学习进度或接口配置。

`tools/generate_joinery.py` 生成开口、承座与剖面数据，结果保存在 `project/assets/joinery.json`。`pattern.gd` 管理构件和讲解，`timber.gd` 建立显示与拾取共用的网格，`joint_study.gd` 用同一网格呈现局部特写。`studio.gd` 管理主视角，`sheet.gd` 画侧剖图，`lesson.gd` 管理交互，`desk.gd`、`paper.gd` 和 `illustration.gd` 绘制界面。普通运行和导出无需 Python 或 Blender。

安装[同版本标准导出模板](https://godotengine.org/download/archive/4.8-stable/)后，在此目录用 PowerShell 5.1 或更高运行下面的命令。也可用 `-Template` 指定官方 `windows_release_x86_64.exe` 的本地路径。

```powershell
./tools/build.ps1 -Godot 'C:/Godot/Godot_v4.8-stable_win64_console.exe'
```

脚本会导入项目、在窗口中发送鼠标与键盘事件、验证十二个视角的落点和撤销，再导出到 `windows/`。需要可用的桌面图形环境。生成的可执行文件内嵌 PCK。

## 移动端

Android 手机、Android 平板、iPhone 与 iPad 共用 `project/` 里的同一套源码，教学内容与 Windows 版逐字相同。新增的部分：

- `device.gd` 回答所有与设备有关的问题：像素密度、物理尺寸、安全区、手机 / 平板 / 桌面三种版面。教学逻辑不直接判断平台。
- `touch.gd` 把原始触摸事件翻译成手势：单指旋转、双指缩放与平移、双击回侧视、点选、长按。`lesson.gd` 只接收手势结果，与鼠标输入走同一个 `place()`。
- `handdesk.gd` 是手机版面（抽屉式构件盘、可折叠侧剖窗、讲解卡）；平板沿用 `desk.gd` 的桌面版面，扩大触摸范围。
- `tools/touch_test.gd` 是移动端专项测试，用合成触摸事件走完五步、榫卯局部、异常路径与版面检查，并审计字体缺字。`tools/input_test.gd` 保留 Windows 回归。`tools/emulator_test.ps1` 在无窗口的 Android 模拟器上以手机与平板两种规格实际运行应用，用 `adb` 驱动点按、拖放、按住、滚动、翻转与返回键，每步截图。

```powershell
./tools/build_mobile.ps1 -Godot '...' -Configuration Debug               # 跑全部测试，导出 Android 调试包
./tools/build_mobile.ps1 -Godot '...' -Targets AAB -Configuration Release -Keystore …   # 商店包
./tools/build_ios.ps1 -Godot '...'                                        # Windows 上导出 Xcode 工程
./tools/emulator_test.ps1 -Godot '...'                                    # Android 模拟器实测（手机与平板规格）
```

```bash
# macOS（需要 Xcode 与 Godot 4.8.stable）
tools/build_ios.sh /Applications/Godot.app/Contents/MacOS/Godot --ipa     # 跑全部测试，编译并审计未签名 arm64 .ipa
```

详见[移动端操作说明](docs/mobile-play.md)、[构建说明](docs/build.md)、[测试报告](docs/test-report.md)与[已知问题](docs/known-issues.md)。

## 资源说明

木构几何和纹理由程序生成。背景为本关生成的水墨山水纸面。字体采用 Ma Shan Zheng、Noto Serif SC 和 Noto Sans SC 子集，许可为 SIL OFL 1.1。Godot、代码和字体许可文本均在 `project/assets/`，运行时也可在「操作」内查看。
