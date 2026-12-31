import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/external_connections_service.dart';
import 'package:memex/domain/models/external_connection.dart';
import 'package:memex/ui/connections/connections_l10n.dart';
import 'package:memex/ui/connections/view_models/connections_viewmodel.dart';
import 'package:memex/ui/connections/widgets/connections_screen.dart';
import 'package:memex/ui/horizonte/motion/horizonte_gestos.dart';
import 'package:memex/ui/horizonte/motion/horizonte_palco_patterns.dart';

Widget _wrapScreen({
  required ConnectionsViewModel viewModel,
  bool disableAnimations = false,
  bool isPt = true,
}) {
  return MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: ConnectionsScreen(
        viewModel: viewModel,
        strings: ConnectionsStrings(isPt: isPt),
      ),
    ),
  );
}

void main() {
  final fixedNow = DateTime.utc(2026, 5, 12, 9, 0);

  group('ConnectionsScreen (V3-08)', () {
    testWidgets('08-08 renders all five providers in the index view',
        (tester) async {
      final vm = ConnectionsViewModel(
        service: ExternalConnectionsService.fake(clock: () => fixedNow),
      );
      await tester.pumpWidget(_wrapScreen(viewModel: vm));

      expect(find.byKey(const ValueKey<String>('conn_index_view')),
          findsOneWidget);
      expect(find.byKey(const ValueKey<String>('conn_tile_outlook')),
          findsOneWidget);
      expect(find.byKey(const ValueKey<String>('conn_tile_gmail')),
          findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('conn_tile_googleDrive')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey<String>('conn_tile_github')),
          findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('conn_tile_googleCalendar')),
        findsOneWidget,
      );
    });

    testWidgets(
        '08-05 Gmail deny and connect with PrivacyCurtain (08-01/08-02)',
        (tester) async {
      final vm = ConnectionsViewModel(
        service: ExternalConnectionsService.fake(clock: () => fixedNow),
      );
      await tester
          .pumpWidget(_wrapScreen(viewModel: vm, disableAnimations: true));

      await tester.tap(find.byKey(const ValueKey<String>('conn_tile_gmail')));
      await tester.pumpAndSettle();

      // Deny consent first.
      await tester.tap(find.byKey(const ValueKey<String>('conn_deny_gmail')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('conn_failure_denied')),
          findsOneWidget);

      // Connect explicitly.
      await tester
          .tap(find.byKey(const ValueKey<String>('conn_connect_gmail')));
      await tester.pumpAndSettle();
      expect(find.text('Acesso concedido'), findsOneWidget);

      // PrivacyCurtain starts obscured.
      final curtainBefore =
          tester.widget<PrivacyCurtain>(find.byType(PrivacyCurtain).first);
      expect(curtainBefore.obscured, isTrue);

      // Authorize local reading lifts PrivacyCurtain.
      await tester
          .tap(find.byKey(const ValueKey<String>('conn_authorize_read_btn')));
      await tester.pumpAndSettle();
      final curtainAfter =
          tester.widget<PrivacyCurtain>(find.byType(PrivacyCurtain).first);
      expect(curtainAfter.obscured, isFalse);
    });

    testWidgets('08-03 Drive picker links an additional file', (tester) async {
      // Phone height: the large title takes one more line than the old bar.
      tester.view.physicalSize = const Size(2400, 2300);
      addTearDown(tester.view.reset);
      final vm = ConnectionsViewModel(
        service: ExternalConnectionsService.fake(clock: () => fixedNow),
      );
      await tester
          .pumpWidget(_wrapScreen(viewModel: vm, disableAnimations: true));

      await tester
          .tap(find.byKey(const ValueKey<String>('conn_tile_googleDrive')));
      await tester.pumpAndSettle();
      await tester
          .tap(find.byKey(const ValueKey<String>('conn_connect_googleDrive')));
      await tester.pumpAndSettle();

      await tester
          .tap(find.byKey(const ValueKey<String>('drive_open_picker_btn')));
      await tester.pumpAndSettle();
      final file2 = find.byKey(const ValueKey<String>('drive_file_drv-2'));
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
      await tester.pumpAndSettle();
      await tester.tap(file2);
      await tester.pumpAndSettle();

      expect(
        vm
            .connectionFor(ConnectionProvider.googleDrive)
            .linkedDriveFiles
            .any((f) => f.id == 'drv-2'),
        isTrue,
      );
      expect(find.text('Notas do encontro.md'), findsOneWidget);
    });

    testWidgets(
        '08-04 GitHub repo selector and 08-09 task proposal confirmation + duplicate guard',
        (tester) async {
      // Phone height: the large title takes one more line than the old bar.
      tester.view.physicalSize = const Size(2400, 2300);
      addTearDown(tester.view.reset);
      final vm = ConnectionsViewModel(
        service: ExternalConnectionsService.fake(clock: () => fixedNow),
      );
      await tester
          .pumpWidget(_wrapScreen(viewModel: vm, disableAnimations: true));

      await tester.tap(find.byKey(const ValueKey<String>('conn_tile_github')));
      await tester.pumpAndSettle();
      await tester
          .tap(find.byKey(const ValueKey<String>('conn_connect_github')));
      await tester.pumpAndSettle();

      // Toggle second repository.
      await tester
          .tap(find.byKey(const ValueKey<String>('github_repo_repo-2')));
      await tester.pumpAndSettle();
      expect(
        vm
            .connectionFor(ConnectionProvider.github)
            .githubRepositories[1]
            .selected,
        isTrue,
      );

      // Propose task (unconfirmed).
      final proposeBtn =
          find.byKey(const ValueKey<String>('ext_item_propose_pr-42'));
      await tester.scrollUntilVisible(
        proposeBtn,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(proposeBtn);
      await tester.pumpAndSettle();
      await tester.tap(proposeBtn);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('conn_proposal_review')),
        findsOneWidget,
      );
      expect(vm.confirmedTasks, isEmpty);

      // Confirm task creation.
      final confirmKey =
          find.byKey(const ValueKey<String>('conn_proposal_confirm_btn'));
      await tester.scrollUntilVisible(
        confirmKey,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(confirmKey);
      await tester.pumpAndSettle();
      expect(vm.confirmedTasks, hasLength(1));

      // Re-proposing shows duplicate badge and disables confirm button.
      await tester.scrollUntilVisible(
        proposeBtn,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(proposeBtn);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        confirmKey,
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      final confirmBtn = tester.widget<FilledButton>(confirmKey);
      expect(confirmBtn.onPressed, isNull);
    });

    testWidgets(
        '08-07 disconnect shows LockLatch and preserves confirmed tasks',
        (tester) async {
      final vm = ConnectionsViewModel(
        service: ExternalConnectionsService.fake(clock: () => fixedNow),
      );
      await vm.connect(ConnectionProvider.outlook, grantConsent: true);
      final item =
          vm.connectionFor(ConnectionProvider.outlook).recentItems.first;
      vm.proposeTask(item);
      vm.confirmPendingProposal();
      vm.selectProvider(ConnectionProvider.outlook);

      await tester
          .pumpWidget(_wrapScreen(viewModel: vm, disableAnimations: true));

      await tester
          .tap(find.byKey(const ValueKey<String>('conn_open_disconnect_btn')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('conn_disconnect_panel')),
        findsOneWidget,
      );
      expect(find.byType(LockLatch), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('conn_confirm_disconnect_btn')),
      );
      await tester.pumpAndSettle();

      expect(vm.connectionFor(ConnectionProvider.outlook).isConnected, isFalse);
      expect(
        find.byKey(const ValueKey<String>('conn_local_preserved_note')),
        findsOneWidget,
      );
    });

    testWidgets('08-10 Google Calendar read-only switch connects and toggles',
        (tester) async {
      final vm = ConnectionsViewModel(
        service: ExternalConnectionsService.fake(clock: () => fixedNow),
      );
      await tester
          .pumpWidget(_wrapScreen(viewModel: vm, disableAnimations: true));

      await tester
          .tap(find.byKey(const ValueKey<String>('conn_tile_googleCalendar')));
      await tester.pumpAndSettle();

      final toggle =
          find.byKey(const ValueKey<String>('calendar_readonly_switch'));
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();

      expect(
        vm
            .connectionFor(ConnectionProvider.googleCalendar)
            .calendarReadOnlyEnabled,
        isTrue,
      );
    });

    testWidgets('08-09 removed item disables propose task button',
        (tester) async {
      final service = ExternalConnectionsService(
        clock: () => fixedNow,
        adapters: {
          ConnectionProvider.outlook: FakeOutlookAdapter(
            clock: () => fixedNow,
            itemsOverride: [
              ExternalItem(
                ref: ExternalRef(
                  provider: ConnectionProvider.outlook,
                  accountAlias: 'outlook-local',
                  remoteId: 'msg-del',
                  revision: 'v1',
                  safeLink: 'https://outlook.office.com/mail/id/msg-del',
                  fetchedAt: fixedNow,
                ),
                kind: ExternalItemKind.email,
                title: 'E-mail removido',
                subtitle: 'Origem não encontrada',
                isRemoved: true,
              ),
            ],
          ),
        },
      );
      final vm = ConnectionsViewModel(service: service);
      await vm.connect(ConnectionProvider.outlook, grantConsent: true);
      vm.selectProvider(ConnectionProvider.outlook);

      await tester
          .pumpWidget(_wrapScreen(viewModel: vm, disableAnimations: true));

      expect(find.text('Item removido na origem'), findsOneWidget);
      final btn = tester.widget<OutlinedButton>(
        find.byKey(const ValueKey<String>('ext_item_propose_msg-del')),
      );
      expect(btn.onPressed, isNull);
    });
  });
}
