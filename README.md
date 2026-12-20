# k-archive-brotli

K0288 · 网页内容压缩 · **v0.2.0** · K `>=0.8.5` · [MIT](LICENSE) · [生态目录](https://github.com/kense-labs/kense/tree/main/ecosystem)

按 https://www.rfc-editor.org/rfc/rfc7932 解码单条 Brotli 字节流，支持静态词典、上下文映射、块切换、元数据和未压缩块。返回位范围、输出位置及窗口，限制累计输出与元块数。具名入口拒绝目录越界。纯内存操作，不支持扩展大窗口和自定义词典。格式没有整体校验和，无法识别所有内容篡改。

## 架构与安装

根门面 [`archive_brotli.k`](archive_brotli.k) 暴露公开类型与 API，核心实现隔离在 [`internal/`](internal/) 目录。

在消费项目运行以下命令安装并锁定兼容版本，随后在源码中 `import archive_brotli;`：

```sh
k add kense-labs/k-archive-brotli --version "^0.2.0"
k lock
k audit
```

## 本地验证与版本演进

[实现](archive_brotli.k) · [端到端测试](tests/e2e.k) · [形式化验证与反例](verification/README.md) · [变更日志](CHANGELOG.md)

```sh
k task ci
# 或分步执行：
k install --locked --offline
k test --locked --offline
k verify
k build --locked --offline
k publish --dry-run
```

验证域：系统 brotli 生成 24 条 0–23 字节样本，交叉末字节截断、尾随数据、非法窗口和三种输出预算，另测重复内容压缩流全部前缀及三档限额。端到端覆盖 256 KiB 多块、UTF-8 网页、逐位扰动、路径、失败保留与重放。未穷举前缀树及静态变换。

[设计](DESIGN.md)、[接口草案](API.md)与[验收规划](ACCEPTANCE.md)保留立项约定；版本演进遵循 [SemVer 2.0.0](https://github.com/kense-labs/kense/blob/main/ecosystem/VERSIONING.md)。
