# MoonFaultGraph 完整项目申报书

**Open-PSA MEF 故障树修订审查与反例复核**

| 项目 | 内容 |
| --- | --- |
| 参赛账号 | `btlqql` |
| 申报版本 | `0.7.1` |
| 交付形式 | MoonBit 库、Node.js 命令行、上游 MEF 校验入口、可复算案例与独立验证程序 |
| 长期使用入口 | 设备供电、联锁和冗余模型维护人员可在修订评审中核对顶事件行为 |
| 程序许可 | Apache-2.0 |

[GitHub 仓库](https://github.com/btlqql/moon-faultgraph) · [公开 CI](https://github.com/btlqql/moon-faultgraph/actions)

## 一、需求与实际工作流

同一套设备的故障树会随冗余方案、设备路径和交付分工一起修订。评审者需要确认一次整理只改变结构写法，还是改变了哪些故障组合会触发顶事件。两版顶事件概率相同仍可能掩盖变化。例如两条冗余列车各自有概率相同的电源事件，短名 `Power` 随门定义移入另一组件会改变引用身份，保留同一个总风险数字。

评审者提交基线和修订的 MEF XML，选择两版需比较的顶事件，再以完整路径明确事件配对及共同概率。审查入口先按上游 MEF 模型语法验证两份输入，随后解析各版定义、角色及引用。最终报告给出等价性、只在基线或修订版成立的故障组合、两方向概率和引用绑定。安全或可靠性工程师可以用报告里的赋值重算两版，定位需要复核的组件。 [MEF 校验说明](https://github.com/btlqql/moon-faultgraph/blob/v0.7.1/docs/MEF_STANDARD.md) · [评审请求](https://github.com/btlqql/moon-faultgraph/blob/v0.7.1/examples/revision-review.json)

## 二、初审反馈与本次交付

| 反馈 | 本次修改 | 复查依据 |
| --- | --- | --- |
| 主要分析与同类项目高度重叠 | 增加两版顶事件修订审查。显式建立跨版本事件身份，输出双向布尔差集、反例及每版引用追踪。 | 复现第六节。总风险相同的两版可以给出相反的结果。等价改写用例返回等价。 |
| MEF 作用域交换本身不足以证明独立贡献 | 使用作用域绑定为修订报告生成证据。每个访问到的引用给出上下文、声明路径和类型。 | 报告同时展示 `Plant.TrainA.Trip` 和 `Plant.TrainB.Trip` 中的 `Power` 实际指向。 |
| MEF 标准执行范围 | 官方 `2.0.d-120-g703be91` 完整模型文档语法已经接入。计算只执行 `moonfaultgraph-static-revision/1`，适用范围是静态顶事件修订。事件树、共因和动态行为的语义超出本次提交。 | 核查有效双文档、事件树通过语法后在静态比较阶段收到范围诊断，以及未知 MEF 元素在语法阶段被拒绝。 |

原有静态概率、最小割集、重要度及 XML 往返供旧调用者继续使用。本次申请的实质增量见修订比较接口、标准校验入口和独立证据。 [旧版本 0.5.0](https://github.com/btlqql/moon-faultgraph/releases/tag/v0.5.0) · [修订算法](https://github.com/btlqql/moon-faultgraph/blob/v0.7.1/revision.mbt)

## 三、算法与工程实现

| 环节 | 实现与输出 |
| --- | --- |
| 标准语法 | Jing 20241231 读取冻结提交的 `mef.rnc` 及其引用语法。报告记录每份输入的 SHA-256、校验状态和诊断。 |
| 静态模型装载 | 将已通过检验的同一份字节快照交给 MoonBit。多棵树和组件的定义按完整声明路径登记。记录所选顶事件可达公式的引用名称、上下文、解析路径和类型。 |
| 引用差异 | `binding_changes` 按门的完整路径和公式位置配对，直接列出变化、新增和移除的引用。每条保留两侧绑定和事件身份。 |
| 跨版本身份 | 用一一对应的显式映射为两版赋予共同事件编号。单边存在的事件以另一边空值表示。重复、缺漏或无法识别的映射会报错。 |
| 同序 BDD | 将基线函数 $F$、修订函数 $G$ 放在共享事件顺序和同一约简 BDD 中编译。根标识相同即可判定布尔等价。 |
| 差集和反例 | 构建 $G\land\neg F$ 及 $F\land\neg G$。非空差集各取一个完整布尔赋值，复算基线与修订顶事件。 |
| 充分条件和反证 | 沿差集 BDD 路径逐项解除固定，在剩余约束下搜索假终端。给出一组充分条件、自由事件和逐条件反证，支持在两份源模型上重放。 |
| 概率 | 在一组独立事件概率下分别计算两个顶事件、两个差集和任一方向行为改变的概率。两版原声明值保存在报告中，共同概率由审查请求显式给定。 |

共同变量代表同一逻辑事件，允许两版门重排或表达式改写后比较。概率相等是数值观察，布尔等价以完整赋值空间上的函数为准。两个方向的差集互斥。共同分布下 $P(G)-P(F)=P(G\land\neg F)-P(F\land\neg G)$。带 $0$ 或 $1$ 的概率模型仍可产生逻辑反例，因此差集概率为零时也以 BDD 结构作等价判断。 [公开核心接口和实现](https://github.com/btlqql/moon-faultgraph/blob/v0.7.1/revision.mbt) · [命令行修订报告](https://github.com/btlqql/moon-faultgraph/blob/v0.7.1/cmd/main/revision_review.mbt)

## 四、真实使用问题的可控复现

供电示例用合成概率复现组件重构中的绑定变化。基线顶事件为 `Grid OR Plant.TrainA.Trip`，修订版改用 `Plant.TrainB.Trip`。两个 `Trip` 的公式都引用本组件的短名 `Power`。完整声明分别是 `Plant.TrainA.Power` 和 `Plant.TrainB.Power`。公共事件 `Grid` 的共同概率为 0.02，两路电源各为 0.10。 [基线 XML](https://github.com/btlqql/moon-faultgraph/blob/v0.7.1/examples/revision-baseline.xml) · [修订 XML](https://github.com/btlqql/moon-faultgraph/blob/v0.7.1/examples/revision-scope-drift.xml)

| 实际报告字段 | 值 | 复查方法 |
| --- | --- | --- |
| `equivalent` | `false` | 对三件事件的 8 种组合分别代入两版 |
| 两版顶事件 | 均为 0.118 | $0.02+0.98\times0.1$ |
| 仅修订版发生 | 0.0882 | 电网未故障，A 未故障，B 故障 |
| 仅基线版发生 | 0.0882 | 电网未故障，A 故障，B 未故障 |
| 行为改变的总概率 | 0.1764 | 双向差集之和 |

反例一把 `grid=false, train-a=false, train-b=true` 送入两版，结果为基线 `false`、修订 `true`。反例二把两路电源状态互换，结果为基线 `true`、修订 `false`。另一组把布尔表达式改写为等价形式，输出 `equivalent=true`，双向差集为空。 [样例请求](https://github.com/btlqql/moon-faultgraph/blob/v0.7.1/examples/revision-review.json) · [独立穷举程序](https://github.com/btlqql/moon-faultgraph/blob/v0.7.1/scripts/verify_revision.py)

引用审计报告在 `Plant.Top` 的 `formula/1` 显示引用由 `TrainA.Trip` 改为 `TrainB.Trip`。它还列出旧门中的 `train-a` 引用被移除、新门中的 `train-b` 引用被添加。德摩根改写实例有 4 条公式位置差异，BDD 同时给出等价和零差集。引用变化是逐位置的复核线索，顶事件等价由全部布尔赋值决定。 [等价改写的固定请求](https://github.com/btlqql/moon-faultgraph/blob/v0.7.1/examples/revision-equivalent-review.json)

### 反例解释与复核

0.6.1 可以展示一个完整赋值。工程师据此设计回归用例时，还需确认哪些部件必须保持给定状态。自 0.7.0 起，程序为新增、消除两个方向分别提取一组充分条件。其他变量可以同时自由变化，差异方向依然成立。报告给出每个条件的反证，评审者从完整赋值出发，按该条记录的 `without.flip_ids` 翻转事件，即可验证其余条件仍满足、原方向差异却已消失。 [实现](https://github.com/btlqql/moon-faultgraph/blob/v0.7.1/witness.mbt) · [字段与重放契约](https://github.com/btlqql/moon-faultgraph/blob/v0.7.1/docs/REVISION_REVIEW.md)

继电器样例在 B 组件引入另一条跳闸路径，修订版顶事件为 `Grid OR TrainB.Power OR TrainB.Relay`。新增风险区域为电网与 A 电源均正常，同时 B 电源或继电器发生故障。输入为四个显式身份，其中继电器在基线侧为 `null`，共同概率为 0.04。 [继电器请求](https://github.com/btlqql/moon-faultgraph/blob/v0.7.1/examples/revision-relay-review.json) · [修订 XML](https://github.com/btlqql/moon-faultgraph/blob/v0.7.1/examples/revision-relay.xml)

| 复核项 | 结果 |
| --- | --- |
| 完整赋值 | 电网与两路电源正常、继电器故障 |
| `sufficient_conditions` | 电网正常、A 电源正常、继电器故障 |
| `free_ids` | B 电源可正常或故障 |
| `condition_probability` | 0.98 × 0.90 × 0.04 = 0.03528 |
| `added_probability` | 0.98 × 0.90 × (0.10 + 0.04 − 0.10 × 0.04) = 0.119952 |
| 撤销条件的复核 | 在完整赋值上把继电器改为正常，两版顶事件均为假。将电网或 A 电源单独改为故障，两版顶事件均为真。 |

每轮尝试释放一个条件时，将已排除的 BDD 节点记入本轮缓存。后续条件只会放宽约束，已得到的反证持续有效。固定 V 个身份、N 个节点时，最坏时间 O(VN + V²)，含输出的额外空间 O(N + V²)。每个方向提取一个不可再删的条件集，结果依赖身份顺序，未优化全局条件个数或情景概率。

### 0.7.1 的外部解释核验

调用者可把既有条件和完整反证交给 `FaultGraph::verify_witness`。核验器以自底向上的顺序计算 BDD 各节点是否在固定条件下必为真。自由变量的两支必须同时满足。随后逐条检查反证是否恰好释放对应条件，保留其余固定条件并退出原差集。对 V 个变量、N 个节点、K 条条件，核验时间 O(N + KV)，额外空间 O(N + V)。CLI 在输出方向反例前执行此项核验。 [可运行示例](https://github.com/btlqql/moon-faultgraph/blob/v0.7.1/examples/replay/main.mbt) · [异常输入与穷举测试](https://github.com/btlqql/moon-faultgraph/blob/v0.7.1/revision_wbtest.mbt)

## 五、标准目标、同类方案与适用范围

MEF 模型文档的校验目标限定为规范站公开的 `2.0.d-120-g703be91`，对应提交 `703be9127ef79fb91779cb4517aff2240995e2c4`。校验从官方入口 `mef/schema/mef.rnc` 加载全套引用语法，其中包含故障树、事件树、随机层、共因组和模型组织。报告层由标准另行描述，其局部格式不属于该模型入口。

语义执行接口 `moonfaultgraph-static-revision/1` 处理单文档里的静态布尔顶事件、组件作用域、固定概率和显式事件映射。统计分布、共因计算、事件树执行、跨文档包含和动态门超出当前执行范围。包含事件树的自制样例通过官方模型文档语法，进入静态修订时收到范围错误。设备概率和运行条件由使用者提供。本案例是模型核对，未使用现场可靠性测量。 [Open-PSA 规范](https://open-psa.github.io/mef/) · [冻结的上游语法](https://github.com/open-psa/mef/blob/703be9127ef79fb91779cb4517aff2240995e2c4/mef/schema/mef.rnc) · [校验范围](https://github.com/btlqql/moon-faultgraph/blob/v0.7.1/docs/MEF_STANDARD.md)

| 相近项目 | 已核查能力 | 本次申报的不同工作流 |
| --- | --- | --- |
| MoonFault 0.4.0 | ROBDD、共享变量、素蕴含项、组件作用域、共因失效、事件路径与报告交换。 | 本次交付两版同序 BDD 比较、方向差集、充分条件、逐条件反证和引用路径报告。对照以已核查的公开接口为范围。 |
| SCRAM | 通用概率风险分析器，可读取 MEF，执行故障树分析并输出结果。 | 先前单版概率和素蕴含项已使用 SCRAM 复算。本轮修订证据使用独立 Python 从源模型枚举并核对两版及反例。 |

校验器与规范通过各自的上游分发，项目记录下载来源与 SHA-256。MoonBit 实现修订比较、作用域解析与风险差集。Python 负责编排规范校验、调用公开 CLI 和独立验算。 [MoonFault 公开源码](https://github.com/forey217/moonfault/tree/201f5eebb64f60c3e8fc0b14d07a9c2f8b53f4be) · [SCRAM](https://github.com/rakhimov/scram) · [Jing 20241231](https://central.sonatype.com/artifact/org.relaxng/jing/20241231)

## 六、验收与评委复现

在已准备 MoonBit `1.0.0-rc3+59b6157b9`、Node.js 22+、Python 3.10+ 和 Java 17 的环境中执行。首次复验下载冻结的规范及校验器，缓存校验通过后可离线重复运行。

```sh
git clone --branch v0.7.1 https://github.com/btlqql/moon-faultgraph.git
cd moon-faultgraph
moon update
moon run examples/replay --target wasm-gc
moon check --target all --deny-warn
moon build --target js --deny-warn
moon test --target js --release --deny-warn
python -B scripts/review_revision.py examples/revision-review.json
python -B scripts/review_revision.py examples/revision-equivalent-review.json
python -B scripts/review_revision.py examples/revision-relay-review.json
python -B scripts/verify_revision.py
python -B scripts/verify_mef_standard.py
```

1. 打开修订报告中的 `binding_changes`，核对顶事件下的门引用变化和两路 `Power` 的事件身份。两侧完整引用清单可继续追查未改动的位置。
2. 比较两版的 0.118 与各 0.0882 的双向差集。用两组反例赋值分别重放基线与修订。
3. 用继电器案例切换自由事件，验证两版顶事件值。逐一重放三份解除条件的反证，核对每项结果。
4. 独立 Python 程序穷举 96 对生成模型，检查 80 组充分条件，其中 67 组含自由事件，逐条重放 150 份反证。MoonBit 测试另覆盖三变量的全部 256 个布尔函数及含 128 个事件的组合案例。再核查 MEF 语法通过、语法拒绝和进入静态执行后被拒绝的三条路径。

此前交付的单版分析有 64 组独立模型对照，本轮继续运行。相关证据包括输入文件、修订报告和仓库中可运行的命令。 [独立修订验算](https://github.com/btlqql/moon-faultgraph/blob/v0.7.1/scripts/verify_revision.py) · [标准验算程序](https://github.com/btlqql/moon-faultgraph/blob/v0.7.1/scripts/verify_mef_standard.py)

## 七、公开发布

版本入口提供源码、完整申报书、一页说明和可复算的案例。 [GitHub 0.7.1](https://github.com/btlqql/moon-faultgraph/releases/tag/v0.7.1) · [MoonCakes 0.7.1](https://mooncakes.io/docs/btlqql/moon_faultgraph@0.7.1) · [0.6.1 历史核验](https://github.com/btlqql/moon-faultgraph/releases/tag/v0.6.1)
