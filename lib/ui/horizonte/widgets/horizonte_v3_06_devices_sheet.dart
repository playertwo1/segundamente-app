import 'package:flutter/material.dart';
import 'package:memex/ui/horizonte/motion/horizonte_gestos_extra.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/utils/user_storage.dart';

bool _isPt() {
  try {
    return UserStorage.l10n.localeName.toLowerCase().startsWith('pt');
  } catch (_) {
    return true;
  }
}

/// 06-02 · Dispositivos (*Eco entre aparelhos*).
///
/// Shows the authorized desktop using factual sync information (last exchange
/// time and pending queue count) without faking an "online" indicator.
class HorizonteAuthorizedDeviceCard extends StatelessWidget {
  const HorizonteAuthorizedDeviceCard({
    super.key,
    required this.deviceName,
    required this.lastExchangeLabel,
    required this.pendingChanges,
    required this.bridgeState,
    required this.isOffline,
    required this.onReviewAccess,
    this.onReconnect,
  });

  final String deviceName;
  final String lastExchangeLabel;
  final int pendingChanges;
  final TraversalState bridgeState;
  final bool isOffline;
  final VoidCallback onReviewAccess;
  final VoidCallback? onReconnect;

  @override
  Widget build(BuildContext context) {
    final pt = _isPt();
    final queueText = pendingChanges == 1
        ? (pt ? '1 alteração na fila' : '1 change queued')
        : (pt
            ? '$pendingChanges alterações na fila'
            : '$pendingChanges changes queued');

    return Semantics(
      container: true,
      label: '$deviceName. $lastExchangeLabel. $queueText.',
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: HorizonteTokens.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: HorizonteTokens.divider),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              deviceName,
              style: HorizonteTokens.displayStyle(fontSize: 20),
            ),
            const SizedBox(height: 6),
            Text(
              lastExchangeLabel,
              style: const TextStyle(
                fontSize: 13,
                color: HorizonteTokens.muted,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              queueText,
              key: const ValueKey<String>('v3_06_device_queue_count'),
              style: TextStyle(
                fontSize: 13,
                color: pendingChanges > 0
                    ? HorizonteTokens.copper
                    : HorizonteTokens.muted,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 12),
            TraversalBridge(
              state: bridgeState,
              sourceLabel: pt ? 'Celular' : 'Phone',
              targetLabel: pt ? 'Notebook' : 'Laptop',
            ),
            const SizedBox(height: 14),
            if (isOffline && onReconnect != null)
              FilledButton.icon(
                key: const ValueKey<String>('v3_06_device_reconnect'),
                onPressed: onReconnect,
                style: FilledButton.styleFrom(
                  backgroundColor: HorizonteTokens.copper,
                  foregroundColor: HorizonteTokens.inkDark,
                  minimumSize: const Size.fromHeight(48),
                ),
                icon: const Icon(Icons.sync_problem_rounded),
                label: Text(pt ? 'Reconectar' : 'Reconnect'),
              )
            else
              OutlinedButton.icon(
                key: const ValueKey<String>('v3_06_device_review_access'),
                onPressed: onReviewAccess,
                style: OutlinedButton.styleFrom(
                  foregroundColor: HorizonteTokens.ivory,
                  side: const BorderSide(color: HorizonteTokens.divider),
                  minimumSize: const Size.fromHeight(48),
                ),
                icon: const Icon(Icons.verified_user_outlined),
                label: Text(pt ? 'Revisar acesso' : 'Review access'),
              ),
          ],
        ),
      ),
    );
  }
}

/// 06-03 · Confirmar vínculo (*Eco entre aparelhos*).
///
/// Requires explicit confirmation of the verification code shown on both
/// screens before binding a desktop device. Respects D-088/089 (no screen
/// mirroring, CLI bridge, or sensitive desktop authorization on phone).
class HorizonteConfirmPairingSheet extends StatelessWidget {
  const HorizonteConfirmPairingSheet({
    super.key,
    required this.deviceName,
    required this.verificationCode,
    required this.expiryLabel,
    this.isOffline = false,
    required this.onConfirm,
    required this.onCancel,
    this.onReconnect,
  });

  final String deviceName;
  final String verificationCode;
  final String expiryLabel;
  final bool isOffline;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;
  final VoidCallback? onReconnect;

  @override
  Widget build(BuildContext context) {
    final pt = _isPt();
    final scopeNote = pt
        ? 'Sem espelhamento, ponte de terminal ou autorização sensível no celular.'
        : 'No screen mirroring, CLI bridge, or sensitive authorization on phone.';

    return Semantics(
      container: true,
      label: pt
          ? 'Confirmar vínculo com $deviceName. Código $verificationCode.'
          : 'Confirm pairing with $deviceName. Code $verificationCode.',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              deviceName,
              style: HorizonteTokens.displayStyle(fontSize: 22),
            ),
            const SizedBox(height: 6),
            Text(
              pt
                  ? 'Confira o código nas duas telas'
                  : 'Match the code on both screens',
              style: const TextStyle(
                fontSize: 14,
                color: HorizonteTokens.muted,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
              decoration: BoxDecoration(
                color: HorizonteTokens.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: HorizonteTokens.copper),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    verificationCode,
                    key: const ValueKey<String>('v3_06_pairing_code'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 28,
                      letterSpacing: 4,
                      fontWeight: FontWeight.w700,
                      color: HorizonteTokens.ivory,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    expiryLabel,
                    style: const TextStyle(
                      fontSize: 12,
                      color: HorizonteTokens.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              scopeNote,
              key: const ValueKey<String>('v3_06_pairing_scope_note'),
              style: const TextStyle(
                fontSize: 12,
                color: HorizonteTokens.muted,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 18),
            if (isOffline && onReconnect != null)
              FilledButton(
                key: const ValueKey<String>('v3_06_pairing_reconnect'),
                onPressed: onReconnect,
                style: FilledButton.styleFrom(
                  backgroundColor: HorizonteTokens.copper,
                  foregroundColor: HorizonteTokens.inkDark,
                  minimumSize: const Size.fromHeight(48),
                ),
                child: Text(pt ? 'Reconectar' : 'Reconnect'),
              )
            else
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const ValueKey<String>('v3_06_pairing_cancel'),
                      onPressed: onCancel,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: HorizonteTokens.ivory,
                        side: const BorderSide(color: HorizonteTokens.divider),
                        minimumSize: const Size.fromHeight(48),
                      ),
                      child: Text(pt ? 'Cancelar' : 'Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      key: const ValueKey<String>('v3_06_pairing_confirm'),
                      onPressed: onConfirm,
                      style: FilledButton.styleFrom(
                        backgroundColor: HorizonteTokens.copper,
                        foregroundColor: HorizonteTokens.inkDark,
                        minimumSize: const Size.fromHeight(48),
                      ),
                      child: Text(pt ? 'Confirmar aparelho' : 'Confirm device'),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

Future<void> showHorizonteConfirmPairingSheet({
  required BuildContext context,
  required String deviceName,
  required String verificationCode,
  required String expiryLabel,
  bool isOffline = false,
  required VoidCallback onConfirm,
  required VoidCallback onCancel,
  VoidCallback? onReconnect,
}) {
  return showHorizonteSuggestionSheet<void>(
    context: context,
    builder: (sheetContext) => SafeArea(
      child: HorizonteConfirmPairingSheet(
        deviceName: deviceName,
        verificationCode: verificationCode,
        expiryLabel: expiryLabel,
        isOffline: isOffline,
        onConfirm: () {
          Navigator.of(sheetContext).pop();
          onConfirm();
        },
        onCancel: () {
          Navigator.of(sheetContext).pop();
          onCancel();
        },
        onReconnect: onReconnect == null
            ? null
            : () {
                Navigator.of(sheetContext).pop();
                onReconnect();
              },
      ),
    ),
  );
}
