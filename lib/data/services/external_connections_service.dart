import 'package:memex/domain/models/external_connection.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/result.dart';

/// Isolated provider adapter contract ready for owner-supplied OAuth clients.
///
/// No real client IDs, secrets, or tokens live in this file.
abstract class ExternalProviderAdapter {
  ConnectionProvider get provider;

  /// Least-privilege default scopes explained before consent.
  List<ConnectionScope> get minimalScopes;

  Future<Result<ExternalConnection>> connect({
    required bool grantConsent,
    List<String> requestedScopeIds = const [],
  });

  Future<Result<List<ExternalItem>>> fetchRecentItems(
    ExternalConnection connection,
  );

  Future<Result<List<GithubRepositoryOption>>> listRepositories(
    ExternalConnection connection,
  ) async =>
      const Ok(<GithubRepositoryOption>[]);

  Future<Result<List<DriveFileEntry>>> listDriveFiles(
    ExternalConnection connection,
  ) async =>
      const Ok(<DriveFileEntry>[]);

  Future<Result<void>> revoke(ExternalConnection connection);
}

/// Local-first orchestrator for V3-08 progressive external connections.
///
/// Guarantees:
/// - Explicit least-privilege consent per provider.
/// - Local-only preview by default (`aiExtractionEnabled == false`).
/// - Disconnect revokes remote access, clears cache, and preserves confirmed
///   local tasks.
/// - "IA propõe, usuário confirma": proposals never persist until confirmed.
class ExternalConnectionsService {
  ExternalConnectionsService({
    required Map<ConnectionProvider, ExternalProviderAdapter> adapters,
    DateTime Function()? clock,
  })  : _adapters = Map<ConnectionProvider, ExternalProviderAdapter>.unmodifiable(
          adapters,
        ),
        _clock = clock ?? DateTime.now {
    for (final entry in _adapters.entries) {
      _connections[entry.key] = ExternalConnection(
        provider: entry.key,
        status: ConnectionStatus.disconnected,
        scopes: entry.value.minimalScopes,
      );
    }
  }

  /// Creates a service wired with isolated local fake adapters (synthetic data).
  factory ExternalConnectionsService.fake({DateTime Function()? clock}) {
    final now = clock ?? DateTime.now;
    return ExternalConnectionsService(
      clock: now,
      adapters: {
        ConnectionProvider.outlook: FakeOutlookAdapter(clock: now),
        ConnectionProvider.gmail: FakeGmailAdapter(clock: now),
        ConnectionProvider.googleDrive: FakeGoogleDriveAdapter(clock: now),
        ConnectionProvider.github: FakeGithubAdapter(clock: now),
        ConnectionProvider.googleCalendar: FakeGoogleCalendarAdapter(clock: now),
      },
    );
  }

  final Map<ConnectionProvider, ExternalProviderAdapter> _adapters;
  final DateTime Function() _clock;
  final _logger = getLogger('ExternalConnectionsService');

  final Map<ConnectionProvider, ExternalConnection> _connections = {};
  final List<ExternalTaskProposal> _confirmedTasks = [];
  final Set<String> _confirmedDedupeKeys = {};

  List<ExternalConnection> get allConnections => ConnectionProvider.values
      .where(_connections.containsKey)
      .map((p) => _connections[p]!)
      .toList(growable: false);

  ExternalConnection connectionFor(ConnectionProvider provider) {
    final existing = _connections[provider];
    if (existing == null) {
      throw StateError('No adapter registered for ${provider.name}');
    }
    return existing;
  }

  List<ExternalTaskProposal> get confirmedTasks =>
      List<ExternalTaskProposal>.unmodifiable(_confirmedTasks);

  bool isDuplicateProposal(ExternalRef ref) =>
      _confirmedDedupeKeys.contains(ref.dedupeKey('propose_task'));

  /// Connects a provider with explicit consent.
  ///
  /// When [grantConsent] is `false`, the connection transitions cleanly to
  /// [ConnectionStatus.denied] without saving credentials or fetching items.
  Future<Result<ExternalConnection>> connect(
    ConnectionProvider provider, {
    required bool grantConsent,
    List<String> requestedScopeIds = const [],
  }) async {
    final adapter = _adapters[provider];
    if (adapter == null) {
      return Error(
        ConnectionException(
          kind: ConnectionFailureKind.unknown,
          provider: provider,
          message: 'Adapter not configured for ${provider.name}',
        ),
      );
    }

    if (!grantConsent) {
      final denied = connectionFor(provider).copyWith(
        status: ConnectionStatus.denied,
        clearMaskedAccount: true,
        recentItems: const [],
        readAuthorized: false,
        aiExtractionEnabled: false,
        lastFailure: ConnectionFailureKind.denied,
        lastFailureMessage: 'Acesso não concedido pelo usuário.',
      );
      _connections[provider] = denied;
      _logger.info('Connection consent denied for ${provider.name}');
      return Ok(denied);
    }

    final result = await adapter.connect(
      grantConsent: true,
      requestedScopeIds: requestedScopeIds,
    );

    return result.when(
      onOk: (conn) {
        final merged = conn.copyWith(
          localTasksPreserved: _countConfirmedFor(provider),
          calendarReadOnlyEnabled: provider == ConnectionProvider.googleCalendar
              ? conn.isConnected
              : conn.calendarReadOnlyEnabled,
          clearFailure: true,
        );
        _connections[provider] = merged;
        return Ok(merged);
      },
      onError: (err, st) {
        final failure = err is ConnectionException
            ? err
            : ConnectionException(
                kind: ConnectionFailureKind.unknown,
                provider: provider,
                message: err.toString(),
              );
        _connections[provider] = _applyFailure(connectionFor(provider), failure);
        return Error(failure, st);
      },
    );
  }

  /// Refreshes recent items from the provider adapter.
  Future<Result<ExternalConnection>> refreshItems(
    ConnectionProvider provider,
  ) async {
    final adapter = _adapters[provider];
    if (adapter == null) {
      return Error(
        ConnectionException(
          kind: ConnectionFailureKind.unknown,
          provider: provider,
          message: 'Adapter not configured for ${provider.name}',
        ),
      );
    }

    final current = connectionFor(provider);
    if (!current.isConnected) {
      final kind = switch (current.status) {
        ConnectionStatus.expired => ConnectionFailureKind.expired,
        ConnectionStatus.revoked => ConnectionFailureKind.revoked,
        ConnectionStatus.offline => ConnectionFailureKind.offline,
        _ => ConnectionFailureKind.denied,
      };
      return Error(
        ConnectionException(
          kind: kind,
          provider: provider,
          message: 'Provider ${provider.name} is not connected (${current.status.name}).',
        ),
      );
    }

    final itemsResult = await adapter.fetchRecentItems(current);
    return itemsResult.when(
      onOk: (items) {
        final marked = items
            .map(
              (item) => item.copyWith(
                isDuplicate:
                    item.isDuplicate || isDuplicateProposal(item.ref),
              ),
            )
            .toList(growable: false);
        final updated = current.copyWith(
          recentItems: marked,
          lastCheckedAt: _clock(),
          clearFailure: true,
        );
        _connections[provider] = updated;
        return Ok(updated);
      },
      onError: (err, st) {
        final failure = err is ConnectionException
            ? err
            : ConnectionException(
                kind: ConnectionFailureKind.unknown,
                provider: provider,
                message: err.toString(),
              );
        _connections[provider] = _applyFailure(current, failure);
        return Error(failure, st);
      },
    );
  }

  /// Explicitly authorizes reading local previews for [provider] (08-02).
  Result<ExternalConnection> authorizeLocalRead(
    ConnectionProvider provider, {
    bool enabled = true,
  }) {
    final updated = connectionFor(provider).copyWith(readAuthorized: enabled);
    _connections[provider] = updated;
    return Ok(updated);
  }

  /// Toggles optional AI extraction (defaults to `false` for privacy).
  Result<ExternalConnection> setAiExtractionEnabled(
    ConnectionProvider provider, {
    required bool enabled,
  }) {
    final updated =
        connectionFor(provider).copyWith(aiExtractionEnabled: enabled);
    _connections[provider] = updated;
    return Ok(updated);
  }

  /// Updates the selected repositories for GitHub App (08-04).
  Result<ExternalConnection> toggleGithubRepository(String repoId) {
    final current = connectionFor(ConnectionProvider.github);
    final updatedRepos = current.githubRepositories
        .map(
          (repo) => repo.id == repoId
              ? repo.copyWith(selected: !repo.selected)
              : repo,
        )
        .toList(growable: false);
    final updated = current.copyWith(githubRepositories: updatedRepos);
    _connections[ConnectionProvider.github] = updated;
    return Ok(updated);
  }

  /// Opens the single-file Drive picker list (08-03).
  Future<Result<List<DriveFileEntry>>> loadAvailableDriveFiles() async {
    final adapter = _adapters[ConnectionProvider.googleDrive];
    if (adapter == null) {
      return const Ok(<DriveFileEntry>[]);
    }
    final current = connectionFor(ConnectionProvider.googleDrive);
    return adapter.listDriveFiles(current);
  }

  /// Links one chosen Google Drive file reference without indexing everything.
  Result<ExternalConnection> linkDriveFile(DriveFileEntry file) {
    if (file.isRevoked) {
      const failure = ConnectionException(
        kind: ConnectionFailureKind.revoked,
        provider: ConnectionProvider.googleDrive,
        message: 'URI de arquivo revogada no provedor.',
      );
      _connections[ConnectionProvider.googleDrive] = _applyFailure(
        connectionFor(ConnectionProvider.googleDrive),
        failure,
      );
      return const Error(failure);
    }
    final current = connectionFor(ConnectionProvider.googleDrive);
    final alreadyLinked =
        current.linkedDriveFiles.any((existing) => existing.id == file.id);
    if (alreadyLinked) {
      return Error(
        ConnectionException(
          kind: ConnectionFailureKind.duplicate,
          provider: ConnectionProvider.googleDrive,
          message: 'Arquivo já vinculado localmente: ${file.name}',
        ),
      );
    }
    final updated = current.copyWith(
      linkedDriveFiles: [...current.linkedDriveFiles, file],
      clearFailure: true,
    );
    _connections[ConnectionProvider.googleDrive] = updated;
    return Ok(updated);
  }

  /// Manages the isolated read-only access switch for Google Calendar (08-10).
  Future<Result<ExternalConnection>> setCalendarReadOnlyEnabled(
    bool enabled,
  ) async {
    final current = connectionFor(ConnectionProvider.googleCalendar);
    if (!current.isConnected && enabled) {
      return connect(
        ConnectionProvider.googleCalendar,
        grantConsent: true,
      );
    }
    if (!enabled) {
      final updated = current.copyWith(
        calendarReadOnlyEnabled: false,
        clearFailure: true,
      );
      _connections[ConnectionProvider.googleCalendar] = updated;
      return Ok(updated);
    }
    final updated = current.copyWith(
      calendarReadOnlyEnabled: true,
      clearFailure: true,
    );
    _connections[ConnectionProvider.googleCalendar] = updated;
    return Ok(updated);
  }

  /// Revokes and disconnects [provider] while preserving confirmed local tasks (08-07).
  Future<Result<ExternalConnection>> disconnect(
    ConnectionProvider provider,
  ) async {
    final adapter = _adapters[provider];
    final current = connectionFor(provider);
    final preserved = _countConfirmedFor(provider);

    if (adapter != null) {
      final revokeResult = await adapter.revoke(current);
      if (revokeResult is Error) {
        _logger.warning(
          'Remote revoke returned error for ${provider.name}; clearing local cache anyway.',
        );
      }
    }

    final disconnected = current.copyWith(
      status: ConnectionStatus.disconnected,
      clearMaskedAccount: true,
      clearLastCheckedAt: true,
      recentItems: const [],
      linkedDriveFiles: const [],
      readAuthorized: false,
      aiExtractionEnabled: false,
      calendarReadOnlyEnabled: false,
      localTasksPreserved: preserved,
      clearFailure: true,
    );
    _connections[provider] = disconnected;
    return Ok(disconnected);
  }

  /// Builds an unconfirmed task proposal from [item] (08-09).
  ///
  /// Refuses removed items with [ConnectionFailureKind.itemRemoved] and marks
  /// already-confirmed items with [ExternalTaskProposal.isDuplicate] = `true`.
  Result<ExternalTaskProposal> proposeTask(ExternalItem item) {
    if (item.isRemoved) {
      return Error(
        ConnectionException(
          kind: ConnectionFailureKind.itemRemoved,
          provider: item.ref.provider,
          message: 'Item removido na origem: ${item.title}',
        ),
      );
    }

    final dedupeKey = item.ref.dedupeKey('propose_task');
    final duplicate = _confirmedDedupeKeys.contains(dedupeKey);
    final proposal = ExternalTaskProposal(
      proposalId: 'prop-${item.ref.provider.name}-${item.ref.remoteId}',
      externalRef: item.ref,
      title: item.title,
      sourceLabel: _sourceLabel(item.ref.provider),
      notes: item.subtitle,
      dedupeKey: dedupeKey,
      confirmed: false,
      isDuplicate: duplicate,
    );
    return Ok(proposal);
  }

  /// Persists a user-confirmed [proposal] into the local confirmed task list.
  ///
  /// Rejects duplicate proposals to prevent reimport duplication (08-09).
  Result<ExternalTaskProposal> confirmTaskProposal(
    ExternalTaskProposal proposal,
  ) {
    if (_confirmedDedupeKeys.contains(proposal.dedupeKey)) {
      return Error(
        ConnectionException(
          kind: ConnectionFailureKind.duplicate,
          provider: proposal.externalRef.provider,
          message: 'Tarefa já criada a partir deste item.',
        ),
      );
    }

    final confirmed = proposal.copyWith(confirmed: true, isDuplicate: false);
    _confirmedTasks.add(confirmed);
    _confirmedDedupeKeys.add(confirmed.dedupeKey);

    final provider = confirmed.externalRef.provider;
    final current = connectionFor(provider);
    final updatedItems = current.recentItems
        .map(
          (item) => item.ref.dedupeKey('propose_task') == confirmed.dedupeKey
              ? item.copyWith(isDuplicate: true)
              : item,
        )
        .toList(growable: false);
    _connections[provider] = current.copyWith(
      recentItems: updatedItems,
      localTasksPreserved: _countConfirmedFor(provider),
    );
    return Ok(confirmed);
  }

  int _countConfirmedFor(ConnectionProvider provider) => _confirmedTasks
      .where((task) => task.externalRef.provider == provider)
      .length;

  ExternalConnection _applyFailure(
    ExternalConnection current,
    ConnectionException failure,
  ) {
    final nextStatus = switch (failure.kind) {
      ConnectionFailureKind.denied ||
      ConnectionFailureKind.forbidden =>
        ConnectionStatus.denied,
      ConnectionFailureKind.expired => ConnectionStatus.expired,
      ConnectionFailureKind.revoked => ConnectionStatus.revoked,
      ConnectionFailureKind.offline => ConnectionStatus.offline,
      _ => current.status,
    };
    return current.copyWith(
      status: nextStatus,
      lastFailure: failure.kind,
      lastFailureMessage: failure.message,
      readAuthorized: nextStatus == ConnectionStatus.connected
          ? current.readAuthorized
          : false,
    );
  }

  String _sourceLabel(ConnectionProvider provider) => switch (provider) {
        ConnectionProvider.outlook => 'Outlook',
        ConnectionProvider.gmail => 'Gmail',
        ConnectionProvider.googleDrive => 'Google Drive',
        ConnectionProvider.github => 'GitHub',
        ConnectionProvider.googleCalendar => 'Google Agenda',
      };
}

// ---------------------------------------------------------------------------
// Synthetic local-first fake adapters (no credentials or network calls)
// ---------------------------------------------------------------------------

class FakeOutlookAdapter extends ExternalProviderAdapter {
  FakeOutlookAdapter({
    DateTime Function()? clock,
    this.simulatedFailure,
    this.itemsOverride,
  }) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final ConnectionException? simulatedFailure;
  final List<ExternalItem>? itemsOverride;

  @override
  ConnectionProvider get provider => ConnectionProvider.outlook;

  @override
  List<ConnectionScope> get minimalScopes => const [
        ConnectionScope(
          id: 'Mail.ReadBasic',
          labelPt: 'Assuntos e remetentes',
          labelEn: 'Subjects and senders',
          descriptionPt: 'Sem corpo nem anexos. Sem permissão de envio.',
          descriptionEn: 'No body or attachments. No send permission.',
        ),
      ];

  @override
  Future<Result<ExternalConnection>> connect({
    required bool grantConsent,
    List<String> requestedScopeIds = const [],
  }) async {
    if (simulatedFailure != null) return Error(simulatedFailure!);
    final now = _clock();
    final items = itemsOverride ?? _defaultItems(now);
    return Ok(
      ExternalConnection(
        provider: provider,
        status: ConnectionStatus.connected,
        scopes: minimalScopes,
        maskedAccount: 'm***@exemplo.com',
        lastCheckedAt: now,
        recentItems: items,
      ),
    );
  }

  @override
  Future<Result<List<ExternalItem>>> fetchRecentItems(
    ExternalConnection connection,
  ) async {
    if (simulatedFailure != null) return Error(simulatedFailure!);
    return Ok(itemsOverride ?? _defaultItems(_clock()));
  }

  @override
  Future<Result<void>> revoke(ExternalConnection connection) async =>
      const Ok.v();

  List<ExternalItem> _defaultItems(DateTime now) => [
        ExternalItem(
          ref: ExternalRef(
            provider: provider,
            accountAlias: 'outlook-local',
            remoteId: 'msg-101',
            revision: 'v1',
            safeLink: 'https://outlook.office.com/mail/id/msg-101',
            fetchedAt: now,
          ),
          kind: ExternalItemKind.email,
          title: 'Responder pauta até sexta',
          subtitle: 'remetente@exemplo.com • Assunto apenas',
          privatePreview: 'Cabeçalho protegido: sem corpo baixado.',
        ),
      ];
}

class FakeGmailAdapter extends ExternalProviderAdapter {
  FakeGmailAdapter({
    DateTime Function()? clock,
    this.simulatedFailure,
    this.itemsOverride,
  }) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final ConnectionException? simulatedFailure;
  final List<ExternalItem>? itemsOverride;

  @override
  ConnectionProvider get provider => ConnectionProvider.gmail;

  @override
  List<ConnectionScope> get minimalScopes => const [
        ConnectionScope(
          id: 'gmail.metadata',
          labelPt: 'Cabeçalhos de e-mail',
          labelEn: 'Email headers',
          descriptionPt: 'Sem permissão de envio. Revogar a qualquer hora.',
          descriptionEn: 'No send permission. Revoke anytime.',
        ),
      ];

  @override
  Future<Result<ExternalConnection>> connect({
    required bool grantConsent,
    List<String> requestedScopeIds = const [],
  }) async {
    if (simulatedFailure != null) return Error(simulatedFailure!);
    final now = _clock();
    return Ok(
      ExternalConnection(
        provider: provider,
        status: ConnectionStatus.connected,
        scopes: minimalScopes,
        maskedAccount: 'n***@exemplo.com',
        lastCheckedAt: now,
        recentItems: itemsOverride ?? _defaultItems(now),
      ),
    );
  }

  @override
  Future<Result<List<ExternalItem>>> fetchRecentItems(
    ExternalConnection connection,
  ) async {
    if (simulatedFailure != null) return Error(simulatedFailure!);
    return Ok(itemsOverride ?? _defaultItems(_clock()));
  }

  @override
  Future<Result<void>> revoke(ExternalConnection connection) async =>
      const Ok.v();

  List<ExternalItem> _defaultItems(DateTime now) => [
        ExternalItem(
          ref: ExternalRef(
            provider: provider,
            accountAlias: 'gmail-local',
            remoteId: 'thr-202',
            revision: 'v1',
            safeLink: 'https://mail.google.com/mail/u/0/#inbox/thr-202',
            fetchedAt: now,
          ),
          kind: ExternalItemKind.email,
          title: 'Confirmação de reunião de terça',
          subtitle: 'equipe@exemplo.com • Cabeçalho',
          privatePreview: 'Trecho visível apenas após autorizar leitura.',
        ),
      ];
}

class FakeGoogleDriveAdapter extends ExternalProviderAdapter {
  FakeGoogleDriveAdapter({
    DateTime Function()? clock,
    this.simulatedFailure,
    this.filesOverride,
  }) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final ConnectionException? simulatedFailure;
  final List<DriveFileEntry>? filesOverride;

  @override
  ConnectionProvider get provider => ConnectionProvider.googleDrive;

  @override
  List<ConnectionScope> get minimalScopes => const [
        ConnectionScope(
          id: 'drive.file',
          labelPt: 'Somente arquivo escolhido',
          labelEn: 'Selected file only',
          descriptionPt:
              'Escrita bloqueada no adaptador. Só vincular referência.',
          descriptionEn:
              'Write blocked in adapter. Link reference only.',
        ),
      ];

  @override
  Future<Result<ExternalConnection>> connect({
    required bool grantConsent,
    List<String> requestedScopeIds = const [],
  }) async {
    if (simulatedFailure != null) return Error(simulatedFailure!);
    final now = _clock();
    final files = filesOverride ?? _defaultFiles();
    return Ok(
      ExternalConnection(
        provider: provider,
        status: ConnectionStatus.connected,
        scopes: minimalScopes,
        maskedAccount: 'd***@exemplo.com',
        lastCheckedAt: now,
        linkedDriveFiles: [files.first],
        recentItems: [
          ExternalItem(
            ref: ExternalRef(
              provider: provider,
              accountAlias: 'drive-local',
              remoteId: files.first.id,
              revision: 'v1',
              safeLink: 'https://drive.google.com/file/d/${files.first.id}/view',
              fetchedAt: now,
            ),
            kind: ExternalItemKind.driveFile,
            title: files.first.name,
            subtitle: 'Só vincular referência • ${files.first.modifiedLabel}',
            privatePreview: 'Prévia do arquivo protegida localmente.',
          ),
        ],
      ),
    );
  }

  @override
  Future<Result<List<ExternalItem>>> fetchRecentItems(
    ExternalConnection connection,
  ) async {
    if (simulatedFailure != null) return Error(simulatedFailure!);
    return Ok(connection.recentItems);
  }

  @override
  Future<Result<List<DriveFileEntry>>> listDriveFiles(
    ExternalConnection connection,
  ) async {
    if (simulatedFailure != null) return Error(simulatedFailure!);
    return Ok(filesOverride ?? _defaultFiles());
  }

  @override
  Future<Result<void>> revoke(ExternalConnection connection) async =>
      const Ok.v();

  List<DriveFileEntry> _defaultFiles() => const [
        DriveFileEntry(
          id: 'drv-1',
          name: 'Pauta de maio.pdf',
          mimeType: 'application/pdf',
          modifiedLabel: 'Hoje • 09:00',
        ),
        DriveFileEntry(
          id: 'drv-2',
          name: 'Notas do encontro.md',
          mimeType: 'text/markdown',
          modifiedLabel: 'Ontem • 18:10',
        ),
      ];
}

class FakeGithubAdapter extends ExternalProviderAdapter {
  FakeGithubAdapter({
    DateTime Function()? clock,
    this.simulatedFailure,
    this.itemsOverride,
    this.reposOverride,
  }) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final ConnectionException? simulatedFailure;
  final List<ExternalItem>? itemsOverride;
  final List<GithubRepositoryOption>? reposOverride;

  @override
  ConnectionProvider get provider => ConnectionProvider.github;

  @override
  List<ConnectionScope> get minimalScopes => const [
        ConnectionScope(
          id: 'issues_prs:read',
          labelPt: 'Issues e PRs • Leitura',
          labelEn: 'Issues and PRs • Read',
          descriptionPt: 'Sem código-fonte nem escrita.',
          descriptionEn: 'No source code or write access.',
        ),
      ];

  @override
  Future<Result<ExternalConnection>> connect({
    required bool grantConsent,
    List<String> requestedScopeIds = const [],
  }) async {
    if (simulatedFailure != null) return Error(simulatedFailure!);
    final now = _clock();
    return Ok(
      ExternalConnection(
        provider: provider,
        status: ConnectionStatus.connected,
        scopes: minimalScopes,
        maskedAccount: '@d***',
        lastCheckedAt: now,
        githubRepositories: reposOverride ?? _defaultRepos(),
        recentItems: itemsOverride ?? _defaultItems(now),
      ),
    );
  }

  @override
  Future<Result<List<ExternalItem>>> fetchRecentItems(
    ExternalConnection connection,
  ) async {
    if (simulatedFailure != null) return Error(simulatedFailure!);
    return Ok(itemsOverride ?? _defaultItems(_clock()));
  }

  @override
  Future<Result<List<GithubRepositoryOption>>> listRepositories(
    ExternalConnection connection,
  ) async {
    if (simulatedFailure != null) return Error(simulatedFailure!);
    return Ok(reposOverride ?? _defaultRepos());
  }

  @override
  Future<Result<void>> revoke(ExternalConnection connection) async =>
      const Ok.v();

  List<GithubRepositoryOption> _defaultRepos() => const [
        GithubRepositoryOption(
          id: 'repo-1',
          fullName: 'exemplo/segundamente',
          isPrivate: false,
          selected: true,
          openIssuesCount: 4,
          openPrsCount: 2,
        ),
        GithubRepositoryOption(
          id: 'repo-2',
          fullName: 'exemplo/lumen-desktop',
          isPrivate: true,
          selected: false,
          openIssuesCount: 2,
          openPrsCount: 1,
        ),
      ];

  List<ExternalItem> _defaultItems(DateTime now) => [
        ExternalItem(
          ref: ExternalRef(
            provider: provider,
            accountAlias: 'github-local',
            remoteId: 'pr-42',
            revision: 'r1',
            safeLink: 'https://github.com/exemplo/segundamente/pull/42',
            fetchedAt: now,
          ),
          kind: ExternalItemKind.pullRequest,
          title: 'Revisão solicitada',
          subtitle: 'GitHub • PR 42',
          privatePreview: 'Diff e comentários ficam no GitHub.',
        ),
      ];
}

class FakeGoogleCalendarAdapter extends ExternalProviderAdapter {
  FakeGoogleCalendarAdapter({
    DateTime Function()? clock,
    this.simulatedFailure,
    this.itemsOverride,
  }) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final ConnectionException? simulatedFailure;
  final List<ExternalItem>? itemsOverride;

  @override
  ConnectionProvider get provider => ConnectionProvider.googleCalendar;

  @override
  List<ConnectionScope> get minimalScopes => const [
        ConnectionScope(
          id: 'calendar.readonly',
          labelPt: 'Somente leitura',
          labelEn: 'Read-only',
          descriptionPt: 'Acesso isolado do Gmail. Nunca cria ou apaga eventos.',
          descriptionEn: 'Isolated from Gmail. Never creates or deletes events.',
        ),
      ];

  @override
  Future<Result<ExternalConnection>> connect({
    required bool grantConsent,
    List<String> requestedScopeIds = const [],
  }) async {
    if (simulatedFailure != null) return Error(simulatedFailure!);
    final now = _clock();
    return Ok(
      ExternalConnection(
        provider: provider,
        status: ConnectionStatus.connected,
        scopes: minimalScopes,
        maskedAccount: 'a***@exemplo.com',
        lastCheckedAt: now,
        calendarReadOnlyEnabled: true,
        recentItems: itemsOverride ?? _defaultItems(now),
      ),
    );
  }

  @override
  Future<Result<List<ExternalItem>>> fetchRecentItems(
    ExternalConnection connection,
  ) async {
    if (simulatedFailure != null) return Error(simulatedFailure!);
    return Ok(itemsOverride ?? _defaultItems(_clock()));
  }

  @override
  Future<Result<void>> revoke(ExternalConnection connection) async =>
      const Ok.v();

  List<ExternalItem> _defaultItems(DateTime now) => [
        ExternalItem(
          ref: ExternalRef(
            provider: provider,
            accountAlias: 'calendar-local',
            remoteId: 'evt-900',
            revision: 'v1',
            safeLink: 'https://calendar.google.com/calendar/u/0/r',
            fetchedAt: now,
          ),
          kind: ExternalItemKind.calendarEvent,
          title: 'Revisar pauta',
          subtitle: '09:30 • Somente leitura',
          privatePreview: 'Evento vinculado sem alterar sua agenda.',
        ),
      ];
}
