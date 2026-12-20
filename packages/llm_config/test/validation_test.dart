import 'package:llm_config/llm_config.dart';
import 'package:test/test.dart';

import 'issue_matchers.dart';

void main() {
  final preset = ProviderPreset(
    name: '自定义服务',
    protocol: 'custom',
    baseUrl: Uri.parse('http://localhost:1234/team/v1'),
  );
  final personal = preset.create(id: 'personal');
  final work = preset.create(id: 'work');
  const personalChat = ModelConfig(
    providerId: 'personal',
    localId: 'chat',
    apiModelId: 'demo/v1',
    displayName: '通用',
  );
  const workChat = ModelConfig(
    providerId: 'work',
    localId: 'chat',
    apiModelId: 'demo/v1',
    displayName: '通用',
  );
  final disabledProvider = preset.create(id: 'work', enabled: false);
  const disabledModel = ModelConfig(
    providerId: 'work',
    localId: 'chat',
    apiModelId: 'demo/v1',
    displayName: '通用',
    enabled: false,
  );
  const summaryPath = "defaults['notes.summary']";

  for (final (code, workProviders, workModels) in [
    (ConfigIssueCode.modelNotFound, [work], <ModelConfig>[]),
    (ConfigIssueCode.providerNotFound, <ProviderConfig>[], [workChat]),
    (ConfigIssueCode.modelDisabled, [work], [disabledModel]),
    (ConfigIssueCode.providerDisabled, [disabledProvider], [workChat]),
    (ConfigIssueCode.duplicateProviderId, [work, disabledProvider], [workChat]),
    (ConfigIssueCode.duplicateModelRef, [work], [workChat, disabledModel]),
  ]) {
    test('08–10 ${code.name} 只影响相关引用，显式失效不回退', () {
      final registry = ModelRegistry(
        providers: [personal, ...workProviders],
        models: [personalChat, ...workModels],
        defaults: {
          'notes.translate': personalChat.ref,
          'notes.summary': workChat.ref,
        },
      );
      final issues = registry.validate();
      expect(issues, contains(issueAt(code, summaryPath)));
      expect(() => registry.resolve('notes.summary'),
          throwsIssue(code, summaryPath));
      expect(() => registry.resolve('notes.translate', selected: workChat.ref),
          throwsIssue(code, 'selected'));
      expect(registry.resolve('notes.translate').model.ref, personalChat.ref);
      expect(
          registry
              .resolve('notes.summary', selected: personalChat.ref)
              .model
              .ref,
          personalChat.ref);
    });
  }

  test('未绑定的禁用项合法，未绑定的孤立模型仍报告缺失连接', () {
    final registry =
        ModelRegistry(providers: [disabledProvider], models: [disabledModel]);
    expect(registry.validate(), isEmpty);
    final orphan = ModelRegistry(providers: [], models: [workChat]);
    expect(orphan.validate(),
        [issueAt(ConfigIssueCode.providerNotFound, 'models[0].providerId')]);
  });

  test('重复标识标出每个冲突的声明位置', () {
    final registry = ModelRegistry(
      providers: [work, work],
      models: [workChat, workChat],
    );
    expect(
        registry.validate(),
        unorderedEquals([
          issueAt(ConfigIssueCode.duplicateProviderId, 'providers[0].id'),
          issueAt(ConfigIssueCode.duplicateProviderId, 'providers[1].id'),
          issueAt(ConfigIssueCode.duplicateModelRef, 'models[0].localId'),
          issueAt(ConfigIssueCode.duplicateModelRef, 'models[1].localId'),
        ]));
  });

  test('11 手填和预设覆盖使用同一地址规则，诊断不输出原始地址或凭据', () {
    const marker = 'sensitive-test-marker';
    for (final input in [
      '/relative/$marker',
      'https:///$marker',
      'ftp://example.com/$marker',
      'https://user:$marker@example.com/v1',
      'https://example.com/v1?key=$marker',
      'https://example.com/v1#$marker',
      'https://example.com/$marker?',
      'https://example.com/$marker#',
    ]) {
      final url = Uri.parse(input);
      for (final invalid in [
        preset.create(id: 'work', baseUrl: url, credentialRef: marker),
        ProviderConfig(
          id: 'work',
          name: '公司网关',
          protocol: 'custom',
          baseUrl: url,
          credentialRef: marker,
        ),
      ]) {
        final registry = ModelRegistry(
          providers: [personal, invalid],
          models: [personalChat, workChat],
          defaults: {
            'notes.translate': personalChat.ref,
            'notes.summary': workChat.ref
          },
        );
        const code = ConfigIssueCode.invalidBaseUrl;
        const path = 'providers[1].baseUrl';
        final issues = registry.validate();
        expect(issues, [issueAt(code, path)]);
        expect(issues.toString(), isNot(contains(marker)));
        expect(
            () => registry.resolve('notes.summary'), throwsIssue(code, path));
        expect(
            () => registry.resolve('notes.translate', selected: workChat.ref),
            throwsA(isA<ConfigException>().having(
                (e) => e.toString(), 'diagnostic', isNot(contains(marker)))));
        expect(registry.resolve('notes.translate').provider.id, 'personal');
      }
    }
  });

  test('11 汇总字段问题，空白覆盖值不会退回预设', () {
    final registry = ModelRegistry(
      providers: [
        work,
        preset.create(id: ' ', name: ' ', protocol: '\n', credentialRef: '\t'),
      ],
      models: const [
        ModelConfig(
            providerId: 'work',
            localId: 'chat',
            apiModelId: ' ',
            displayName: ''),
        ModelConfig(
            providerId: '', localId: ' ', apiModelId: 'v1', displayName: '通用'),
      ],
      defaults: {'notes.summary': workChat.ref, ' ': workChat.ref},
    );
    const code = ConfigIssueCode.blankField;
    expect(
        registry.validate(),
        unorderedEquals([
          for (final path in [
            'providers[1].id',
            'providers[1].name',
            'providers[1].protocol',
            'providers[1].credentialRef',
            'models[0].apiModelId',
            'models[0].displayName',
            'models[1].providerId',
            'models[1].localId',
            "defaults[' ']",
          ])
            issueAt(code, path),
        ]));
    expect(() => registry.resolve('notes.summary'),
        throwsIssue(code, 'models[0].apiModelId'));
    expect(() => registry.resolve(' ', selected: workChat.ref),
        throwsIssue(code, 'purpose'));
  });

  test('空白引用字段定位到绑定或显式选择，不当作未选择', () {
    const badRef = (providerId: 'work', localId: '');
    final registry = ModelRegistry(
      providers: [work],
      models: [workChat],
      defaults: {'notes.translate': workChat.ref, 'notes.summary': badRef},
    );
    const code = ConfigIssueCode.blankField;
    expect(registry.validate(), [issueAt(code, '$summaryPath.localId')]);
    expect(() => registry.resolve('notes.translate', selected: badRef),
        throwsIssue(code, 'selected.localId'));
  });
}
