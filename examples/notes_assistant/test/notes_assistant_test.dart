import 'dart:convert';

import 'package:llm_config/llm_config.dart';
import 'package:notes_assistant/notes_assistant.dart';
import 'package:notes_assistant/sample_registry.dart';
import 'package:test/test.dart';

const translate = 'notes.translate';
const local = (providerId: 'device', localId: 'chat');
const work = (providerId: 'work', localId: 'chat');

Matcher throwsIssue(ConfigIssueCode code, String path) =>
    throwsA(isA<ConfigException>()
        .having((e) => e.issue.code, 'code', code)
        .having((e) => e.issue.path, 'path', path));

NotesAssistant restart(NotesAssistant app) {
  final saved = app.save();
  return NotesAssistant.restore(
    registryJson: saved.registryJson,
    selectionsJson: saved.selectionsJson,
  );
}

void main() {
  late NotesAssistant app;
  setUp(() => app = NotesAssistant(createNotesRegistry()));

  test('四个用途通过完整引用区分同名模型和同一服务的两个账号', () {
    expect(app.registry.validate(), isEmpty);
    for (final (purpose, provider) in [
      (translate, 'personal'),
      ('notes.summary', 'work'),
      ('notes.polish', 'personal'),
      ('notes.extract_tags', 'device'),
    ]) {
      final target = app.resolve('draft', purpose);
      final offline = provider == 'device';
      expect(target.provider.id, provider);
      expect(target.provider.protocol, offline ? 'ollama' : 'openai-chat');
      expect(target.provider.baseUrl.toString(),
          offline ? 'http://localhost:11434/api' : 'https://api.deepseek.com');
      expect(target.provider.credentialRef, offline ? null : 'vault/$provider');
      expect(target.model.ref, (providerId: provider, localId: 'chat'));
      expect(target.model.displayName, '通用');
      expect(
          target.model.apiModelId, offline ? 'demo-local:8b' : 'demo/Chat-V1');
    }
  });

  test('两份 JSON 独立往返，重启和改绑都不覆盖笔记选择', () {
    final original = app.registry;
    app.select('diary', local);
    final saved = app.save();
    expect(jsonDecode(saved.registryJson), original.toJson());
    expect(jsonDecode(saved.selectionsJson), {
      'diary': {'providerId': 'device', 'localId': 'chat'},
    });

    app = restart(app);
    expect(app.resolve('diary', translate).model.ref, local);
    app.setDefault(translate, work);
    app = restart(app);
    expect(original.resolve(translate).provider.id, 'personal');
    expect(
        app.resolve('draft', translate).provider.credentialRef, 'vault/work');
    expect(app.resolve('draft', 'notes.polish').provider.id, 'personal');
    final pinned = app.resolve('diary', translate);
    expect(pinned.model.apiModelId, 'demo-local:8b');
    expect(pinned.provider.baseUrl, Uri.parse('http://localhost:11434/api'));
    expect(pinned.provider.protocol, 'ollama');
    expect(pinned.provider.credentialRef, isNull);
    expect(app.resolve('diary', 'notes.summary').model.ref, local);

    app.clearSelection('diary');
    expect(restart(app).resolve('diary', translate).model.ref, work);
  });

  test('删除前分别检查用途和笔记，删除后保留失效选择直到用户修复', () {
    app.select('diary', local);
    app.select('report', work);
    app.select('draft', local);
    final original = app.registry;
    final impact = original.inspectModelImpact(local);
    expect(impact.purposes, ['notes.extract_tags']);
    expect(app.notesUsing(local), ['diary', 'draft']);
    expect(original.inspectProviderImpact('device').models.single.ref, local);

    app.deleteModel(local);
    app = restart(app);
    expect(original.resolve('notes.extract_tags').model.ref, local);
    expect(app.registry.validate(), isEmpty);
    expect(app.registry.defaults, isNot(contains('notes.extract_tags')));
    expect(app.notesUsing(local), ['diary', 'draft']);
    expect(() => app.resolve('diary', translate),
        throwsIssue(ConfigIssueCode.modelNotFound, 'selected'));
    expect(app.resolve('report', translate).model.ref, work);
    app.select('diary', work);
    expect(app.resolve('diary', translate).model.ref, work);
    app.clearSelection('draft');
    expect(app.resolve('draft', translate).provider.id, 'personal');
  });

  for (final (table, code) in [
    ('providers', ConfigIssueCode.providerDisabled),
    ('models', ConfigIssueCode.modelDisabled),
    ('providers', ConfigIssueCode.providerNotFound),
  ]) {
    test('重启后本机目标 ${code.name}，无关笔记的翻译仍可用', () {
      app.select('diary', local);
      final saved = app.save();
      final json = jsonDecode(saved.registryJson);
      final rows = json[table] as List;
      final key = table == 'providers' ? 'id' : 'providerId';
      if (code == ConfigIssueCode.providerNotFound) {
        rows.removeWhere((row) => row[key] == 'device');
      } else {
        rows.singleWhere((row) => row[key] == 'device')['enabled'] = false;
      }
      app = NotesAssistant.restore(
        registryJson: jsonEncode(json),
        selectionsJson: saved.selectionsJson,
      );
      expect(app.registry.validate(), isNotEmpty);
      expect(
          () => app.resolve('diary', translate), throwsIssue(code, 'selected'));
      expect(app.resolve('draft', translate).provider.id, 'personal');
    });
  }

  test('损坏的记录不能被当作未选择，其他笔记不受影响', () {
    for (final (value, code, path) in [
      (null, ConfigIssueCode.invalidJson, 'selected'),
      ({'localId': 'chat'}, ConfigIssueCode.invalidJson, 'selected.providerId'),
      (
        {'providerId': 'device', 'localId': false},
        ConfigIssueCode.invalidJson,
        'selected.localId'
      ),
      (
        {'providerId': 'device', 'localId': ' '},
        ConfigIssueCode.blankField,
        'selected.localId'
      ),
    ]) {
      app = NotesAssistant.restore(
        registryJson: app.save().registryJson,
        selectionsJson: jsonEncode({'diary': value}),
      );
      expect(() => app.resolve('diary', translate), throwsIssue(code, path));
      expect(app.resolve('draft', translate).provider.id, 'personal');
      app.select('diary', local);
      expect(app.resolve('diary', translate).model.ref, local);
    }
  });

  test('保存选择时仅保留引用字段，结构损坏时先要求修复', () {
    final registryJson = app.save().registryJson;
    app = NotesAssistant.restore(
      registryJson: registryJson,
      selectionsJson: jsonEncode({
        'diary': {
          'providerId': 'device',
          'localId': 'chat',
          'token': 'fictional-marker',
        },
      }),
    );
    expect(app.save().selectionsJson, isNot(contains('fictional-marker')));
    expect(restart(app).resolve('diary', translate).model.ref, local);

    app = NotesAssistant.restore(
      registryJson: registryJson,
      selectionsJson: '{"diary":null}',
    );
    expect(app.save, throwsIssue(ConfigIssueCode.invalidJson, 'selections[0]'));
    app.clearSelection('diary');
    expect(restart(app).resolve('diary', translate).provider.id, 'personal');
  });

  test('批量检查定位到记录和字段，单条解析保持原路径且不影响其他笔记', () {
    final saved = app.save();
    for (final (value, suffix) in <(Object?, String)>[
      (null, ''),
      ({'providerId': 'device'}, '.localId'),
      ({'providerId': 7, 'localId': 'chat'}, '.providerId'),
    ]) {
      app = NotesAssistant.restore(
        registryJson: saved.registryJson,
        selectionsJson: jsonEncode({
          'first': {'providerId': 'device', 'localId': 'chat'},
          'fictional-marker': value,
          'last': {'providerId': 'work', 'localId': 'chat'},
        }),
      );
      final failure =
          throwsIssue(ConfigIssueCode.invalidJson, 'selections[1]$suffix');
      expect(app.save, failure);
      expect(() => app.notesUsing(local), failure);
      expect(() => app.resolve('fictional-marker', translate),
          throwsIssue(ConfigIssueCode.invalidJson, 'selected$suffix'));
      expect(app.resolve('last', translate).model.ref, work);
      app.select('fictional-marker', work);
      expect(restart(app).notesUsing(work), ['fictional-marker', 'last']);
    }
  });

  test('拒绝注册表和笔记选择原文中的重复键，保留文档位置且不回显数据', () {
    final saved = app.save();
    const first = '"fictional-marker":{"providerId":"device","localId":"chat"}';
    const second =
        r'"\u0066ictional-marker":{"providerId":"work","localId":"chat"}';
    for (final text in [
      '{$first,$second}',
      '{$second,$first}',
      '{"fictional-marker":{"providerId":"device","providerId":"work","localId":"chat"}}',
    ]) {
      expect(
        () => NotesAssistant.restore(
          registryJson: saved.registryJson,
          selectionsJson: text,
        ),
        throwsA(isA<ConfigException>()
            .having(
                (e) => e.issue.code, 'code', ConfigIssueCode.duplicateJsonKey)
            .having((e) => e.issue.path, 'path', 'notes')
            .having((e) => e.issue.position?.line, 'line', 1)
            .having((e) => e.toString(), 'diagnostic',
                isNot(contains('fictional-marker')))),
      );
    }
    final duplicate = saved.registryJson
        .replaceFirst('"defaults":', '"defaults":{},"defaults":');
    expect(
        () => NotesAssistant.restore(
            registryJson: duplicate, selectionsJson: saved.selectionsJson),
        throwsIssue(ConfigIssueCode.duplicateJsonKey, 'registry'));
  });

  test('31 恢复时检查注册表版本原文，允许笔记使用同名标识', () {
    app.select('schemaVersion', local);
    final saved = app.save();
    expect(restart(app).resolve('schemaVersion', translate).model.ref, local);
    for (final version in ['1.0', '1e0']) {
      expect(
        () => NotesAssistant.restore(
          registryJson: saved.registryJson
              .replaceFirst('"schemaVersion":1', '"schemaVersion":$version'),
          selectionsJson: saved.selectionsJson,
        ),
        throwsIssue(ConfigIssueCode.invalidJson, 'schemaVersion'),
      );
    }
  });

  test('无法读取的笔记选择不会被当成空列表或回显内容', () {
    for (final text in ['{"fictional-marker":', '[]', 'null']) {
      expect(
        () => NotesAssistant.restore(
          registryJson: app.save().registryJson,
          selectionsJson: text,
        ),
        throwsA(isA<ConfigException>()
            .having((e) => e.issue.path, 'path', 'notes')
            .having((e) => e.toString(), '诊断',
                isNot(contains('fictional-marker')))),
      );
    }
  });
}
