import 'dart:convert';

import 'package:llm_config/llm_config.dart';
import 'package:test/test.dart';

void expectEqualValues<T extends Object>(T a, T b) {
  expect(a, isNot(same(b)));
  expect(a, equals(b));
  expect(b, equals(a));
  expect(a.hashCode, b.hashCode);
  expect({a, b}, hasLength(1));
  expect({a: 'saved'}[b], 'saved');
}

void main() {
  ProviderConfig provider({
    String id = 'work',
    String name = '网关',
    String protocol = 'custom',
    String baseUrl = 'https://gateway.example.com/v1',
    String? credentialRef,
    bool enabled = true,
  }) =>
      ProviderConfig(
        id: id,
        name: name,
        protocol: protocol,
        baseUrl: Uri.parse(baseUrl),
        credentialRef: credentialRef,
        enabled: enabled,
      );

  ModelConfig model({
    String providerId = 'work',
    String localId = 'chat',
    String apiModelId = 'demo/v1',
    String displayName = '通用',
    String? group,
    bool enabled = true,
  }) =>
      ModelConfig(
        providerId: providerId,
        localId: localId,
        apiModelId: apiModelId,
        displayName: displayName,
        group: group,
        enabled: enabled,
      );

  test('32 连接的每个字段都参与值比较', () {
    final original = provider();
    expectEqualValues(original, provider());
    expect(provider(id: 'personal'), isNot(original));
    expect(provider(name: '个人'), isNot(original));
    expect(provider(protocol: 'other'), isNot(original));
    expect(
        provider(baseUrl: 'https://gateway.example.com/v2'), isNot(original));
    expect(provider(credentialRef: 'vault/work'), isNot(original));
    expect(provider(enabled: false), isNot(original));
  });

  test('32 模型的每个字段都参与值比较，升级 API ID 可保留引用', () {
    final original = model();
    expectEqualValues(original, model());
    expect(model(providerId: 'personal'), isNot(original));
    expect(model(localId: 'other'), isNot(original));
    final upgraded = model(apiModelId: 'demo/v2');
    expect(upgraded.ref, original.ref);
    expect(upgraded, isNot(original));
    expect(model(displayName: '新版'), isNot(original));
    expect(model(group: '团队'), isNot(original));
    expect(model(enabled: false), isNot(original));
  });

  test('32 重复解析和 JSON 恢复后按连接和模型比较结果', () {
    final work = provider(credentialRef: 'vault/work');
    final chat = model(group: '团队');
    ModelRegistry registry(ProviderConfig connection, ModelConfig entry) =>
        ModelRegistry(
          providers: [connection],
          models: [entry],
          defaults: {'summary': entry.ref},
        );

    final original = registry(work, chat);
    final target = original.resolve('summary');
    expectEqualValues(
        target, original.resolve('translate', selected: chat.ref));
    final restored =
        ModelRegistry.fromJson(decodeConfigJson(jsonEncode(original)));
    final again = restored.resolve('summary');
    expectEqualValues(target.provider, again.provider);
    expectEqualValues(target.model, again.model);
    expectEqualValues(target, again);
    expect(registry(provider(), chat).resolve('summary'), isNot(target));
    expect(registry(work, model()).resolve('summary'), isNot(target));
  });

  test('32 诊断按错误码、字段路径和完整的可选位置比较', () {
    const code = ConfigIssueCode.duplicateJsonKey;
    const pos = (offset: 8, line: 2, column: 3);
    final issue = ConfigIssue(code, 'registry', position: pos);
    expectEqualValues(issue, ConfigIssue(code, 'registry', position: pos));
    expectEqualValues(
        ConfigIssue(code, 'registry'), ConfigIssue(code, 'registry'));
    expect(ConfigIssue(ConfigIssueCode.invalidJson, 'registry', position: pos),
        isNot(issue));
    expect(ConfigIssue(code, 'notes', position: pos), isNot(issue));
    for (final position in [
      null,
      (offset: 9, line: 2, column: 3),
      (offset: 8, line: 3, column: 3),
      (offset: 8, line: 2, column: 4),
    ]) {
      expect(ConfigIssue(code, 'registry', position: position), isNot(issue));
    }
  });
}
