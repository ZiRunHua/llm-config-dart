part of 'model_registry.dart';

const _schemaVersion = 1;

Map<String, Object?> _registryToJson(ModelRegistry registry) => {
      'schemaVersion': _schemaVersion,
      'providers': [
        for (final (i, provider) in registry.providers.indexed)
          {
            'id': provider.id,
            'name': provider.name,
            'protocol': provider.protocol,
            'baseUrl':
                _checkedBaseUrl(provider.baseUrl, 'providers[$i].baseUrl')
                    .toString(),
            if (provider.credentialRef != null)
              'credentialRef': provider.credentialRef,
            'enabled': provider.enabled,
          },
      ],
      'models': [
        for (final model in registry.models)
          {
            'providerId': model.providerId,
            'localId': model.localId,
            'apiModelId': model.apiModelId,
            'displayName': model.displayName,
            if (model.group != null) 'group': model.group,
            'enabled': model.enabled,
          },
      ],
      'defaults': {
        for (final entry in registry.defaults.entries)
          entry.key: {
            'providerId': entry.value.providerId,
            'localId': entry.value.localId,
          },
      },
    };

ModelRegistry _registryFromJson(Object? data) {
  final json = _object(data, r'$');
  if (!json.containsKey('schemaVersion')) {
    throw const ConfigException(
      ConfigIssue(ConfigIssueCode.missingSchemaVersion, 'schemaVersion'),
    );
  }
  if (data is _DecimalVersionMap && data.hasDecimalVersion) {
    throw const ConfigException(
      ConfigIssue(ConfigIssueCode.invalidJson, 'schemaVersion'),
    );
  }
  if (_read<int>(json['schemaVersion'], 'schemaVersion') != _schemaVersion) {
    throw const ConfigException(
      ConfigIssue(ConfigIssueCode.unsupportedSchemaVersion, 'schemaVersion'),
    );
  }

  final providers = _read<List<Object?>>(json['providers'], 'providers');
  final models = _read<List<Object?>>(json['models'], 'models');
  final defaults = _object(json['defaults'], 'defaults');
  return ModelRegistry(
    providers: [
      for (final (i, value) in providers.indexed)
        _providerFromJson(value, 'providers[$i]'),
    ],
    models: [
      for (final (i, value) in models.indexed)
        _modelFromJson(value, 'models[$i]'),
    ],
    defaults: {
      for (final (i, entry) in defaults.entries.indexed)
        entry.key: _refFromJson(entry.value, _defaultPath(entry.key, i)),
    },
  );
}

ProviderConfig _providerFromJson(Object? value, String path) {
  final json = _object(value, path);
  final url = _read<String>(json['baseUrl'], '$path.baseUrl');
  return ProviderConfig(
    id: _read<String>(json['id'], '$path.id'),
    name: _read<String>(json['name'], '$path.name'),
    protocol: _read<String>(json['protocol'], '$path.protocol'),
    baseUrl: _checkedBaseUrl(Uri.tryParse(url), '$path.baseUrl'),
    credentialRef: _read<String?>(json['credentialRef'], '$path.credentialRef'),
    enabled: _read<bool>(json['enabled'], '$path.enabled'),
  );
}

ModelConfig _modelFromJson(Object? value, String path) {
  final json = _object(value, path);
  return ModelConfig(
    providerId: _read<String>(json['providerId'], '$path.providerId'),
    localId: _read<String>(json['localId'], '$path.localId'),
    apiModelId: _read<String>(json['apiModelId'], '$path.apiModelId'),
    displayName: _read<String>(json['displayName'], '$path.displayName'),
    group: _read<String?>(json['group'], '$path.group'),
    enabled: _read<bool>(json['enabled'], '$path.enabled'),
  );
}

/// Reads a [ModelRef] from a decoded object saved separately by the host.
///
/// A missing field, a wrong type or a null object throws [ConfigException].
/// [ModelRegistry.resolve] checks blank IDs and target availability later.
/// For batch diagnostics, use a fixed label and index such as `selections[0]`
/// for [path] to avoid exposing record names.
ModelRef modelRefFromJson(Object? json, {String path = 'selected'}) =>
    _refFromJson(json, path);

ModelRef _refFromJson(Object? value, String path) {
  final json = _object(value, path);
  return (
    providerId: _read<String>(json['providerId'], '$path.providerId'),
    localId: _read<String>(json['localId'], '$path.localId'),
  );
}

Uri _checkedBaseUrl(Uri? url, String path) {
  if (url == null || !_isValidBaseUrl(url)) {
    throw ConfigException(ConfigIssue(ConfigIssueCode.invalidBaseUrl, path));
  }
  return url;
}

Map<String, Object?> _object(Object? value, String path) {
  final map = _read<Map<Object?, Object?>>(value, path);
  if (map.keys.any((key) => key is! String)) {
    throw ConfigException(ConfigIssue(ConfigIssueCode.invalidJson, path));
  }
  return map.cast<String, Object?>();
}

T _read<T>(Object? value, String path) {
  if (value is T) return value;
  throw ConfigException(ConfigIssue(ConfigIssueCode.invalidJson, path));
}
