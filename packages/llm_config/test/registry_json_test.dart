import 'dart:convert';

import 'package:llm_config/llm_config.dart';
import 'package:test/test.dart';

import 'issue_matchers.dart';

void main() {
  const provider = {
    'id': 'work',
    'name': '公司网关',
    'protocol': 'company-chat',
    'baseUrl': 'https://gateway.example.com/team/v1',
    'credentialRef': 'vault/work',
    'enabled': true,
  };
  const ref = {'providerId': 'work', 'localId': 'chat'};
  const model = {
    ...ref,
    'apiModelId': 'demo/Chat-V1:latest',
    'displayName': '通用',
    'group': '团队',
    'enabled': true,
  };
  const config = {
    'schemaVersion': 1,
    'providers': [provider],
    'models': [model],
    'defaults': {'notes.summary': ref},
  };

  test('单独恢复显式选择，与版本 1 的默认绑定共用引用格式', () {
    final registry = ModelRegistry.fromJson(config);
    final defaults = registry.toJson()['defaults'] as Map;
    final text = jsonEncode(defaults['notes.summary']);
    final saved = modelRefFromJson(jsonDecode(text));
    expect(saved, (providerId: 'work', localId: 'chat'));
    expect(
        registry.resolve('notes.translate', selected: saved).model.ref, saved);
    expect(registry.toJson(), config);
  });

  test('损坏的显式选择定位到字段，不回显输入或转换为未选择', () {
    for (final (value, path) in <(Object?, String)>[
      (null, 'selected'),
      (['fictional-marker'], 'selected'),
      ({0: 'fictional-marker'}, 'selected'),
      ({'localId': 'fictional-marker'}, 'selected.providerId'),
      ({...ref, 'providerId': 1}, 'selected.providerId'),
      ({...ref, 'localId': null}, 'selected.localId'),
    ]) {
      expect(
        () => modelRefFromJson(value),
        throwsA(isA<ConfigException>()
            .having((e) => e.issue, 'issue',
                issueAt(ConfigIssueCode.invalidJson, path))
            .having((e) => e.toString(), '诊断',
                isNot(contains('fictional-marker')))),
      );
    }
  });

  test('完整引用保留原始标识，解析时才检查空白和缺失目标', () {
    final registry = ModelRegistry.fromJson(config);
    for (final (id, code, path) in [
      (' ', ConfigIssueCode.blankField, 'selected.localId'),
      ('Chat', ConfigIssueCode.modelNotFound, 'selected'),
    ]) {
      final saved = modelRefFromJson({...ref, 'localId': id});
      expect(saved.localId, id);
      expect(() => registry.resolve('notes.summary', selected: saved),
          throwsIssue(code, path));
    }
  });

  test('18 版本 1 的 JSON 文本保留字段、解析结果和完整引用', () {
    final registry = ModelRegistry.fromJson(config);
    final restored =
        ModelRegistry.fromJson(jsonDecode(jsonEncode(registry.toJson())));
    expect(restored.toJson(), config);
    expect(restored.validate(), isEmpty);
    final summary = restored.resolve('notes.summary');
    expect(summary.provider.protocol, 'company-chat');
    expect(summary.provider.baseUrl,
        Uri.parse('https://gateway.example.com/team/v1'));
    expect(summary.provider.credentialRef, 'vault/work');
    expect(summary.model.group, '团队');
    expect(summary.model.apiModelId, 'demo/Chat-V1:latest');
    final saved = registry.models.single.ref;
    expect(
        restored.resolve('notes.translate', selected: saved).model.ref, saved);
    expect(restored.inspectModelImpact(saved).purposes, ['notes.summary']);
  });

  test('18 空快照和未填写的可选字段可恢复，导入导出互不共享可变集合', () {
    final empty = ModelRegistry(providers: [], models: []);
    expect(ModelRegistry.fromJson(empty.toJson()).toJson(), {
      'schemaVersion': 1,
      'providers': [],
      'models': [],
      'defaults': {},
    });

    final source = {...provider, 'credentialRef': null};
    final registry = ModelRegistry.fromJson({
      ...config,
      'providers': [source],
      'models': [
        {...model, 'group': null}
      ],
    });
    source['id'] = 'other';
    final exported = registry.toJson();
    expect((exported['providers'] as List).single,
        isNot(contains('credentialRef')));
    expect((exported['models'] as List).single, isNot(contains('group')));
    final restored = ModelRegistry.fromJson(exported);
    (exported['defaults'] as Map).clear();
    expect(registry.resolve('notes.summary').provider.id, 'work');
    expect(restored.resolve('notes.summary').provider.credentialRef, isNull);
    expect(restored.models.single.group, isNull);
  });

  test('19 失效引用、重复项和禁用状态往返后可定位，仍能解析其他绑定', () {
    const disabled = {'providerId': 'work', 'localId': 'disabled'};
    const duplicate = {'providerId': 'work', 'localId': 'duplicate'};
    final data = {
      ...config,
      'providers': [
        provider,
        {...provider, 'id': 'off', 'enabled': false},
      ],
      'models': [
        model,
        {...model, ...disabled, 'enabled': false},
        {...model, ...duplicate},
        {...model, ...duplicate, 'apiModelId': 'demo/Chat-V2'},
        {...model, 'providerId': 'off'},
      ],
      'defaults': {
        'valid': ref,
        'gone': {...ref, 'localId': 'missing'},
        'removed': {...ref, 'providerId': 'removed'},
        'off': {...ref, 'providerId': 'off'},
        'disabled': disabled,
        'duplicate': duplicate,
      },
    };
    final original = ModelRegistry.fromJson(data);
    final restored = ModelRegistry.fromJson(jsonDecode(jsonEncode(original)));
    expect(restored.toJson(), data);
    final issues = restored.validate();
    for (final (purpose, code) in [
      ('gone', ConfigIssueCode.modelNotFound),
      ('removed', ConfigIssueCode.providerNotFound),
      ('off', ConfigIssueCode.providerDisabled),
      ('disabled', ConfigIssueCode.modelDisabled),
      ('duplicate', ConfigIssueCode.duplicateModelRef),
    ]) {
      final path = "defaults['$purpose']";
      expect(issues, contains(issueAt(code, path)));
      expect(() => restored.resolve(purpose), throwsIssue(code, path));
    }
    expect(restored.resolve('valid').provider.id, 'work');
    expect(restored.inspectProviderImpact('removed').purposes, ['removed']);
    expect(() => restored.resolve('valid', selected: restored.defaults['gone']),
        throwsIssue(ConfigIssueCode.modelNotFound, 'selected'));
  });

  test('20 优先识别版本，区分缺失、错误类型和不支持的版本', () {
    expect(() => ModelRegistry.fromJson({}),
        throwsIssue(ConfigIssueCode.missingSchemaVersion, 'schemaVersion'));
    for (final value in [null, '1', 1.5, true]) {
      expect(() => ModelRegistry.fromJson({'schemaVersion': value}),
          throwsIssue(ConfigIssueCode.invalidJson, 'schemaVersion'));
    }
    for (final value in [0, 2]) {
      expect(
          () => ModelRegistry.fromJson({'schemaVersion': value}),
          throwsIssue(
              ConfigIssueCode.unsupportedSchemaVersion, 'schemaVersion'));
    }
  });

  test('31 完整注册表按原文区分整数版本和小数、指数写法', () {
    ModelRegistry read(String version) => ModelRegistry.fromJson(
          decodeConfigJson('{"models":[],"schemaVersion": $version,'
              '"providers":[],"defaults":{}}'),
        );

    expect(read('1').validate(), isEmpty);
    for (final token in ['1.0', '1.00', '1e0', '1E+0', '10e-1', '1.5', '2.0']) {
      expect(() => read(token),
          throwsIssue(ConfigIssueCode.invalidJson, 'schemaVersion'),
          reason: token);
    }
    for (final token in ['0', '2', '-1']) {
      expect(
          () => read(token),
          throwsIssue(
              ConfigIssueCode.unsupportedSchemaVersion, 'schemaVersion'));
    }
  });

  test('31 嵌套对象独立校验，转义键、数组和同名业务字段互不干扰', () {
    const text = r'''{
      "schemaVersion": 1.0,
      "label": "\"schemaVersion\":1.0",
      "entries": [0, {"schema\u0056ersion" : 10e-1,"providers":[],
        "models":[],"defaults":{}}, [{"schemaVersion":1,"providers":[],
        "models":[],"defaults":{},"meta":{"schemaVersion":1.0}}]]
    }''';
    final data = decodeConfigJson(text) as Map;
    expect(data, jsonDecode(text));
    final entries = data['entries'] as List;
    expect(() => ModelRegistry.fromJson(entries[1]),
        throwsIssue(ConfigIssueCode.invalidJson, 'schemaVersion'));
    expect(ModelRegistry.fromJson(entries[2][0]).validate(), isEmpty);
    entries[1]['schemaVersion'] = 1;
    expect(ModelRegistry.fromJson(entries[1]).validate(), isEmpty);
  });

  test('31 重复键优先于版本校验，文档原文和版本值不会出现在错误中', () {
    for (final text in [
      r'{"schemaVersion":1.0,"schema\u0056ersion":1}',
      '{"x":[0,{"schemaVersion":1.0}],"x":[]}',
      '{"x":{"schemaVersion":1.0},"x":null}',
      '{"x":{"inner":{"schemaVersion":1.0}},"x":[{}]}',
    ]) {
      expect(() => decodeConfigJson(text, path: 'input'),
          throwsIssue(ConfigIssueCode.duplicateJsonKey, 'input'));
    }
    final decoded = decodeConfigJson('{"schemaVersion":1.0,"extra":"marker"}');
    expect(
        () => ModelRegistry.fromJson(decoded),
        throwsA(isA<ConfigException>()
            .having((e) => e.issue, 'issue',
                issueAt(ConfigIssueCode.invalidJson, 'schemaVersion'))
            .having((e) => e.toString(), 'diagnostic',
                'ConfigException: invalidJson at schemaVersion')));
  });

  test('31 外部解码的 Map 只能按现有类型判断，不能恢复数字原文', () {
    final number = jsonDecode('1.0');
    final data = {...config, 'schemaVersion': number};
    if (number is int) {
      expect(ModelRegistry.fromJson(data).validate(), isEmpty);
    } else {
      expect(() => ModelRegistry.fromJson(data),
          throwsIssue(ConfigIssueCode.invalidJson, 'schemaVersion'));
    }
  });

  test('20 损坏的容器、字段或绑定报告位置，不跳过坏记录', () {
    void invalid(Object? input, String path) {
      expect(() => ModelRegistry.fromJson(input),
          throwsIssue(ConfigIssueCode.invalidJson, path));
    }

    invalid(null, r'$');
    invalid([], r'$');
    invalid({'schemaVersion': 1}, 'providers');
    final missingState = {...provider}..remove('enabled');
    final badCredential = {...provider, 'credentialRef': 0};
    final badState = {...model, 'enabled': 'true'};
    final badGroup = {...model, 'group': false};
    for (final (field, value, path) in <(String, Object?, String)>[
      ('models', {}, 'models'),
      ('defaults', [], 'defaults'),
      ('defaults', {1: ref}, 'defaults'),
      ('providers', [provider, null], 'providers[1]'),
      ('providers', [missingState], 'providers[0].enabled'),
      ('providers', [badCredential], 'providers[0].credentialRef'),
      ('models', [model, badState], 'models[1].enabled'),
      ('models', [badGroup], 'models[0].group'),
      ('defaults', {'a': null}, "defaults['a']"),
      (
        'defaults',
        {
          'a': {'providerId': 'work'}
        },
        "defaults['a'].localId"
      ),
      (
        'defaults',
        {
          'a': {...ref, 'providerId': 7}
        },
        "defaults['a'].providerId"
      ),
    ]) {
      invalid({...config, field: value}, path);
    }
  });

  test('21 导出只包含约定字段，不转存输入里的额外密钥', () {
    const value = 'sensitive-test-marker';
    final registry = ModelRegistry.fromJson({
      ...config,
      'apiKey': value,
      'providers': [
        {...provider, 'apiKey': value}
      ],
      'models': [
        {...model, 'token': value}
      ],
      'defaults': {
        'notes.summary': {...ref, 'secret': value}
      },
    });
    expect(registry.toJson(), config);
    expect(jsonEncode(registry), isNot(contains(value)));
  });

  test('21 用途键误填地址时按位置报告，不把地址带入诊断', () {
    const key = 'https://example.com/v1?key=sensitive-test-marker';
    final data = {
      ...config,
      'defaults': {
        'valid': ref,
        key: {'providerId': 'work'}
      },
    };
    expect(() => ModelRegistry.fromJson(data),
        throwsIssue(ConfigIssueCode.invalidJson, 'defaults[1].localId'));

    final restored = ModelRegistry.fromJson({
      ...config,
      'defaults': {
        'valid': ref,
        key: {...ref, 'localId': 'missing'}
      },
    });
    expect(restored.defaults.keys, ['valid', key]);
    expect(restored.validate(),
        [issueAt(ConfigIssueCode.modelNotFound, 'defaults[1]')]);
    expect(() => restored.resolve(key),
        throwsIssue(ConfigIssueCode.modelNotFound, 'defaults'));
  });

  test('21 导入导出拒绝无效地址，异常不会回显原始值', () {
    const marker = 'sensitive-test-marker';
    const path = 'providers[0].baseUrl';
    final failure = throwsA(isA<ConfigException>()
        .having((e) => e.issue, 'issue',
            issueAt(ConfigIssueCode.invalidBaseUrl, path))
        .having((e) => e.toString(), 'message', isNot(contains(marker))));
    for (final url in [
      'https://user:$marker@example.com',
      'https://example.com/v1?key=$marker',
      'https://example.com/v1#$marker',
      '/$marker',
      'https://[broken/$marker',
    ]) {
      final data = {
        ...config,
        'providers': [
          {...provider, 'baseUrl': url}
        ],
      };
      expect(() => ModelRegistry.fromJson(data), failure);
      final uri = Uri.tryParse(url);
      if (uri == null) continue;
      final registry = ModelRegistry(
        providers: [
          ProviderConfig(
              id: 'work', name: '网关', protocol: 'custom', baseUrl: uri)
        ],
        models: [],
      );
      expect(registry.toJson, failure);
    }
  });
}
