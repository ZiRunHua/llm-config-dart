import 'dart:convert';

import 'package:llm_config/llm_config.dart';

/// 每篇笔记可指定一个模型，用于这篇笔记的所有操作。
final class NotesAssistant {
  NotesAssistant(this.registry);

  ModelRegistry registry;
  final _selections = <String, Object?>{};

  void select(String noteId, ModelRef ref) =>
      _selections[noteId] = _toJson(ref);

  void clearSelection(String noteId) => _selections.remove(noteId);

  ResolvedModelConfig resolve(String noteId, String purpose) {
    // 即使值为 null，只要有这条记录就必须先检查，不能改用默认值。
    final selected = _selections.containsKey(noteId)
        ? modelRefFromJson(_selections[noteId])
        : null;
    return registry.resolve(purpose, selected: selected);
  }

  void setDefault(String purpose, ModelRef ref) {
    registry = ModelRegistry(
      providers: registry.providers,
      models: registry.models,
      defaults: {...registry.defaults, purpose: ref},
    );
  }

  // 批量操作只用顺序位置定位损坏的记录，不在诊断中暴露笔记标识。
  Iterable<MapEntry<String, ModelRef>> get _selectionRefs sync* {
    for (final (index, entry) in _selections.entries.indexed) {
      final ref = modelRefFromJson(entry.value, path: 'selections[$index]');
      yield MapEntry(entry.key, ref);
    }
  }

  /// 注册表只能查到默认用途，笔记引用由宿主另查。
  List<String> notesUsing(ModelRef ref) => [
        for (final entry in _selectionRefs)
          if (entry.value == ref) entry.key,
      ];

  /// 用户确认删除后，解除受影响的默认绑定，保留笔记选择等待修复。
  void deleteModel(ModelRef ref) {
    registry = ModelRegistry(
      providers: registry.providers,
      models: registry.models.where((model) => model.ref != ref).toList(),
      defaults: {...registry.defaults}
        ..removeWhere((purpose, target) => target == ref),
    );
  }

  ({String registryJson, String selectionsJson}) save() => (
        registryJson: jsonEncode(registry.toJson()),
        // 仅写入两个标识，不转存导入时可能附带的额外字段。
        selectionsJson: jsonEncode({
          for (final entry in _selectionRefs) entry.key: _toJson(entry.value),
        }),
      );

  factory NotesAssistant.restore({
    required String registryJson,
    required String selectionsJson,
  }) {
    final registry = ModelRegistry.fromJson(
      decodeConfigJson(registryJson, path: 'registry'),
    );
    final selections = decodeConfigJson(selectionsJson, path: 'notes');
    if (selections is! Map<String, Object?>) {
      throw const ConfigException(
          ConfigIssue(ConfigIssueCode.invalidJson, 'notes'));
    }
    // 按笔记读取引用，让单篇笔记的数据损坏只阻断对它的解析。
    return NotesAssistant(registry).._selections.addAll(selections);
  }
}

Map<String, String> _toJson(ModelRef ref) => {
      'providerId': ref.providerId,
      'localId': ref.localId,
    };
