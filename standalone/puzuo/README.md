# 宋式补间铺作 · 三维绘图单关

[下载 v0.0.3 Windows x64 单文件版](https://github.com/yangshenlong/yingzaofashi-liujiachuan-godot/releases/download/v0.0.3/Yingzao-Puzuo-v0.0.3-Windows-x64.exe)　·　[发行说明](https://github.com/yangshenlong/yingzaofashi-liujiachuan-godot/releases/tag/v0.0.3)　·　[历史版本 v0.0.2](https://github.com/yangshenlong/yingzaofashi-liujiachuan-godot/releases/tag/v0.0.2)

双击可执行文件后，点「开始绘图」。本版只开放一个练习，全程离线。所有构件、文字和画面都已嵌入文件。进度只在当前窗口保留，返回首页或退出会清空。安卓和 iOS 暂未发布。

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

按手绘图的两处外跳和下昂托枓关系，采用五铺作外单抄单下昂、里转双抄的图解。正心顶层压槽枋依同型图推定。材高十五分，契高六分，层距二十一分，出跳间距三十分。统一提供足材属于教学简化。详见[构造依据与复核](MODEL.md)。

## 独立开发与验收

独立导入此目录的 `project/project.godot`，使用 Godot 4.8 stable 运行。上一级的 `.gdignore` 防止原工程导入本关。独立应用使用自己的用户目录，不读取旧课件、学习进度或接口配置。

`tools/generate_joinery.py` 生成开口、承座与剖面数据，结果保存在 `project/assets/joinery.json`。`pattern.gd` 管理构件和讲解，`timber.gd` 建立显示与拾取共用的网格，`joint_study.gd` 用同一网格呈现局部特写。`studio.gd` 管理主视角，`sheet.gd` 画侧剖图，`lesson.gd` 管理交互，`desk.gd`、`paper.gd` 和 `illustration.gd` 绘制界面。普通运行和导出无需 Python 或 Blender。

安装[同版本标准导出模板](https://godotengine.org/download/archive/4.8-stable/)后，在此目录用 PowerShell 7 运行下面的命令。也可用 `-Template` 指定官方 `windows_release_x86_64.exe` 的本地路径。

```powershell
./tools/build.ps1 -Godot 'C:/Godot/Godot_v4.8-stable_win64_console.exe'
```

脚本会导入项目、在窗口中发送鼠标与键盘事件、验证十二个视角的落点和撤销，再导出到 `windows/`。需要可用的桌面图形环境。生成的可执行文件内嵌 PCK。

## 资源说明

木构几何和纹理由程序生成。背景为本关生成的水墨山水纸面。字体采用 Ma Shan Zheng、Noto Serif SC 和 Noto Sans SC 子集，许可为 SIL OFL 1.1。Godot、代码和字体许可文本均在 `project/assets/`，运行时也可在「操作」内查看。
