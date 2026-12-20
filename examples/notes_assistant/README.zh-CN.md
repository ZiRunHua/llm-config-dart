# AI 笔记助手

[English](README.md) · 简体中文 · [项目首页](../../README.zh-CN.md)

草稿跟随应用的默认翻译模型，私人日记始终指定本机模型。应用重启、切换默认账号后，日记仍然留在本机。如果用户删除了本机模型，日记会怎样？

这个纯 Dart 示例使用 [llm_config](../../packages/llm_config/README.md) 和 [llm_config_presets](../../packages/llm_config_presets/README.md)，只离线解析虚构的模型配置。无需 API 密钥、模型服务或 Flutter 环境。

## 运行

使用 Dart 3，从仓库根目录执行以下命令。

```sh
cd examples/notes_assistant
dart pub get
dart run bin/main.dart
```

## 对比两篇笔记的翻译目标

[示例入口](bin/main.dart)先输出四个用途的默认目标，再为 `diary` 指定本机模型，在内存中模拟保存和重启。将默认翻译改为工作账号后，控制台会输出以下两行。

```text
draft / notes.translate → 工作账号 / demo/Chat-V1
diary / notes.translate → 本机 / demo-local:8b
```

| 操作 | 草稿 `draft` | 私人日记 `diary` |
| --- | --- | --- |
| 为日记指定本机模型 | 个人账号 | 本机 |
| 恢复两份配置，修改默认翻译 | 工作账号 | 本机 |
| 删除本机模型 | 工作账号 | `modelNotFound at selected` |
| 用户主动清除日记选择 | 工作账号 | 工作账号 |

这里的报错符合预期。只有用户主动清除日记选择后，日记才会使用新的默认账号。

## 如何保存笔记选择

[初始配置](lib/sample_registry.dart)用同一个 DeepSeek 模板创建个人和工作两个账号，用 Ollama 模板创建本机连接。三个模型的显示名都叫“通用”，局部标识都是 `chat`，通过连接 ID 区分。

| 连接 ID | 默认用途 |
| --- | --- |
| `personal` | 翻译 `notes.translate`、润色 `notes.polish` |
| `work` | 摘要 `notes.summary` |
| `device` | 标签提取 `notes.extract_tags` |

[NotesAssistant](lib/notes_assistant.dart) 为一篇笔记指定的模型适用于该笔记的所有用途。`save()` 返回两份 JSON 文本，一份保存版本 1 的注册表，另一份只保存显式指定了模型的笔记。

```json
{
  "diary": { "providerId": "device", "localId": "chat" }
}
```

`restore()` 对两份原文分别调用 `decodeConfigJson`。改绑默认模型时，应用创建新的注册表，保留原有的笔记选择。

## 删除模型前检查引用

1. 用 `inspectModelImpact(ref)` 查到默认用途 `notes.extract_tags`。
2. 用 `notesUsing(ref)` 在应用保存的记录中查到 `diary`。
3. 用户确认后，`deleteModel(ref)` 删除模型并解除受影响的默认绑定，保留日记引用供用户修复。

重新分配标签提取的默认模型前，未指定模型的笔记请求该用途会得到 `purposeUnbound`。

## 排查失效选择

- 只有记录不存在时才使用默认值。已有记录为 `null` 或结构损坏时，`modelRefFromJson` 会报错。结构完整的引用应原样传给 `resolve()`，由它检查目标是否存在或被禁用。
- 文档内同一对象出现重复键时，恢复会以 `duplicateJsonKey` 失败。路径 `registry` 或 `notes` 表明出错的文档，文本位置指向第二次出现的键。
- 某条引用结构损坏时，其他笔记仍可按需解析。若第二条记录缺少 `localId`，单独读取这篇笔记会得到 `invalidJson at selected.localId`。`save()` 和 `notesUsing(ref)` 检查全部记录时，都会报告 `invalidJson at selections[1].localId`。

## 验证

在 `examples/notes_assistant` 目录运行[测试](test/notes_assistant_test.dart)和检查。

```sh
dart format --output=none --set-exit-if-changed bin lib test
dart analyze
dart test
```

需要在执行前检查整份配置时，可参考[代码审查工具](../code_review_cli/README.zh-CN.md)。
