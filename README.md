# 《营造法式》六架椽屋数字化教学实践平台（Godot 4.8）

[![License: Code MIT](https://img.shields.io/badge/Code-MIT-blue.svg)](./LICENSE)
[![License: Data CC BY-NC 4.0](https://img.shields.io/badge/Models%20%26%20Data-CC%20BY--NC%204.0-green.svg)](./LICENSE-DATA.md)
[![Godot 4.8](https://img.shields.io/badge/Godot-4.8.stable-478cbf.svg)](https://godotengine.org/)

面向高校《中国建筑史》课程的实时三维教学平台原型，基于 **Blender 5.1 → glTF 2.0 (`.glb`) → Godot 4.8.stable** 全开源链路构建，**零外部常驻 Python 服务**、**不填 API Key 亦可完整离线运行**。

平台围绕《营造法式》卷三十一“六架椽屋”展开，内置四套同地盘对照模型（共 **2,193 个语义网格实例**，覆盖 **52 类实模构件 + 2 类概念卡**），践行《伦敦宪章》与《塞维利亚原则》的复原透明度要求，将“复原依据来源（A / B / C / U）”与“几何表达保真度（完整 / 近似 / 示意 / 省略）”双轴独立记录。

---

## 界面预览

| 正交剖切与卷三十一线稿叠合 | 四/五铺作耦合、Paradata 与力流 |
| :---: | :---: |
| ![正交剖切](screenshots/S01_ortho_section_vol31_overlay.png) | ![四五铺作耦合](screenshots/S03_p5_coupling_paradata_forceflow.png) |

| 十步营造工序与越序拦截 | 构件拼装工坊（8 关） |
| :---: | :---: |
| ![十步工序](screenshots/v1.0/v1_02_dag_violation_red.png) | ![构件工坊](screenshots/v1.0/wb_01_p4_align_green.png) |

| 瓦作/石作/小木作/彩画作联动展示 | 内置 GraphRAG 问答与视口锚点 |
| :---: | :---: |
| ![四作展示](screenshots/v1.0/crafts_02_tile_slice_pingqi.png) | ![GraphRAG问答](screenshots/S04_graphrag_viewport_linkage.png) |

---

## 四套同地盘三维模型（第六等材 `1 分° = 12.48 mm`）

| 资产文件 | 方案 | 梁架与进深分段 | 铺作制式 | 实例数 |
| :--- | :--- | :--- | :--- | :---: |
| `assets/models/M-01_V1_Fenxin.glb` | `V1` | 分心用三柱（3 + 3） | 四铺作单抄（全用单栱造） | 508 |
| `assets/models/M-02_V2_RufuSichuan.glb` | `V2` | 乳栿对四椽栿用三柱（2 + 4） | 四铺作单抄（全用单栱造） | 500 |
| `assets/models/M-03_V3_RufuZhaqian.glb` | `V3` | 前乳栿后劄牵用四柱（2 + 3 + 1） | 四铺作单抄（全用单栱造） | 513 |
| `assets/models/M-04_V2_P5_Xiaang.glb` | `V2_P5` | 沿用 V2 地盘对照（2 + 4） | 五铺作单抄单下昂（重栱造） | 672 |

---

## 核心功能与架构

### 教学功能模块

| 模块 | 主要脚本 | 核心能力 |
| :--- | :--- | :--- |
| **拆解、剖切与结构树** | `core/viewport_stage.gd`, `core/section_material_system.gd`, `ui/component_tree_panel.gd` | 四级拆解、正交剖切与穿透拾取（自动过滤已裁切前景）、卷三十一线稿叠合、孤立检视 / X-Ray / 同类高亮 |
| **F-02 讲解卡与双轴溯源** | `modules/f02_knowledge_paradata.gd`, `ui/encyclopedia_panel.gd` | 52+2 全构件六板块讲解卡（含邻接构件跳转、施工步直达、双轴 Paradata 与原典摘录）、知识百科（111 单元 / 396 边 / 286 检索词 / 29 语料切片）、宋清术语速查表 |
| **F-03 十步工序沙盒** | `modules/f03_assembly_dag.gd`, `core/diancaojia_visualizer.gd` | 覆盖 `STEP_01` 平壁点草架放样到 `STEP_10` 屋面合龙；导览与自主攒装双模式、越序红光定位与复盘卡片 |
| **F-04 侧样耦合与定量推演** | `modules/f04_variant_coupling.gd`, `core/force_flow_visualizer.gd`, `ui/quantitative_tools_panel.gd` | 四方案无缝切换、P4⇄P5 五项非等幅变化与力流矢量线、第五等材非线性换算对比器、换瓦敏感性联动试算 |
| **F-05 思辨题库与课堂引导** | `modules/f05_reasoning_quiz.gd`, `ui/micro_lesson_panel.gd`, `core/learning_progress.gd` | 20 道 5 类交互题（含三维视口直接点选 `pick_3d`、盲测与错题本）、4 个引导任务（S-01..S-04）、本地进度持久化 |
| **F-06 内置 GraphRAG 智能体** | `agent/graphrag_retriever.gd`, `agent/llm_client.gd`, `agent/graphrag_agent.gd`, `ui/api_config_dialog.gd` | 进程内实体消解、多跳图谱召回与原典注入；支持 7 类主流/兼容 API 预设，密钥仅存本机 `user://llm_user_config.json`，断网或无密钥自动回退离线合成 |
| **F-07 构件拼装工坊（8 关）** | `modules/f07_puzuo_builder.gd`, `core/puzuo_workbench.gd`, `ui/puzuo_builder_panel.gd` | 交互式对齐、旋转吸附、选型与查错：四/五铺作柱头铺作、补间挑斡、屋脊三角桁架、单缝排架、错漏排查、小木作格子门、石作台基柱础与瓦作檐口 |
| **四作拓展可视化** | `core/four_crafts_visualizer.gd` | 与大木作统一剖切着色器的瓦作、石作、小木作、彩画作联动示意 |

### 核心领域与基础设施层

- `core/building_spec.gd`：统一的参数与算例真值口径入口（基于 `data/liujiachuan_params.json`）。
- `core/glb_asset_store.gd`：GLB 资产加载、包围盒与碰撞体构建复用。
- `core/section_material_system.gd`：写实、Paradata 四色光谱、X-Ray 与剖切平面的统一着色管理。
- `core/viewport_stage.gd`：视口状态、面板联动与工坊/整屋模式切换的单一入口。
- 领域术语约定见 [CONTEXT.md](./CONTEXT.md)。

---

## 快速开始

### 1. 运行平台
1. 安装 **Godot 4.8.stable**（标准版或控制台版）。
2. 导入本目录内的 `project.godot`。
3. 按 `F5` 运行（默认窗口 `1600×960`，使用 `gl_compatibility` 渲染后端）。

详细操作说明请阅读 [《v1.0.0 用户使用手册》](./README_RELEASE_v1.0.md) 与 [发行说明](./RELEASE_NOTES_v1.0.md)。

### 2. API Key 安全配置（可选）
- 不填写任何 API Key 即可完整使用离线检索问答、四段式结构化答复与三维视口锚点。
- 如需接入在线大模型，点击界面内 **“API 配置”** 按钮选择厂商预设（DeepSeek、智谱 GLM、通义千问、Kimi、OpenAI、Anthropic 或自定义兼容接口）。
- 密钥**仅保存于本机用户目录 `user://llm_user_config.json`**，绝不写入 `res://` 工程目录；[data/llm_config.example.json](./data/llm_config.example.json) 仅保留环境变量名示例。

### 3. 自动化校验与回归测试

```powershell
# 刷新全局类缓存（增删含 class_name 的脚本后执行）
Godot_v4.8-stable_win64_console.exe --headless --path . --import --quit

# 基础数据、模型连通性与 Paradata 校验
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://scripts/tools/headless_verify.gd

# 全量回归测试（无泄漏、不污染真实 user:// 文件）
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://scripts/tools/regression_test_v1.gd

# 自动化场景截屏
Godot_v4.8-stable_win64_console.exe --path . --windowed --resolution 1600x960 -- --capture-scenarios
```

> 注：`scripts/tools/run_benchmark_40q*.py` 为论文实验辅助脚本，其原始导出日志与大体积审计文件位于本地 `audits/` 目录（已由 `.gitignore` 排除，不随代码仓库分发）。

---

## 学术口径与边界提示

- 四铺作单抄柱心只置 `72 分° 令栱`（无泥道栱、慢栱、瓜子栱）；五铺作重栱对照方案柱心叠置 `62 分° 泥道栱` 与 `92 分° 慢栱`，第一跳置 `62 分° 瓜子栱`。
- 北宋高平开化寺大雄宝殿（1073）与泽州河底成汤庙正殿（1108）均无木构出跳补间铺作，仅用于柱头参照，不用于实证补间挑斡；补间挑斡须参照金初陵川龙岩寺中殿（1129）与西溪二仙庙后殿（1142）。
- 换材（第五等材）、换瓦敏感性与举高试算均为纯前端对比演算，不改变第六等材冻结基准。

---

## 许可协议与引用

- **软件代码**：[MIT License](./LICENSE)
- **三维模型、线稿、截图与教学数据**：[CC BY-NC 4.0](./LICENSE-DATA.md)
- **学术引用**：仓库内置 [CITATION.cff](./CITATION.cff)，可直接通过 GitHub 右侧 “Cite this repository” 生成引用格式。
