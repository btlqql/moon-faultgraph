# MoonFaultGraph 0.7.1

MoonFaultGraph 用于审查故障树模型修订。它先检查两份 MEF XML 是否符合固定版本的官方完整模型文档语法，再在显式事件身份对应下，判断选定顶事件是否对所有状态等价，计算新增和消除的风险区域，并给出可重放反例及作用域引用证据。程序还能从反例中识别哪些状态足以复现这次差异，哪些状态可以任意变化。

## 快速复现

安装 MoonBit 编译器与 Core `1.0.0-rc3+59b6157b9`，核对 `moonc -v`。以下示例仅使用 MoonBit 和模块依赖，首次安装需要网络。

```sh
git clone --branch v0.7.1 https://github.com/btlqql/moon-faultgraph.git
cd moon-faultgraph
moon update
moon run examples/replay --target wasm-gc
```

预期输出为 `verified: A=false C=true B=free; incomplete proof rejected`。旧门只由 A 故障触发，新门由 A、B、C 中任一故障触发。示例验证 A 正常且 C 故障时 B 的两种状态均导致新增故障，再故意删除 C 条件，确认核验器拒绝这份不充分的解释。 [可运行源码](examples/replay/main.mbt)

## 审查一次组件移动

使用 MoonBit `1.0.0-rc3+59b6157b9`、Node.js 22+、Python 3.10+ 和 Java 17，在仓库根目录执行：

```sh
moon update
python -B scripts/review_revision.py examples/revision-review.json
python -B scripts/review_revision.py examples/revision-equivalent-review.json
python -B scripts/review_revision.py examples/revision-relay-review.json
```

示例将 `Trip` 门从 `TrainA` 移到 `TrainB`，门内的短名 `Power` 随作用域改为引用另一个物理事件。两个电源的概率均为 0.1，修改前后的顶事件概率也同为 0.118，但两个逻辑并不等价。报告分别给出 0.0882 的新增和消除风险，变化区域总概率为 0.1764。新增风险的反例为电网正常、A 电源正常、B 电源故障；反向状态复现消除区域。输入是自行编写的回归案例，数值不代表真实设施评估。 [请求](examples/revision-review.json) · [原模型](examples/revision-baseline.xml) · [修订模型](examples/revision-scope-drift.xml)

`binding_changes` 将同一个门、同一公式位置上的引用并排列出，方便核对原拼写、解析目标和对应事件身份。示例中 `Plant.Top` 的 `formula/1` 从 `TrainA.Trip` 改为 `TrainB.Trip`，两个子门的引用则分别列为移除和新增。公式等价性仍由 BDD 在全部赋值上判定。 [绑定差异口径](docs/REVISION_REVIEW.md)

第二条审查使用德摩根律改写的固定请求。预期为 `equivalent: true`，两个方向的差集为空。这两份请求都经过同一个标准校验入口。 [等价改写请求](examples/revision-equivalent-review.json) · [改写后的 XML](examples/revision-equivalent.xml)

## 哪些事件状态足以复现差异

第三份请求在移动门的同时加入继电器故障 `relay`。在 `added_counterexample` 下，完整赋值有四项。只需保持电网和 A 电源正常、继电器故障，即可保证仅修订版触发。B 电源状态列入 `free_ids`，两种取值都能重现差异。每个固定条件下的 `without.flip_ids` 指出从完整赋值翻转哪些事件，可以在满足其余条件的同时离开这次差集。 [继电器请求](examples/revision-relay-review.json) · [每个字段的含义](docs/REVISION_REVIEW.md)

这组三项条件的覆盖概率 `condition_probability` 为 0.03528，完整新增区域 `added_probability` 为 0.119952。前者只计入选出的一个充分情景，后者包括所有新增情景。结果按请求中的身份顺序确定，给出一组不能再删减的条件。其他充分情景可能用到更少条件。

### 在 MoonBit 库中复用

在另一个 MoonBit 模块的根目录运行 `moon add btlqql/moon_faultgraph@0.7.1`。在需要调用的包的 `moon.pkg` 中添加以下测试依赖。

```moonbit
import {
  "btlqql/moon_faultgraph" @fg,
} for "wbtest"
```

把下方代码保存为该包的 `review_wbtest.mbt`，执行 `moon test --target wasm-gc`。这段测试把旧版的单个事件改成三个事件任一触发。新增区域只需固定第 0 项和第 2 项。两次解除条件后的赋值都可以直接交给 `evaluate` 验证。

```moonbit
test "review a redundant trip path" {
  let old = @fg.compile([@fg.Event(0)], 1)
  let updated = @fg.compile([
    @fg.Event(0), @fg.Event(1), @fg.Event(2), @fg.Or(0, 1), @fg.Or(2, 3),
  ], 3)
  let delta = old.compare_revision(updated, [0], [0, 1, 2], 3)
  guard delta.added.sufficient_witness() is Some(proof) else {
    fail("missing added region")
  }
  assert_true(delta.added.verify_witness(proof))
  assert_false(delta.removed.verify_witness(proof))
  assert_eq(proof.assignment, [false, false, true])
  assert_eq(proof.conditions.map(fn(c) { c.variable }), [0, 2])
  for condition in proof.conditions {
    assert_false(delta.added.evaluate(condition.without))
  }
}
```

0.7.1 的 `verify_witness` 支持核验外部构造的解释。核验器在方向差集图上自底向上判定充分性，逐一重放撤销条件后的反证。CLI 在输出前执行相同检查，非空反例中 `verified: true` 表示该方向的解释通过核验。 [检查范围与复杂度](docs/REVISION_REVIEW.md)

### 事件和标准范围

每个身份条目必须明确列出两侧的完整声明路径和共同分析概率。新增或删除的事件在另一侧写 `null`。路径覆盖两份文档中的全部基础事件，每侧禁止重复绑定，不提供短名或通配符自动配对。事件身份是用户提供的评审前提，工具不能确认两个声明是否对应现实中的同一部件。声明概率和共同分析概率分栏输出，概率为零也不会使逻辑反例消失。 [修订契约与标准范围](docs/REVISION_REVIEW.md)

标准入口使用官方 `2.0.d-120-g703be91` 完整模型文档 RNC；静态 Boolean 解释范围单独固定为 `moonfaultgraph-static-revision/1`。事件树等合法标准结构可以通过语法层，随后在静态解释层被明确拒绝。直接运行 `moon run cmd/main --target js -- examples/revision-review.json` 只执行静态语义部分，供已有输入校验的调用者使用。 [官方标准冻结与验证](docs/MEF_STANDARD.md)

## 分析包含多棵树的 MEF

安装 MoonBit 和 Node.js 22，在仓库根目录运行以下命令。

```sh
moon update
moon run cmd/main --target js -- examples/scoped-power-plant-a.json
moon run cmd/main --target js -- examples/scoped-power-plant-b.json
```

两个请求分别选择同一文档里的 `PlantA.Top` 和 `PlantB.Top`，输出概率 0.804 和 0.378。模型包含公开事件 `Grid`、三个各自独立的私有 `Power`，以及嵌套组件 `PlantA.Pump`。第一棵树的 XOR 使用组件内的 NAND 门，第二棵树的 NOR 引用第一棵树的两个事件。 [模型 XML](examples/scoped-power.xml)

在 `examples` 下另建 `scoped-power-export.json`，添加以下请求，运行时按请求文件定位输入与输出。如果输出文件已存在，CLI 会报错并保留原文件。

```json
{
  "mef": "scoped-power.xml",
  "top": "PlantA.Top",
  "prime_implicants": true,
  "probability_overrides": { "PlantA.Power": 0.25 },
  "export": "scoped-power-exported.xml"
}
```

```sh
moon run cmd/main --target js -- examples/scoped-power-export.json
```

将两个原始请求中 `mef` 改为导出的 XML 并重新运行，两个顶事件的概率分别为 0.690 和 0.315。导出保留故障树、组件、角色、门和引用。写入的概率仅覆盖 `PlantA.Power`，第二棵树的变化来自跨树引用。可运行验证脚本自动完成这些步骤。 [往返验证](docs/VALIDATION.md)

## 支持的 MEF 范围

- 一份 XML 可包含多棵 `define-fault-tree`、嵌套 `define-component` 和可选的 `model-data`。
- 公式支持 AND、OR、NOT、XOR、NAND、NOR、`atleast`、事件直连和布尔常量。基础事件使用固定概率，状态事件使用布尔值。
- 支持公开短名、在当前容器下的相对路径和完整限定名。私有角色从最近容器继承，可显式覆盖。不同作用域的私有同名事件各自独立。显式限定路径可引用私有事件。
- `top` 接受公开门名或完整路径。多候选顶事件时需显式选择。概率覆盖接受公开基础事件名或完整路径。
- 静态子集以独立基础变量建模。动态门、概率分布、参数表达式、共因组和外部引用由校验拒绝。资源上限按整个文档计算。 [当前范围](docs/VALIDATION.md)

## 供电方案评审

```sh
moon run cmd/main --target js -- examples/power-design-review.json
```

批量请求 `design_review` 指定统一的结果定义、概率口径和可选目标，对比基准和备选的风险、相对变化和事件预防效果。共用电源基准概率为 0.1540，改善共用电源后为 0.0788，改用独立馈电后为 0.1036。按示例设定的 0.09 上限，改善共用电源的方案达标。案例数值用于复算测试。 [方案输入](examples/power-design-review.json)

对当前方案，设顶事件概率为 `Q`，指定事件置为发生和未发生后概率为 `Q1`、`Q0`。RAW 为 `Q1/Q`，RRW 为 `Q/Q0`，FV/DIF 采用 SCRAM 口径 `p×Q1/Q`。报告也提供 `Q1−Q0` 和零分母状态。有符号素蕴含项保留事件发生与未发生两种条件。 [指标和技术说明](docs/proposal.md)

## 仓库自测

从本仓库根目录执行。完整测试使用 Node.js 22、Python 3.10+ 和 Java 17。CI 在四个后端执行检查、构建、普通与 Release 模式测试，并核对源文件格式和公开接口。

```sh
moon update
moon fmt --check
moon check --target all --deny-warn
moon build --target js --deny-warn
moon test --target js --deny-warn
moon test --target js --release --deny-warn
python scripts/verify.py
python scripts/verify_revision.py
python -B scripts/verify_mef_standard.py
```

核心分析 API 为 `btlqql/moon_faultgraph`，MEF API 为 `btlqql/moon_faultgraph/mef`。XML 读写复用 Milky2018/xml，作用域解析、公共身份空间的 BDD 比较、差集概率和反例由 MoonBit 实现。Python 入口负责固定官方语法校验和文件快照。 [MoonCakes 模块](https://mooncakes.io/docs/btlqql/moon_faultgraph) · [验证说明](docs/VALIDATION.md) · [报名版](docs/proposal-summary.md) · [完整申报书](docs/proposal.md) · [来源与许可](THIRD_PARTY.md)
