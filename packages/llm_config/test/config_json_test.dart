import 'dart:convert';

import 'package:llm_config/llm_config.dart';
import 'package:test/test.dart';

import 'issue_matchers.dart';

void main() {
  const duplicate = ConfigIssueCode.duplicateJsonKey;

  test('27 同一对象内任意层级的重复键都被拒绝，包括相同值和空键', () {
    for (final text in [
      '{"schemaVersion":1,"schemaVersion":1}',
      '{"":0,"":null}',
      '{"providers":[{"baseUrl":"a","baseUrl":"b"}]}',
      '{"defaults":{"notes.translate":{},"notes.translate":{}}}',
      '{"providerId":"local","child":{"providerId":"ok"},"providerId":"work"}',
      '[{"x":0},[{"x":1,"x":2}]]',
    ]) {
      expect(() => decodeConfigJson(text), throwsIssue(duplicate, r'$'));
    }
  });

  test('27 文本错误定位到第二次出现的键，兼容三种换行且不回显键和值', () {
    for (final newline in ['\n', '\r\n', '\r']) {
      final prefix =
          ['{', '  "fictional-marker": "vault/private",', '  '].join(newline);
      final text = '$prefix"fictional-marker": "https://secret.example.com"}';
      final position = (offset: prefix.length, line: 3, column: 3);
      expect(
        () => decodeConfigJson(text, path: 'input'),
        throwsA(isA<ConfigException>()
            .having((e) => e.issue, 'issue', issueAt(duplicate, 'input'))
            .having((e) => e.issue.position, 'position', position)
            .having((e) => e.toString(), 'diagnostic',
                'ConfigException: duplicateJsonKey at input (offset ${prefix.length}, line 3, column 3)')),
      );
    }
  });

  test('27 语法损坏始终保留路径，仅在 SDK 提供偏移时报告位置', () {
    for (final text in [
      '',
      '{"fictional-marker":',
      '{"a":1,"a":',
      '["unterminated'
    ]) {
      try {
        jsonDecode(text);
        fail('Expected invalid JSON');
      } on FormatException catch (error) {
        final offset = error.offset;
        final expected = offset == null
            ? null
            : (offset: offset, line: 1, column: offset + 1);
        expect(
          () => decodeConfigJson(text, path: 'input'),
          throwsA(isA<ConfigException>()
              .having((e) => e.issue, 'issue',
                  issueAt(ConfigIssueCode.invalidJson, 'input'))
              .having((e) => e.issue.position, 'position', expected)
              .having((e) => e.toString(), 'diagnostic',
                  isNot(contains('fictional-marker')))),
        );
      }
    }
  });

  test('28 等价转义、代理对和转义引号按解码后的键比较', () {
    for (final text in [
      r'{"a":1,"\u0061":2}',
      r'{"\u4e2d":0,"中":1}',
      r'{"🍎":0,"\uD83C\uDF4E":1}',
      r'{"a\"b":0,"a\u0022b":1}',
      r'{"a/b":0,"a\/b":1}',
      r'{"a\\":0,"a\u005c":1}',
    ]) {
      expect(() => decodeConfigJson(text), throwsIssue(duplicate, r'$'));
    }
  });

  test('28 允许不同对象同名、大小写差异和字符串内容里的伪字段', () {
    for (final text in [
      '{"id":1,"ID":2,"child":{"id":3},"others":[{"id":4},{"id":5}]}',
      r'{"id":"} { \"id\": 2","nested":{"id":"a\\b"}}',
      '{"first" \r\n\t: [], "second" : [true,null,0.5]}',
      r'{"{}":"{}", "\\":"[]", "\"":"a\":2", "":"empty"}',
      '"top-level string"',
      'null',
      '42',
    ]) {
      expect(decodeConfigJson(text), jsonDecode(text));
    }
  });

  test('29 自定义记录位置只影响结构错误路径，旧调用仍使用 selected', () {
    const invalid = {'providerId': 'fictional-marker'};
    expect(() => modelRefFromJson(invalid, path: 'selections[3]'),
        throwsIssue(ConfigIssueCode.invalidJson, 'selections[3].localId'));
    expect(() => modelRefFromJson(invalid),
        throwsIssue(ConfigIssueCode.invalidJson, 'selected.localId'));
    const issue = ConfigIssue(ConfigIssueCode.invalidJson, 'selected');
    expect(issue.position, isNull);
    expect(issue.toString(), 'invalidJson at selected');
  });
}
