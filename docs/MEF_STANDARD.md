# Open-PSA MEF 标准校验与修订审查

## 冻结版本

交换输入的语法目标是 Open-PSA Model Exchange Format `2.0.d-120-g703be91` 的完整模型文档语法 `mef/schema/mef.rnc`，固定到规范仓库提交 `703be9127ef79fb91779cb4517aff2240995e2c4`。校验器由入口语法加载同一提交的全部引用语法，覆盖该入口定义的故障树、事件树、随机层、共因组、替换和模型组织等结构。报告层由规范另行描述，其局部格式不属于模型文档入口。 [规范版本](https://open-psa.github.io/mef/) · [固定的模型文档语法](https://github.com/open-psa/mef/blob/703be9127ef79fb91779cb4517aff2240995e2c4/mef/schema/mef.rnc) · [报告层](https://open-psa.github.io/mef/mef/report_layer.html)

| 层次 | 校验内容 | 输出 |
| --- | --- | --- |
| XML 输入 | 单份文档最多 16,000,000 字节，禁止 DTD 声明 | 结构错误或输入错误 |
| 上游 RNC | Jing 对两份 XML 分别应用完整模型文档语法 | 规则版本、每份输入的 SHA-256、是否通过及诊断 |
| 静态语义 `moonfaultgraph-static-revision/1` | 所选静态顶事件、声明路径与引用、事件配对表、布尔差集及反例 | 可复查的修订报告，或说明超出当前语义支持范围的字段 |

语法通过后，程序将同一份输入字节交给 MoonBit。官方文档语法验证 XML 的元素、属性和结构。名称绑定、循环、事件配对由 MoonBit 再验证。统计函数、共因、事件树执行、外部包含及报告语义超出静态修订接口范围。事件树样例可以单独通过语法校验，进入静态比较时会被明确拒绝。 [校验入口](../scripts/validate_mef_standard.py) · [整合入口](../scripts/review_revision.py)

## 复验

使用 Python 3.10+、Java 17、MoonBit 和 Node.js 22+。首次运行将规范仓库压缩包和 Jing 20241231 下载到 `_build/mef-standard` 并核对内置 SHA-256。后续可使用同一缓存离线校验。规范语法和 Jing 由上游分发。仓库保留下载来源及哈希。

```sh
python -B scripts/review_revision.py examples/revision-review.json
python -B scripts/validate_mef_standard.py examples/mef-schema-event-tree.xml
python -B scripts/verify_mef_standard.py
```

第一条命令产出标准校验结果及修订语义证据。第二条只校验完整模型语法。第三条核对正常双文档、可校验的事件树进静态流程被拒绝，以及 XML 写法合法但含未知 MEF 元素被拦在校验阶段的路径。 [第三方 Jing 版本](https://central.sonatype.com/artifact/org.relaxng/jing/20241231) · [校验脚本](../scripts/verify_mef_standard.py)
