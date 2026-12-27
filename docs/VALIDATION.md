# MoonFaultGraph 0.7.1 验证说明

## 修订审查验收

使用精确编译器 `1.0.0-rc3+59b6157b9`，本机通过全后端静态检查，JS、Wasm、Wasm GC 三个后端分别通过普通与 Release 两轮测试，每轮 30 项。Native 运行结果由 Linux CI 提供。 [公开 CI](https://github.com/btlqql/moon-faultgraph/actions)

四个后端的 CI 任务都会先核对实际编译器版本，然后检查、构建、执行普通与 Release 测试，运行 `moon run examples/replay --target <后端>`。JS 任务另外执行 `moon fmt --check`、`moon info` 及接口文件差异检查。 [工作流](../.github/workflows/ci.yml)

### 充分条件的独立检验

`verify_witness` 检查外部构造的解释，接受提取器未选取的有效条件组合。测试向核验器提交缺失条件、重复条件、越界索引、长度错误、方向错误及篡改的反证，均预期拒绝。对下述三变量真值表中的每份非空解释，另按条件逐项删除并确认核验器拒绝残缺解释。 [演示](../examples/replay/main.mbt)

MoonBit 单测将三变量的全部 256 个布尔函数分别表达为最小项之和，再用原始真值掩码逐赋值检验。覆盖无解、空条件、初始路径包含冗余条件，以及解除一项后还需翻转自由事件的情形。另一项用 64 对独立事件构造 `(E0 | E1) & … & (E126 | E127)`，该模型有 2⁶⁴ 组素蕴含项。单例解释提取返回其中一组 64 个条件及对应的 64 份反证。 [核心测试](../revision_wbtest.mbt)

独立 Python 程序对 96 对模型计算源公式真值表，检查 80 组解释，其中 67 组含自由事件。它将自由事件的所有取值组合代回源公式，重算覆盖概率，并把 150 组翻转列表还原成赋值，检查每次仅释放一个已固定条件，确认翻转后的顶事件值和方向。检验也核对了身份顺序、最先满足的完整赋值、自由状态和条件的互补关系。该做法参照 MoonBit Core 已合并的差分库工作中对小输入逐一穷举、核对完整输出顺序与位置的方法。 [独立验算](../scripts/verify_revision.py) · [MoonBit Core PR 4894](https://github.com/moonbitlang/core/pull/4894)

`python scripts/verify_revision.py` 已完成 96 对源模型的独立穷举，逐状态核对 Boolean 等价、两个方向反例及复放、差集概率和共同概率测度下的守恒关系。概率包含 0 和 1，变量声明顺序与身份顺序均变化。主回归的两个顶事件概率均为 0.118，作用域移动后新增和消除区域各为 0.0882；德摩根改写判为等价，7 类非法身份映射被拒绝。报告在 `_build/revision-oracle/comparison.json`，主案例完整报告在同目录 `scope-drift-report.json`。 [独立脚本](../scripts/verify_revision.py) · [精确契约](REVISION_REVIEW.md)

引用编辑记录另验门移动的三条变化、相同拼写受到局部声明遮蔽、身份保持的声明改名及未改动模型的空变化列表；重复引用通过公式位置区分，避免配对时覆盖同名记录。

官方完整模型文档语法和静态语义分层验证的入口为：

```sh
python -B scripts/review_revision.py examples/revision-review.json
python -B scripts/review_revision.py examples/revision-equivalent-review.json
python -B scripts/review_revision.py examples/revision-relay-review.json
python -B scripts/verify_mef_standard.py
```

固定标准版本、输入快照、第三方验证器和可复现结果见 [MEF_STANDARD.md](MEF_STANDARD.md)。

## 多树 MEF 的往返验收

`examples/scoped-power.xml` 包含两棵故障树、一个组件、三个同名私有事件和一个全局公开事件。两棵树通过相对引用和完整限定名使用组件或其他树中的事件。验证脚本把 `PlantA.Power` 的概率从 0.10 覆盖为 0.25 后导出，逐节点比较新 XML 的树、组件、角色、门、引用与事件声明。随后重导入同一个导出文件并分别计算两个顶事件。 [案例 XML](../examples/scoped-power.xml) · [对照脚本](../scripts/verify_scram.py)

| 顶事件 | 原模型概率 | 导出后重导入概率 | 带符号素蕴含项 |
| --- | ---: | ---: | ---: |
| `PlantA.Top` | 0.804 | 0.690 | 3 |
| `PlantB.Top` | 0.378 | 0.315 | 1 |

手算中，PlantA 的联锁门为 `NAND(Pump.Power, Grid)`，概率为 `1−0.4×0.3=0.88`。它与 `PlantA.Power` 组成 XOR，输入为 0.10 时结果为 0.804，改为 0.25 后为 0.690。PlantB 的顶事件为三个独立事件的 NOR，结果由 `(1−0.3)×(1−0.10)×(1−0.4)` 变为 `(1−0.3)×(1−0.25)×(1−0.4)`。

## 从源码运行

以下命令在仓库根目录执行。命令行示例需要 Node.js 22。独立校验需要 Python 3。

```sh
moon update
moon test --target js --deny-warn
moon run cmd/main --target js -- examples/scoped-power-plant-a.json
moon run cmd/main --target js -- examples/scoped-power-plant-b.json
python scripts/verify.py
```

独立真值表脚本覆盖 64 组共享变量模型，检查顶事件概率、强制事件概率、重要度和有符号素蕴含项。其中 40 组还核对正割集、单调区间和修复效果。旧 CLI 回归覆盖三种供电方案、模式切换、文件覆盖保护与非法输入。MoonBit 单测另检验顶事件选择、类型错误、跨树循环、重名、结构往返、XML 转义及资源上限。 [真值表验证脚本](../scripts/verify.py) · [MEF 单测](../mef)

## SCRAM 独立对照

参考程序为 SCRAM 0.16.2，源码固定到 `9c9a75ca0c5c2fbb5b4a7d32e29fd25bf90f7bab`。在有 SCRAM 可执行文件和该提交源码的环境运行以下命令，将路径替换为本机实际位置。

```sh
python scripts/verify_scram.py --scram /path/to/scram --reference-model /path/to/scram-source/tests/input/core/ab_bc.xml
```

脚本按顶事件名核对原 XML 和导出 XML 的概率与有符号素蕴含项，同时验证导出结构和限定名。除纯 NOR 的 `PlantB.Top` 外，继续逐项核对 SCRAM 报告中的有限 DIF、RAW、RRW。纯 NOR 分别枚举变量状态，检验 MoonFaultGraph 的强制状态结果，并在报告中记录两个引擎的差异。命令生成 `_build/scram-comparison.json`。分母为零的比率状态由 MoonFaultGraph 单测验证。 [SCRAM 固定版本](https://github.com/rakhimov/scram/tree/9c9a75ca0c5c2fbb5b4a7d32e29fd25bf90f7bab) · [CI 配置](../.github/workflows/ci.yml) · [对照附件入口](https://github.com/btlqql/moon-faultgraph/releases/download/v0.5.0/scram-comparison.json)

## 范围与上限

互操作覆盖固定概率、公开或限定名引用的静态 MEF 子集。每份输入最多 200 万编码单元、12,000 个 XML 元素，解析栈上限为 96 层。最多登记 1,024 个组件、1,024 个事件或门定义、128 个基础事件，并受 4,096 个编译门的上限约束。动态门、参数表达式、概率分布、共因组和外部引用不在当前范围内。 [MEF 实现](../mef)
