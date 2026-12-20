import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:llm_config/llm_config.dart';
import 'package:llm_config_presets/llm_config_presets.dart';

void main() {
  testWidgets('Locale changes update labels but preserve the saved account', (
    tester,
  ) async {
    final preset = ProviderPresets.bailian;
    const chinese = '阿里云百炼（千问 · 北京）';
    final account = preset.create(id: 'work', name: preset.localizedName('zh'));
    for (final (locale, expected) in [
      (const Locale('en', 'US'), preset.name),
      (const Locale('zh', 'CN'), chinese),
      (
        const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
        preset.name,
      ),
    ]) {
      String? label;
      await tester.pumpWidget(
        Localizations(
          locale: locale,
          delegates: const [DefaultWidgetsLocalizations.delegate],
          child: Builder(
            builder: (context) {
              final tag = Localizations.localeOf(context).toLanguageTag();
              label = preset.localizedName(tag);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(label, expected);
      expect(account.name, chinese);
    }
  });

  test(
    'Restoring a pinned local model never sends it to the cloud default',
    () {
      final cloud = ProviderPresets.deepSeek.create(
        id: 'work',
        credentialRef: 'vault/work',
      );
      final local = ProviderPresets.ollama.create(id: 'local');
      final models = [
        for (final provider in [cloud, local])
          ModelConfig(
            providerId: provider.id,
            localId: 'chat',
            apiModelId: 'demo/Chat-V1',
            displayName: 'General',
          ),
      ];
      final registry = ModelRegistry(
        providers: [cloud, local],
        models: models,
        defaults: {'translate': models.first.ref},
      );
      final restored = ModelRegistry.fromJson(
        decodeConfigJson(jsonEncode(registry.toJson())),
      );
      final selected = modelRefFromJson(
        decodeConfigJson('{"providerId":"local","localId":"chat"}'),
      );
      expect(restored.resolve('translate').provider, cloud);
      final target = restored.resolve('translate', selected: selected);
      expect(target.provider, local);
      expect(target.provider.credentialRef, isNull);
      expect(target.model, models.last);

      final edited = ModelRegistry(
        providers: restored.providers,
        models: [restored.models.first],
        defaults: restored.defaults,
      );
      expect(
        () => edited.resolve('translate', selected: selected),
        throwsA(
          isA<ConfigException>()
              .having(
                (e) => e.issue.code,
                'code',
                ConfigIssueCode.modelNotFound,
              )
              .having((e) => e.issue.path, 'path', 'selected'),
        ),
      );
    },
  );

  test('A decimal schema version fails on both the VM and web', () {
    const json =
        '{"schemaVersion":1.0,"providers":[],"models":[],"defaults":{}}';
    expect(
      () => ModelRegistry.fromJson(decodeConfigJson(json)),
      throwsA(
        isA<ConfigException>()
            .having((e) => e.issue.code, 'code', ConfigIssueCode.invalidJson)
            .having((e) => e.issue.path, 'path', 'schemaVersion'),
      ),
    );
  });
}
