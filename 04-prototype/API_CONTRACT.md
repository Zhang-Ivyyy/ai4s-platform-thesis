# 清智探达 V1.2 逐页工程交接与接口契约文档

**对应构建版本**：`v1.2`  
**交付清单**：`index.html`、`HANDOFF_API_CONTRACT.md`、`DEPLOY_README.md`、`deploy.sh`、`structure_supplement_20261215/`  
**文档目的**：逐页明确「清智探达」全部核心工作台页面的**入参字段、出参字段、数据类型、三态规则（正常 / 空值 / 异常失败）**，以及当前原型展示逻辑与后端真实算法服务之间的替换边界。

---

## 0. 原型态 vs 真实后端服务边界总表

| 模块 | 当前原型（V1.2）实现方式 | 接入后端后的替换接口 |
| --- | --- | --- |
| **文献综述与原文高亮** | 内置 10 篇代表论文元数据、47 条关联记录、页码锚点及本地 `pdfs/P01.pdf`～`P10.pdf`；通过 `vendor/pdf.min.js` 逐页渲染并高亮。 | `GET /api/topics/{topic_id}/sources`、`GET /api/papers/{paper_id}/pdf`、`GET /api/papers/{paper_id}/anchors` |
| **结构化数据抽取（CATDA）** | 内置抽取宽表与 3 套模板，支持双击原位修订、自定义列、跨文献对比与图谱写回；新课题支持本地 PDF 浏览。 | `POST /api/catda/extract`、`PATCH /api/catda/samples/{sample_id}`、`POST /api/catda/sync-graph` |
| **全局知识图谱（CatGraph）** | 内嵌 1,787 个概念节点、3,775 条边、1,000 条实验记录、15 类核心表征词表、446 篇文献元数据及 6 项质量核验记录。 | `GET /api/graph/subgraph`、`GET /api/graph/records`、`POST /api/graph/reviews` |
| **三维构型准备与 3D 渲染** | 内嵌 3 套晶态参考晶胞（`ZIF-7.cif` 522 atoms、`ZIF-9.cif` 522 atoms、`UIO-66.cif` 432 atoms），与 `structure_supplement_20261215/` 字节同源。 | `POST /api/structures/validate`、`POST /api/structures/build`、`POST /api/structures/relax` |
| **模型组合与快速预测（CatAI）** | **原型演示路径**：对校验通过的本地构型文件，基于完整文件字节摘要与所选模型 ID 生成确定性**参考评分**（界面标注 `参考评分 · 建议结合实验/DFT 复核`），**非真实神经网络推理**。 | `POST /api/catai/compose`、`POST /api/catai/models/upload`、`POST /api/catai/predict` |

---

## 1. 逐页接口契约与三态规则（覆盖全部 10 个核心页面）

### 页面 1：课题对话协同栏与异步任务（`chatPane` / `asyncTasks`）
* **推荐接口**：`POST /api/chat/messages`、`GET /api/tasks/active`
* **入参字段**：

| 字段 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `topic_id` | `string` | 是 | 当前激活课题 ID |
| `message` | `string` | 是 | 用户输入文本（可含 `@引用` 标记） |
| `chat_mode` | `enum("研究","文献","写作","实验","评审")` | 是 | 对话协同模式 |
| `exec_mode` | `enum("review","auto")` | 是 | `review`=关键步骤前确认；`auto`=自动串联 |
| `context_ids` | `string[]` | 否 | 勾选继承的上下文记忆项 ID 列表 |

* **出参字段**：

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `reply_id` | `string` | 回复消息 ID |
| `content` | `string` | 协同答复正文 |
| `suggested_actions` | `Array<{ label: string, target_tab: string, payload?: object }>` | 下一步工作台联动跳转建议 |
| `active_tasks` | `Array<{ task_id: string, name: string, status: "queued"|"running"|"done"|"failed", progress_pct: number, eta_text: string }>` | 底部异步任务托盘列表 |

* **三态规则**：
  * **正常态**：流式渲染回复与快捷跳转胶囊；底部异步托盘实时展示 `progress_pct < 100` 的运行/排队任务与 GPU 空闲槽位。
  * **空值态**：点击「清空当前上下文」并二次确认后，对话流切换为空状态提示，等待新问题输入；无进行中任务时托盘显示“当前没有正在运行的后台任务”。
  * **异常失败态**：后台任务失败时归入托盘「失败 / 报错」页签，展示明确失败原因与定位修复按钮；聊天发送失败时保留用户输入草稿并提示重试。

---

### 页面 2：本轮参考来源与课题资料库（`lit_list`）
* **推荐接口**：`GET /api/topics/{topic_id}/sources`、`POST /api/topics/{topic_id}/upload-pdf`
* **入参字段**：

| 字段 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `topic_id` | `string` | 是 | 课题 ID |
| `query` | `string` | 否 | 标题/作者/摘要关键词检索 |
| `status_filter` | `enum("all","parsed","extracting","undownloaded")` | 否 | 解析状态筛选 |
| `sort_by` | `enum("year_desc","year_asc","rel","paper_first","patent_first")` | 否 | 列表排序方式 |
| `files` | `File[]` | 条件必填 | 新建课题上传本地 `.pdf` 时传入 |

* **出参字段（`items[]` 单条文献）**：

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `paper_id` | `string` | 文献唯一 ID（如 `P01`～`P10` 或本地上传生成的 `local_pdf_*`） |
| `title` | `string` | 文献标题 |
| `doi` | `string | null` | 规范 DOI（独立本地 PDF 可为 `null`） |
| `year` | `integer | null` | 发表年份 |
| `doc_type` | `enum("论文","专利","本地上传")` | 资料类型 |
| `status` | `enum("已抽取","已解析","抽取中","未下载","待结构化抽取")` | 解析状态 |
| `relevance` | `number` | 相关度评分（`0.00`～`1.00`） |
| `pages_count` | `integer | null` | PDF 总页数 |

* **三态规则**：
  * **正常态**：展示文献表格、勾选统计与底部批量操作条（送入批量抽取 / 收藏为素材 / 导出 RIS / `@引用`）；新课题上传本地 PDF 后展示已导入列表并支持一键阅读原件。
  * **空值态**：新建空白课题未导入任何文献时，展示虚线上传引导区（支持选择本地 PDF 或从团队文献库选取）；检索无结果时显示空列表提示。
  * **异常失败态**：上传非 `.pdf` 文件或文件读取失败时弹出原因提示并阻止入库，不影响已有列表。

---

### 页面 3：调研综述报告页（`report_pdf`）
* **推荐接口**：`GET /api/topics/{topic_id}/report`、`POST /api/topics/{topic_id}/report/generate`
* **入参字段**：

| 字段 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `topic_id` | `string` | 是 | 课题 ID |
| `paper_ids` | `string[]` | 否 | 指定纳入综合的文献 ID 集合 |

* **出参字段**：

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `report_id` | `string` | 报告 ID |
| `title` | `string` | 综述报告标题 |
| `sections` | `Array<{ heading: string, markdown: string }>` | 报告章节内容 |
| `citations` | `Array<{ ref_idx: integer, paper_id: string, anchor_page: integer, field_label: string }>` | 可点击跳转的文内页码引用锚点 |
| `comparison_rows` | `Array<Record<string, string>>` | 报告内嵌定量对比表行数据 |

* **三态规则**：
  * **正常态**：渲染结构化综述、定量对比表与可点击引用角标，点击角标直达「原文溯源阅读器」对应页码，支持导出报告与跳转参考来源。
  * **空值态**：新课题尚未导入文献时，自动引导至「课题资料库」先上传或关联文献后再生成综述。
  * **异常失败态**：报告生成超时或失败时保留已关联文献列表，展示错误提示与重新生成入口。

---

### 页面 4：原文溯源阅读器（`patent_pdf`）
* **推荐接口**：`GET /api/papers/{paper_id}`、`GET /api/papers/{paper_id}/pdf`
* **入参字段**：

| 字段 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `paper_id` | `string` | 是 | 目标文献 ID（库内 `P01`～`P10` 或本地上传文档 ID） |
| `page` | `integer` | 否 | 初始定位页码（默认 `1`，自动钳位至 `[1, pages_count]`） |
| `highlight_field` | `string` | 否 | 来源表格点击带入的高亮字段名 |
| `render_mode` | `enum("embed","text")` | 否 | `embed`=原版 PDF.js 渲染；`text`=高亮文本模式 |

* **出参字段**：

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `pdf_url` | `string` | PDF 文件地址或本地 `blob:` URL |
| `pages_count` | `integer` | 总页数 |
| `anchors` | `Array<{ page: integer, phrase: string, level: "exact"|"passage" }>` | 页内荧光高亮定位短语 |
| `structure_status` | `object` | 逐篇 3D 结构状态（`reference_cif` 展示 3D 预览按钮；`external_lammps` 展示 DOI `10.18126/rowi-jn5s`、CC-BY 4.0 并停用直接加载；`unavailable` 展示 `暂无 3D 结构`） |

* **三态规则**：
  * **正常态**：顶部渲染文献元信息、逐篇 3D 结构状态条与翻页控制栏；PDF.js 渲染目标页并叠加橙色（关键数值）/ 黄色（原文段落）高亮框，支持缩放与末页跳转。
  * **空值态**：当前页无特定异常标黄时，状态栏如实提示“本页无特定异常标黄，可切高亮文本查看”；无 3D 结构的文献明确标示 `暂无 3D 结构`。
  * **异常失败态**：PDF.js 脚本加载超时（>8s）或 PDF 拉取超时（>15s）时自动降级为浏览器内嵌 `iframe` 预览，并提供一键切换「改用高亮文本」。

---

### 页面 5：科研资产库（`asset_hub`）
* **推荐接口**：`GET /api/assets/{category}`、`POST /api/assets/{category}`、`PUT /api/assets/{category}/{id}`、`DELETE /api/assets/{category}/{id}`
* **入参字段**：

| 字段 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `category` | `enum("materials","modules30","templates","deliverables","geo_models")` | 是 | 5 大资产子仓目（收藏素材 / 30 知识模块 / 抽取模板 / 课题成果 / 构型与模型库） |
| `query` | `string` | 否 | 仓目内关键词检索 |
| `mod_family` | `enum("all","Stability","Electronic","Surface","Mechanical","Transport","Thermodynamic")` | 否 | 仅 `modules30` 仓目使用的物理化学模块大类过滤 |

* **出参字段**：

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `items` | `Array<object>` | 对应仓目的结构化资产列表（含 `id`、`name/title`、`kind/tag`、`meta`、`desc`、`updated_at`） |
| `total` | `integer` | 匹配总数 |
| `unread_tabs` | `Record<string, integer>` | 各仓目新增红点计数 |

* **三态规则**：
  * **正常态**：支持 5 仓目切换、即时检索、新增/编辑/删除、多格式导出（`.ris`/`.bib`/`.csv`/`.json`/`.cif`/`.xyz`/`.vasp`）及 3D 晶胞直接预览（附参考晶体用途与零电荷说明）。
  * **空值态**：检索无命中或用户清空某仓目后，表格/网格渲染“未找到匹配的资产”空提示并保留「+ 新增」入口。
  * **异常失败态**：编辑弹窗必填项为空时阻止提交并高亮提示；导出/删除失败时提示错误并回滚列表状态。

---

### 页面 6：结构化数据抽取与跨文献对比（`catda_extract`）
* **推荐接口**：`POST /api/catda/extract`、`PATCH /api/catda/samples/{sample_id}`、`POST /api/catda/sync-graph`
* **入参字段**：

| 字段 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `paper_ids` | `string[]` | 是 | 已勾选待抽取文献 ID 列表（`length >= 1`） |
| `template_id` | `string` | 是 | 抽取模板 ID |
| `fields` | `string[]` | 是 | 动态列头字段数组（支持即时增删列） |
| `output_mode` | `enum("图 + 表","仅宽表","仅图谱")` | 否 | 展示模式 |
| `model_level` | `enum("标准科研模型","高精度深度模型")` | 否 | 抽取模型档位 |

* **出参字段（`samples[]` 单条记录）**：

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `sample_id` | `string` | 样品唯一标识 |
| `paper_id` | `string` | 来源文献 ID |
| `page` | `integer` | 原文锚点页码 |
| `values` | `Record<string, string | null>` | 按模板字段映射的实测值 |
| `flags` | `Record<string, "missing" | "lowconf">` | 缺项或低置信/口径待核对标记 |
| `verified` | `Record<string, boolean>` | 人工原位修订确认状态 |

* **三态规则**：
  * **正常态**：`idle`（待确认配置）→ `running`（3 步进度条）→ `done`（宽表 + 单样品图谱 + 跨文献对比）；双击任意单元格支持原位修改并写入 `verified`，点击页码角标直达原文高亮。
  * **空值态**：原文未报道字段显示灰色虚线 `— ✎`（绝不编造补值）；勾选文献数 `< 2` 时跨文献对比区提示需勾选 ≥ 2 篇；新课题纯本地 PDF 尚未完成抽取时状态列如实标为 `待结构化抽取`。
  * **异常失败态**：未勾选文献点击抽取时拦截并提示；接口报错时回退到配置态并保留已选参数供重试。

---

### 页面 7：全局知识图谱与质量核验（`catgraph_api`）
* **推荐接口**：`GET /api/graph/subgraph`、`GET /api/graph/records`、`GET /api/graph/quality-checks`、`POST /api/graph/reviews`
* **入参字段**：

| 字段 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `view_mode` | `enum("graph","papers")` | 否 | `graph`=层级图谱视图；`papers`=446 篇文献库视图 |
| `focus_node_id` | `string` | 否 | 当前下钻聚焦的概念节点 ID（默认根节点） |
| `method_filters` | `string[]` | 否 | 15 类核心表征方法多选过滤 |
| `cat_filter` | `string` | 否 | 材料大类筛选 |
| `query` | `string` | 否 | 概念/材料/文献全文检索词 |
| `page` / `page_size` | `integer` | 否 | 证据抽屉分页（默认 `page_size=20`） |

* **出参字段（节点 / 实验记录 / 质量核验项）**：

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `nodes[]` / `edges[]` | `Array<object>` | 概念树节点（`id`、`label`、`subtree_count`、`child_count`）与跨体系边 |
| `records[]` | `Array<{ id, paper_id, title, material, method, property, finding, quantities, page, qc_ids, is_synced }>` | 命中实验记录，含逐篇 `structure_status` 映射 |
| `qchecks[]` | `Array<{ id, paper_id, page, raw_value, raw_unit, si_value, si_unit, status, review_state }>` | 6 项质量核验队列（原位单位切换不覆写原值） |

* **三态规则**：
  * **正常态**：支持图谱缩放/拖拽/下钻、15 类表征词表筛选、证据抽屉（含逐篇 3D 状态条）、双栏 PDF 原文高亮对照、单位原位切换与核验留痕导出（`.json`）。
  * **空值态**：筛选无匹配记录时抽屉展示清空筛选引导；P03–P07/P09/P10 显示 `暂无 3D 结构`，P08 展示 LAMMPS Data 元数据与外链并禁用 3D 加载。
  * **异常失败态**：核验提交失败时回滚按钮状态并提示重试；演示重置可通过顶部「⋯ → 重置当前工作台」清空本地核验与单位缓存。

---

### 页面 8：三维构型准备与 3D 确认（`bridge_3d`）
* **推荐接口**：`POST /api/structures/build`、`POST /api/structures/relax`
* **入参字段**：

| 字段 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `template_key` | `enum("UIO-66","ZIF-7","ZIF-9")` | 是 | 晶态参考框架键名 |
| `active_site_desc` | `string` | 否 | 活性中心/配位描述 |
| `probe_molecule` | `string` | 是 | 探针/吸附分子（如 `CO₂`、`H₂`） |
| `pre_relax_engine` | `string` | 否 | 预优化势函数（默认 `MACE-MP-0`，收敛阈值 `0.05 eV/Å`） |

* **出参字段**：

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `struct_key` | `string` | 生成/选中的参考晶胞标识 |
| `atom_count` | `integer` | 晶胞原子数（`ZIF-7`: 522、`ZIF-9`: 522、`UIO-66`: 432） |
| `cell_matrix` | `number[3][3]` | 3×3 晶胞矢量（Å） |
| `elements` / `positions` | `string[]` / `number[][3]` | 展开后的原子元素数组与笛卡尔坐标 |
| `academic_notice` | `string` | 参考晶体用途、非晶实测坐标差异与零电荷限制声明 |

* **三态规则**：
  * **正常态**：`idle` → `running`（3 步进度条）→ `done`（交互式 3D Canvas 渲染、支持显隐氢原子/正视/孔道/侧视/对比模式与 CIF/XYZ/POSCAR 导出，底部常驻参考晶体与零电荷说明）。
  * **空值态**：未执行生成前展示待配置引导；未匹配库内标准晶胞的外部标识返回 `null` 并提示 `暂无 3D 结构`，绝不映射为 `UiO-66`。
  * **异常失败态**：几何预优化超过最大步数未收敛（残余受力 > 0.05 eV/Å）时提示调参重试，并记录至异步任务报错页签。

---

### 页面 9：模型组合与训练（`catai_compose`）
* **推荐接口**：`POST /api/catai/compose`、`POST /api/catai/models/upload`
* **入参字段**：

| 字段 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `data_source` | `enum("example","custom")` | 是 | 内置基准集或用户自带带标签构型集 |
| `dataset_id` | `string` | 条件必填 | `data_source="example"` 时为 `BindingEnergyC2H4` 或 `EO3` |
| `geo_files` / `label_file` | `File[]` / `File` | 条件必填 | `data_source="custom"` 时上传的 3D 构型文件与标签 CSV |
| `backbone` | `enum("ORB-v2","JMP-base")` | 是 | 预训练底座模型 |
| `split_ratio` / `seed` / `reg_mode` | `string` / `integer` / `enum("L2","L1")` | 否 | 高级训练超参 |

* **出参字段**：

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `job_id` | `string` | 组合训练任务 ID |
| `selected_modules` | `Array<{ code: string, name: string, family: string, weight_pct: number }>` | 从 30 个物理化学模块中筛出的融合权重明细 |
| `val_mae` | `number` | 验证集 MAE 指标 |
| `kit_download_url` | `string` | 含 `train.py`、`train.yaml`、`weights_detail.json`、`manifest.json` 的训练包 |

* **三态规则**：
  * **正常态**：展示 30 模块表征与融合权重条形图、支持导出训练包 4 件套及「回传本地微调模型到库」。
  * **空值态**：选择「上传自有数据集」但未同时选齐构型文件与标签 CSV 时，启动按钮置灰禁用。
  * **异常失败态**：上传空文件或非法格式构型文件时由 `validateStructureFileContent` 当场拦截并弹出失败原因，清空非法状态并支持重新选择。

---

### 页面 10：候选构型快速筛选（`catai_predict` / `catai_predict_N`）
* **推荐接口**：`POST /api/catai/predict`、`POST /api/catai/predict/{job_id}/write-kg`
* **入参字段**：

| 字段 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `model_id` | `string` | 是 | 已选模型库模型 ID |
| `source_type` | `enum("upload_5","bridge_8","asset_lib")` | 是 | 构型来源（本地上传 / 构型准备 / 资料库） |
| `files` | `File[]` | 条件必填 | `source_type="upload_5"` 时上传的无标签 3D 构型文件 |
| `pre_relax` | `boolean` | 否 | 是否先做几何预优化（默认 `false`） |

* **上传文件前端强校验契约（后端需保持同口径）**：
  1. `size === 0`（0 字节空文件）→ 拦截，错误码 `EMPTY_FILE`。
  2. 后缀不在 `.cif / .xyz / .poscar / .vasp / .pdb / .zip`（及 `POSCAR`/`CONTCAR`）内 → 拦截，错误码 `UNSUPPORTED_FORMAT`。
  3. `.xyz`：首行须为正整数 `N`，且第 3 行起至少包含 `N` 行合法三维坐标（元素符号/原子序数 + 3 个浮点数），否则拦截 `INVALID_XYZ_FORMAT`。
  4. `.cif`：须含 `data_` 块头及 `_atom_site_` 或 `_cell_length_a`，否则拦截 `INVALID_CIF_FORMAT`。
  5. `.poscar`/`.vasp`：至少 7 非空行且含非零缩放因子与 3×3 晶格矢量，否则拦截 `INVALID_POSCAR_FORMAT`。
  6. `.pdb`：至少 1 条 `ATOM`/`HETATM` 记录；`.zip`：长度 ≥ 22 字节且魔数为 `PK`（`0x50 0x4B`）。
* **出参字段（`results[]` 排名条目）**：

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `candidate_id` | `string` | 候选构型 ID |
| `name` | `string` | 构型名称 |
| `struct_key` | `string | null` | 匹配的参考晶胞 ID；未匹配返回 `null`（严禁回退映射成其他晶胞） |
| `score` | `number` | 预测分值（原型路径固定标明为 `参考评分`，接入后端后替换为真实模型推理值） |
| `unit` | `string` | 物理单位（如 `eV`、`GPa`） |
| `delta` | `string` | 相对基线差值 |
| `status` | `enum("优先验证","候补观察","对照参考")` | 筛选建议 |

* **三态规则**：
  * **正常态**：所有文件校验通过后启用「开始快速预测打分」，展示 3 步进度条，输出排序结果表（标注 `参考评分 · 建议结合实验/DFT 复核`）、支持 CSV 导出、3D 预览与一键写回图谱。
  * **空值态**：未上传文件或构型准备未生成时按钮禁用；点击未匹配库内晶胞的候选行 3D 预览时，弹窗展示 `暂无 3D 结构` 占位而非替代结构。
  * **异常失败态**：任一上传文件为 0 字节或格式非法时，上传框切红并列明逐文件失败原因，**禁用并拦截评分按钮**；点击「重新选择文件…」上传合法文件即可立即恢复。

---

## 2. 3D 增补包（`structure_supplement_20261215/`）与学术免责边界

1. **完整校验**：随包附带 `structure_supplement_20261215/` 全部原版文件，包含 `cif/*.cif`（3 个）、`coordinates/*.json`（ASE 展开坐标）、`structures.json`、`paper_structure_status.csv`、`checksums.json` 及 `provenance/`（RASPA 许可与 P08 外部数据集元数据），清单 13/13 项 SHA-256 全部一致。
2. **参考晶体用途声明**：`ZIF-7.cif`（522 atoms）、`ZIF-9.cif`（522 atoms）对应 P01 涉及的晶态参考框架，**不代表非晶态 aZIF-7 / aZIF-9 胶体球实测坐标**；`UIO-66.cif`（432 atoms）对应 P02 涉及的晶态参考框架，**不代表晶体—玻璃复合材料及界面实测坐标**。
3. **零电荷限制**：原始 CIF 电荷列均为 `0`，不可直接作为定量力场电荷；定量 DFT/MD 计算前须重新核验电荷、氢原子、缺陷与客体状态。
4. **其余 8 篇论文**：P03–P07、P09、P10 均显示 `暂无 3D 结构`；P08 保留公开 LAMMPS Data 元数据（DOI `10.18126/rowi-jn5s`，CC-BY 4.0）并停用直接 3D 加载。
