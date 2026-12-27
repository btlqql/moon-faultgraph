# 来源与归属

本项目为 AI 辅助的 MoonBit 实现，许可证为 Apache-2.0。分析核心使用 MoonBit core，MEF 子包通过 Milky2018/xml 0.5.0（Apache-2.0）读取和写出 XML，语义解析和故障分析由本项目实现。JS 宿主负责文件读写和退出状态。 [XML 库及许可](https://github.com/moonbit-community/xml-mbt)

库按 [moon.mod](moon.mod) 引用 XML 依赖，注册表包和 GitHub 发布附件均不打包该依赖的源代码或编译产物。领域参考与同类项目的公开功能对照见 [生态对照](docs/ECOSYSTEM.md)。

SCRAM 0.16.2 是独立 CI 对照工具，由工作流从固定上游源码构建。SCRAM 程序和测试输入保留上游许可，通过 CI 使用。Open-PSA MEF 规范用于格式定义。 [SCRAM 版本](https://github.com/rakhimov/scram/tree/9c9a75ca0c5c2fbb5b4a7d32e29fd25bf90f7bab) · [MEF 规范](https://open-psa.github.io/mef/)

修订审查的校验入口按 SHA-256 获取上游 Open-PSA MEF 规范仓库快照和 BSD-3-Clause 许可的 Jing 20241231。规范语法及 Jing 文件由原始上游分发，代码仓库包含下载位置、版本和完整性核对逻辑。 [MEF 冻结提交](https://github.com/open-psa/mef/tree/703be9127ef79fb91779cb4517aff2240995e2c4) · [Jing 发布与许可](https://central.sonatype.com/artifact/org.relaxng/jing/20241231)
