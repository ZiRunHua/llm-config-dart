import 'dart:collection';
import 'dart:convert';

import 'config.dart';
import 'config_issue.dart';

part 'config_json.dart';
part 'registry_json.dart';

/// A validated target. The host retrieves credentials and makes the request.
///
/// Targets are equal when their [provider] and [model] configurations are equal.
final class ResolvedModelConfig {
  const ResolvedModelConfig._(this.provider, this.model);

  /// The receiving connection, with its original base URL.
  final ProviderConfig provider;

  /// The selected model, with the exact ID to send to the API.
  final ModelConfig model;

  @override
  bool operator ==(Object other) =>
      other is ResolvedModelConfig &&
      provider == other.provider &&
      model == other.model;

  @override
  int get hashCode => Object.hash(provider, model);
}

/// A read-only view of the declarations and defaults affected by an edit.
final class ConfigImpact {
  ConfigImpact._(Iterable<ModelConfig> models, Iterable<String> purposes)
      : models = List.unmodifiable(models),
        purposes = List.unmodifiable(purposes);

  /// Matching entries in declaration order, including disabled and duplicate entries.
  final List<ModelConfig> models;

  /// Default bindings in insertion order, including dangling references.
  final List<String> purposes;
}

/// An immutable snapshot of connections, models and default bindings.
///
/// Build a new registry after edits. Use [validate] to inspect the whole
/// snapshot or [resolve] to check only the target for one operation.
final class ModelRegistry {
  /// Copies the collections without discarding malformed or disabled entries.
  ModelRegistry({
    required List<ProviderConfig> providers,
    required List<ModelConfig> models,
    Map<String, ModelRef> defaults = const {},
  })  : providers = List.unmodifiable(providers),
        models = List.unmodifiable(models),
        defaults = Map.unmodifiable(defaults);

  /// Restores a decoded schema version 1 object, keeping dangling references.
  ///
  /// Throws [ConfigException] for invalid structure, version or base URL.
  /// Use [decodeConfigJson] on the original text to reject duplicate keys and
  /// non-integer version spellings. A map from another decoder can lose both.
  factory ModelRegistry.fromJson(Object? json) => _registryFromJson(json);

  /// Returns a detached JSON object containing credential references only.
  /// Throws [ConfigException] if a base URL is invalid.
  Map<String, Object?> toJson() => _registryToJson(this);

  /// All connections in declaration order.
  final List<ProviderConfig> providers;

  /// All model entries, including disabled ones.
  final List<ModelConfig> models;

  /// One default per host-defined purpose. Absent keys have no default.
  final Map<String, ModelRef> defaults;

  // 保留每个标识的所有位置，防止重复项覆盖已有配置。
  late final _providerRows = _index(providers, (p) => p.id);
  late final _modelRows = _index(models, (m) => m.ref);

  /// Lists models and default bindings referring to [providerId].
  ConfigImpact inspectProviderImpact(String providerId) =>
      _impactWhere((ref) => ref.providerId == providerId);

  /// Lists model declarations and default bindings matching the full [ref].
  /// The host must check its own persisted selections separately.
  ConfigImpact inspectModelImpact(ModelRef ref) =>
      _impactWhere((candidate) => candidate == ref);

  ConfigImpact _impactWhere(bool Function(ModelRef) matches) => ConfigImpact._(
        models.where((model) => matches(model.ref)),
        defaults.entries.where((e) => matches(e.value)).map((e) => e.key),
      );

  /// Checks every declaration and binding. Unused disabled entries are valid.
  List<ConfigIssue> validate() => [
        for (var i = 0; i < providers.length; i++) ..._providerIssues(i),
        for (var i = 0; i < models.length; i++) ..._modelIssues(i),
        for (final (i, entry) in defaults.entries.indexed) ...[
          if (entry.key.trim().isEmpty)
            ConfigIssue(ConfigIssueCode.blankField, _defaultPath(entry.key, i)),
          ..._referenceIssues(entry.value, _defaultPath(entry.key, i)),
        ],
      ];

  /// Resolves [selected] when provided, otherwise the default for [purpose].
  ///
  /// Throws [ConfigException] for an invalid target or an unbound purpose
  /// without a selection. An invalid selection never falls back to a default.
  ResolvedModelConfig resolve(String purpose, {ModelRef? selected}) {
    if (purpose.trim().isEmpty) {
      throw const ConfigException(
          ConfigIssue(ConfigIssueCode.blankField, 'purpose'));
    }
    final ref = selected ?? defaults[purpose];
    final path = selected == null ? _defaultPath(purpose) : 'selected';
    if (ref == null) {
      throw ConfigException(ConfigIssue(ConfigIssueCode.purposeUnbound, path));
    }

    final referenceIssue = _referenceIssues(ref, path).firstOrNull;
    if (referenceIssue != null) throw ConfigException(referenceIssue);

    final providerRow = _providerRows[ref.providerId]!.single;
    final modelRow = _modelRows[ref]!.single;
    final issue = _providerIssues(providerRow).firstOrNull ??
        _modelIssues(modelRow).firstOrNull;
    if (issue != null) throw ConfigException(issue);
    return ResolvedModelConfig._(providers[providerRow], models[modelRow]);
  }

  List<ConfigIssue> _providerIssues(int i) {
    final provider = providers[i];
    final path = 'providers[$i]';
    return [
      if (provider.id.trim().isEmpty)
        ConfigIssue(ConfigIssueCode.blankField, '$path.id'),
      if (_providerRows[provider.id]!.length > 1)
        ConfigIssue(ConfigIssueCode.duplicateProviderId, '$path.id'),
      if (provider.name.trim().isEmpty)
        ConfigIssue(ConfigIssueCode.blankField, '$path.name'),
      if (provider.protocol.trim().isEmpty)
        ConfigIssue(ConfigIssueCode.blankField, '$path.protocol'),
      if (provider.credentialRef?.trim().isEmpty ?? false)
        ConfigIssue(ConfigIssueCode.blankField, '$path.credentialRef'),
      if (!_isValidBaseUrl(provider.baseUrl))
        ConfigIssue(ConfigIssueCode.invalidBaseUrl, '$path.baseUrl'),
    ];
  }

  List<ConfigIssue> _modelIssues(int i) {
    final model = models[i];
    final path = 'models[$i]';
    return [
      if (model.providerId.trim().isEmpty)
        ConfigIssue(ConfigIssueCode.blankField, '$path.providerId')
      else if (!_providerRows.containsKey(model.providerId))
        ConfigIssue(ConfigIssueCode.providerNotFound, '$path.providerId'),
      if (model.localId.trim().isEmpty)
        ConfigIssue(ConfigIssueCode.blankField, '$path.localId'),
      if (_modelRows[model.ref]!.length > 1)
        ConfigIssue(ConfigIssueCode.duplicateModelRef, '$path.localId'),
      if (model.apiModelId.trim().isEmpty)
        ConfigIssue(ConfigIssueCode.blankField, '$path.apiModelId'),
      if (model.displayName.trim().isEmpty)
        ConfigIssue(ConfigIssueCode.blankField, '$path.displayName'),
    ];
  }

  List<ConfigIssue> _referenceIssues(ModelRef ref, String path) {
    final providerRows = _providerRows[ref.providerId];
    final modelRows = _modelRows[ref];
    return [
      if (ref.providerId.trim().isEmpty)
        ConfigIssue(ConfigIssueCode.blankField, '$path.providerId')
      else if (providerRows == null)
        ConfigIssue(ConfigIssueCode.providerNotFound, path)
      else if (providerRows.length > 1)
        ConfigIssue(ConfigIssueCode.duplicateProviderId, path)
      else if (!providers[providerRows.single].enabled)
        ConfigIssue(ConfigIssueCode.providerDisabled, path),
      if (ref.localId.trim().isEmpty)
        ConfigIssue(ConfigIssueCode.blankField, '$path.localId')
      else if (modelRows == null)
        ConfigIssue(ConfigIssueCode.modelNotFound, path)
      else if (modelRows.length > 1)
        ConfigIssue(ConfigIssueCode.duplicateModelRef, path)
      else if (!models[modelRows.single].enabled)
        ConfigIssue(ConfigIssueCode.modelDisabled, path),
    ];
  }
}

bool _isValidBaseUrl(Uri url) =>
    (url.scheme == 'https' || url.scheme == 'http') &&
    url.host.isNotEmpty &&
    url.userInfo.isEmpty &&
    !url.hasQuery &&
    !url.hasFragment;

// 用途可能来自外部 JSON。避免把地址、换行或路径分隔符拼进诊断信息。
final _unsafePathChars = RegExp(r"[\x00-\x1f'\\:/@?#=]");

String _defaultPath(String purpose, [int? index]) {
  if (!_unsafePathChars.hasMatch(purpose)) return "defaults['$purpose']";
  return index == null ? 'defaults' : 'defaults[$index]';
}

Map<K, List<int>> _index<T, K>(List<T> items, K Function(T) key) {
  final rows = <K, List<int>>{};
  for (final (i, item) in items.indexed) {
    (rows[key(item)] ??= []).add(i);
  }
  return rows;
}
