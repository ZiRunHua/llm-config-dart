import 'dart:convert';

import 'package:llm_config/llm_config.dart';

void main() {
  final personalPreset = ProviderPreset(
    name: 'Personal',
    protocol: 'openai-chat',
    baseUrl: Uri.parse('https://personal.example.com/v1'),
  );
  final personal = personalPreset.create(
    id: 'personal',
    credentialRef: 'vault/personal',
  );
  final work = ProviderConfig(
    id: 'work',
    name: 'Work gateway',
    protocol: 'company-chat',
    baseUrl: Uri.parse('https://gateway.example.com/team/v1'),
    credentialRef: 'vault/work',
  );

  final personalChat = ModelConfig(
    providerId: personal.id,
    localId: 'chat',
    apiModelId: 'demo/Chat-V1',
    displayName: 'General',
  );
  final workChat = ModelConfig(
    providerId: work.id,
    localId: 'chat',
    apiModelId: 'demo/Chat-V1',
    displayName: 'General',
  );

  final registry = ModelRegistry(
    providers: [personal, work],
    models: [personalChat, workChat],
    defaults: {
      'notes.translate': personalChat.ref,
      'notes.summary': workChat.ref,
    },
  );

  assert(registry.validate().isEmpty);
  final target = registry.resolve('notes.translate');
  assert(target.provider.id == 'personal');
  assert(target.provider.baseUrl == personalPreset.baseUrl);
  assert(target.provider.protocol == 'openai-chat');
  assert(target.provider.credentialRef == 'vault/personal');
  assert(target.model.apiModelId == 'demo/Chat-V1');

  final summary = registry.resolve('notes.summary');
  assert(summary.provider.id == 'work');

  // Save the reference with the note and pass it on each resolution.
  final saved = workChat.ref;
  final pinned = registry.resolve('notes.translate', selected: saved);
  assert(pinned == summary);
  assert(
    pinned.provider.baseUrl == Uri.parse('https://gateway.example.com/team/v1'),
  );
  assert(pinned.provider.protocol == 'company-chat');
  assert(pinned.provider.credentialRef == 'vault/work');
  assert(pinned.model.apiModelId == 'demo/Chat-V1');
  assert(registry.resolve('notes.translate').provider.id == 'personal');

  print('Translation → ${target.provider.name} / ${target.model.apiModelId}');
  print('Summary → ${summary.provider.name} / ${summary.model.apiModelId}');
  print('Pinned note → ${pinned.provider.name} / ${pinned.model.apiModelId}');

  final impact = registry.inspectProviderImpact(work.id);
  print('Work gateway → ${impact.models.length} model(s), '
      'default for ${impact.purposes.join(', ')}');
  final modelImpact = registry.inspectModelImpact(workChat.ref);
  assert(modelImpact.purposes.single == 'notes.summary');

  // Store the registry and the note's selection separately.
  final text = jsonEncode(registry.toJson());
  final selectionText = jsonEncode({
    'providerId': saved.providerId,
    'localId': saved.localId,
  });
  final restored = ModelRegistry.fromJson(decodeConfigJson(text));
  assert(restored.validate().isEmpty);
  assert(restored.resolve('notes.translate').model.ref == personalChat.ref);
  final selection = modelRefFromJson(decodeConfigJson(selectionText));
  final again = restored.resolve('notes.translate', selected: selection);
  assert(again.model.ref == workChat.ref);
  assert(again == pinned);
  print('Restored note → ${again.provider.name} / ${again.model.apiModelId}');
}
