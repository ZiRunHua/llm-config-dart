import 'dart:convert';

import 'package:llm_config/llm_config.dart';
import 'package:llm_config_presets/llm_config_presets.dart';
import 'package:test/test.dart';

void main() {
  test('04 本地服务无凭据，同一连接下的两个模型可分别绑定用途', () {
    final server = ProviderPresets.ollama.create(id: 'local');
    final chat = ModelConfig(
      providerId: server.id,
      localId: 'chat',
      apiModelId: 'demo/chat:latest',
      displayName: '通用',
    );
    final code = ModelConfig(
      providerId: server.id,
      localId: 'code',
      apiModelId: 'demo/code:small',
      displayName: '代码',
    );
    final registry = ModelRegistry(
      providers: [server],
      models: [chat, code],
      defaults: {'notes.summary': chat.ref, 'code.review': code.ref},
    );
    expect(registry.validate(), isEmpty);
    for (final (purpose, model) in [
      ('notes.summary', chat),
      ('code.review', code)
    ]) {
      final target = registry.resolve(purpose);
      expect(target.provider.baseUrl, Uri.parse('http://localhost:11434/api'));
      expect(target.provider.protocol, 'ollama');
      expect(target.provider.credentialRef, isNull);
      expect(target.model.apiModelId, model.apiModelId);
    }
  });

  test('13 厂商预设创建个人连接，翻译使用宿主指定的模型', () {
    final personal = ProviderPresets.deepSeek.create(
      id: 'personal',
      name: '个人服务',
      credentialRef: 'vault/deepseek',
    );
    final chat = ModelConfig(
      providerId: personal.id,
      localId: 'chat',
      apiModelId: 'demo/Chat-V1',
      displayName: '通用',
    );
    final registry = ModelRegistry(
      providers: [personal],
      models: [chat],
      defaults: {'notes.translate': chat.ref},
    );
    final target = registry.resolve('notes.translate');
    expect(target.provider.id, 'personal');
    expect(target.provider.baseUrl, Uri.parse('https://api.deepseek.com'));
    expect(target.provider.protocol, 'openai-chat');
    expect(target.provider.credentialRef, 'vault/deepseek');
    expect(target.model.apiModelId, 'demo/Chat-V1');
  });

  test('24 同一模板创建独立连接，覆盖值不改变其他连接或恢复后的接收方', () {
    final preset = ProviderPresets.deepSeek;
    final personal =
        preset.create(id: 'personal', credentialRef: 'vault/personal');
    final url = Uri.parse('https://gateway.example.com/team/v1');
    final work = preset.create(
      id: 'work',
      name: '公司网关',
      baseUrl: url,
      protocol: 'company-chat',
      credentialRef: 'vault/work',
    );
    final registry = ModelRegistry(providers: [personal, work], models: []);
    final restored = ModelRegistry.fromJson(jsonDecode(jsonEncode(registry)));
    expect(restored.models, isEmpty);
    expect(restored.defaults, isEmpty);
    expect(restored.providers.first.id, 'personal');
    expect(restored.providers.first.baseUrl,
        Uri.parse('https://api.deepseek.com'));
    expect(restored.providers.first.credentialRef, 'vault/personal');
    expect(restored.providers.last.id, 'work');
    expect(restored.providers.last.baseUrl, url);
    expect(restored.providers.last.protocol, 'company-chat');
    expect(restored.providers.last.credentialRef, 'vault/work');
    expect(preset.baseUrl, personal.baseUrl);
    expect(preset.protocol, 'openai-chat');
    expect(preset.create(id: 'another').credentialRef, isNull);

    final invalid =
        preset.create(id: 'invalid', baseUrl: Uri.parse('/relative'));
    final issue =
        ModelRegistry(providers: [invalid], models: []).validate().single;
    expect(issue.code, ConfigIssueCode.invalidBaseUrl);
    expect(issue.path, 'providers[0].baseUrl');
  });

  test('24 Ollama 中英文同名，宿主可单独指定连接名', () {
    final preset = ProviderPresets.ollama;
    expect(preset.localizedName('zh-CN'), 'Ollama');
    expect(preset.localizedName('en'), 'Ollama');
    expect(preset.create(id: 'custom', name: '本机').name, '本机');
    expect(preset.create(id: 'local').name, 'Ollama');
  });

  test('33 仅显式指定时保存本地化名称，切换语言不改写已有连接', () {
    final preset = ProviderPresets.volcengine;
    final label = preset.localizedName('zh-Hans');
    final providers = [
      preset.create(id: 'default'),
      preset.create(id: 'work', name: label, credentialRef: 'vault/work'),
      preset.create(id: 'custom', name: '个人账号'),
    ];
    final registry = ModelRegistry(providers: providers, models: []);
    final text = jsonEncode(registry.toJson());
    expect(preset.localizedName('en-US'), 'Volcengine Ark (Doubao, Beijing)');
    expect(jsonEncode(registry.toJson()), text);
    final restored = ModelRegistry.fromJson(decodeConfigJson(text));
    expect(restored.providers, providers);
    expect(restored.providers.map((p) => p.name),
        ['Volcengine Ark (Doubao, Beijing)', '火山方舟（豆包 · 北京）', '个人账号']);
    final work = restored.providers[1];
    expect(work.baseUrl, preset.baseUrl);
    expect(work.protocol, preset.protocol);
    expect(work.credentialRef, 'vault/work');
    expect(work.id, 'work');
  });

  test('25 全部预设经版本 1 JSON 往返后独立解析，模板数据不落入配置', () {
    final providers = [
      for (final (i, preset) in ProviderPresets.all.indexed)
        preset.create(id: 'service-$i', credentialRef: 'vault/test-$i'),
    ];
    final models = [
      for (final provider in providers)
        ModelConfig(
          providerId: provider.id,
          localId: 'chat',
          apiModelId: 'demo/Chat-V1',
          displayName: '通用',
        ),
    ];
    final registry = ModelRegistry(
      providers: providers,
      models: models,
      defaults: {
        for (final model in models) 'test.${model.providerId}': model.ref
      },
    );
    expect(registry.validate(), isEmpty);
    final json = registry.toJson();
    expect(json['schemaVersion'], 1);
    expect(json['providers'], [
      for (final p in providers)
        {
          'id': p.id,
          'name': p.name,
          'protocol': p.protocol,
          'baseUrl': p.baseUrl.toString(),
          'credentialRef': p.credentialRef,
          'enabled': true,
        },
    ]);
    final restored = ModelRegistry.fromJson(jsonDecode(jsonEncode(json)));
    expect(restored.validate(), isEmpty);
    for (final provider in providers) {
      final target = restored.resolve('test.${provider.id}');
      expect(target.provider.id, provider.id);
      expect(target.provider.baseUrl, provider.baseUrl);
      expect(target.provider.protocol, provider.protocol);
      expect(target.provider.credentialRef, provider.credentialRef);
      expect(target.model.apiModelId, 'demo/Chat-V1');
    }
  });
}
