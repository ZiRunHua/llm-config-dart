# llm_config_presets

Create connections for `llm_config` from 15 built-in provider presets in Dart and Flutter.

## Installation

Add the following to your app's `pubspec.yaml`, then run `dart pub get` or `flutter pub get`.

```yaml
dependencies:
  llm_config: ^1.0.0
  llm_config_presets: ^1.0.0
```

## Usage

Choose a preset and create a connection for one account. This example runs offline.

```dart
import 'package:llm_config_presets/llm_config_presets.dart';

void main() {
  final preset = ProviderPresets.deepSeek;
  final provider = preset.create(id: 'work', credentialRef: 'vault/work');
  print(provider.name); // DeepSeek
  print(provider.protocol); // openai-chat
}
```

| Task | API |
| --- | --- |
| List all presets | `ProviderPresets.all` |
| Find a preset by ID | `ProviderPresets.findById('deepseek')` |
| Create a connection | `ProviderPresets.deepSeek.create(id: 'work')` |
| Get a localized name | `preset.localizedName('zh-CN')` |
| List suggested models | `preset.recommendedModelIds` |

Give each account its own connection ID. Store only a lookup key in `credentialRef`. The [full example](example/main.dart) adds models and defaults to the connections.

## Catalog

Service names link to official documentation checked on 2026-12-19.

The Beijing preset for Alibaba Cloud Model Studio uses the shared DashScope endpoint. To use [your workspace endpoint](https://help.aliyun.com/zh/model-studio/compatibility-of-openai-with-dashscope), set `baseUrl` in `create()` to the OpenAI-compatible URL and use credentials for the same region.

[DeepSeek](https://api-docs.deepseek.com/zh-cn/) · [OpenAI](https://developers.openai.com/api/reference/resources/chat/subresources/completions/methods/create) · [Anthropic (Claude)](https://platform.claude.com/docs/en/get-started) · [Google Gemini](https://aistudio.google.com/docs/openai) · [Zhipu GLM](https://docs.bigmodel.cn/cn/guide/start/quick-start) ·
[Alibaba Cloud Model Studio (Qwen, Beijing)](https://help.aliyun.com/zh/model-studio/compatibility-of-openai-with-dashscope) · [Kimi (Moonshot AI)](https://platform.kimi.com/docs/get-api-key) · [MiniMax](https://platform.minimax.cn/docs/api-reference/text-openai-api) · [Volcengine Ark (Doubao, Beijing)](https://docs.volcengine.com/docs/ark/compatible-with-openai-sdk?lang=zh) · [Mistral AI](https://docs.mistral.ai/api/endpoint/chat) ·
[Grok (xAI)](https://docs.grok.com/developers/quickstart) · [OpenRouter](https://openrouter.ai/docs/api_reference/overview) · [SiliconFlow](https://docs.siliconflow.cn/docs/userguide/quickstart) · [Ollama](https://docs.ollama.com/api/introduction) · [LM Studio](https://lmstudio.ai/docs/developer/openai-compat)

---

[Changelog](CHANGELOG.md) · [License](LICENSE)
