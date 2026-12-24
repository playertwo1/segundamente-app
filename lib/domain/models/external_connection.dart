/// Domain models for V3-08 progressive external connections.
///
/// Pure Dart models with no dependency on Flutter, repositories, or services.
/// Follows `docs/v3/contrato.md` (least-privilege scopes, explicit consent,
/// local-first storage, and immutable external references).
library;

/// Supported external providers in V3-08.
enum ConnectionProvider {
  outlook,
  gmail,
  googleDrive,
  github,
  googleCalendar,
}

/// Lifecycle state of a single provider connection on this device.
enum ConnectionStatus {
  disconnected,
  awaitingConsent,
  connected,
  denied,
  expired,
  revoked,
  offline,
}

/// Enumerated failure categories surfaced to the user with explicit recovery.
enum ConnectionFailureKind {
  denied,
  expired,
  revoked,
  itemRemoved,
  duplicate,
  offline,
  forbidden,
  rateLimited,
  unknown,
}

/// Kind of external item linked locally via [ExternalRef].
enum ExternalItemKind {
  email,
  pullRequest,
  issue,
  driveFile,
  calendarEvent,
}

/// Least-privilege scope descriptor shown before OAuth consent.
class ConnectionScope {
  const ConnectionScope({
    required this.id,
    required this.labelPt,
    required this.labelEn,
    required this.descriptionPt,
    required this.descriptionEn,
    this.isReadOnly = true,
    this.isMinimalDefault = true,
  });

  final String id;
  final String labelPt;
  final String labelEn;
  final String descriptionPt;
  final String descriptionEn;
  final bool isReadOnly;
  final bool isMinimalDefault;

  String label({required bool isPt}) => isPt ? labelPt : labelEn;

  String description({required bool isPt}) =>
      isPt ? descriptionPt : descriptionEn;
}

/// Safe pointer to an external resource as specified in `docs/v3/contrato.md`.
///
/// Never carries tokens, secrets, or unreviewed remote bodies.
class ExternalRef {
  const ExternalRef({
    required this.provider,
    required this.accountAlias,
    required this.remoteId,
    required this.revision,
    required this.safeLink,
    required this.fetchedAt,
  });

  final ConnectionProvider provider;
  final String accountAlias;
  final String remoteId;
  final String revision;
  final String safeLink;
  final DateTime fetchedAt;

  /// Stable deduplication key scoped by provider, account, item, and action.
  String dedupeKey(String action) =>
      '${provider.name}:$accountAlias:$remoteId:$action';
}

/// Read-only external item preview shown inside the Connections flow.
class ExternalItem {
  const ExternalItem({
    required this.ref,
    required this.kind,
    required this.title,
    required this.subtitle,
    this.privatePreview,
    this.hasBodyAvailable = false,
    this.isRemoved = false,
    this.isDuplicate = false,
  });

  final ExternalRef ref;
  final ExternalItemKind kind;
  final String title;
  final String subtitle;

  /// Sensitive snippet or metadata masked by [PrivacyCurtain] until authorized.
  final String? privatePreview;
  final bool hasBodyAvailable;
  final bool isRemoved;
  final bool isDuplicate;

  ExternalItem copyWith({
    ExternalRef? ref,
    ExternalItemKind? kind,
    String? title,
    String? subtitle,
    String? privatePreview,
    bool? hasBodyAvailable,
    bool? isRemoved,
    bool? isDuplicate,
  }) {
    return ExternalItem(
      ref: ref ?? this.ref,
      kind: kind ?? this.kind,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      privatePreview: privatePreview ?? this.privatePreview,
      hasBodyAvailable: hasBodyAvailable ?? this.hasBodyAvailable,
      isRemoved: isRemoved ?? this.isRemoved,
      isDuplicate: isDuplicate ?? this.isDuplicate,
    );
  }
}

/// File entry returned by the Google Drive single-file picker (08-03).
class DriveFileEntry {
  const DriveFileEntry({
    required this.id,
    required this.name,
    required this.mimeType,
    required this.modifiedLabel,
    this.isRevoked = false,
  });

  final String id;
  final String name;
  final String mimeType;
  final String modifiedLabel;
  final bool isRevoked;
}

/// Repository option for scoped GitHub App selection (08-04).
class GithubRepositoryOption {
  const GithubRepositoryOption({
    required this.id,
    required this.fullName,
    this.isPrivate = false,
    this.selected = false,
    this.openIssuesCount = 0,
    this.openPrsCount = 0,
  });

  final String id;
  final String fullName;
  final bool isPrivate;
  final bool selected;
  final int openIssuesCount;
  final int openPrsCount;

  GithubRepositoryOption copyWith({
    String? id,
    String? fullName,
    bool? isPrivate,
    bool? selected,
    int? openIssuesCount,
    int? openPrsCount,
  }) {
    return GithubRepositoryOption(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      isPrivate: isPrivate ?? this.isPrivate,
      selected: selected ?? this.selected,
      openIssuesCount: openIssuesCount ?? this.openIssuesCount,
      openPrsCount: openPrsCount ?? this.openPrsCount,
    );
  }
}

/// Task proposal derived from an [ExternalItem] (08-09).
///
/// The AI/adapter only proposes; nothing is persisted locally until the user
/// explicitly confirms it.
class ExternalTaskProposal {
  const ExternalTaskProposal({
    required this.proposalId,
    required this.externalRef,
    required this.title,
    required this.sourceLabel,
    required this.dedupeKey,
    this.notes,
    this.dueLabel,
    this.confirmed = false,
    this.isDuplicate = false,
  });

  final String proposalId;
  final ExternalRef externalRef;
  final String title;
  final String sourceLabel;
  final String dedupeKey;
  final String? notes;
  final String? dueLabel;
  final bool confirmed;
  final bool isDuplicate;

  ExternalTaskProposal copyWith({
    String? title,
    String? notes,
    String? dueLabel,
    bool? confirmed,
    bool? isDuplicate,
  }) {
    return ExternalTaskProposal(
      proposalId: proposalId,
      externalRef: externalRef,
      title: title ?? this.title,
      sourceLabel: sourceLabel,
      dedupeKey: dedupeKey,
      notes: notes ?? this.notes,
      dueLabel: dueLabel ?? this.dueLabel,
      confirmed: confirmed ?? this.confirmed,
      isDuplicate: isDuplicate ?? this.isDuplicate,
    );
  }
}

/// Failure payload returned by [ExternalConnectionsService] operations.
class ConnectionException implements Exception {
  const ConnectionException({
    required this.kind,
    required this.message,
    this.provider,
  });

  final ConnectionFailureKind kind;
  final String message;
  final ConnectionProvider? provider;

  @override
  String toString() =>
      'ConnectionException(${kind.name}${provider != null ? ', ${provider!.name}' : ''}): $message';
}

/// Current state snapshot for one external provider on this device.
class ExternalConnection {
  const ExternalConnection({
    required this.provider,
    required this.status,
    required this.scopes,
    this.maskedAccount,
    this.lastCheckedAt,
    this.recentItems = const [],
    this.githubRepositories = const [],
    this.linkedDriveFiles = const [],
    this.readAuthorized = false,
    this.aiExtractionEnabled = false,
    this.calendarReadOnlyEnabled = false,
    this.lastFailure,
    this.lastFailureMessage,
    this.localTasksPreserved = 0,
    this.cacheTtl = const Duration(hours: 24),
  });

  final ConnectionProvider provider;
  final ConnectionStatus status;
  final List<ConnectionScope> scopes;

  /// Masked display identifier (e.g. `m***@exemplo.com`). Never a raw token.
  final String? maskedAccount;
  final DateTime? lastCheckedAt;
  final List<ExternalItem> recentItems;
  final List<GithubRepositoryOption> githubRepositories;
  final List<DriveFileEntry> linkedDriveFiles;

  /// Whether the user explicitly authorized reading selected previews (08-02).
  final bool readAuthorized;

  /// Defaults to `false`: local-only reading unless explicitly opted in.
  final bool aiExtractionEnabled;

  /// Isolated read-only switch for Google Calendar (08-10).
  final bool calendarReadOnlyEnabled;
  final ConnectionFailureKind? lastFailure;
  final String? lastFailureMessage;

  /// Count of locally confirmed tasks preserved after disconnecting (08-07).
  final int localTasksPreserved;

  /// Local cache TTL (24h proposed in `docs/v3/contrato.md`).
  final Duration cacheTtl;

  bool get isConnected => status == ConnectionStatus.connected;

  bool get needsAccessReview =>
      status == ConnectionStatus.denied ||
      status == ConnectionStatus.expired ||
      status == ConnectionStatus.revoked ||
      status == ConnectionStatus.offline;

  ExternalConnection copyWith({
    ConnectionStatus? status,
    List<ConnectionScope>? scopes,
    String? maskedAccount,
    bool clearMaskedAccount = false,
    DateTime? lastCheckedAt,
    bool clearLastCheckedAt = false,
    List<ExternalItem>? recentItems,
    List<GithubRepositoryOption>? githubRepositories,
    List<DriveFileEntry>? linkedDriveFiles,
    bool? readAuthorized,
    bool? aiExtractionEnabled,
    bool? calendarReadOnlyEnabled,
    ConnectionFailureKind? lastFailure,
    String? lastFailureMessage,
    bool clearFailure = false,
    int? localTasksPreserved,
    Duration? cacheTtl,
  }) {
    return ExternalConnection(
      provider: provider,
      status: status ?? this.status,
      scopes: scopes ?? this.scopes,
      maskedAccount:
          clearMaskedAccount ? null : (maskedAccount ?? this.maskedAccount),
      lastCheckedAt:
          clearLastCheckedAt ? null : (lastCheckedAt ?? this.lastCheckedAt),
      recentItems: recentItems ?? this.recentItems,
      githubRepositories: githubRepositories ?? this.githubRepositories,
      linkedDriveFiles: linkedDriveFiles ?? this.linkedDriveFiles,
      readAuthorized: readAuthorized ?? this.readAuthorized,
      aiExtractionEnabled: aiExtractionEnabled ?? this.aiExtractionEnabled,
      calendarReadOnlyEnabled:
          calendarReadOnlyEnabled ?? this.calendarReadOnlyEnabled,
      lastFailure: clearFailure ? null : (lastFailure ?? this.lastFailure),
      lastFailureMessage: clearFailure
          ? null
          : (lastFailureMessage ?? this.lastFailureMessage),
      localTasksPreserved: localTasksPreserved ?? this.localTasksPreserved,
      cacheTtl: cacheTtl ?? this.cacheTtl,
    );
  }
}
