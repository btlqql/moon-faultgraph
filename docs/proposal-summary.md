# MoonFaultGraph 一页项目说明

**0.7.1 · Open-PSA MEF 故障树修订审查与反例复核**

参赛账号 `btlqql`。项目以 MoonBit 实现核心，代码采用 Apache-2.0。 [GitHub](https://github.com/btlqql/moon-faultgraph) · [公开 CI](https://github.com/btlqql/moon-faultgraph/actions)

## 解决的问题

同一套供电或联锁设备的故障树会随组件迁移、表达式重构和设备改名反复修订。即使两版顶事件概率相同，触发顶事件的故障组合仍可能变化。可靠性工程师可以提交两版 MEF、指定顶事件并填写完整路径的事件对应表，核查修订是否改变行为。

## 交付与独立贡献

程序按共同身份顺序构建两版约简 BDD，判定布尔等价，计算两个方向的差集，按门和公式位置列出引用修改。MoonFault 0.4.0 已提供单模型故障树、共因失效与事件路径分析。本项目聚焦跨版本行为比较。 [修订核心](https://github.com/btlqql/moon-faultgraph/blob/v0.7.1/revision.mbt) · [对照项目](https://github.com/forey217/moonfault/tree/201f5eebb64f60c3e8fc0b14d07a9c2f8b53f4be)

程序把每一方向的反例压缩为一组不可再删的充分条件。0.7.1 新增自底向上的条件核验，支持复核外部提供的解释。报告标出可任意变化的事件，并为每个保留条件给出撤销它后能使该方向差异消失的反证。独立穷举在 96 对模型中核对了 80 组解释与 150 份反证。 [条件提取](https://github.com/btlqql/moon-faultgraph/blob/v0.7.1/witness.mbt) · [复核契约](https://github.com/btlqql/moon-faultgraph/blob/v0.7.1/docs/REVISION_REVIEW.md)

交换校验采用冻结版 Open-PSA MEF `2.0.d-120-g703be91` 的完整模型文档语法，分别核验两份 XML 并记录 SHA-256。语义执行范围为 `moonfaultgraph-static-revision/1` 静态顶事件。事件树范例通过官方语法，但进入静态修订接口后得到范围诊断。 [标准口径及复验](https://github.com/btlqql/moon-faultgraph/blob/v0.7.1/docs/MEF_STANDARD.md)

## 评审复现

供电样例的总风险均为 0.118。组件移动改变 `Power` 的实际绑定，双向差集各为 0.0882，程序输出两组反例。另有等价重构、96 对独立穷举模型、身份映射负例和标准校验负例。示例概率为演算设定。 [公开样例](https://github.com/btlqql/moon-faultgraph/blob/v0.7.1/examples/revision-review.json)

使用 MoonBit 与 Core `1.0.0-rc3+59b6157b9`。仓库根目录的首个示例仅依赖 MoonBit 环境与模块依赖，完整 MEF 审查另需 Node.js 22、Python 3.10+ 和 Java 17。

```sh
moon update
moon run examples/replay --target wasm-gc
python -B scripts/review_revision.py examples/revision-review.json
python -B scripts/review_revision.py examples/revision-equivalent-review.json
python -B scripts/review_revision.py examples/revision-relay-review.json
python -B scripts/verify_revision.py
python -B scripts/verify_mef_standard.py
```

第三份请求加入继电器故障。在电网和 A 电源正常、继电器故障时，B 电源状态可任意变化，均只有修订版触发。该组三项条件覆盖概率 0.03528，全部新增区域概率为 0.119952。 [继电器请求](https://github.com/btlqql/moon-faultgraph/blob/v0.7.1/examples/revision-relay-review.json) · [发布附件](https://github.com/btlqql/moon-faultgraph/releases/tag/v0.7.1) · [MoonCakes](https://mooncakes.io/docs/btlqql/moon_faultgraph@0.7.1)
