import 'package:memex/domain/models/external_connection.dart';
import 'package:memex/utils/user_storage.dart';

/// Local EN/PT string helper for the V3-08 Connections module.
///
/// Keeps UI copy scoped to `lib/ui/connections/` without touching global ARB
/// files.
class ConnectionsStrings {
  const ConnectionsStrings({required this.isPt});

  factory ConnectionsStrings.current() {
    try {
      return ConnectionsStrings(
        isPt: UserStorage.l10n.localeName.toLowerCase().startsWith('pt'),
      );
    } catch (_) {
      return const ConnectionsStrings(isPt: true);
    }
  }

  final bool isPt;

  String get screenTitle => isPt ? 'Contas e arquivos' : 'Accounts and files';
  String get chooseService => isPt ? 'Escolher serviço' : 'Choose service';
  String get backToIndex => isPt ? 'Voltar para conexões' : 'Back to connections';
  String get groupMail => isPt ? 'Outlook e Gmail' : 'Outlook and Gmail';
  String get groupFilesCode => isPt ? 'Drive e GitHub' : 'Drive and GitHub';
  String get groupCalendar => isPt ? 'Google Agenda' : 'Google Calendar';

  // Status labels
  String statusLabel(ConnectionStatus status) => switch (status) {
        ConnectionStatus.disconnected => isPt ? 'Desconectado' : 'Disconnected',
        ConnectionStatus.awaitingConsent =>
          isPt ? 'Aguardando revisão' : 'Awaiting review',
        ConnectionStatus.connected =>
          isPt ? 'Acesso concedido' : 'Access granted',
        ConnectionStatus.denied =>
          isPt ? 'Acesso não concedido' : 'Access not granted',
        ConnectionStatus.expired => isPt ? 'Acesso expirado' : 'Access expired',
        ConnectionStatus.revoked => isPt ? 'Acesso revogado' : 'Access revoked',
        ConnectionStatus.offline => isPt ? 'Sem conexão' : 'Offline',
      };

  String providerName(ConnectionProvider provider) => switch (provider) {
        ConnectionProvider.outlook => 'Outlook',
        ConnectionProvider.gmail => 'Gmail',
        ConnectionProvider.googleDrive => 'Google Drive',
        ConnectionProvider.github => 'GitHub',
        ConnectionProvider.googleCalendar =>
          isPt ? 'Google Agenda' : 'Google Calendar',
      };

  String providerSummary(ConnectionProvider provider) => switch (provider) {
        ConnectionProvider.outlook => isPt
            ? 'Assuntos e remetentes • Sem corpo'
            : 'Subjects and senders • No body',
        ConnectionProvider.gmail => isPt
            ? 'Cabeçalhos de e-mail • Sem envio'
            : 'Email headers • No send',
        ConnectionProvider.googleDrive => isPt
            ? 'Só vincular referência'
            : 'Link reference only',
        ConnectionProvider.github => isPt
            ? 'Issues e PRs • Leitura'
            : 'Issues and PRs • Read-only',
        ConnectionProvider.googleCalendar => isPt
            ? 'Somente leitura • Isolado do Gmail'
            : 'Read-only • Isolated from Gmail',
      };

  // 08-01 Conta conectada
  String get accessGranted => isPt ? 'Acesso concedido' : 'Access granted';
  String get lastCheckNow =>
      isPt ? 'Última consulta • Agora' : 'Last checked • Just now';
  String get lastCheckPending =>
      isPt ? 'Ainda não consultado' : 'Not checked yet';
  String get seeRecentItems => isPt ? 'Ver itens recentes' : 'View recent items';
  String get reviewAccess => isPt ? 'Rever acesso' : 'Review access';
  String get removeConnection => isPt ? 'Remover conexão' : 'Remove connection';

  // 08-02 Revisar acesso (PrivacyCurtain)
  String get destinationOnDevice =>
      isPt ? 'Destino • Neste aparelho' : 'Destination • On this device';
  String get selectedItemOnly =>
      isPt ? 'Somente item escolhido' : 'Selected item only';
  String get aiDisabled => isPt ? 'IA desativada' : 'AI disabled';
  String get aiEnabled => isPt ? 'IA autorizada' : 'AI authorized';
  String get authorizeRead => isPt ? 'Autorizar leitura' : 'Authorize reading';
  String get hidePreview => isPt ? 'Ocultar prévia' : 'Hide preview';
  String get privacyCurtainLabel => isPt
      ? 'Prévia protegida até autorizar leitura'
      : 'Preview protected until reading is authorized';

  // 08-03 Google Drive
  String get selectFile => isPt ? 'Selecionar arquivo' : 'Select file';
  String get openPicker => isPt ? 'Abrir seletor' : 'Open picker';
  String get onlyLinkReference =>
      isPt ? 'Só vincular referência' : 'Link reference only';
  String get linkedFilesTitle =>
      isPt ? 'Arquivos vinculados' : 'Linked files';

  // 08-04 GitHub
  String get selectedRepos =>
      isPt ? 'Repositórios selecionados' : 'Selected repositories';
  String get chooseRepos =>
      isPt ? 'Escolher repositórios' : 'Choose repositories';
  String get noSourceCode =>
      isPt ? 'Sem código-fonte' : 'No source code';

  // 08-05 Gmail & 08-06 Outlook
  String get connectGmail => isPt ? 'Conectar Gmail' : 'Connect Gmail';
  String get connectOutlook => isPt ? 'Conectar conta' : 'Connect account';
  String get denyAccess => isPt ? 'Agora não' : 'Not now';
  String get minimalScopeNote => isPt
      ? 'Escopo mínimo com leitura explícita'
      : 'Minimal scope with explicit reading';

  // 08-07 Desconectar
  String disconnectTitle(ConnectionProvider provider) => isPt
      ? '${providerName(provider)} neste aparelho'
      : '${providerName(provider)} on this device';
  String get clearLocalCache =>
      isPt ? 'Remover cache local' : 'Clear local cache';
  String get keepConfirmedTasks =>
      isPt ? 'Manter tarefas confirmadas' : 'Keep confirmed tasks';
  String disconnectAction(ConnectionProvider provider) => isPt
      ? 'Desconectar ${providerName(provider)}'
      : 'Disconnect ${providerName(provider)}';
  String get disconnectedState => isPt ? 'Desconectado' : 'Disconnected';
  String get connectedState => isPt ? 'Conectado' : 'Connected';
  String preservedTasksCount(int count) => isPt
      ? '$count tarefa(s) confirmada(s) preservada(s)'
      : '$count confirmed task(s) preserved';

  // 08-09 Item externo
  String get proposeTask => isPt ? 'Propor tarefa' : 'Propose task';
  String get confirmTask => isPt ? 'Confirmar criação' : 'Confirm creation';
  String get cancel => isPt ? 'Cancelar' : 'Cancel';
  String get proposalSheetTitle =>
      isPt ? 'Criar tarefa local?' : 'Create local task?';
  String get proposalReviewHint => isPt
      ? 'Nada é salvo sem sua confirmação explícita.'
      : 'Nothing is saved without your explicit confirmation.';
  String get itemRemovedBadge =>
      isPt ? 'Item removido na origem' : 'Item removed at source';
  String get duplicateBadge =>
      isPt ? 'Já vinculada a uma tarefa' : 'Already linked to a task';

  // 08-10 Google Agenda
  String get linkedCalendar =>
      isPt ? 'Calendário vinculado' : 'Linked calendar';
  String get readOnlyLabel => isPt ? 'Somente leitura' : 'Read-only';
  String get manageAccess => isPt ? 'Gerenciar acesso' : 'Manage access';
  String get calendarSwitchLabel => isPt
      ? 'Acesso somente leitura ao calendário'
      : 'Read-only calendar access';

  // Failure hints
  String failureBanner(ConnectionFailureKind kind) => switch (kind) {
        ConnectionFailureKind.denied => isPt
            ? 'Acesso não concedido. Revise as permissões para continuar.'
            : 'Access not granted. Review permissions to continue.',
        ConnectionFailureKind.expired => isPt
            ? 'Sessão expirada. Faça uma nova revisão de acesso.'
            : 'Session expired. Review access again.',
        ConnectionFailureKind.revoked => isPt
            ? 'Acesso revogado no provedor. Reconecte quando quiser.'
            : 'Access revoked at provider. Reconnect when ready.',
        ConnectionFailureKind.itemRemoved => isPt
            ? 'Este item foi removido na origem e não pode virar tarefa.'
            : 'This item was removed at source and cannot become a task.',
        ConnectionFailureKind.duplicate => isPt
            ? 'Tarefa já criada a partir deste item. Duplicação evitada.'
            : 'Task already created from this item. Duplication prevented.',
        ConnectionFailureKind.offline => isPt
            ? 'Sem conexão. Os dados locais continuam disponíveis.'
            : 'Offline. Local data remains available.',
        ConnectionFailureKind.forbidden => isPt
            ? 'Permissão insuficiente no provedor.'
            : 'Insufficient permission at provider.',
        ConnectionFailureKind.rateLimited => isPt
            ? 'Limite temporário atingido. Tente mais tarde.'
            : 'Temporary rate limit reached. Try again later.',
        ConnectionFailureKind.unknown => isPt
            ? 'Não foi possível concluir a operação agora.'
            : 'Could not complete this action right now.',
      };
}
