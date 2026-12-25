# 《营造法式》六架椽屋数字化教学实践平台 v1.0.0 路线图与现状诊断

> 文档定位：阶段 0 盘点基线与 Milestone 1–5 迭代执行清单  
> 工程路径：`Godot平台工程/`（仅修改本目录内部文件，不触碰论文主稿、Blender 工程、矢量插图与验收归档）

## 一、现状盘点基线（2026-12-23）

| 维度 | 现状实测值 | 备注 |
| :--- | :--- | :--- |
| 引擎版本 | Godot Engine v4.8.stable | 控制台无头检验可用 |
| 正式三维模型（`assets/models/*.glb`） | 4 套全部成功加载（`glb_official`） | M-01(V1)=508, M-02(V2)=500, M-03(V3)=513, M-04(V2_P5)=672，合计 **2,193** 实例 |
| 语义构件映射 | 正向 2,193 / 2,193（100%） | 52 类实模 + 2 类概念卡（`BoFengBan`、`ZheChuanBan`），合计 54 项 L2 |
| 五级知识单元 | 111 项 | L1=25, L2=54, L3=10, L4=10, L5=12 |
| 知识图谱与检索词 | 396 条边 / 286 条检索词 | 含 217 条权威 `alias_index` 与清式术语污染拦截表 |
| 原典与遗构语料 | 29 条切片 | 24 条《营造法式》原典与校注 + 5 条宋金遗构互证 |
| 装配 DAG | 10 步 / 14 边（无环） | 9 条主链边 + 5 条跨步重力承托传递边 |
| 练习题库 | 8 题 / 3 类 | 缺少读图指认（三维点选）与工序试错题型 |
| 双轴 Paradata | 2,193 / 2,193 挂载完整 | A=1,761, B=318, C=66, D=48（D 层望版/瓦作边界依据仍为 A、表达为示意） |
| 基线 `headless_verify.gd` | 通过（退出码 0） | 0 Errors |

## 二、已识别核心缺口与 Bug 清单

1. **剖切态射线拾取穿透失效 & 碰撞体过粗**
   - `camera_rig.gd` 的 `raycast_from_screen` 未按 `clip_plane` 剔除被着色器 `discard` 的前景碰撞体，导致正交剖切模式下点击深层构件（内柱、驼峰、垫方、挑斡、薄隐枓等）易被前景透明化部位拦截。
   - `model_manager.gd` 默认挂载粗 `BoxShape3D` 包围盒，斜置屋面（`RoofBoundary`/`WangBan`）、椽木（`Chuan`）、下昂（`XiaAng`）存在严重射线误遮挡。
2. **52+2 全构件讲解深度不足 & 缺少浏览/透视工具**
   - 54 条 L2 单元缺乏独立的 `structural_role`、`construction_method`、上下左右相接构件清单字段，`format_card_bbcode` 仅回退显示简短 `primary_text_ref`。
   - 缺少按子系统/间缝浏览的《构件结构树》，缺少单构件/单节点的 **孤立检视（Isolate）** 与 **半透明透视（X-Ray）**，以及同类构件高亮切换。
   - `ModelManager._build_procedural_fallback` 中 P4 四铺作分支误建了 `NiDaoGong`（应仅 P5 建泥道栱/慢栱/瓜子栱）。
3. **F-03 十步搭建周期教学表现与考核闭环待深化**
   - STEP_01（平壁点草架 1:10 侧样放样）无三维放样辅助线框引导。
   - 缺少柔和入场动画、播放/暂停/步进/倍速（0.5x/1x/2x）控制。
   - 自主攒装模式下缺乏精确红光缺失前置部位定位、“一键查看缺失前置部位”按钮与完成后搭建复盘卡（用时/越序/易错提示/重练）。
   - 需强化 4 套方案切换时每步差异高亮与自动运镜。
4. **缺少内置知识百科、版本校勘与交互定量推演工具**
   - 五级知识单元、29 条语料切片、宋清术语速查表缺乏可视化百科检索面板。
   - 缺乏“卷三十一陶湘本图十九、图二十校订对照”与“四/五铺作五项非等幅标高增量”专题展示。
   - 缺乏前端交互式“第五等材非线性换算对比器”（角柱差 6.24 mm、8.80 寸超限、390 分° 错半档、266/342/266 求解）与“换瓦敏感性联动试算条”（㼧瓦 `0.2700` → `+14.19 mm` 变为 瓪瓦 `0.2625` → `−11.51 mm`，临界 `k ≈ 0.26586`）。
5. **辅助学习闭环不完整**
   - `practice_exercises.json` 仅 8 题 3 类，缺乏三维视口直接点选作答（`pick_3d`）、盲测开关、错题本、4 个一键引导课堂微课（S-01..S-04）与 `user://learning_progress.json` 持久化。
6. **学生自助 API Key 配置与上下文问答待补齐**
   - 原 `LLMClient` 仅支持环境变量读取，零代码基础学生无法在界面内配置 API Key（需支持 DeepSeek/智谱/通义/Kimi/OpenAI/Anthropic/自定义兼容接口、掩码显示、`max_tokens=2400`、真实 HTTP 测试延迟、仅存 `user://llm_user_config.json`）。
   - 问答界面缺少当前视口上下文注入、快捷追问芯片、加载态与取消按钮、可折叠检索依据溯源面板与历史记录。

## 三、学术与安全红线核对准则

- 不修改 `data/liujiachuan_params.json` 任何冻结算例真值（第六等材 `1 分° = 12.48 mm`）。
- 四铺作单抄严守单栱造（柱心 72 分° 令栱，无泥道栱与慢栱）；五铺作柱心 62 分° 泥道栱叠 92 分° 慢栱、第一跳 62 分° 瓜子栱。
- 高平开化寺大雄宝殿与泽州河底成汤庙正殿两柱间均无木构出跳补间铺作，仅可参照柱头；补间挑斡须指向金初陵川龙岩寺中殿（1129）与西溪二仙庙后殿（1142）。
- 坚持双轴 Paradata 分离：`evidence_level` (A/B/C/U) × `representation_fidelity` (完整/近似/示意/省略)，D 层望版/瓦作边界依据仍为 A、表达为示意。
- 学生 API Key 仅保存至 `user://llm_user_config.json`，严禁写入 `res://`、日志、报错或截图。

## 四、Milestone 1–5 迭代计划与门禁

- **M1：底层交互与视觉基础设施**
  - 新增 `section_clip_xray.gdshader` 透视着色器
  - 升级 `model_manager.gd`（trimesh 碰撞、孤立/X-Ray、自定义红/金高亮、步骤入场动画、修正 fallback P4 泥道栱）
  - 升级 `camera_rig.gd`（按 `clip_plane` 裁剪射线并过滤隐藏前景）
  - 升级 `theme_builder.gd`（深/浅双学术主题）
  - 新增 `component_tree_panel.gd`（子系统/间缝双视图构件结构树）
  - 门禁：`headless_verify.gd` 0 Errors
- **M2：全周期 10 步搭建深化**
  - 新增 `diancaojia_visualizer.gd`（平壁点草架 1:10 侧样放样三维引导）
  - 升级 `f03_assembly_dag.gd` 与 UI（导览/考核双模式、步进/暂停/倍速、四方案差异高亮与运镜、红光缺件定位与一键跳转、复盘卡片）
  - 门禁：`headless_verify.gd` 0 Errors
- **M3：52+2 全构件深度讲解、知识百科与定量推演**
  - 新增 `data/component_details_v1.json`（覆盖全部 52 实模 + 2 概念卡）
  - 升级 `data_repository.gd` 与 `f02_knowledge_paradata.gd`（6 大板块、邻接构件点击跳转、当前方案 L3 置顶、一键跳施工步、双轴依据与原典摘录）
  - 新增 `encyclopedia_panel.gd`（五级单元检索、29 语料浏览、宋清速查、版本校勘与五项非等幅增量专题）
  - 升级 `f04_variant_coupling.gd` 并新增 `quantitative_tools_panel.gd`（第五等材非线性对比器、换瓦敏感性试算条）
  - 门禁：`headless_verify.gd` 0 Errors
- **M4：学生自助 API Key 配置与上下文 GraphRAG 问答**
  - 升级 `llm_client.gd`（7 厂商预设、`user://llm_user_config.json` 安全读写、掩码、测连、取消、`max_tokens=2400`）
  - 新增 `api_config_dialog.gd`（零代码弹窗）
  - 升级 `graphrag_retriever.gd`、`graphrag_agent.gd` 与问答 UI（上下文注入、快捷追问、加载/取消、溯源折叠面板、历史记录、无缝离线回退）
  - 门禁：`headless_verify.gd` 0 Errors
- **M5：辅助学习闭环、全量专项回归与发布文档**
  - 新增 `learning_progress.gd`（`user://learning_progress.json`）
  - 新增 `micro_lesson_panel.gd`（S-01..S-04 四个一键引导课堂微课）
  - 扩充 `practice_exercises.json` 至 20 题（5 类含 `pick_3d` 三维点选题），升级 `f05_reasoning_quiz.gd`（盲测、错题本、进度存档）
  - 新增 `scripts/tools/regression_test_v1.gd` 全量断言测试（52+2 构件非空、剖切射线穿透、4 模型 10 步通关与越序拦截、定量算例核算、API 安全与离线回退、题库与进度、主场景与主题）
  - 撰写 `README_RELEASE_v1.0.md` 与 `RELEASE_NOTES_v1.0.md`
  - 最终门禁：`headless_verify.gd` 与 `regression_test_v1.gd` 均退出码 0、0 Errors、0 Leaks
