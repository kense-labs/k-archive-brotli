# k-archive-brotli

K0288 · 网页内容压缩 · **实验性实现** · [MIT](LICENSE) · [生态目录](https://github.com/kense-labs/kense/tree/main/ecosystem)

按 https://www.rfc-editor.org/rfc/rfc7932 解码单条 Brotli 字节流，支持静态词典、上下文映射、块切换、元数据和未压缩块。返回位范围、输出位置及窗口，限制累计输出与元块数。具名入口拒绝目录越界。纯内存操作，不支持扩展大窗口和自定义词典。格式没有整体校验和，无法识别所有内容篡改。

## 使用与验证

在消费项目运行 `k add kense-labs/k-archive-brotli` 和 `k lock`，然后在源码中使用 `import archive_brotli;`。

[实现](archive_brotli.k) · [端到端示例](tests/e2e.k) · [验证记录与反例](verification/README.md)

~~~sh
k install --locked --offline
k test --locked --offline
k verify
k build --locked --offline
~~~

系统 brotli 生成 24 条 0–23 字节样本，交叉末字节截断、尾随数据、非法窗口和三种输出预算，另测重复内容压缩流全部前缀及三档限额。端到端覆盖 256 KiB 多块、UTF-8 网页、逐位扰动、路径、失败保留与重放。未穷举前缀树及静态变换。

[设计](DESIGN.md)、[接口草案](API.md)和[验收规划](ACCEPTANCE.md)保留立项时的约定。已验证边界以当前证据为准。
