part of 'model_registry.dart';

/// Decodes JSON text, rejecting duplicate keys within the same object.
///
/// Throws [ConfigException] on invalid syntax or duplicate keys. Supply a
/// non-sensitive document label for [path]. Pass the decoded registry directly
/// to [ModelRegistry.fromJson] so it can check the original version spelling.
/// Other objects may freely use a field named `schemaVersion`.
Object? decodeConfigJson(String text, {String path = r'$'}) {
  final Object? value;
  try {
    value = jsonDecode(text);
  } on FormatException catch (error) {
    throw ConfigException(ConfigIssue(ConfigIssueCode.invalidJson, path,
        position: _position(text, error.offset)));
  }

  // SDK 已验证语法。沿原文跟踪解码后的当前容器，根值也作为一个可替换的元素。
  final root = <Object?>[value];
  final scopes = [_JsonScope(root)];
  for (var i = 0; i < text.length; i++) {
    switch (text[i]) {
      case '{':
      case '[':
        scopes.add(_JsonScope(scopes.last.child));
      case ',':
        scopes.last.index++;
      case '}':
      case ']':
        scopes.removeLast();
      case '"':
        final start = i;
        i++;
        while (text[i] != '"') {
          i += text[i] == '\\' ? 2 : 1;
        }
        var next = i + 1;
        while (next < text.length && text.codeUnitAt(next) <= 0x20) {
          next++;
        }
        if (next == text.length || text[next] != ':') continue;

        // 只有含转义的键需要再交给 SDK 还原。
        final raw = text.substring(start + 1, i);
        final key = raw.contains('\\')
            ? jsonDecode(text.substring(start, i + 1)) as String
            : raw;
        final scope = scopes.last;
        if (!scope.keys.add(key)) {
          throw ConfigException(ConfigIssue(
              ConfigIssueCode.duplicateJsonKey, path,
              position: _position(text, start)));
        }
        scope.key = key;
        final map = scope.value;
        if (key == 'schemaVersion' &&
            map is Map<String, dynamic> &&
            map[key] is int &&
            _decimalVersion.matchAsPrefix(text, next + 1) != null) {
          scopes[scopes.length - 2].replaceChild(_DecimalVersionMap(map));
        }
    }
  }
  return root.single;
}

final class _JsonScope {
  _JsonScope(this.value);

  final Object? value;
  late final keys = <String>{};
  String? key;
  int index = 0;

  // 重复键可能已把前一项覆盖为不同结构。继续扫描原文，让第二个键报告错误。
  Object? get child {
    final parent = value;
    if (parent is Map) return parent[key];
    if (parent is List && index < parent.length) return parent[index];
    return null;
  }

  void replaceChild(_DecimalVersionMap replacement) {
    final parent = value;
    if (parent is Map) {
      parent[key] = replacement;
    } else {
      (parent as List)[index] = replacement;
    }
  }
}

// 仅匹配已知键冒号后的数字前缀，不匹配字符串或键名。
final _decimalVersion = RegExp(r'\s*-?[0-9]+[.eE]');

// Web 可能把 1.0 和 1e0 解码成整数。只给受影响的对象保留一个标记，
// 不保存原始文本。宿主显式改写版本后按新值校验。
final class _DecimalVersionMap extends MapBase<String, dynamic> {
  _DecimalVersionMap(this._fields);

  final Map<String, dynamic> _fields;
  bool hasDecimalVersion = true;

  @override
  Iterable<String> get keys => _fields.keys;

  @override
  dynamic operator [](Object? key) => _fields[key];

  @override
  void operator []=(String key, dynamic value) {
    if (key == 'schemaVersion') hasDecimalVersion = false;
    _fields[key] = value;
  }

  @override
  dynamic remove(Object? key) => _fields.remove(key);

  @override
  void clear() => _fields.clear();
}

({int offset, int line, int column})? _position(String text, int? offset) {
  if (offset == null) return null;
  var line = 1;
  var start = 0;
  for (var i = 0; i < offset; i++) {
    if (text[i] == '\r' || text[i] == '\n') {
      if (text[i] == '\r' || i == 0 || text[i - 1] != '\r') line++;
      start = i + 1;
    }
  }
  return (offset: offset, line: line, column: offset - start + 1);
}
