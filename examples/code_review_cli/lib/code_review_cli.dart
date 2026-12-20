import 'package:llm_config/llm_config.dart';

const purposes = {
  'code.review',
  'code.commit_message',
  'code.explain',
  'code.generate_tests',
};

/// 指定了仓库却找不到对应记录时，拒绝使用默认接收方。
final class UnknownRepository implements Exception {}

ResolvedModelConfig resolveTask(Object? config, String purpose,
    {String? repository}) {
  if (config is! Map<String, Object?>) {
    throw const ConfigException(ConfigIssue(ConfigIssueCode.invalidJson, r'$'));
  }

  final data = config['registry'];
  if (data is! Map<String, Object?>) {
    throw const ConfigException(
        ConfigIssue(ConfigIssueCode.invalidJson, 'registry'));
  }
  final registry = ModelRegistry.fromJson(data);
  // CLI 在执行前要求整份注册表通过校验，即使本次指定了其他模型。
  final issues = registry.validate();
  if (issues.isNotEmpty) throw ConfigException(issues.first);

  final repositories = config['repositories'];
  if (repositories is! Map<String, Object?>) {
    throw const ConfigException(
        ConfigIssue(ConfigIssueCode.invalidJson, 'repositories'));
  }
  // 仓库选择不属于注册表，也要逐项检查。只保留当前仓库的结果。
  ResolvedModelConfig? selected;
  for (final (index, entry) in repositories.entries.indexed) {
    final path = 'repositories[$index]';
    final ref = modelRefFromJson(entry.value, path: path);
    try {
      final target = registry.resolve(purpose, selected: ref);
      if (entry.key == repository) selected = target;
    } on ConfigException catch (error) {
      // 仓库名来自外部文件，诊断只显示顺序位置。
      final issue = error.issue;
      throw ConfigException(
          ConfigIssue(issue.code, issue.path.replaceFirst('selected', path)));
    }
  }
  if (repository == null) return registry.resolve(purpose);
  return selected ?? (throw UnknownRepository());
}
