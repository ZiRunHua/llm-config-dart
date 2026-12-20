import 'dart:convert';

import 'package:llm_config/llm_config.dart';
import 'package:llm_config_presets/llm_config_presets.dart';

void main() {
  // Extend a copy so that the built-in options remain unchanged.
  final options = [
    ...ProviderPresets.all,
    ProviderPreset(
      id: 'my-gateway',
      name: 'Team gateway',
      protocol: 'company-chat',
      baseUrl: Uri.parse('https://gateway.example.com/team/v1'),
    ),
  ];
  for (final option in options) {
    print('${option.id}  ${option.localizedName('en')} / '
        '${option.localizedName('zh-CN')}');
  }

  // Save a localized label explicitly. Future language changes leave it intact.
  final kimi = ProviderPresets.moonshot;
  final personal = kimi.create(
    id: 'personal',
    name: kimi.localizedName('zh-CN'),
    credentialRef: 'vault/kimi',
  );
  final local = ProviderPresets.findById('ollama');
  if (local == null) return;
  final server = local.create(id: 'local');

  // These IDs are fictional. No credentials or requests are needed.
  final chat = ModelConfig(
    providerId: personal.id,
    localId: 'chat',
    apiModelId: 'demo/Chat-V1',
    displayName: 'General',
  );
  final offline = ModelConfig(
    providerId: server.id,
    localId: 'chat',
    apiModelId: 'demo-local:latest',
    displayName: 'General',
  );
  final registry = ModelRegistry(
    providers: [personal, server],
    models: [chat, offline],
    defaults: {'notes.translate': chat.ref, 'notes.summary': offline.ref},
  );
  final text = jsonEncode(registry.toJson());
  final restored = ModelRegistry.fromJson(decodeConfigJson(text));
  assert(restored.validate().isEmpty);
  assert(kimi.localizedName('en') == 'Kimi (Moonshot AI)');
  assert(restored.resolve('notes.translate').provider.name == 'Kimi（月之暗面）');
  assert(restored.resolve('notes.summary').provider.name == 'Ollama');
  for (final purpose in restored.defaults.keys) {
    final target = restored.resolve(purpose);
    print('$purpose → ${target.provider.name} / ${target.model.apiModelId}');
  }
}
