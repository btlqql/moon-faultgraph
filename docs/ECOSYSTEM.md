# 与相邻项目的职责对照

本次检查固定于 2026-12-07。基础 BDD、重要度、有符号素蕴含项和静态 MEF 导入已由相邻项目覆盖，不作为本轮独立贡献。

| 项目 | 已有能力 | MoonFaultGraph 本轮修订审查 |
|---|---|---|
| `forey217/moonfault` 0.3.0，`cb104ef9bf102f5319e92ab8945a19615a92973d` | ROBDD、素蕴含项、重要度、多树/组件 MEF、表达式和寿命分布；路线文档提出完整 MEF 2.0 目标 | 检查公开 API 和 JSON 演示未见双模型等价、方向风险差集、反例重放或引用绑定审计；本轮交付集中于这组修订证据 |
| `wcx789ll/moon-reliability`，`cd0e11607b9091172e25cc72e4586682835c5fe3` | 可靠性工程、寿命分布、系统/网络可靠性与故障树辅助能力 | 面向两份模型修订的显式身份契约和语义审查结果 |
| SCRAM 0.16.2 | 成熟 PRA 引擎、MEF、BDD、概率与重要度 | 外部独立分析对照；本轮不把重现其故障树功能称为新算法 |

[moonfault 固定 API](https://github.com/forey217/moonfault/blob/cb104ef9bf102f5319e92ab8945a19615a92973d/pkg.generated.mbti) · [JSON 演示](https://github.com/forey217/moonfault/blob/cb104ef9bf102f5319e92ab8945a19615a92973d/docs/json-api.md) · [标准路线](https://github.com/forey217/moonfault/blob/cb104ef9bf102f5319e92ab8945a19615a92973d/docs/mef-roadmap.md) · [moon-reliability 固定版本](https://github.com/wcx789ll/moon-reliability/tree/cd0e11607b9091172e25cc72e4586682835c5fe3) · [SCRAM 固定版本](https://github.com/rakhimov/scram/tree/9c9a75ca0c5c2fbb5b4a7d32e29fd25bf90f7bab)

与本仓 0.5.0 基线 `5568ab6b671d16fbb8bdcaf4b95defb6de1c9a21` 相比，本轮新增公共事件身份空间重建、严格等价判定、方向差集概率、完整反例、逐引用路径溯源、固定官方完整模型语法校验和独立穷举复核。输入采用不同作用域下同名事件造成相同标量风险却不等价的案例。独立贡献是这套可复现修订审查工作流及其实现，不是 Boolean 等价这一已有问题；此次检查不能保证其他项目没有未公开或此后增加的同类能力。 [修订契约](REVISION_REVIEW.md) · [验证记录](VALIDATION.md)
