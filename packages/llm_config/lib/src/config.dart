/// Identifies a model entry within a specific connection.
///
/// Persist both fields. Renaming a model or changing its API ID does not break
/// this reference. Never reuse a deleted pair for an unrelated model.
typedef ModelRef = ({String providerId, String localId});

/// An immutable connection to one recipient.
///
/// Equality compares all fields, including the name and credential reference.
final class ProviderConfig {
  /// Creates a connection. Assign a new [id] when changing recipients.
  const ProviderConfig({
    required this.id,
    required this.name,
    required this.protocol,
    required this.baseUrl,
    this.credentialRef,
    this.enabled = true,
  });

  /// Stable identifier unique within the registry.
  final String id;

  /// User-facing connection name.
  final String name;

  /// Protocol identifier interpreted by the host, such as `openai-chat`.
  final String protocol;

  /// HTTP(S) base URL including any gateway path. The host adds the endpoint.
  final Uri baseUrl;

  /// Optional lookup key for host-managed credentials. Never store a secret here.
  final String? credentialRef;

  /// Whether this connection can be selected. Disabled entries remain stored.
  final bool enabled;

  @override
  bool operator ==(Object other) =>
      other is ProviderConfig &&
      id == other.id &&
      name == other.name &&
      protocol == other.protocol &&
      baseUrl == other.baseUrl &&
      credentialRef == other.credentialRef &&
      enabled == other.enabled;

  @override
  int get hashCode =>
      Object.hash(id, name, protocol, baseUrl, credentialRef, enabled);
}

/// Connection defaults applied once, when [create] is called.
final class ProviderPreset {
  /// Copies [recommendedModelIds] so later edits cannot change the template.
  ProviderPreset({
    this.id,
    required this.name,
    required this.protocol,
    required this.baseUrl,
    List<String> recommendedModelIds = const [],
  }) : recommendedModelIds = List.unmodifiable(recommendedModelIds);

  /// Optional template identifier, independent of [ProviderConfig.id].
  final String? id;

  /// Default display name for new connections.
  final String name;

  /// Default protocol for new connections.
  final String protocol;

  /// Default base URL for new connections.
  final Uri baseUrl;

  /// Read-only suggestions. They do not create models or imply account access.
  final List<String> recommendedModelIds;

  /// Creates an independent connection with the caller's [id] and overrides.
  ///
  /// The template never stores credentials. An omitted [credentialRef] stays
  /// null. Explicit blank values are preserved for registry validation.
  ProviderConfig create({
    required String id,
    String? name,
    String? protocol,
    Uri? baseUrl,
    String? credentialRef,
    bool enabled = true,
  }) =>
      ProviderConfig(
        id: id,
        name: name ?? this.name,
        protocol: protocol ?? this.protocol,
        baseUrl: baseUrl ?? this.baseUrl,
        credentialRef: credentialRef,
        enabled: enabled,
      );
}

/// A model entry scoped to a single connection.
///
/// Equality compares all fields. Compare [ref] to track the same entry across
/// edits to its API model ID or display settings.
final class ModelConfig {
  /// Creates an entry with separate local, display and API identifiers.
  const ModelConfig({
    required this.providerId,
    required this.localId,
    required this.apiModelId,
    required this.displayName,
    this.group,
    this.enabled = true,
  });

  /// The [ProviderConfig.id] of the receiving connection.
  final String providerId;

  /// Stable identifier unique within the connection.
  final String localId;

  /// Exact API model ID, including case, path, punctuation and version.
  final String apiModelId;

  /// Display label. Multiple entries may share this name.
  final String displayName;

  /// Optional group for organizing models in the host.
  final String? group;

  /// Whether this model can be selected.
  final bool enabled;

  /// The pair to store as a default or an explicit selection.
  ModelRef get ref => (providerId: providerId, localId: localId);

  @override
  bool operator ==(Object other) =>
      other is ModelConfig &&
      providerId == other.providerId &&
      localId == other.localId &&
      apiModelId == other.apiModelId &&
      displayName == other.displayName &&
      group == other.group &&
      enabled == other.enabled;

  @override
  int get hashCode =>
      Object.hash(providerId, localId, apiModelId, displayName, group, enabled);
}
