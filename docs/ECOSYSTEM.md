# 与相邻项目的职责对照

下表按固定源码快照核查。基础 BDD、重要度、有符号素蕴含项和静态 MEF 导入已由相邻项目覆盖，本次核对重点为跨版本的行为证据。

| 项目 | 已有能力 | MoonFaultGraph 本轮修订审查 |
|---|---|---|
| `forey217/moonfault` 0.4.0，`201f5eebb64f60c3e8fc0b14d07a9c2f8b53f4be` | ROBDD、素蕴含项、重要度、组件作用域、共因模型、事件路径与报告片段 | 检查公开 API 和 README 未见双模型方向差集、逐条件反证及跨文档引用绑定差异的组合接口。0.7.0 以同一身份空间下的双模型审查为交付范围。 |
| `wcx789ll/moon-reliability`，`cd0e11607b9091172e25cc72e4586682835c5fe3` | 可靠性工程、寿命分布、系统/网络可靠性与故障树辅助能力 | 面向两份模型修订的显式身份契约和语义审查结果 |
| SCRAM 0.16.2 | 成熟 PRA 引擎、MEF、BDD、概率与重要度 | 外部独立分析对照；本轮不把重现其故障树功能称为新算法 |

[moonfault 固定 API](https://github.com/forey217/moonfault/blob/201f5eebb64f60c3e8fc0b14d07a9c2f8b53f4be/pkg.generated.mbti) · [项目说明](https://github.com/forey217/moonfault/blob/201f5eebb64f60c3e8fc0b14d07a9c2f8b53f4be/README.md) · [moon-reliability 固定版本](https://github.com/wcx789ll/moon-reliability/tree/cd0e11607b9091172e25cc72e4586682835c5fe3) · [SCRAM 固定版本](https://github.com/rakhimov/scram/tree/9c9a75ca0c5c2fbb5b4a7d32e29fd25bf90f7bab)

相对 0.6.1，0.7.0 将每项方向差异的完整反例压缩为不可再删的充分条件，同时返回覆盖概率、自由事件和逐条件反证。测试工程师可以用报告直接检查复现差异所需的输入，或把反证作为对照用例。 [新版继电器请求](../examples/revision-relay-review.json) · [上一版源码](https://github.com/btlqql/moon-faultgraph/tree/f436acd24e7271e8f4b9648428fdfd7421e94a55)

与本仓 0.5.0 基线 `5568ab6b671d16fbb8bdcaf4b95defb6de1c9a21` 相比，本轮新增公共事件身份空间重建、严格等价判定、方向差集概率、完整反例、逐引用路径溯源、固定官方完整模型语法校验和独立穷举复核。输入采用不同作用域下同名事件造成相同标量风险却不等价的案例。独立贡献是这套可复现修订审查工作流及其实现，不是 Boolean 等价这一已有问题；此次检查不能保证其他项目没有未公开或此后增加的同类能力。 [修订契约](REVISION_REVIEW.md) · [验证记录](VALIDATION.md)
