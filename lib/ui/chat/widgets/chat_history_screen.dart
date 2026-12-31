import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:memex/ui/chat/view_models/chat_viewmodel.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/utils/date_util.dart';
import 'package:memex/utils/toast_helper.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:memex/ui/core/widgets/agent_logo_loading.dart';
import 'package:memex/ui/core/widgets/character_avatar.dart';
import 'package:memex/ui/core/widgets/editorial_scaffold.dart';
import 'package:memex/ui/core/widgets/editorial_state_view.dart';
import 'package:memex/ui/core/widgets/grow_transition.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/horizonte/widgets/horizonte_header.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/ui/chat/widgets/agent_chat_dialog.dart';
import 'package:memex/ui/chat/widgets/open_super_agent_dialog.dart';
import 'package:memex/ui/chat/widgets/session_report_screen.dart';
import 'package:memex/ui/chat/widgets/transcript_file_import_button.dart';
import 'package:memex/ui/core/themes/app_colors.dart';

bool _isSameCalendarDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

@visibleForTesting
String formatChatHistoryDateTime(String? isoString, {DateTime? now}) {
  if (isoString == null) return '';
  final dateTime = parseLocalDateTime(isoString);
  if (dateTime == null) return isoString;
  final current = now ?? DateTime.now();
  final time = DateFormat('HH:mm').format(dateTime);

  if (_isSameCalendarDay(dateTime, current)) {
    return time;
  }
  if (_isSameCalendarDay(dateTime, current.subtract(const Duration(days: 1)))) {
    return UserStorage.l10n.yesterdayAt(time);
  }
  final daysAgo = DateTime(current.year, current.month, current.day)
      .difference(DateTime(dateTime.year, dateTime.month, dateTime.day))
      .inDays;
  if (daysAgo < 7) {
    return UserStorage.l10n.daysAgo(daysAgo);
  }
  return DateFormat('MM-dd HH:mm').format(dateTime);
}

/// Chat history list screen. Receives [viewModel] from parent (Compass-style).
class ChatHistoryScreen extends StatefulWidget {
  final ChatViewModel viewModel;
  final String? agentName;
  final String? title;

  const ChatHistoryScreen({
    super.key,
    required this.viewModel,
    this.agentName,
    this.title,
  });

  @override
  State<ChatHistoryScreen> createState() => _ChatHistoryScreenState();
}

class _ChatHistoryScreenState extends State<ChatHistoryScreen> {
  late final TextEditingController _searchController;
  String? _openSessionId;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.viewModel.query);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.viewModel.loadPersonas().ignore();
      widget.viewModel.loadSessions().catchError((e) {
        if (mounted) {
          ToastHelper.showError(
              context, UserStorage.l10n.loadSessionListFailed(e.toString()));
        }
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Hides the conversation and erases it only when Undo is gone.
  Future<void> _deleteSession(ChatViewModel vm, String sessionId) async {
    final l10n = UserStorage.l10n;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _openSessionId = null);
    vm.hideForDeletion(sessionId);
    messenger.hideCurrentSnackBar();
    final closed = await messenger
        .showSnackBar(SnackBar(
          content: Text(l10n.conversationDeleted),
          persist: false,
          duration: const Duration(seconds: 5),
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: l10n.undoAction,
            onPressed: () => vm.undoDeletion(sessionId),
          ),
        ))
        .closed;
    if (closed == SnackBarClosedReason.action) return;
    try {
      await vm.confirmDeletion(sessionId);
    } catch (e) {
      if (mounted) {
        ToastHelper.showError(context, l10n.deleteFailed(e.toString()));
      }
    }
  }

  void _openReport(String sessionId) {
    Navigator.of(context).push(
      SessionReportScreen.route(router: MemexRouter(), sessionId: sessionId),
    );
  }

  Future<void> _openSession(
    ChatViewModel vm,
    String sessionId,
    Map<String, dynamic> session,
    Rect? origin,
  ) async {
    if (session['agent_name'] == 'memex_agent' &&
        canResumeSuperAgentSession(session)) {
      await UserStorage.setLatestSuperAgentHomeSessionId(sessionId);
      if (!mounted) return;
    }
    _openChat(vm, sessionId, origin);
  }

  void _openChat(ChatViewModel vm, String? sessionId, [Rect? origin]) {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: '',
      barrierColor: Colors.transparent,
      transitionDuration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : HorizonteTokens.growDuration,
      transitionBuilder: GrowTransition.builder(origin),
      pageBuilder: (context, animation, secondaryAnimation) {
        return AgentChatDialog(
          initialSessionId: sessionId,
        );
      },
    ).then((_) {
      if (mounted) vm.loadSessions();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        return EditorialScaffold(
          title: widget.title ?? l10n.conversationsTitle,
          onBack: () => Navigator.of(context).pop(),
          actions: [
            TranscriptFileImportButton(
              onStored: () => widget.viewModel.loadSessions(),
            ),
          ],
          body: vm.isLoading
              ? const Center(child: AgentLogoLoading())
              : vm.sessions.isNotEmpty
                  ? _buildList(vm)
                  : vm.loadFailed
                      ? EditorialStateView(
                          message: l10n.conversationsLoadFailed,
                          actionLabel: l10n.retry,
                          onAction: vm.loadSessions,
                        )
                      : EditorialStateView(
                          message: l10n.noConversations,
                          actionLabel: l10n.conversationsNew,
                          onAction: () => _openChat(vm, null),
                        ),
        );
      },
    );
  }

  Widget _buildList(ChatViewModel vm) {
    final l10n = UserStorage.l10n;
    final sessions = vm.visibleSessions;
    return RefreshIndicator(
      onRefresh: vm.loadSessions,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          EditorialSearchField(
            controller: _searchController,
            hint: l10n.conversationsSearch,
            onChanged: vm.setQuery,
          ),
          const SizedBox(height: 8),
          _NewConversationRow(onTap: () => _openChat(vm, null)),
          for (final session in sessions) _buildRow(vm, session),
          if (sessions.isEmpty && vm.query.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: Text(
                l10n.conversationsNoMatch,
                style: const TextStyle(
                  fontSize: 16,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRow(ChatViewModel vm, Map<String, dynamic> session) {
    final sessionId = session['session_id'] as String? ?? '';
    final open = _openSessionId == sessionId;
    return Builder(
      key: ValueKey('conversation_row_$sessionId'),
      builder: (rowContext) => _ConversationRow(
        key: ValueKey('conversation_$sessionId'),
        sessionId: sessionId,
        title: session['title'] as String? ?? UserStorage.l10n.newChat,
        preview: session['last_message_preview'] as String? ?? '',
        when: formatChatHistoryDateTime(session['updated_at'] as String?),
        readOnly: session['is_quick_query'] == true,
        participants: vm.participantsOf(session),
        open: open,
        onOpen: () =>
            _openSession(vm, sessionId, session, growOriginOf(rowContext)),
        onToggleActions: () =>
            setState(() => _openSessionId = open ? null : sessionId),
        onReport: () => _openReport(sessionId),
        onDelete: () => _deleteSession(vm, sessionId),
      ),
    );
  }
}

class _NewConversationRow extends StatelessWidget {
  const _NewConversationRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: InkWell(
        key: const ValueKey('conversation_new'),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 76),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.divider)),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: HorizonteTokens.copper.withValues(alpha: 0.22),
                child: const Icon(Icons.add, color: HorizonteTokens.copperSoft),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  UserStorage.l10n.conversationsNew,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: HorizonteTokens.copperSoft,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConversationRow extends StatelessWidget {
  const _ConversationRow({
    super.key,
    required this.sessionId,
    required this.title,
    required this.preview,
    required this.when,
    required this.readOnly,
    required this.participants,
    required this.open,
    required this.onOpen,
    required this.onToggleActions,
    required this.onReport,
    required this.onDelete,
  });

  final String sessionId;
  final String title;
  final String preview;
  final String when;
  final bool readOnly;
  final List<CharacterModel> participants;
  final bool open;
  final VoidCallback onOpen;
  final VoidCallback onToggleActions;
  final VoidCallback onReport;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    final speaker = participants.firstOrNull;
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.divider)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  button: true,
                  child: InkWell(
                    onTap: onOpen,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Row(
                        children: [
                          ExcludeSemantics(
                            child: SizedBox.square(
                              dimension: 52,
                              child: speaker == null
                                  ? const Center(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: HorizonteOrbitMark(),
                                      ),
                                    )
                                  : CharacterAvatar(
                                      avatar: speaker.avatar,
                                      name: speaker.name,
                                      size: 52,
                                    ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                              child: _buildText(l10n.conversationsReadOnly)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Semantics(
                expanded: open,
                child: IconButton(
                  key: ValueKey('conversation_actions_$sessionId'),
                  tooltip: l10n.moreActions,
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                  icon: const Icon(
                    Icons.more_horiz,
                    color: AppColors.textSecondary,
                  ),
                  onPressed: onToggleActions,
                ),
              ),
            ],
          ),
          EditorialReveal(
            open: open,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(start: 54, bottom: 8),
              child: Wrap(
                children: [
                  TextButton(
                    key: ValueKey('open_session_report_$sessionId'),
                    style: _actionStyle,
                    onPressed: onReport,
                    child: Text(l10n.openSessionReport),
                  ),
                  TextButton(
                    key: ValueKey('delete_session_$sessionId'),
                    style: _actionStyle,
                    onPressed: onDelete,
                    child: Text(l10n.delete),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static final ButtonStyle _actionStyle = TextButton.styleFrom(
    foregroundColor: AppColors.textPrimary,
    minimumSize: const Size(48, 48),
  );

  Widget _buildText(String readOnlyLabel) {
    final meta = [
      if (when.isNotEmpty) when,
      if (readOnly) readOnlyLabel,
    ].join(', ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        if (preview.isNotEmpty)
          Text(
            preview,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 15,
              height: 1.4,
              color: AppColors.textSecondary,
            ),
          ),
        if (meta.isNotEmpty)
          Text(
            meta,
            style: const TextStyle(
              fontSize: 14,
              height: 1.4,
              color: AppColors.textSecondary,
            ),
          ),
      ],
    );
  }
}
