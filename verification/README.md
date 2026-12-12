# 有限域契约验证

- 实现提交 `79566511b653271483f9098d97c692f2a474d041`，工具 `k v0.4.1-65-gaa152f5 (runtime ad0b647c1a57)`
- [端到端程序](../tests/e2e.k) 通过。验证范围为按 https://www.rfc-editor.org/rfc/rfc7932 解码单条 Brotli 字节流，支持静态词典、上下文映射、块切换、元数据和未压缩块。返回位范围、输出位置及窗口，限制累计输出与元块数。具名入口拒绝目录越界。纯内存操作，不支持扩展大窗口和自定义词典。格式没有整体校验和，无法识别所有内容篡改。
- [独立判据及枚举](model.k) 生成 333 个观察值，期望为真的有 50 个，为假的有 283 个。
- 输入边界为系统 brotli 生成 24 条 0–23 字节样本，交叉末字节截断、尾随数据、非法窗口和三种输出预算，另测重复内容压缩流全部前缀及三档限额。端到端覆盖 256 KiB 多块、UTF-8 网页、逐位扰动、路径、失败保留与重放。未穷举前缀树及静态变换。
- 契约文件 SHA-256 为 `6b117f8f46718981643a2ee8b2c62ff633796bfcb40db49e7b6196a27e5f8930`。

## 结果

```text
states: 665 generated, 333 distinct, 0 left on queue, depth 2
actions (times enabled): Done=332 Evaluate=332
VERDICT: PASS
states: 667 generated, 334 distinct, 0 left on queue, depth 2
actions (times enabled): Done=333 Evaluate=333
VERDICT: PASS
```

TLC 穷举前 N−1 和全部 N 个观察值。每个编号由 K 测试程序的循环确定。每行包含编号、独立预期、实际判定与后置条件。模型校验判定相符且后置条件成立。检查对象是实际 K 代码在有限域内的结果表，不覆盖未枚举输入、真实并发交错、编译器正确性或外部服务行为。

## 反例

在临时副本把 `if size > limit - buf.len` 改为 `if size >= limit - buf.len` 后，第 16 号观察值出现反例。预期 1，实际 0，后置条件 0。模型中反转 Observed 判断也触发 ContractHolds 违规。原始源码未被更改。

## 复核

运行 `k run tests/e2e.k` 和 `k run verification/model.k`。正式复核使用 kense 主仓库的 [验证脚本](https://github.com/kense-labs/kense/blob/main/ecosystem/verify.py) 和 dmoka/skills 的 model-check-design 工具。
