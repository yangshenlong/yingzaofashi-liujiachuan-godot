# 构建说明（v0.0.4）

三个终端共用 `project/` 下的同一套源码，由 `export_presets.cfg` 里的四个导出预设分别产出：Windows Desktop、Android APK、Android AAB、iOS。

## 环境

| 组件 | 版本 | 备注 |
| --- | --- | --- |
| Godot | 4.8 stable（标准版，非 .NET） | 本次构建为 `4.8.stable.official.6b1d9928d` |
| 导出模板 | 与引擎同版本 | 官方 `.tpz`，安装到 `%APPDATA%\Godot\export_templates\4.8.stable\`。Windows、Android、iOS 四个预设都从这里取运行库 |
| JDK | 17 | 仅 Android 导出需要。签名校验用其自带的 `apksigner`、`jarsigner` |
| Android SDK | platform-tools、build-tools、platforms、cmdline-tools | 仅 Android 导出需要。AAB 另需 NDK 与 CMake |
| PowerShell | 5.1 或更高 | Windows 自带即可，脚本按 5.1 语法编写 |
| Python | 3.8 或更高 | `build_ios.ps1` 结尾的工程校验需要；重建字体子集另需 `pip install fonttools` |

在 Godot 编辑器的 **Editor Settings → Export → Android** 中填写 Java SDK Path 与 Android SDK Path。这两个路径保存在 `%APPDATA%\Godot\editor_settings-4.8.tres`，不在仓库里。`java` 不在 `PATH` 上时，运行 Gradle 构建前先设置 `JAVA_HOME`。

构建脚本会在导出前运行全部测试，任何一个失败都不会产出安装包。需要可用的桌面图形环境（触摸测试要开窗口）。测试内容见 [test-report.md](test-report.md)。

## Windows

```powershell
./tools/build.ps1 -Godot 'C:/Godot/Godot_v4.8-stable_win64_console.exe'
```

导入项目 → 运行鼠标与键盘回归 → 导出到 `windows/Yingzao-Puzuo-v0.0.4-Windows-x64.exe`，并校验文件版本 `0.0.4.0`。`-SkipInputTest` 跳过回归，`-Template` 指定自定义导出模板。

## Android

```powershell
# 调试包：运行全部测试，用 Godot 自带的调试密钥库签名
./tools/build_mobile.ps1 -Godot 'C:/Godot/Godot_v4.8-stable_win64_console.exe' -Configuration Debug

# 测试用 Release 包：把调试密钥库当参数传入，得到未带调试标记的构建
./tools/build_mobile.ps1 -Godot '...' -Configuration Release `
    -Keystore "$env:APPDATA\Godot\keystores\debug.keystore" `
    -KeystoreUser androiddebugkey -KeystorePass android -SkipTests

# 正式包：用你自己的发布证书
./tools/build_mobile.ps1 -Godot '...' -Configuration Release -Keystore release.keystore -KeystoreUser <别名> -KeystorePass <密码>
```

| 参数 | 说明 |
| --- | --- |
| `-Targets` | `APK`（默认）、`AAB`、`Both` |
| `-Configuration` | `Release`（默认）或 `Debug` |
| `-Keystore` `-KeystoreUser` `-KeystorePass` | Release 构建的签名身份。**不要写进仓库**，脚本只在导出期间把它们写进预设，结束后立即还原 |
| `-Mirror` | 供 GitHub 与 Google 不通畅的网络使用，见下文 [AAB](#aab) |
| `-SkipTests` | 跳过测试，不建议 |

产物在 `android/`：`Yingzao-Puzuo-v0.0.4-arm-debug.apk`、`Yingzao-Puzuo-v0.0.4-arm-release.apk`、`Yingzao-Puzuo-v0.0.4-release.aab`。脚本会打开每个包，核对两种 ABI 的引擎库、榫卯数据、脚本和工程文件都在里面，最后输出每个文件的 SHA256。

### 签名

Godot 4.8 把签名身份放在导出预设的 `keystore/debug`、`keystore/release` 等选项里。仓库中的预设不包含这些键。没有 `-Keystore` 时 Debug 构建使用编辑器设置里的调试密钥库；Release 构建会被 Godot 拒绝并报“找不到发布密钥库”。

随本版提供的 Release 测试包是用调试证书签名的，只适合安装测试。正式发布前：

1. 生成自己的发布密钥库（`keytool -genkeypair -keystore release.keystore ...`），妥善备份。
2. 把 `export_presets.cfg` 中两个 Android 预设的 `package/unique_name` 改为你拥有的包名。
3. 用 `-Keystore …` 构建并上架。

### AAB

AAB 走 Gradle 构建，工程在 `project/android/build/`，是 Godot 官方 Android 构建模板的原样副本，随仓库提交，没有做任何修改。构件数据、图标、应用名、清单等都在导出时由 Godot 写入工程的导出副本，改这里的文件不会影响 Godot 导出的结果。

```powershell
$env:JAVA_HOME = 'D:\path\to\jdk17'          # java 不在 PATH 上时
./tools/build_mobile.ps1 -Godot '...' -Configuration Release -Targets AAB `
    -Keystore "$env:APPDATA\Godot\keystores\debug.keystore" -KeystoreUser androiddebugkey -KeystorePass android
```

首次构建要联网下载三类东西，之后都缓存在 `%USERPROFILE%\.gradle\`：

| 依赖 | 来源 | 本机情况（2026-12-28） |
| --- | --- | --- |
| Gradle 8.14.5 分发包（138 MB） | `services.gradle.org`，实际 307 跳转到 `github.com` | **GitHub 超时，直接构建失败** |
| Android Gradle Plugin 8.13.2、Kotlin 2.1.21 等 | Google Maven、Maven Central、Gradle 插件门户 | 可达 |
| `godot-lib` | 不下载。导出器从已安装的导出模板里把 `godot-lib.template_release.aar` 复制进 `libs/` | — |

GitHub 不通时加 `-Mirror`：脚本在构建期间把 Gradle 包装器指向腾讯云镜像的同一分发包，并钉住 Gradle 官方公布的 SHA256（`6f74b601…98e854`，镜像内容与之逐字节一致才会被解压），同时把阿里云的 `google()`、`mavenCentral()` 镜像排在原仓库之前。构建结束后这些改动全部还原，`-Mirror` 路径已在本机完整跑通。

也可以手动把分发包放进包装器缓存：从镜像下载 `gradle-8.14.5-bin.zip`，核对 SHA256 后放到 `%USERPROFILE%\.gradle\wrapper\dists\gradle-8.14.5-bin\<哈希目录>\`。哈希目录名由分发包 URL 算出，目录已存在时直接放入即可。

构建结束后 Gradle 守护进程会继续驻留（默认空闲三小时后自行退出），不占用构建结果。想立即结束：在 `project/android/build/` 下运行 `gradlew.bat --stop`。

### 屏幕方向

`project.godot` 设了 `display/window/handheld/orientation=4`（随重力感应的横屏）。但 Godot 在桌面上启动时会把这项设置**改写成当前屏幕的方向**，与工程文件里写的值无关：在 Windows 上无论是运行还是导出，读到的都是 0（固定横屏），打进包里的 `project.binary` 存的也是 0。这是引擎行为，已在 Godot 4.8 源码 `editor/export/editor_export_platform_apple_embedded.cpp` 与本机实测中确认。由此产生三处后果与对应处理：

| 位置 | 导出时的值 | 处理 |
| --- | --- | --- |
| APK 清单 `screenOrientation` | `0`（固定横屏） | `lesson.gd` 在 Android 与 iOS 上启动时调用 `DisplayServer.screen_set_orientation(SCREEN_SENSOR_LANDSCAPE)`。导出模板的 Android 运行库带有这条桥接（Java 侧 `setScreenOrientation` → `setRequestedOrientation`），已从导出包的 `classes.dex` 与 `libgodot_android.so` 中确认 |
| AAB 清单 `screenOrientation` | 同样是 `0`。导出器另行生成清单写入 Gradle 工程的导出副本，`project/android/build/` 里那份不参与 | 同上，靠运行时切换 |
| iOS `Info.plist` 的 `UISupportedInterfaceOrientations` | iPhone 只有 LandscapeLeft，iPad 只有 LandscapeRight | iOS 只允许 plist 里列出的方向，所以 `tools/ios_project_fix.py` 在每次导出后把它改成两个横屏方向 |

运行时切换方向这一步仍需实机确认，见 [known-issues.md](known-issues.md)。

## iOS

Godot 可以在任何桌面上导出 Xcode 工程；编译、签名、生成 IPA 需要 macOS 与 Xcode。本版的 Xcode 工程是在 Windows 上生成的，生成后立即校验。

```powershell
# Windows
./tools/build_ios.ps1 -Godot 'C:/Godot/Godot_v4.8-stable_win64_console.exe'
# 填入自己的 Team ID 与 Bundle ID，Xcode 里就不用再改
./tools/build_ios.ps1 -Godot '...' -Team A1B2C3D4E5 -BundleIdentifier com.example.puzuo
```

```bash
# macOS
tools/build_ios.sh /Applications/Godot.app/Contents/MacOS/Godot [TEAM_ID BUNDLE_ID]
```

两个脚本做的事相同：

1. 把 Team ID 与 Bundle ID 临时写进 iOS 预设（Godot 没有这两项就拒绝导出；不传参数时用占位值），导出后还原。
2. 导出到 `ios/Xcode/Yingzao-Puzuo-v0_0_4/`：`Yingzao-Puzuo-v0_0_4.xcodeproj`、同名 `.pck`、`.xcframework`，以及 `AccessKit`、`MoltenVK` 等依赖。工程名里的点号换成下划线，因为 Xcode 会把它当作文件扩展名截掉。
3. 运行 `tools/ios_project_fix.py`：修正 plist 的方向，并核对 pbxproj 里的设备族（iPhone 与 iPad）、Team、产品名、版本号、包名，`.pck` 里的榫卯数据与脚本，以及 arm64 真机静态库。任何一项缺失脚本即失败。

之后在 Mac 上：

1. 用 Xcode 打开 `.xcodeproj`，在 Signing & Capabilities 里选择你的 Team。
2. **应用图标**：准备一张 1024×1024 的 PNG，填到 iOS 预设的 Icon，或在 Xcode 的 Asset Catalog 里设置。仓库里只有用于 Windows 和 Android 的印章图标。
3. Product → Archive，导出 IPA 并上传。正式包的 Bundle ID 需要改为你自己名下的。

`ios_project_fix.py <目录> --check` 只校验不修改，退出码非 0 表示有缺失项。

没有提供“一条命令出 IPA”的脚本：Godot 自己的 IPA 构建在内部生成 Xcode 工程，无法在打包前修正 plist，产出的包在 iPhone 上只能朝一个方向横屏。

## 版本号

版本号出现在以下位置，升版时一起改：

| 位置 | 内容 |
| --- | --- |
| `project/project.godot` | `config/version`。首页显示的版本号从这里读取 |
| `project/export_presets.cfg` | 各预设的 `export_path`、`version/name`、`version/code`，Windows 的 `file_version`、`product_version`，iOS 的 `short_version`、`version` |
| `tools/build.ps1`、`tools/build_mobile.ps1`、`tools/build_ios.ps1` | `$Version` |
| `tools/build_ios.sh` | 从 `project.godot` 读取 |

## 文案与字体

三个内嵌字体都是子集，界面文案里出现子集以外的字会显示成空方框。触摸测试内置了审计：它扫描 `project/scripts/*.gd` 的字符串字面量，逐字核对 `sans.ttf`、`serif.ttf` 与 `brush.ttf`，有缺字时输出 `TEXT_AUDIT missing=N` 并失败。新增或修改文案后请跑一次测试。

需要补字时用 `tools/build_fonts.py` 从 OFL 源字体重建子集，源文件的下载地址与 SHA256 写在脚本开头：

```powershell
python tools/build_fonts.py --sources <放三个源字体的目录>            # 重写 project/assets/*.ttf
python tools/build_fonts.py --sources <目录> --check                  # 只报告是否缺字
```

字符集取脚本字面量、榫卯数据里的构件名与现有子集的并集，重建不会丢掉 Windows 版正在使用的字。可变字体按脚本里记录的字重实例化（Serif 650、Sans 470），与 v0.0.3 已有的字形逐点一致。脚本保留源字体自己的时间戳，同样的输入重复构建得到逐字节相同的文件，只补了字的子集才会在版本库里显示为改动。

重建之后要重新导入工程，应用内的缺字审计才会读到新子集。构建脚本会自动导入；单独以 `--script` 运行测试之前先执行一次：

```powershell
godot --headless --path project --import --quit
```
