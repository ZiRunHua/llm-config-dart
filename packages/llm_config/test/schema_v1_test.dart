import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:llm_config/llm_config.dart';
import 'package:test/test.dart';

import 'issue_matchers.dart';

// 两个平台共用 v0.4.0 导出的原文件。浏览器只访问 dart test 的本机服务器。
Future<String> _fixture(String name) async {
  final path = 'fixtures/schema_v1/$name.json';
  if (const bool.fromEnvironment('dart.library.io')) {
    return File('test/$path').readAsString();
  }
  return utf8.decode(await http.readBytes(Uri.base.resolve(path)));
}

void main() {
  for (final name in [
    'basic',
    'multiple_providers',
    'disabled_models',
    'broken_references'
  ]) {
    test('30 版本 1 历史样本 $name 恢复、导出、再次恢复', () async {
      final text = await _fixture(name);
      final original = jsonDecode(text);
      final loaded = ModelRegistry.fromJson(decodeConfigJson(text));
      final restored =
          ModelRegistry.fromJson(decodeConfigJson(jsonEncode(loaded)));
      for (final registry in [loaded, restored]) {
        expect(registry.toJson(), original);
        final target = registry.resolve('translate');
        expect(target.provider.id, 'work');
        expect(target.provider.protocol, 'company-v2');
        expect(target.provider.baseUrl.toString(),
            'https://gateway.example.com/team/v2/');
        expect(target.provider.credentialRef, 'vault/demo');
        expect(target.model.apiModelId, 'demo/Chat-V1:beta');
        expect(target.model.group, '团队');
        final issues = registry.validate();
        if (name == 'basic' || name == 'multiple_providers') {
          expect(issues, isEmpty);
        }
        if (name == 'multiple_providers') {
          final local = registry.resolve('summary');
          expect(local.provider.id, 'device');
          expect(
              local.provider.baseUrl.toString(), 'http://localhost:9000/api');
          expect(local.provider.credentialRef, isNull);
          expect(local.model.apiModelId, target.model.apiModelId);
          expect(
              registry
                  .resolve('translate', selected: local.model.ref)
                  .provider
                  .id,
              'device');
        }
        if (name == 'disabled_models') {
          expect(registry.providers.last.enabled, isFalse);
          expect(registry.models[1].enabled, isFalse);
          expect(issues, [
            issueAt(ConfigIssueCode.modelDisabled, "defaults['off']"),
            issueAt(ConfigIssueCode.providerDisabled, "defaults['archived']"),
          ]);
          expect(
              () => registry.resolve('translate',
                  selected: registry.defaults['off']),
              throwsIssue(ConfigIssueCode.modelDisabled, 'selected'));
        }
        if (name == 'broken_references') {
          expect(issues, [
            issueAt(ConfigIssueCode.providerNotFound, 'models[1].providerId'),
            issueAt(ConfigIssueCode.providerNotFound, "defaults['orphan']"),
            issueAt(ConfigIssueCode.modelNotFound, "defaults['missing']"),
          ]);
          expect(
              () => registry.resolve('orphan'),
              throwsIssue(
                  ConfigIssueCode.providerNotFound, "defaults['orphan']"));
          expect(
              () => registry.resolve('translate',
                  selected: registry.defaults['missing']),
              throwsIssue(ConfigIssueCode.modelNotFound, 'selected'));
        }
      }
    });
  }

  test('30 未来版本拒绝读取，不猜测旧格式', () async {
    final data = jsonDecode(await _fixture('basic'))..['schemaVersion'] = 2;
    expect(() => ModelRegistry.fromJson(decodeConfigJson(jsonEncode(data))),
        throwsIssue(ConfigIssueCode.unsupportedSchemaVersion, 'schemaVersion'));
  });
}
