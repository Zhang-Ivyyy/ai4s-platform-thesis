# TANDA AI4S 材料研发操作系统架构与研发闭环

TANDA AI4S 面向高校科研人员、企业研发团队、计算与实验科学家、工程工艺团队和产业合作伙伴。系统以研发问题、性能目标和工艺约束为输入，由平台统一编排任务和调用专业能力，串起文献调研、建模筛选、计算与实验验证，以及结果回流和迭代优化。总体架构将产业化交付纳入平台覆盖范围。

## 一、平台架构

| 层级 | 职责与组成 |
| --- | --- |
| 用户与产业需求层 | 提出研发问题，给出可验证的性能门槛与工艺约束。例如设计 CO₂ 还原催化剂，要求活性大于 `x`、选择性大于 `y`。 |
| AI4S 操作系统与 Agent 协同层 | TANDA 负责任务规划与编排，管理 Agent、模型和工具的注册与调用，维护记忆与知识，执行结果评估和安全校验，并提供 API / SDK 接口。Agent 调度方式见第二节。 |
| 专业模型与 Agent 能力层 | 核心研发子系统为 CatMaster、CatDA、CatAI，职责见第三节。总体架构同时列出 Palinova（实验设计辅助）、Retraxis（分子逆合成）、Ontology Builder（领域本体与知识图谱）及工业放大智能体。 |
| 数据与模型底座层 | 架构图标注 6M+ 化学与材料数据，涵盖文献、结构、合成和测试知识，以及 DFT、KMC 和实验数据。模型侧涵盖 CatAI 的 30 个预训练物化知识模块与六大理化性质类别。知识侧包括领域本体与知识图谱，闭环中由基于 Neo4j 的 CatGraph 承担知识存储和回流。 |

## 二、WebUI 中的 Agent 调度

主 Agent 在同一研究任务中使用同步助手 `general-purpose`，规划回合切换为 `hypothesis_proposer`，比较实验结果时切换为 `experiment_pair_comparator`。需要独立执行的工作通过 `start_async_task` 派给后台 Agent，调用立即返回 `task_id`，研究线程可继续推进。

| 后台 Agent | 职责 | 可派发的 Worker |
| --- | --- | --- |
| `experiment_specialist` | 执行范围明确的计算任务，记录过程并核验结果 | `materials_worker`、`dynamics_worker`、`ml_worker`、`orca_xtb_worker` |
| `writing_specialist` | 使用已有证据撰写报告、论文、PPT 或回复 | `writing_worker_agent`、`presentation_worker`、`plot_worker` |
| `peer_review_specialist` | 对指定稿件开展编辑式审稿 | `peer_review_worker_agent` |
| `litreview_agent` | 检索、选文、精读并整理引用 | `litreview_worker_agent`、`general-purpose` |
| `research_specialist` | 独立推进一条假设、方法与结果分支 | — |
| `research_challenger` | 复核研究前提、文献遗漏及是否过早收敛 | — |

Worker 由对应的后台 Agent 调度。表中的短横线表示材料未列出 Worker。`research_challenger` 的任务止于质疑与复核。

## 三、研发闭环与子系统分工

| 阶段 | 主责与协作 | 工作与产物 |
| --- | --- | --- |
| 1. 需求定义 | CatMaster，结合知识图谱 | 将自然语言目标、性能门槛与工艺约束拆解为带依赖关系的里程碑任务图（Task Graph），检索图谱以明确已知研究边界。 |
| 2. 文献与数据 | CatDA、CatGraph | 调研文献和专利，产出包含体系范围、领域知识和关键影响因素的报告（`report.pdf`）。需要结构化数据时，由研究人员先审核抽取 Schema，再逐条复核 CatDA 提取的材料性质、合成步骤、反应条件与性能指标。已审数据可形成 CSV 或 JSON 并写入 CatGraph。DatasetAgent 导出可用于机器学习训练的数据表，CatAgent 提供带引用的自然语言检索。 |
| 3. 建模与假设 | CatAI、CatMaster，结合知识图谱 | CatAI 读取图谱与数据集中的先验信息，按需组合预训练知识模块，视数据情况微调模型并预测性能，形成候选清单。CatMaster 结合调研证据和候选，构建原子或表面三维结构，提出可验证的反应机理假设。 |
| 4. 计算与实验 | CatMaster、CatAI、ACEP | CatMaster 调度多保真度计算，先用 MACE 代理模型高通量粗筛，再用 VASP/DFT 复核。湿实验侧由 CatAI 配合自动化实验平台 ACEP，按选定配方与条件并行合成和测试收率。每项计算验证聚焦一个具体问题。 |
| 5. 结果回流 | CatGraph、CatMaster、CatDA | CatMaster 通过文件契约（File-centric Contract）持久化计算结构、能量日志和实验实测收率。经校验的新结果与文献证据一起回写 CatGraph 和项目研究内核（Research Kernel），形成带来源的事实记录，并用于更新调研报告。 |
| 6. 模型与方案优化 | CatAI、CatMaster，结合知识图谱 | CatAI 将新实测数据加入累计训练集，通过主动学习更新预测与不确定度，兼顾探索与利用，筛选下一批候选。CatMaster 通过自我批评（Self-critique）修正机理假设或调整下一轮计算方案。 |

### 单轮分支与人工决策

- **仅做初步调研**时，以调研报告作为本轮交付。**继续研究**时，基于报告提出待验证假设。
- **问题已经具体**时，可直接进入针对该问题的计算验证。**需要补充结构化证据**时，先抽取并审核数据。已审数据可直接支撑计算，也可用于模型预测和候选筛选。
- 模型给出候选后，由研究人员决定是否推进后续验证。已审数据和候选可用于更新领域数据图，查看已收录的研究领域。验证结果回到调研报告，校验后进入知识沉淀与下一轮优化。

## 四、材料尚未明确的系统关系

- 总体架构中的 TANDA 协同层、闭环中的 CatMaster，以及 WebUI 的主 Agent 分别描述平台、研发子系统和任务角色。三者的具体绑定关系有待确认。
- Palinova、Retraxis、Ontology Builder 和工业放大智能体出现在总体架构中，其在当前闭环中的调用时点，以及从实验验证转入工业放大和产业化交付的条件，仍待明确。

## 材料来源

- `系统结构.png`
- `agent-subagent.png`
- `diagram.png`
- `分系统与研发闭环 对应关系.png`

本文将材料中 `CatDA` 与 `CATDA` 的写法统一为 `CatDA`。
