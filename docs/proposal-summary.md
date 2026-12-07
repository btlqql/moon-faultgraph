# MoonFaultGraph 一页项目说明

**0.6.1 · Open-PSA MEF 故障树修订审查与反例复核**

参赛账号 `btlqql`。项目以 MoonBit 实现核心，代码采用 Apache-2.0。 [GitHub](https://github.com/btlqql/moon-faultgraph) · [公开 CI](https://github.com/btlqql/moon-faultgraph/actions)

## 解决的问题

同一套供电或联锁设备的故障树会随组件迁移、表达式重构和设备改名反复修订。即使两版顶事件概率相同，触发顶事件的故障组合仍可能变化。可靠性工程师可以提交两版 MEF、指定顶事件并填写完整路径的事件对应表，核查修订是否改变行为。

## 交付与独立贡献

程序用同一事件身份和顺序编译两版约简 BDD，判定布尔等价，计算两个方向的差集并输出可重放反例。报告按门和公式位置列出修改、新增和移除的引用。已有 MoonFault 提供故障树分析和组件作用域解析，本次申请交付的是两份文档之间的修订行为核对。 [修订核心](https://github.com/btlqql/moon-faultgraph/blob/v0.6.1/revision.mbt) · [MoonFault](https://github.com/forey217/moonfault/tree/cb104ef9bf102f5319e92ab8945a19615a92973d)

交换校验采用冻结版 Open-PSA MEF `2.0.d-120-g703be91` 的完整模型文档语法，分别核验两份 XML 并记录 SHA-256。语义执行范围为 `moonfaultgraph-static-revision/1` 静态顶事件。事件树范例通过官方语法，但进入静态修订接口后得到范围诊断。 [标准口径及复验](https://github.com/btlqql/moon-faultgraph/blob/v0.6.1/docs/MEF_STANDARD.md)

## 评审复现

供电样例的总风险均为 0.118。组件移动改变 `Power` 的实际绑定，双向差集各为 0.0882，程序输出两组反例。另有等价重构、96 对独立穷举模型、身份映射负例和标准校验负例。示例概率为演算设定。 [公开样例](https://github.com/btlqql/moon-faultgraph/blob/v0.6.1/examples/revision-review.json)

```sh
python -B scripts/review_revision.py examples/revision-review.json
python -B scripts/review_revision.py examples/revision-equivalent-review.json
python -B scripts/verify_revision.py
python -B scripts/verify_mef_standard.py
```

首份报告列出三条引用变化和双向反例。第二份报告仍有公式位置差异，但判定顶事件等价，两个方向概率均为零。 [发布附件](https://github.com/btlqql/moon-faultgraph/releases/tag/v0.6.1) · [MoonCakes](https://mooncakes.io/docs/btlqql/moon_faultgraph@0.6.1)
