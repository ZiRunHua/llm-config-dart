import 'package:llm_config/llm_config.dart';
import 'package:test/test.dart';

import 'issue_matchers.dart';

void main() {
  final personal = ProviderPreset(
    name: '个人服务',
    protocol: 'openai-chat',
    baseUrl: Uri.parse('https://personal.example.com/v1'),
  ).create(id: 'personal', credentialRef: 'vault/personal');
  final work = ProviderConfig(
    id: 'work',
    name: '公司网关',
    protocol: 'company-chat',
    baseUrl: Uri.parse('https://gateway.example.com/team/v1'),
    credentialRef: 'vault/work',
  );
  const personalChat = ModelConfig(
    providerId: 'personal',
    localId: 'chat',
    apiModelId: 'demo/Chat-V1',
    displayName: '通用',
  );
  const workChat = ModelConfig(
    providerId: 'work',
    localId: 'chat',
    apiModelId: 'demo/Chat-V1',
    displayName: '通用',
  );
  const translate = 'notes.translate';
  const summary = 'notes.summary';
  final defaults = {translate: personalChat.ref, summary: workChat.ref};
  final registry = ModelRegistry(
    providers: [personal, work],
    models: [personalChat, workChat],
    defaults: defaults,
  );

  test('01 预设创建的个人连接提供翻译默认值', () {
    expect(registry.validate(), isEmpty);
    final target = registry.resolve(translate);
    expect(target.provider.id, 'personal');
    expect(
        target.provider.baseUrl, Uri.parse('https://personal.example.com/v1'));
    expect(target.provider.protocol, 'openai-chat');
    expect(target.provider.credentialRef, 'vault/personal');
    expect(target.model.apiModelId, 'demo/Chat-V1');
  });

  test('02 显式选择区分同名模型，保留网关路径并且不改写默认值', () {
    for (final target in [
      registry.resolve(summary),
      registry
          .resolve(translate, selected: (providerId: 'work', localId: 'chat')),
    ]) {
      expect(target.provider.id, 'work');
      expect(target.provider.baseUrl,
          Uri.parse('https://gateway.example.com/team/v1'));
      expect(target.provider.protocol, 'company-chat');
      expect(target.provider.credentialRef, 'vault/work');
      expect(target.model.ref, workChat.ref);
      expect(target.model.apiModelId, 'demo/Chat-V1');
    }
    expect(registry.resolve(translate).model.ref, personalChat.ref);
  });

  test('05 稳定引用跟随新版本，编辑不会修改旧快照或其他连接', () {
    final providers = [personal, work];
    final models = [personalChat, workChat];
    final bindings = {...defaults};
    final old =
        ModelRegistry(providers: providers, models: models, defaults: bindings);
    final saved = old.resolve(summary);

    models[1] = const ModelConfig(
      providerId: 'work',
      localId: 'chat',
      apiModelId: 'demo/Chat-V2',
      displayName: '新版',
      group: '团队',
    );
    final updated =
        ModelRegistry(providers: providers, models: models, defaults: bindings);
    providers.clear();
    models.clear();
    bindings.clear();

    final target = updated.resolve(summary).model;
    expect(target.ref, saved.model.ref);
    expect(target.apiModelId, 'demo/Chat-V2');
    expect(target.displayName, '新版');
    expect(target.group, '团队');
    expect(updated.resolve(translate).model.apiModelId, 'demo/Chat-V1');
    expect(old.resolve(summary).model.apiModelId, 'demo/Chat-V1');
    expect(saved.model.apiModelId, 'demo/Chat-V1');
    expect(() => old.providers.clear(), throwsUnsupportedError);
    expect(() => old.models.clear(), throwsUnsupportedError);
    expect(() => old.defaults.clear(), throwsUnsupportedError);
  });

  test('06 更换默认绑定后，清除显式选择才使用新默认值', () {
    final saved = registry.resolve(summary).model.ref;
    final updated = ModelRegistry(
      providers: registry.providers,
      models: registry.models,
      defaults: {...defaults, summary: personalChat.ref},
    );
    expect(updated.resolve(summary, selected: saved).provider.id, 'work');
    expect(updated.resolve(summary, selected: null).provider.id, 'personal');
  });

  test('07 未绑定的用途可显式选择，不产生新绑定', () {
    const purpose = 'notes.rewrite';
    expect(
        () => registry.resolve(purpose),
        throwsIssue(
            ConfigIssueCode.purposeUnbound, "defaults['notes.rewrite']"));
    expect(registry.resolve(purpose, selected: workChat.ref).model.ref,
        workChat.ref);
    expect(registry.defaults, isNot(contains(purpose)));
  });

  test('14 共享配置整体升级，也可以单独改绑一个用途', () {
    const upgraded = ModelConfig(
      providerId: 'work',
      localId: 'chat',
      apiModelId: 'demo/Chat-V2',
      displayName: '通用',
    );
    const separate = ModelConfig(
      providerId: 'work',
      localId: 'translation',
      apiModelId: 'demo/Translate-v3:latest',
      displayName: '翻译',
    );
    final shared = ModelRegistry(
      providers: [work],
      models: [upgraded],
      defaults: {translate: workChat.ref, summary: workChat.ref},
    );
    expect(shared.resolve(translate).model.apiModelId, 'demo/Chat-V2');
    expect(shared.resolve(summary).model.apiModelId, 'demo/Chat-V2');

    final split = ModelRegistry(
      providers: [work],
      models: [upgraded, separate],
      defaults: {...shared.defaults, translate: separate.ref},
    );
    expect(
        split.resolve(translate).model.apiModelId, 'demo/Translate-v3:latest');
    expect(split.resolve(summary).model.apiModelId, 'demo/Chat-V2');
    expect(split.resolve(translate, selected: workChat.ref).model.apiModelId,
        'demo/Chat-V2');
  });

  test('15 新接收方使用新连接 ID 后，旧引用保持失效', () {
    final replacement = ProviderConfig(
      id: 'new-work',
      name: '新网关',
      protocol: work.protocol,
      baseUrl: Uri.parse('https://new.example.com/v1'),
    );
    const newModel = ModelConfig(
      providerId: 'new-work',
      localId: 'chat',
      apiModelId: 'demo/Chat-V1',
      displayName: '通用',
    );
    final updated = ModelRegistry(
      providers: [replacement],
      models: [newModel],
      defaults: {summary: newModel.ref},
    );
    expect(updated.resolve(summary).provider.credentialRef, isNull);
    expect(() => updated.resolve(summary, selected: workChat.ref),
        throwsIssue(ConfigIssueCode.providerNotFound, 'selected'));
  });
}
