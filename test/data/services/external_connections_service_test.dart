import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/external_connections_service.dart';
import 'package:memex/domain/models/external_connection.dart';
import 'package:memex/utils/result.dart';

void main() {
  final fixedNow = DateTime.utc(2026, 5, 12, 9, 0);

  group('ExternalConnectionsService', () {
    test('registers all five providers with least-privilege read-only scopes',
        () {
      final service = ExternalConnectionsService.fake(clock: () => fixedNow);

      expect(service.allConnections, hasLength(5));
      for (final conn in service.allConnections) {
        expect(conn.status, ConnectionStatus.disconnected);
        expect(conn.scopes, isNotEmpty);
        expect(conn.scopes.every((s) => s.isReadOnly), isTrue);
        expect(conn.aiExtractionEnabled, isFalse);
      }

      expect(
        service.connectionFor(ConnectionProvider.outlook).scopes.first.id,
        'Mail.ReadBasic',
      );
      expect(
        service.connectionFor(ConnectionProvider.gmail).scopes.first.id,
        'gmail.metadata',
      );
      expect(
        service.connectionFor(ConnectionProvider.googleDrive).scopes.first.id,
        'drive.file',
      );
      expect(
        service.connectionFor(ConnectionProvider.github).scopes.first.id,
        'issues_prs:read',
      );
      expect(
        service
            .connectionFor(ConnectionProvider.googleCalendar)
            .scopes
            .first
            .id,
        'calendar.readonly',
      );
    });

    test('denying consent transitions cleanly to denied without items',
        () async {
      final service = ExternalConnectionsService.fake(clock: () => fixedNow);

      final result = await service.connect(
        ConnectionProvider.gmail,
        grantConsent: false,
      );
      expect(result.isOk, isTrue);
      final conn = result.valueOrThrow;
      expect(conn.status, ConnectionStatus.denied);
      expect(conn.lastFailure, ConnectionFailureKind.denied);
      expect(conn.recentItems, isEmpty);
      expect(conn.maskedAccount, isNull);
    });

    test('surfaces expired and revoked failures on connect and refresh',
        () async {
      final expiredService = ExternalConnectionsService(
        clock: () => fixedNow,
        adapters: {
          ConnectionProvider.outlook: FakeOutlookAdapter(
            clock: () => fixedNow,
            simulatedFailure: const ConnectionException(
              kind: ConnectionFailureKind.expired,
              provider: ConnectionProvider.outlook,
              message: '401 token expired',
            ),
          ),
        },
      );

      final expiredResult = await expiredService.connect(
        ConnectionProvider.outlook,
        grantConsent: true,
      );
      expect(expiredResult.isError, isTrue);
      final expiredConn =
          expiredService.connectionFor(ConnectionProvider.outlook);
      expect(expiredConn.status, ConnectionStatus.expired);
      expect(expiredConn.lastFailure, ConnectionFailureKind.expired);

      final revokedService = ExternalConnectionsService(
        clock: () => fixedNow,
        adapters: {
          ConnectionProvider.github: FakeGithubAdapter(
            clock: () => fixedNow,
            simulatedFailure: const ConnectionException(
              kind: ConnectionFailureKind.revoked,
              provider: ConnectionProvider.github,
              message: 'installation removed',
            ),
          ),
        },
      );

      final revokedResult = await revokedService.connect(
        ConnectionProvider.github,
        grantConsent: true,
      );
      expect(revokedResult.isError, isTrue);
      final revokedConn = revokedService.connectionFor(ConnectionProvider.github);
      expect(revokedConn.status, ConnectionStatus.revoked);
      expect(revokedConn.lastFailure, ConnectionFailureKind.revoked);
    });

    test('proposes task without saving until explicit confirmation and blocks duplicates',
        () async {
      final service = ExternalConnectionsService.fake(clock: () => fixedNow);
      await service.connect(ConnectionProvider.github, grantConsent: true);
      final item =
          service.connectionFor(ConnectionProvider.github).recentItems.first;

      final proposalResult = service.proposeTask(item);
      expect(proposalResult.isOk, isTrue);
      final proposal = proposalResult.valueOrThrow;
      expect(proposal.confirmed, isFalse);
      expect(proposal.isDuplicate, isFalse);
      // Not saved until user confirms.
      expect(service.confirmedTasks, isEmpty);

      final confirmResult = service.confirmTaskProposal(proposal);
      expect(confirmResult.isOk, isTrue);
      expect(service.confirmedTasks, hasLength(1));
      expect(service.confirmedTasks.first.confirmed, isTrue);

      // Re-proposing flags as duplicate and confirming again fails cleanly.
      final dupProposal = service.proposeTask(item).valueOrThrow;
      expect(dupProposal.isDuplicate, isTrue);
      final dupConfirm = service.confirmTaskProposal(dupProposal);
      expect(dupConfirm.isError, isTrue);
      expect(
        (dupConfirm as Error).error,
        isA<ConnectionException>()
            .having((e) => e.kind, 'kind', ConnectionFailureKind.duplicate),
      );
      expect(service.confirmedTasks, hasLength(1));
    });

    test('refuses removed external items from becoming tasks', () {
      final service = ExternalConnectionsService.fake(clock: () => fixedNow);
      final removedItem = ExternalItem(
        ref: ExternalRef(
          provider: ConnectionProvider.outlook,
          accountAlias: 'outlook-local',
          remoteId: 'msg-removed',
          revision: 'v1',
          safeLink: 'https://outlook.office.com/mail/id/msg-removed',
          fetchedAt: fixedNow,
        ),
        kind: ExternalItemKind.email,
        title: 'Mensagem apagada',
        subtitle: 'Removida no servidor',
        isRemoved: true,
      );

      final result = service.proposeTask(removedItem);
      expect(result.isError, isTrue);
      expect(
        (result as Error).error,
        isA<ConnectionException>()
            .having((e) => e.kind, 'kind', ConnectionFailureKind.itemRemoved),
      );
    });

    test('disconnect clears remote cache while preserving confirmed local tasks',
        () async {
      final service = ExternalConnectionsService.fake(clock: () => fixedNow);
      await service.connect(ConnectionProvider.gmail, grantConsent: true);
      service.authorizeLocalRead(ConnectionProvider.gmail, enabled: true);

      final item =
          service.connectionFor(ConnectionProvider.gmail).recentItems.first;
      final proposal = service.proposeTask(item).valueOrThrow;
      service.confirmTaskProposal(proposal);

      final disconnected =
          (await service.disconnect(ConnectionProvider.gmail)).valueOrThrow;
      expect(disconnected.status, ConnectionStatus.disconnected);
      expect(disconnected.maskedAccount, isNull);
      expect(disconnected.recentItems, isEmpty);
      expect(disconnected.readAuthorized, isFalse);
      expect(disconnected.localTasksPreserved, 1);
      expect(service.confirmedTasks, hasLength(1));
    });

    test('handles Drive single-file linking, duplicate and revoked URI',
        () async {
      final service = ExternalConnectionsService.fake(clock: () => fixedNow);
      await service.connect(
        ConnectionProvider.googleDrive,
        grantConsent: true,
      );
      final files = (await service.loadAvailableDriveFiles()).valueOrThrow;
      expect(files, hasLength(2));

      // First file is already linked on connect -> duplicate.
      final dupLink = service.linkDriveFile(files.first);
      expect(dupLink.isError, isTrue);
      expect(
        (dupLink as Error).error,
        isA<ConnectionException>()
            .having((e) => e.kind, 'kind', ConnectionFailureKind.duplicate),
      );

      // Linking second file succeeds.
      final okLink = service.linkDriveFile(files[1]);
      expect(okLink.isOk, isTrue);
      expect(okLink.valueOrThrow.linkedDriveFiles, hasLength(2));

      // Revoked URI fails cleanly.
      final revokedLink = service.linkDriveFile(
        const DriveFileEntry(
          id: 'drv-revoked',
          name: 'Revogado.pdf',
          mimeType: 'application/pdf',
          modifiedLabel: 'Hoje',
          isRevoked: true,
        ),
      );
      expect(revokedLink.isError, isTrue);
      expect(
        service.connectionFor(ConnectionProvider.googleDrive).status,
        ConnectionStatus.revoked,
      );
    });

    test('toggles GitHub selected repositories and Google Calendar read-only switch',
        () async {
      final service = ExternalConnectionsService.fake(clock: () => fixedNow);

      await service.connect(ConnectionProvider.github, grantConsent: true);
      final initialRepos =
          service.connectionFor(ConnectionProvider.github).githubRepositories;
      expect(initialRepos[1].selected, isFalse);

      service.toggleGithubRepository(initialRepos[1].id);
      expect(
        service
            .connectionFor(ConnectionProvider.github)
            .githubRepositories[1]
            .selected,
        isTrue,
      );

      final enabledCal =
          (await service.setCalendarReadOnlyEnabled(true)).valueOrThrow;
      expect(enabledCal.isConnected, isTrue);
      expect(enabledCal.calendarReadOnlyEnabled, isTrue);

      final disabledCal =
          (await service.setCalendarReadOnlyEnabled(false)).valueOrThrow;
      expect(disabledCal.calendarReadOnlyEnabled, isFalse);
    });
  });
}
