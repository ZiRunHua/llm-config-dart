# llm_config

Manage LLM connections, models and feature defaults in Dart and Flutter with your choice of inference SDK.

## Installation

Add the following to your app's `pubspec.yaml`, then run `dart pub get` or `flutter pub get`.

```yaml
dependencies:
  llm_config: ^1.0.0
```

## Usage

This example resolves the default translation model offline. Replace the fictional gateway and model ID with your own when connecting to a service.

```dart
import 'package:llm_config/llm_config.dart';

void main() {
  final provider = ProviderConfig(
    id: 'work',
    name: 'Team gateway',
    protocol: 'openai-chat',
    baseUrl: Uri.parse('https://gateway.example.com/team/v1'),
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
  print(target.model.apiModelId); // demo/Chat-V1
}
```

| Task | API |
| --- | --- |
| Resolve the default model | `registry.resolve('translate')` |
| Use a specific model | `registry.resolve('translate', selected: model.ref)` |
| Check the whole configuration | `registry.validate()` |
| Find defaults that use a model | `registry.inspectModelImpact(model.ref).purposes` |
| Export the configuration | `registry.toJson()` |
| Restore from JSON text | `ModelRegistry.fromJson(decodeConfigJson(text))` |

If the selected model is missing or disabled, `resolve()` throws `ConfigException` without switching to the default.

Keep API keys in secure storage and put only a lookup key in `credentialRef`. See the [full example](example/main.dart) for saving and restoring a registry and a separate selection.

---

[Changelog](CHANGELOG.md) · [License](LICENSE)
