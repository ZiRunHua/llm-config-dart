# LLM Config for Dart 1.0.0 usage guide

English · [简体中文](guide.zh-CN.md) · [Project home](../README.md)

Which service will translate a note? Your app defines a connection, adds a model to it and binds the `translate` purpose to that model. A note can also save its own selection. The library resolves the target offline. Your app retrieves the credential and sends the request through its chosen SDK.

[Installation](#installation) · [First example](#set-a-default-model) · [Presets](#create-a-connection-from-a-preset) · [Selection](#resolve-a-selection) · [Edits](#check-the-impact-of-an-edit) · [JSON](#save-and-restore-json) · [Errors](#handle-configuration-errors) · [Service catalog](#built-in-services)

## Installation

Both packages require Dart 3. Use `llm_config` on its own for a custom gateway or local server. Add `llm_config_presets` for the [15 built-in services](#built-in-services).

To try the code from a checkout, run the [code review CLI](../examples/code_review_cli/README.md#run) with the core package or the [notes assistant](../examples/notes_assistant/README.md#run) with both packages. Both examples use local path dependencies and fictional data.

Once version `1.0.0` is available on pub.dev, you can install each package by adding it to your app's `pubspec.yaml`.

```yaml
dependencies:
  llm_config: ^1.0.0
  llm_config_presets: ^1.0.0  # Optional
```

Run `dart pub get` in a Dart app or `flutter pub get` in a Flutter app.

## Set a default model

Save this program as `bin/main.dart` in a Dart app with `llm_config` and run `dart run bin/main.dart`. It prints `demo/Chat-V1` without contacting the gateway.

```dart
import 'package:llm_config/llm_config.dart';

void main() {
  final provider = ProviderConfig(
    id: 'team',
    name: 'Team gateway',
    protocol: 'openai-chat',
    baseUrl: Uri.parse('https://gateway.example.com/team/v1'),
    credentialRef: 'vault/team',
  );

  final model = ModelConfig(
    providerId: provider.id,
    localId: 'chat',
    apiModelId: 'demo/Chat-V1',
    displayName: 'General',
  );

  final registry = ModelRegistry(
    providers: [provider],
    models: [model],
    defaults: {'translate': model.ref},
  );

  final target = registry.resolve('translate');
  print(target.model.apiModelId);
}
```

- Give each **connection** a unique, stable `ProviderConfig.id`. Use an absolute HTTP(S) URL with a host. Omit user information, query parameters and fragments. Preserve the gateway path when adding the API endpoint.
- Identify a **model** by `model.ref`, a `ModelRef` record with the fields `providerId` and `localId`. The local ID only needs to be unique within its connection. Two accounts can use the same display name and API model ID. When replacing the fictional ID, preserve the exact case, path and version the service expects.
- Choose a **purpose** name such as `translate` for each feature. Multiple purposes can share a model reference. Changing the model's display name or optional `group` leaves that reference intact.

Keep secrets in your app's secure storage. Put only a lookup key in `credentialRef` and omit it for services that need no credential. Before using a credential, check that the destination and protocol are trusted. See [handling configuration in a host](../SECURITY.md#handling-configuration-in-a-host).

## Create a connection from a preset

To use DeepSeek in the same program, add this import at the top of the file.

```dart
import 'package:llm_config_presets/llm_config_presets.dart';
```

Replace just the `provider` declaration inside `main()`. The rest of the example uses `provider.id` and works unchanged.

```dart
final provider = ProviderPresets.deepSeek.create(
  id: 'work',
  credentialRef: 'vault/work',
);
```

The preset ID identifies the template. The connection ID identifies an account. Call `create()` with a different connection ID for each account. You can override `name`, `baseUrl` and `protocol` per connection, or define your own [`ProviderPreset`](../packages/llm_config/example/main.dart) for a shared gateway.

A preset creates only the connection. Your app adds the models and sets purpose defaults. Check that your account has access to a recommended model before using it.

## Resolve a selection

| What the app needs | Call |
| --- | --- |
| The default translation model | `registry.resolve('translate')` |
| A specific model for one operation | `registry.resolve('translate', selected: model.ref)` |
| All configuration issues | `registry.validate()` |

`resolve()` checks only the chosen model and its dependencies. It returns a `ResolvedModelConfig`. Read `target.provider.baseUrl`, `target.provider.protocol`, `target.provider.credentialRef` and `target.model.apiModelId` to prepare the request. A valid explicit selection works even if the purpose has no default.

**An invalid explicit selection never falls back to the default.** If a private note uses a local model and someone removes or disables the model or its connection, `resolve()` throws `ConfigException`. Let the user repair or clear the selection before sending the note anywhere else. Passing `selected: null` asks for the default.

Use `validate()` to review the entire registry. The [notes assistant](../examples/notes_assistant/README.md) resolves one note at a time. The [code review CLI](../examples/code_review_cli/README.md) checks the entire file before it returns a target.

## Check the impact of an edit

| Before editing | Call |
| --- | --- |
| A connection and all its models | `registry.inspectProviderImpact(provider.id)` |
| One model on one connection | `registry.inspectModelImpact(model.ref)` |

The returned `ConfigImpact` lists matching `models` in declaration order and affected default `purposes` in binding order. Both lists are read-only. Check saved selections in your own records separately.

- To upgrade a shared model for everyone, keep its `providerId` and `localId` and change its `apiModelId`. Existing references will resolve to the new version in the updated registry.
- To upgrade translation alone, add a model with a new `localId` and change only the `translate` binding.
- When the recipient changes, assign a new connection ID and choose credentials for that recipient. Never reuse a deleted connection ID or a deleted model's local ID within the same connection.

Build a new `ModelRegistry` after editing. The old snapshot and targets you already resolved stay unchanged.

## Save and restore JSON

Add `import 'dart:convert';` at the top of the program. Insert the following lines at the end of `main()`. The app handles file or database access.

```dart
final text = jsonEncode(registry.toJson());
final restored = ModelRegistry.fromJson(decodeConfigJson(text));
final issues = restored.validate();
print(issues.length); // 0
```

- The schema version is independent of the package version. The top-level object contains `schemaVersion`, `providers`, `models` and `defaults`. Write the version as the integer `1`. The spellings `1.0`, `1e0` and `"1"` are invalid.
- Pass the original text to `decodeConfigJson` to catch duplicate keys. Pass its result directly to `ModelRegistry.fromJson` to preserve the version check. A map from another decoder can lose duplicate keys and the original number spelling.
- Every connection and model in the file needs a boolean `enabled`. The registry preserves disabled entries, duplicate declarations and dangling references for validation. A disabled entry is valid on its own. A binding to it reports an availability issue.
- A saved connection retains its name, URL, protocol and optional credential reference. Restoring it does not require the preset package. See the [version 1 sample files](../packages/llm_config/test/fixtures/schema_v1/).

### Store explicit selections separately

A registry export includes purpose defaults. Store a note's explicit selection with the note itself. This example saves both fields of `model.ref` and reads them back after restoring the registry. Add it after the JSON example inside `main()`.

```dart
const noteId = 'draft';
final selections = <String, Object?>{
  noteId: {
    'providerId': model.ref.providerId,
    'localId': model.ref.localId,
  },
};

final selected = selections.containsKey(noteId)
    ? modelRefFromJson(selections[noteId])
    : null;
final noteTarget = restored.resolve('translate', selected: selected);
print(noteTarget.provider.id); // team, or work with the DeepSeek preset
```

Check `containsKey` before reading the value. An absent record means the note follows the default. An existing record with a null value, a missing field or a wrong field type causes `modelRefFromJson` to throw. A structurally valid reference to a missing model fails later in `resolve()`.

## Handle configuration errors

Read `ConfigException.issue` when an operation throws. For a full check, inspect each `ConfigIssue` returned by `validate()`. Use `code` to decide what to do and `path` to identify the field. For example, `providers[0].baseUrl` identifies the first connection's address and `selected` identifies an explicit choice.

| Code | What to do |
| --- | --- |
| `blankField`, `invalidBaseUrl` | Fill in the indicated field or correct the service URL. |
| `duplicateProviderId`, `duplicateModelRef` | Make connection IDs unique and check local IDs within each connection. |
| `purposeUnbound` | Set a default for this purpose or pass a valid selection. |
| `providerNotFound`, `modelNotFound` | Restore the referenced configuration or ask the user to choose again. |
| `providerDisabled`, `modelDisabled` | Enable the target or choose another one. |
| `invalidJson`, `duplicateJsonKey` | Check the syntax, field types and repeated keys in each JSON object. |
| `missingSchemaVersion`, `unsupportedSchemaVersion` | Check the file's origin and schema. This release supports version 1. |

When available, `issue.position` includes a zero-based offset and one-based line and column. A duplicate key points to the opening quote of its second occurrence. For batch imports, use a fixed label and index such as `modelRefFromJson(value, path: 'selections[1]')` to keep private record names out of diagnostics.

## Built-in services

| Task | API |
| --- | --- |
| List presets in display order | `ProviderPresets.all` |
| Look up a case-sensitive ID | `ProviderPresets.findById('deepseek')` |
| Get a Simplified Chinese label | `preset.localizedName('zh-CN')` |
| Inspect the endpoint and suggestions | `preset.baseUrl` and `preset.recommendedModelIds` |

`findById('deepseek')` returns `ProviderPresets.deepSeek`. Unknown IDs return `null`. Store the stable preset ID if your app needs to remember which template the user picked.

Built-in presets use English names by default. Pass `name: preset.localizedName('zh-CN')` to `create()` to save a localized name. The original name is used for untranslated presets, unsupported languages and custom templates. Switching languages or updating the catalog leaves saved connections unchanged.

Each member below belongs to `ProviderPresets`. The service names link to official documentation checked on 2026-12-19.

| Service | Static member | Preset ID | Protocol |
| --- | --- | --- | --- |
| [DeepSeek](https://api-docs.deepseek.com/zh-cn/) | `deepSeek` | `deepseek` | `openai-chat` |
| [OpenAI](https://developers.openai.com/api/reference/resources/chat/subresources/completions/methods/create) | `openAI` | `openai` | `openai-chat` |
| [Anthropic (Claude)](https://platform.claude.com/docs/en/get-started) | `anthropic` | `anthropic` | `anthropic-messages` |
| [Google Gemini](https://aistudio.google.com/docs/openai) | `gemini` | `gemini` | `openai-chat` |
| [Zhipu GLM](https://docs.bigmodel.cn/cn/guide/start/quick-start) | `zhipu` | `zhipu` | `openai-chat` |
| [Alibaba Cloud Model Studio (Qwen, Beijing)](https://help.aliyun.com/zh/model-studio/compatibility-of-openai-with-dashscope) | `bailian` | `bailian` | `openai-chat` |
| [Kimi (Moonshot AI)](https://platform.kimi.com/docs/get-api-key) | `moonshot` | `moonshot` | `openai-chat` |
| [MiniMax](https://platform.minimax.cn/docs/api-reference/text-openai-api) | `miniMax` | `minimax` | `openai-chat` |
| [Volcengine Ark (Doubao, Beijing)](https://docs.volcengine.com/docs/ark/compatible-with-openai-sdk?lang=zh) | `volcengine` | `volcengine` | `openai-chat` |
| [Mistral AI](https://docs.mistral.ai/api/endpoint/chat) | `mistral` | `mistral` | `openai-chat` |
| [Grok (xAI)](https://docs.grok.com/developers/quickstart) | `xAI` | `xai` | `openai-responses` |
| [OpenRouter](https://openrouter.ai/docs/api_reference/overview) | `openRouter` | `openrouter` | `openai-chat` |
| [SiliconFlow](https://docs.siliconflow.cn/docs/userguide/quickstart) | `siliconFlow` | `siliconflow` | `openai-chat` |
| [Ollama](https://docs.ollama.com/api/introduction) | `ollama` | `ollama` | `ollama` |
| [LM Studio](https://lmstudio.ai/docs/developer/openai-compat) | `lmStudio` | `lmstudio` | `openai-chat` |

`openai-chat` uses Chat Completions, `openai-responses` uses Responses, `anthropic-messages` uses Claude Messages and `ollama` uses the native Ollama API. Choose an endpoint and credentials for the same region. For local services, `localhost` refers to the device running the app.

The Beijing preset for Alibaba Cloud Model Studio uses the shared DashScope endpoint. To use a [workspace endpoint](https://help.aliyun.com/zh/model-studio/compatibility-of-openai-with-dashscope), pass the OpenAI-compatible URL as `baseUrl` to `create()`. Keep the `/compatible-mode/v1` suffix.

---

[Project home](../README.md) · [Core package](../packages/llm_config/README.md) · [Presets package](../packages/llm_config_presets/README.md) · [Security](../SECURITY.md)
