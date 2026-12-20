/// Machine-readable reasons for configuration and resolution failures.
enum ConfigIssueCode {
  /// A required identifier or field is blank.
  blankField,

  /// The base URL is missing a host, uses an unsupported scheme, or contains
  /// user info, a query or a fragment.
  invalidBaseUrl,

  /// Multiple connections use the same ID.
  duplicateProviderId,

  /// A connection contains more than one model with the same local ID.
  duplicateModelRef,

  /// The referenced connection does not exist.
  providerNotFound,

  /// The referenced model does not exist.
  modelNotFound,

  /// The selected connection is disabled.
  providerDisabled,

  /// The selected model is disabled.
  modelDisabled,

  /// No explicit selection or default was available for this purpose.
  purposeUnbound,

  /// The registry object lacks a schema version.
  missingSchemaVersion,

  /// The schema version is an unsupported integer.
  unsupportedSchemaVersion,

  /// The JSON syntax, structure or field type is invalid.
  invalidJson,

  /// The same decoded key occurs more than once in a JSON object.
  duplicateJsonKey,
}

/// A diagnostic with a code and location. Raw input is never attached.
///
/// Equality compares [code], [path] and the optional [position].
final class ConfigIssue {
  /// Creates a diagnostic. Use a non-sensitive [path] for host-defined errors.
  const ConfigIssue(this.code, this.path, {this.position});

  /// The reason this configuration cannot be used.
  final ConfigIssueCode code;

  /// Field or binding location, for example `models[0].localId`.
  final String path;

  /// Optional text position. The offset is zero-based, line and column are
  /// one-based. Offset and column count UTF-16 code units.
  final ({int offset, int line, int column})? position;

  @override
  bool operator ==(Object other) =>
      other is ConfigIssue &&
      code == other.code &&
      path == other.path &&
      position == other.position;

  @override
  int get hashCode => Object.hash(code, path, position);

  @override
  String toString() {
    final message = '${code.name} at $path';
    final pos = position;
    if (pos == null) return message;
    return '$message (offset ${pos.offset}, line ${pos.line}, column ${pos.column})';
  }
}

/// Thrown when importing, exporting or resolving a configuration fails.
final class ConfigException implements Exception {
  /// Wraps a structured [issue] without retaining the configuration.
  const ConfigException(this.issue);

  /// The diagnostic to handle programmatically.
  final ConfigIssue issue;

  @override
  String toString() => 'ConfigException: $issue';
}
