# LLM Config for Dart 1.0.0 使用指南

[English](guide.md) · 简体中文 · [项目首页](../README.zh-CN.md)

## 安装

在应用的 `pubspec.yaml` 中添加 `llm_config`。需要[内置厂商预设](#内置服务列表)时，再添加 `llm_config_presets`。

```yaml
dependencies:
  llm_config: ^1.0.0
  llm_config_presets: ^1.0.0  # 可选
```

需要 Dart 3。Dart 项目运行 `dart pub get`，Flutter 项目运行 `flutter pub get`。

```dart
import 'package:llm_config/llm_config.dart';
import 'package:llm_config_presets/llm_config_presets.dart'; // 使用内置预设时导入
```

## 创建服务连接

预设 ID 标识服务模板，连接 ID 标识具体账号。同一厂商的多个账号各用一个连接 ID。以下两种方式任选其一。

**使用厂商预设**

```dart
final provider = ProviderPresets.deepSeek.create(
  id: 'work',
  credentialRef: 'vault/work',
);
```

**手填网关或本地服务**

```dart
final provider = ProviderConfig(
  id: 'team',
  name: '团队网关',
  protocol: 'openai-chat',
  baseUrl: Uri.parse('https://gateway.example.com/team/v1'),
  credentialRef: 'vault/team',
);
```

- `baseUrl` 须为带主机名的 HTTP(S) 绝对地址，不含用户信息、查询参数或片段。拼接请求地址时保留网关路径。
- `credentialRef` 只保存查找凭据的标识，无需凭据时省略。密钥由应用单独保管，使用前核对接收方和协议。
- 多个账号共用网关设置时，可自建 `ProviderPreset`。调用 `create()` 时可按连接覆盖 `name`、`baseUrl` 和 `protocol`。

## 设置默认模型

用途名由应用定义。下面把 `translate` 绑定到 `model.ref`。接入时将 `demo/Chat-V1` 换成真实的 API 模型 ID，保留大小写、路径和版本号。

```dart
final model = ModelConfig(
  providerId: provider.id,
  localId: 'chat',
  apiModelId: 'demo/Chat-V1',
  displayName: '通用',
);
final registry = ModelRegistry(
  providers: [provider],
  models: [model],
  defaults: {'translate': model.ref},
);
```

`model.ref` 是由 `providerId` 和 `localId` 组成的 `ModelRef`。连接 ID 在注册表内唯一，`localId` 只需在所属连接内唯一。不同账号可以使用相同的 API 模型 ID 和显示名。

## 解析与校验

| 操作 | 方法 |
| --- | --- |
| 使用翻译的默认模型 | `registry.resolve('translate')` |
| 指定本次使用的模型，不修改默认绑定 | `registry.resolve('translate', selected: model.ref)` |
| 检查整份配置，返回所有问题 | `registry.validate()` |

`resolve()` 只检查本次选中的模型及其连接。应用从返回的 `ResolvedModelConfig` 中读取 `provider.baseUrl`、`provider.protocol`、`provider.credentialRef` 和 `model.apiModelId`，用自己的 SDK 发起请求。

**显式选择失效时不会回退到默认模型。** 指定的模型或连接被删除、禁用时，`resolve()` 抛出 `ConfigException`。只有用户未指定模型或主动清除选择时，才省略 `selected`。

## 编辑前检查引用影响

| 操作 | 方法 |
| --- | --- |
| 检查一条连接下的模型及默认用途 | `registry.inspectProviderImpact(provider.id)` |
| 检查一个模型及其默认用途 | `registry.inspectModelImpact(model.ref)` |

查询结果的 `models` 和 `purposes` 分别列出匹配的模型和默认用途。删除前还要检查应用单独保存的显式选择。编辑后用新数据创建 `ModelRegistry`，旧注册表保持不变。

- 升级共享模型时，保留 `providerId` 和 `localId`，更新 `apiModelId`。所有引用该模型的用途和显式选择都会使用新版本。
- 只升级一个用途时，为新模型分配新的 `localId`，单独修改该用途的默认绑定。
- 更换接收方时，分配新的连接 ID 并重新指定凭据。不要把已删除的连接 ID 或同一连接下已删除的 `localId` 分配给其他对象。

## JSON 保存与恢复

导入 `dart:convert` 后，用 `jsonEncode` 生成文本。文件或数据库读写由应用负责。

```dart
final text = jsonEncode(registry.toJson());
final restored = ModelRegistry.fromJson(decodeConfigJson(text));
final issues = restored.validate();
```

- 配置格式版本独立于包版本。顶层包含 `schemaVersion`、`providers`、`models` 和 `defaults`。版本号必须写成整数 `1`，`1.0`、`1e0` 和 `"1"` 均无效。
- 直接将 `decodeConfigJson(text)` 的结果传给 `fromJson()`。先转成普通 Map 可能丢失重复键或原始数字写法。
- 手写 JSON 时，连接和模型都需要布尔字段 `enabled`。恢复后保留禁用状态和失效引用。禁用本身合法，引用禁用项时才会报错。

### 单独保存显式选择

显式选择不随注册表导出。将引用的两个字段随业务记录保存，例如 `{"providerId":"work","localId":"chat"}`。若 `selections` 按笔记 ID 存放这些引用，先判断记录是否存在。

```dart
final selected = selections.containsKey(noteId)
    ? modelRefFromJson(selections[noteId])
    : null;
final target = restored.resolve('translate', selected: selected);
```

已有记录的值为 `null`、缺少字段或类型错误时，`modelRefFromJson` 会报错。提示用户修复或清除选择，避免把损坏的记录当作未选择。

## 常见错误

从 `ConfigException.issue` 或 `validate()` 返回的每个 `ConfigIssue` 读取 `code` 和 `path`。例如 `providers[0].baseUrl` 指向第一条连接的地址，`selected` 指向本次显式选择。

| 错误码 | 处理方法 |
| --- | --- |
| `blankField`、`invalidBaseUrl` | 按字段路径补全内容或修正服务地址 |
| `duplicateProviderId`、`duplicateModelRef` | 检查重复的连接 ID 或同一连接内重复的 `localId` |
| `purposeUnbound` | 给用途设置默认模型，或在本次调用时指定模型 |
| `providerNotFound`、`modelNotFound` | 恢复缺失的配置或重新选择 |
| `providerDisabled`、`modelDisabled` | 启用对应的连接或模型，或重新选择 |
| `invalidJson`、`duplicateJsonKey` | 检查 JSON 语法、字段类型及同一对象内的重复键 |
| `missingSchemaVersion`、`unsupportedSchemaVersion` | 核对配置来源和版本。当前支持整数 `1` |

`issue.position` 可用时提供行列。重复键定位到第二次出现的起始引号。批量读取引用时，可用 `modelRefFromJson(value, path: 'selections[1]')` 标识第二条记录，避免在诊断中暴露业务数据。

## 内置服务列表

| 操作 | 方法 |
| --- | --- |
| 获取全部预设 | `ProviderPresets.all` |
| 按 ID 查找 | `ProviderPresets.findById('deepseek')`，区分大小写，找不到时返回 `null` |
| 获取简体中文名称 | `preset.localizedName('zh-CN')`，无译名时使用原名 |
| 查看默认地址和推荐模型 | `preset.baseUrl`、`preset.recommendedModelIds` |

内置预设的 `create()` 默认使用英文名。要保存中文名，传入 `name: preset.localizedName('zh-CN')`。切换语言或更新预设不会改写已有连接。预设只创建连接，推荐模型仅供参考。

下表的静态入口均属于 `ProviderPresets`。服务名链接到厂商官方文档，核实日期为 2026-12-19。

| 服务 | 静态入口 | 预设 ID | 协议 |
| --- | --- | --- | --- |
| [DeepSeek](https://api-docs.deepseek.com/zh-cn/) | `deepSeek` | `deepseek` | `openai-chat` |
| [OpenAI](https://developers.openai.com/api/reference/resources/chat/subresources/completions/methods/create) | `openAI` | `openai` | `openai-chat` |
| [Anthropic（Claude）](https://platform.claude.com/docs/en/get-started) | `anthropic` | `anthropic` | `anthropic-messages` |
| [Google Gemini](https://aistudio.google.com/docs/openai) | `gemini` | `gemini` | `openai-chat` |
| [智谱 GLM](https://docs.bigmodel.cn/cn/guide/start/quick-start) | `zhipu` | `zhipu` | `openai-chat` |
| [阿里云百炼（千问 · 北京）](https://help.aliyun.com/zh/model-studio/compatibility-of-openai-with-dashscope) | `bailian` | `bailian` | `openai-chat` |
| [Kimi（月之暗面）](https://platform.kimi.com/docs/get-api-key) | `moonshot` | `moonshot` | `openai-chat` |
| [MiniMax](https://platform.minimax.cn/docs/api-reference/text-openai-api) | `miniMax` | `minimax` | `openai-chat` |
| [火山方舟（豆包 · 北京）](https://docs.volcengine.com/docs/ark/compatible-with-openai-sdk?lang=zh) | `volcengine` | `volcengine` | `openai-chat` |
| [Mistral AI](https://docs.mistral.ai/api/endpoint/chat) | `mistral` | `mistral` | `openai-chat` |
| [Grok (xAI)](https://docs.grok.com/developers/quickstart) | `xAI` | `xai` | `openai-responses` |
| [OpenRouter](https://openrouter.ai/docs/api_reference/overview) | `openRouter` | `openrouter` | `openai-chat` |
| [硅基流动](https://docs.siliconflow.cn/docs/userguide/quickstart) | `siliconFlow` | `siliconflow` | `openai-chat` |
| [Ollama](https://docs.ollama.com/api/introduction) | `ollama` | `ollama` | `ollama` |
| [LM Studio](https://lmstudio.ai/docs/developer/openai-compat) | `lmStudio` | `lmstudio` | `openai-chat` |

`openai-chat` 对应 Chat Completions，`openai-responses` 对应 Responses，`anthropic-messages` 对应 Claude Messages，`ollama` 对应 Ollama 原生接口。按账号所在地域选择地址和凭据。本地服务的 `localhost` 指运行应用的设备。

百炼北京预设使用通用的 DashScope 地址。如需使用[业务空间专属域名](https://help.aliyun.com/zh/model-studio/compatibility-of-openai-with-dashscope)，请在 `create()` 中将 `baseUrl` 设为该空间的 OpenAI 兼容地址，保留末尾的 `/compatible-mode/v1`，并指定同地域的凭据引用。

---

[项目首页](../README.zh-CN.md) · [核心包](../packages/llm_config/README.md) · [预设包](../packages/llm_config_presets/README.md) · [安全说明](../SECURITY.md)
