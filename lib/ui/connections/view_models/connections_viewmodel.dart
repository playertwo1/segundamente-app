import 'package:flutter/foundation.dart';
import 'package:memex/data/services/external_connections_service.dart';
import 'package:memex/domain/models/external_connection.dart';
import 'package:memex/utils/result.dart';

/// ViewModel for V3-08 progressive connections (08-01 through 08-10).
///
/// Follows MVVM + Provider: no dependency on `BuildContext` or widgets.
/// Uses `Result` from [ExternalConnectionsService] without raw try/catch.
class ConnectionsViewModel extends ChangeNotifier {
  ConnectionsViewModel({required ExternalConnectionsService service})
      : _service = service;

  final ExternalConnectionsService _service;

  ConnectionProvider? _selectedProvider;
  ConnectionProvider? _busyProvider;
  ExternalTaskProposal? _pendingProposal;
  List<DriveFileEntry> _availableDriveFiles = const [];
  bool _drivePickerOpen = false;
  bool _disconnectConfirmOpen = false;
  ConnectionFailureKind? _lastFailureKind;
  String? _lastMessage;

  List<ExternalConnection> get connections => _service.allConnections;

  ConnectionProvider? get selectedProvider => _selectedProvider;

  ExternalConnection? get selectedConnection => _selectedProvider == null
      ? null
      : _service.connectionFor(_selectedProvider!);

  ConnectionProvider? get busyProvider => _busyProvider;

  ExternalTaskProposal? get pendingProposal => _pendingProposal;

  List<ExternalTaskProposal> get confirmedTasks => _service.confirmedTasks;

  List<DriveFileEntry> get availableDriveFiles => _availableDriveFiles;

  bool get drivePickerOpen => _drivePickerOpen;

  bool get disconnectConfirmOpen => _disconnectConfirmOpen;

  ConnectionFailureKind? get lastFailureKind => _lastFailureKind;

  String? get lastMessage => _lastMessage;

  ExternalConnection connectionFor(ConnectionProvider provider) =>
      _service.connectionFor(provider);

  void selectProvider(ConnectionProvider provider) {
    _selectedProvider = provider;
    _drivePickerOpen = false;
    _disconnectConfirmOpen = false;
    _lastFailureKind = _service.connectionFor(provider).lastFailure;
    _lastMessage = null;
    notifyListeners();
  }

  void clearSelection() {
    _selectedProvider = null;
    _drivePickerOpen = false;
    _disconnectConfirmOpen = false;
    _lastFailureKind = null;
    _lastMessage = null;
    notifyListeners();
  }

  void openDisconnectConfirm() {
    _disconnectConfirmOpen = true;
    notifyListeners();
  }

  void closeDisconnectConfirm() {
    _disconnectConfirmOpen = false;
    notifyListeners();
  }

  /// Connects [provider] with explicit user consent (08-05, 08-06, etc.).
  Future<void> connect(
    ConnectionProvider provider, {
    required bool grantConsent,
  }) async {
    _busyProvider = provider;
    _lastMessage = null;
    notifyListeners();

    final result = await _service.connect(
      provider,
      grantConsent: grantConsent,
    );
    _busyProvider = null;
    result.when(
      onOk: (conn) {
        _lastFailureKind = conn.lastFailure;
        _lastMessage = conn.lastFailureMessage;
      },
      onError: (err, _) {
        _lastFailureKind = err is ConnectionException
            ? err.kind
            : ConnectionFailureKind.unknown;
        _lastMessage = err.toString();
      },
    );
    notifyListeners();
  }

  /// Refreshes recent items from [provider] (08-01).
  Future<void> refreshItems(ConnectionProvider provider) async {
    _busyProvider = provider;
    notifyListeners();

    final result = await _service.refreshItems(provider);
    _busyProvider = null;
    result.when(
      onOk: (conn) {
        _lastFailureKind = conn.lastFailure;
        _lastMessage = null;
      },
      onError: (err, _) {
        _lastFailureKind = err is ConnectionException
            ? err.kind
            : ConnectionFailureKind.unknown;
        _lastMessage = err.toString();
      },
    );
    notifyListeners();
  }

  /// Toggles explicit reading authorization (lifts or closes PrivacyCurtain, 08-02).
  void setReadAuthorized(ConnectionProvider provider, {required bool enabled}) {
    final result = _service.authorizeLocalRead(provider, enabled: enabled);
    result.when(
      onOk: (_) {
        _lastFailureKind = null;
      },
      onError: (err, _) {
        _lastFailureKind = err is ConnectionException
            ? err.kind
            : ConnectionFailureKind.unknown;
      },
    );
    notifyListeners();
  }

  /// Toggles optional AI extraction (off by default, 08-02).
  void setAiExtractionEnabled(
    ConnectionProvider provider, {
    required bool enabled,
  }) {
    _service.setAiExtractionEnabled(provider, enabled: enabled);
    notifyListeners();
  }

  /// Opens the single-file Drive picker list (08-03).
  Future<void> openDrivePicker() async {
    _busyProvider = ConnectionProvider.googleDrive;
    notifyListeners();

    final result = await _service.loadAvailableDriveFiles();
    _busyProvider = null;
    result.when(
      onOk: (files) {
        _availableDriveFiles = files;
        _drivePickerOpen = true;
        _lastFailureKind = null;
      },
      onError: (err, _) {
        _lastFailureKind = err is ConnectionException
            ? err.kind
            : ConnectionFailureKind.unknown;
      },
    );
    notifyListeners();
  }

  void closeDrivePicker() {
    _drivePickerOpen = false;
    notifyListeners();
  }

  void linkDriveFile(DriveFileEntry file) {
    final result = _service.linkDriveFile(file);
    result.when(
      onOk: (_) {
        _drivePickerOpen = false;
        _lastFailureKind = null;
        _lastMessage = null;
      },
      onError: (err, _) {
        _lastFailureKind = err is ConnectionException
            ? err.kind
            : ConnectionFailureKind.unknown;
        _lastMessage = err.toString();
      },
    );
    notifyListeners();
  }

  /// Toggles a repository for scoped GitHub App selection (08-04).
  void toggleGithubRepository(String repoId) {
    _service.toggleGithubRepository(repoId);
    notifyListeners();
  }

  /// Toggles read-only Google Calendar access (08-10).
  Future<void> toggleCalendarReadOnly(bool enabled) async {
    _busyProvider = ConnectionProvider.googleCalendar;
    notifyListeners();

    final result = await _service.setCalendarReadOnlyEnabled(enabled);
    _busyProvider = null;
    result.when(
      onOk: (conn) {
        _lastFailureKind = conn.lastFailure;
      },
      onError: (err, _) {
        _lastFailureKind = err is ConnectionException
            ? err.kind
            : ConnectionFailureKind.unknown;
      },
    );
    notifyListeners();
  }

  /// Revokes and disconnects [provider] while preserving confirmed local tasks (08-07).
  Future<void> disconnect(ConnectionProvider provider) async {
    _busyProvider = provider;
    notifyListeners();

    final result = await _service.disconnect(provider);
    _busyProvider = null;
    _disconnectConfirmOpen = false;
    result.when(
      onOk: (_) {
        _lastFailureKind = null;
        _lastMessage = null;
      },
      onError: (err, _) {
        _lastFailureKind = err is ConnectionException
            ? err.kind
            : ConnectionFailureKind.unknown;
      },
    );
    notifyListeners();
  }

  /// Proposes a local task from an external item without saving it (08-09).
  void proposeTask(ExternalItem item) {
    final result = _service.proposeTask(item);
    result.when(
      onOk: (proposal) {
        _pendingProposal = proposal;
        _lastFailureKind =
            proposal.isDuplicate ? ConnectionFailureKind.duplicate : null;
        _lastMessage = null;
      },
      onError: (err, _) {
        _pendingProposal = null;
        _lastFailureKind = err is ConnectionException
            ? err.kind
            : ConnectionFailureKind.unknown;
        _lastMessage = err.toString();
      },
    );
    notifyListeners();
  }

  /// Explicitly confirms and saves the pending task proposal (08-09).
  void confirmPendingProposal() {
    final proposal = _pendingProposal;
    if (proposal == null) return;

    final result = _service.confirmTaskProposal(proposal);
    result.when(
      onOk: (_) {
        _pendingProposal = null;
        _lastFailureKind = null;
        _lastMessage = null;
      },
      onError: (err, _) {
        _pendingProposal = null;
        _lastFailureKind = err is ConnectionException
            ? err.kind
            : ConnectionFailureKind.unknown;
        _lastMessage = err.toString();
      },
    );
    notifyListeners();
  }

  void dismissProposal() {
    _pendingProposal = null;
    notifyListeners();
  }
}
