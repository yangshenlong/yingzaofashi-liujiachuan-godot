# RELEASE NOTES — 《营造法式》六架椽屋数字化教学实践平台 v1.0.0

**发布版本**：`v1.0.0`（首次正式发布版）  
**发布日期**：2026-12-23  
**适用课程**：高校《中国建筑史》理论讲授、大木构造实训与课程思辨研讨  
**技术栈**：Blender 5.1 → glTF 2.0 (`.glb`) → Godot 4.8.stable（全进程内置 GraphRAG，零外部后台服务）

---

## 一、核心升级摘要（相对论文原型 v0.x）

1. **底层交互与视觉基础设施加固**
   - 新增 `assets/shaders/section_clip_xray.gdshader` 半透明透视着色器，消除 X-Ray 与常规写实通道的深度排序伪影。
   - `model_manager.gd` 碰撞体由粗 `BoxShape3D` 升级为三角面级 `create_trimesh_shape()`，并新增 **孤立检视（Isolate）**、**半透明透视（X-Ray）**、**同类高亮**、步骤入场落位动画与自定义颜色（金/红）高亮。
   - `camera_rig.gd` 实现 `raycast_world_ray_clipped` / `raycast_from_screen_clipped`，严格按 `clip_plane` 裁剪射线区间并剔除隐藏前景碰撞体，彻底解决剖切模式下深层构件拾取被遮挡的痛点。
   - `theme_builder.gd` 新增深色工作室 / 浅色宣纸高对比双学术主题。
   - 新增 `component_tree_panel.gd`《构件结构树》，支持按四大子系统或间缝/单朵铺作浏览、过滤与快捷检视。
   - 修正 `model_manager.gd` 程序化回退分支中四铺作误建 `NiDaoGong` / `GuaZiGong` 的口径瑕疵。

2. **覆盖六架椽屋全周期 10 步搭建（STEP_01 → STEP_10）**
   - 新增 `diancaojia_visualizer.gd`：严格按第六等材冻结真值在三维视口绘制 STEP_01「平壁点草架 1:10 侧样放样」引导线框与标注。
   - 全面升级 `f03_assembly_dag.gd`：教学导览/自主攒装考核双模式、播放/暂停/步进/0.5×–2.0×倍速、四方案差异说明与自动运镜、越序三维红光定位缺失承托构件、“一键查看缺失前置部位”与搭建完成复盘卡片。

3. **52+2 全构件深度讲解、知识百科与定量推演**
   - 新增 `data/component_details_v1.json`，覆盖全部 **54 项 L2**（52 类实模 + 抟风版/遮椽版 2 项概念卡），确保无空字段、无缺失讲解。
   - 升级 `data_repository.gd` 与 `f02_knowledge_paradata.gd`：六板块详情卡支持可点击邻接构件跳转、当前方案 L3 节点优先置顶、一键跳转对应施工步、双轴 Paradata 分离标注与原典条文摘录。
   - 新增 `encyclopedia_panel.gd`《知识百科与检索面板》（五级单元 111 项、286 词检索、29 条原典与遗构语料、宋清速查表、卷三十一陶本图十九/图二十校订对照与四/五铺作五项非等幅标高增量专题）。
   - 新增 `quantitative_tools_panel.gd`（第五等材非线性换算对比器、五铺作换瓦敏感性联动试算条）。

4. **学生自助 API Key 配置与上下文 GraphRAG 问答**
   - 升级 `llm_client.gd`：内置 7 大厂商预设（DeepSeek、智谱 GLM、通义千问、Kimi、OpenAI、Anthropic、自定义 OpenAI 兼容接口），支持 `user://llm_user_config.json` 安全存储、密钥掩码脱敏、`max_tokens=2400`、真实 HTTP 状态与延迟测连、取消请求及无 Key/断网无缝回退离线引擎。
   - 新增 `api_config_dialog.gd` 零代码配置弹窗。
   - 升级 `graphrag_retriever.gd`、`graphrag_agent.gd` 与问答 UI：视口上下文注入、快捷追问芯片、加载态/取消按钮、可折叠检索依据溯源面板、三维视口锚点与历史问答切换。

5. **辅助学习闭环与自动化回归测试**
   - 新增 `learning_progress.gd`（`user://learning_progress.json`）与 `micro_lesson_panel.gd`（S-01..S-04 四个一键引导式微课任务）。
   - 扩充 `practice_exercises.json` 至 **20 题 5 类**，支持 `pick_3d` 三维视口直接点选作答、盲测开关与错题本。
   - 新增 `scripts/tools/regression_test_v1.gd` 全量自动化回归测试套件。

---

## 二、学术红线与安全合规核验表

| 红线项 | 核验状态 | 实测说明 |
| :--- | :--- | :--- |
| `liujiachuan_params.json` 冻结真值未改动 | ✅ 通过 | 第六等材 `1 分° = 12.48 mm` 与全部算例真值原样保留 |
| 四铺作单栱造 / 五铺作重栱造口径 | ✅ 通过 | P4 严守 72 分° 令栱无泥道/慢栱；P5 配 62 分° 泥道栱叠 92 分° 慢栱、第一跳 62 分° 瓜子栱 |
| 宋金遗构边界 | ✅ 通过 | 开化寺与河底成汤庙无木构出跳补间铺作，仅证柱头；补间挑斡指向金初陵川龙岩寺中殿（1129）与西溪二仙庙后殿（1142） |
| 双轴 Paradata 分离原则 | ✅ 通过 | `WangBan`/`RoofBoundary` 均为 `evidence_level="A"`、`representation_fidelity="示意"` |
| API Key 安全存储 | ✅ 通过 | 仅读写 `user://llm_user_config.json`，`res://` 零密钥文件，UI 与报错全脱敏 |
| 论文其他目录零修改 | ✅ 通过 | 所有变更仅位于 `Godot平台工程/` 内 |

---

## 三、自动化验收结果

- `headless_verify.gd`：**退出码 0，0 Errors**（`L1=25, L2=54, L3=10, L4=10, L5=12, component_details=54, DAG_steps=10, corpus_chunks=29, kg_edges=396, aliases_indexed=286`，4 套正式 `.glb` 共 **2,193** 实例 100% 正向连通图谱与挂载 Paradata）。
- `regression_test_v1.gd`：**退出码 0，75 / 75 PASSED，0 FAILED，0 Errors，0 Leaks**：
  - TEST 1：52+2 全量构件详情非空、六板块 BBCode 完整、双轴分离红线（`WangBan`/`RoofBoundary` 依据 A、表达示意）通过；
  - TEST 2：4 套 `.glb` 实例数精确一致（508/500/513/672=2,193），V2 与 V2_P5 剖切态射线成功过滤裁切前景并命中保留侧深层构件；
  - TEST 3：V1/V2/V3/V2_P5 点草架放样构建、10 步 DAG 越序红光拦截（含首个缺失前置步精确返回）、10 步合法通关与复盘卡统计通过；
  - TEST 4：第五等材非线性换算（角柱误差 `6.24 mm`、原网椽距 `8.80 寸`、`266/342/266` 通面阔 `874 分°`）与换瓦敏感性（`0.2700 → +14.19 mm`、`0.26586 → ≈0.00 mm`、`0.2625 → −11.51 mm`）通过；
  - TEST 5：API Key `user://llm_user_config.json` 安全读写（`max_tokens=2400`）、掩码脱敏、`res://` 零密钥文件、清除密钥与离线四段式回退问答+视口锚点通过；
  - TEST 6：20 题 5 类题库、`pick_3d` 三维点选判分与 `user://learning_progress.json` 持久化通过；
  - TEST 7：`res://scenes/main.tscn` 全量实例化、深/浅双主题切换与全部新增面板挂载通过。
