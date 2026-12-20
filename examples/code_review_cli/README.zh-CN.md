# AI 代码审查工具

[English](README.md) · 简体中文 · [项目首页](../../README.zh-CN.md)

同一个代码审查任务默认使用企业网关，指定仓库 `private-demo` 时改用本地模型。这个纯 Dart 示例读取 JSON 配置，输出连接 ID 和 API 模型 ID。程序不读取仓库源码、不取密钥、不发起推理请求。

示例只依赖 [llm_config](../../packages/llm_config/README.md)，两条服务连接均为手填配置。

## 运行

使用 Dart 3，从仓库根目录执行以下命令。第一次按默认配置解析，第二次指定仓库。

```sh
cd examples/code_review_cli
dart pub get
dart run bin/main.dart config/example.json code.review
dart run bin/main.dart config/example.json code.review private-demo
```

两次解析依次输出以下目标。

```text
code.review → company / demo/Code-V2.1
code.review → local / demo-code:7b
```

## 选择任务

[入口](bin/main.dart)接收配置文件路径、用途和可选的仓库名。省略仓库名时使用用途默认值。指定仓库名时，配置中必须有对应的选择。

| 用途 | 默认连接 | 指定 `private-demo` |
| --- | --- | --- |
| `code.review` 审查 | `company` | `local` |
| `code.commit_message` 提交信息 | `local` | `local` |
| `code.explain` 解释 | `local` | `local` |
| `code.generate_tests` 测试生成 | `company` | `local` |

## 读取配置

[示例文件](config/example.json)是 UTF-8 编码的 JSON 对象，包含两个必填字段。

- `registry` 保存版本 1 的注册表。企业网关使用自定义协议 `company-review-v2` 和完整路径 `/teams/dev/v2`。本地服务使用 `local-code`，无需凭据引用。两个模型的局部标识都是 `coder`。
- `repositories` 保存应用管理的仓库选择。没有选择时填 `{}`。示例中这个字段的值如下。

```json
{
  "private-demo": { "providerId": "local", "localId": "coder" }
}
```

[解析代码](lib/code_review_cli.dart)在返回结果前检查整份文件。这是 CLI 的策略，核心包也支持像[笔记助手](../notes_assistant/README.zh-CN.md)那样按需检查单条选择。

1. `decodeConfigJson` 检查原始文本中的语法错误和重复键。已解码的 Map 可能已丢失重复键。
2. `ModelRegistry.fromJson` 恢复注册表，`validate()` 检查所有声明和默认绑定。
3. `modelRefFromJson` 和 `resolve()` 逐条检查仓库选择。即使本次指定的仓库有效，其他仓库的选择失效也会使命令终止。

## 试用未知仓库名

在 `examples/code_review_cli` 目录运行下面的命令，无需修改示例文件。这次命令预期会失败。

```sh
dart run bin/main.dart config/example.json code.review unknown-demo
```

CLI 在标准错误中输出 `unknownRepository at repositories`，标准输出为空，退出码为 `1`。拼错仓库名时，程序不会自动改用企业网关。

## 退出码和诊断

| 退出码 | 含义 | 输出 |
| --- | --- | --- |
| `0` | 解析成功 | 标准输出显示用途、连接 ID 和 API 模型 ID |
| `1` | 文件不可读、JSON 损坏、配置或仓库选择无效 | 标准错误显示读取提示或首个问题的错误码与位置 |
| `64` | 缺少参数、参数过多或用途不受支持 | 标准错误显示用法和支持的用途 |

`providers[0].baseUrl` 等路径相对 `registry`。仓库选择按文件中的顺序从 0 开始编号。第一条记录指向不存在的模型时，程序报告 `modelNotFound at repositories[0]`。重复键错误 `duplicateJsonKey` 指向第二次出现的键的起始引号。诊断不输出原始 JSON、服务地址或凭据引用。

## 验证

在 `examples/code_review_cli` 目录运行[测试](test/code_review_cli_test.dart)和检查。测试会核对实际解析字段，并启动独立进程验证命令输出和退出码。

```sh
dart format --output=none --set-exit-if-changed bin lib test
dart analyze
dart test
```
