import 'package:llm_config/llm_config.dart';
import 'package:test/test.dart';

void main() {
  final preset = ProviderPreset(
    name: '网关',
    protocol: 'company-chat',
    baseUrl: Uri.parse('https://gateway.example.com/team/v1'),
  );
  const chat = ModelConfig(
    providerId: 'work',
    localId: 'chat',
    apiModelId: 'demo/Chat-V1',
    displayName: '通用',
  );
  const personal = ModelConfig(
    providerId: 'personal',
    localId: 'chat',
    apiModelId: 'demo/Chat-V1',
    displayName: '通用',
  );
  const reasoning = ModelConfig(
    providerId: 'work',
    localId: 'reasoning',
    apiModelId: 'demo/Reasoning-V1',
    displayName: '推理',
  );

  test('16 连接和模型分别按连接 ID 和完整引用查询，保留顺序', () {
    final registry = ModelRegistry(
      providers: [preset.create(id: 'work'), preset.create(id: 'personal')],
      models: [reasoning, personal, chat],
      defaults: {
        'notes.translate': chat.ref,
        'notes.rewrite': personal.ref,
        'code.review': reasoning.ref,
        'notes.summary': chat.ref,
      },
    );
    registry.resolve('notes.rewrite', selected: chat.ref);
    final work = registry.inspectProviderImpact('work');
    expect(work.models, [reasoning, chat]);
    expect(work.purposes, ['notes.translate', 'code.review', 'notes.summary']);
    final model = registry.inspectModelImpact(chat.ref);
    expect(model.models, [chat]);
    expect(model.purposes, ['notes.translate', 'notes.summary']);
    expect(
        registry.inspectModelImpact(personal.ref).purposes, ['notes.rewrite']);
    expect(() => work.models.clear(), throwsUnsupportedError);
    expect(() => model.purposes.clear(), throwsUnsupportedError);
    expect(registry.resolve('notes.rewrite').model.ref, personal.ref);
  });

  test('17 禁用项、重复声明和未绑定的模型都在查询范围内', () {
    const disabled = ModelConfig(
      providerId: 'work',
      localId: 'chat',
      apiModelId: 'demo/Chat-V2',
      displayName: '新版',
      enabled: false,
    );
    final registry = ModelRegistry(
      providers: [preset.create(id: 'work', enabled: false)],
      models: [chat, disabled, reasoning],
      defaults: {'notes.summary': chat.ref},
    );
    expect(registry.inspectProviderImpact('work').models,
        [chat, disabled, reasoning]);
    final impact = registry.inspectModelImpact(chat.ref);
    expect(impact.models, [chat, disabled]);
    expect(impact.purposes, ['notes.summary']);
    expect(registry.inspectModelImpact(reasoning.ref).purposes, isEmpty);
  });

  test('17 独立检查已有声明和失效绑定，完全无匹配时返回空列表', () {
    final registry = ModelRegistry(
      providers: [],
      models: [reasoning],
      defaults: {'notes.summary': chat.ref},
    );
    final work = registry.inspectProviderImpact('work');
    expect(work.models, [reasoning]);
    expect(work.purposes, ['notes.summary']);
    final missing = registry.inspectModelImpact(chat.ref);
    expect(missing.models, isEmpty);
    expect(missing.purposes, ['notes.summary']);
    expect(registry.inspectProviderImpact('personal').models, isEmpty);
    expect(registry.inspectModelImpact(personal.ref).purposes, isEmpty);
  });
}
