import 'package:flutter/material.dart';

import 'package:memex/data/services/engine_run_recorder.dart';
import 'package:memex/domain/models/engine_run.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/horizonte/widgets/constellation_links.dart';
import 'package:memex/ui/horizonte/widgets/event_trail_indicator.dart';
import 'package:memex/ui/horizonte/widgets/horizonte_header.dart';
import 'package:memex/utils/user_storage.dart';

enum InboxFilter { all, unread, personas, pc }

/// Lightweight display item for [InboxTabScreen].
class HorizonteInboxItem {
  const HorizonteInboxItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.category,
    this.stages,
    this.activeStage = 0,
    this.evidenceLabels = const <String>[],
    this.evidenceCenterLabel,
    this.onTap,
    this.leading,
    this.time,
    this.content,
    this.dismissible = true,
  });

  final String id;
  final String title;
  final String subtitle;
  final InboxFilter category;
  final List<String>? stages;
  final int activeStage;
  final List<String> evidenceLabels;
  final String? evidenceCenterLabel;
  final VoidCallback? onTap;

  /// Portrait of who sent it.
  final Widget? leading;
  final String? time;

  /// Drawn in place of the title, for an item that is answered right here.
  /// The subtitle still says where it came from.
  final Widget? content;

  /// False when the item only leaves once it is read or answered.
  final bool dismissible;
}

/// "Caixa" tab matching reference `04-02.png` in the Horizonte AMOLED style.
///
/// Connects optional [EngineRunRecorder] entries as observable
/// [EventTrailIndicator] items and supports the *Correspondência* pattern
/// (dismiss + undo) without requiring swipe gestures.
class InboxTabScreen extends StatefulWidget {
  const InboxTabScreen({
    super.key,
    this.items = const [],
    this.runRecorder,
    this.onMenuTap,
    this.onOpenSearch,
    this.onOrbitTap,
    this.isOrbitActive = false,
  });

  final List<HorizonteInboxItem> items;
  final EngineRunRecorder? runRecorder;
  final VoidCallback? onMenuTap;
  final VoidCallback? onOpenSearch;
  final VoidCallback? onOrbitTap;
  final bool isOrbitActive;

  @override
  State<InboxTabScreen> createState() => _InboxTabScreenState();
}

class _InboxTabScreenState extends State<InboxTabScreen> {
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _dismissedIds = <String>{};
  InboxFilter _filter = InboxFilter.all;
  String _query = '';
  String? _lastDismissedId;
  String? _lastDismissedTitle;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _isPt(BuildContext context) {
    final code = Localizations.maybeLocaleOf(context)?.languageCode;
    return (code ?? 'pt').toLowerCase().startsWith('pt');
  }

  InboxFilter _categoryForRun(EngineRun run) {
    final source = run.source.toLowerCase();
    final executor = run.executor.toLowerCase();
    if (source.contains('persona') ||
        source.contains('character') ||
        executor.contains('persona')) {
      return InboxFilter.personas;
    }
    if (source.contains('lumen') ||
        source.contains('pc') ||
        source.contains('desktop') ||
        executor.contains('lumen')) {
      return InboxFilter.pc;
    }
    return InboxFilter.unread;
  }

  List<String> _stagesForRun(bool isPt) {
    return isPt
        ? const ['Salvo', 'Tentado', 'Aceito', 'Lido']
        : const ['Saved', 'Attempted', 'Accepted', 'Read'];
  }

  int _activeStageForRun(EngineRun run) {
    return switch (run.stage) {
      EngineRunStage.scheduled || EngineRunStage.started => -1,
      EngineRunStage.saved => 0,
      EngineRunStage.attempted || EngineRunStage.blocked => 1,
      EngineRunStage.accepted || EngineRunStage.opened => 2,
      EngineRunStage.read => 3,
    };
  }

  String _subtitleForRun(EngineRun run, bool isPt) {
    if (run.sanitizedError != null && run.sanitizedError!.isNotEmpty) {
      return isPt
          ? 'Falha observada · ${run.sanitizedError}'
          : 'Observed failure · ${run.sanitizedError}';
    }
    if (run.stage == EngineRunStage.blocked) {
      return isPt
          ? 'Canal bloqueado · leitura não confirmada'
          : 'Channel blocked · read not confirmed';
    }
    if (run.status == EngineRunStatus.skipped) {
      return isPt
          ? 'Execução ignorada · ${run.reasonCode ?? 'sem amostra'}'
          : 'Run skipped · ${run.reasonCode ?? 'no sample'}';
    }
    if (run.status == EngineRunStatus.failed) {
      return isPt ? 'Falha na execução' : 'Execution failed';
    }
    if (run.status == EngineRunStatus.running) {
      return isPt ? 'Em andamento' : 'In progress';
    }
    if (run.stage == EngineRunStage.saved) {
      return isPt
          ? 'Salvo localmente · leitura não confirmada'
          : 'Saved locally · read not confirmed';
    }
    return isPt
        ? 'Etapa observada: ${run.stage.name}'
        : 'Observed stage: ${run.stage.name}';
  }

  List<HorizonteInboxItem> _combinedItems(BuildContext context) {
    final isPt = _isPt(context);
    final combined = <HorizonteInboxItem>[...widget.items];
    final recorder = widget.runRecorder;
    if (recorder != null) {
      final runs = recorder.listRecent(limit: 20);
      for (final run in runs) {
        combined.add(
          HorizonteInboxItem(
            id: 'engine_run_${run.runId}',
            title: run.source,
            subtitle: _subtitleForRun(run, isPt),
            category: _categoryForRun(run),
            stages: _stagesForRun(isPt),
            activeStage: _activeStageForRun(run),
            evidenceCenterLabel: run.source,
            evidenceLabels: run.sourceRefs,
          ),
        );
      }
    }
    return combined;
  }

  List<HorizonteInboxItem> _filteredItems(BuildContext context) {
    final normalizedQuery = _query.trim().toLowerCase();
    return _combinedItems(context).where((item) {
      if (_dismissedIds.contains(item.id)) return false;
      if (_filter != InboxFilter.all && item.category != _filter) return false;
      if (normalizedQuery.isEmpty) return true;
      return item.title.toLowerCase().contains(normalizedQuery) ||
          item.subtitle.toLowerCase().contains(normalizedQuery);
    }).toList();
  }

  void _dismissItem(HorizonteInboxItem item) {
    setState(() {
      _dismissedIds.add(item.id);
      _lastDismissedId = item.id;
      _lastDismissedTitle = item.title;
    });
  }

  void _undoDismiss() {
    final id = _lastDismissedId;
    if (id == null) return;
    setState(() {
      _dismissedIds.remove(id);
      _lastDismissedId = null;
      _lastDismissedTitle = null;
    });
  }

  Widget _buildBody(BuildContext context) {
    final l10n = AppLocalizations.of(context) ?? UserStorage.l10n;
    final isPt = _isPt(context);
    final waiting = _combinedItems(context)
        .where((item) => !_dismissedIds.contains(item.id))
        .length;
    final emptyLabel = switch (_filter) {
      InboxFilter.all => l10n.inboxEmptyAll,
      InboxFilter.unread => l10n.horizonteInboxEmptyUnread,
      InboxFilter.personas => l10n.horizonteInboxEmptyPersonas,
      InboxFilter.pc => l10n.horizonteInboxEmptyPc,
    };
    final filteredItems = _filteredItems(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      backgroundColor: HorizonteTokens.bg,
      body: Column(
        children: [
          HorizonteHeader(
            onMenuTap: widget.onMenuTap ??
                () => Scaffold.maybeOf(context)?.openDrawer(),
            onSearchTap: widget.onOpenSearch,
            onOrbitTap: widget.onOrbitTap,
            isOrbitActive: widget.isOrbitActive,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    l10n.navInbox,
                    style: HorizonteTokens.displayStyle(
                      fontSize: 38,
                      letterSpacing: -0.5,
                      height: 1.12,
                    ),
                  ),
                ),
                if (waiting > 0) ...[
                  const SizedBox(height: 4),
                  Text(
                    l10n.inboxWaiting(waiting),
                    style: const TextStyle(
                      fontSize: 15,
                      color: HorizonteTokens.muted,
                      height: 1.35,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color: HorizonteTokens.surface,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: HorizonteTokens.divider),
                  ),
                  padding: const EdgeInsets.only(left: 16, right: 4),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.search_rounded,
                        color: HorizonteTokens.muted,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          onChanged: (v) => setState(() => _query = v),
                          cursorColor: HorizonteTokens.copper,
                          style: const TextStyle(
                            color: HorizonteTokens.ivory,
                            fontSize: 15,
                          ),
                          decoration: InputDecoration(
                            hintText: l10n.globalSearchOpen,
                            hintStyle: const TextStyle(
                              color: HorizonteTokens.muted,
                              fontSize: 15,
                            ),
                            border: InputBorder.none,
                            isDense: true,
                          ),
                        ),
                      ),
                      if (_query.isNotEmpty)
                        IconButton(
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                          tooltip: l10n.clearSearchTooltip,
                          icon: const Icon(
                            Icons.close_rounded,
                            color: HorizonteTokens.muted,
                            size: 18,
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 40,
                            minHeight: 40,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _FilterChip(
                      key: const Key('horizonte_inbox_filter_all'),
                      label: l10n.inboxFilterAll,
                      selected: _filter == InboxFilter.all,
                      onSelected: () =>
                          setState(() => _filter = InboxFilter.all),
                    ),
                    _FilterChip(
                      key: const Key('horizonte_inbox_filter_unread'),
                      label: l10n.horizonteInboxFilterUnread,
                      selected: _filter == InboxFilter.unread,
                      onSelected: () =>
                          setState(() => _filter = InboxFilter.unread),
                    ),
                    _FilterChip(
                      key: const Key('horizonte_inbox_filter_personas'),
                      label: l10n.horizonteInboxFilterPersonas,
                      selected: _filter == InboxFilter.personas,
                      onSelected: () =>
                          setState(() => _filter = InboxFilter.personas),
                    ),
                    _FilterChip(
                      key: const Key('horizonte_inbox_filter_pc'),
                      label: l10n.horizonteInboxFilterPc,
                      selected: _filter == InboxFilter.pc,
                      onSelected: () =>
                          setState(() => _filter = InboxFilter.pc),
                    ),
                  ],
                ),
                if (_lastDismissedId != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    key: const Key('horizonte_inbox_undo_banner'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: HorizonteTokens.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: HorizonteTokens.divider),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            isPt
                                ? 'Dispensado: ${_lastDismissedTitle ?? ''}'
                                : 'Dismissed: ${_lastDismissedTitle ?? ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: HorizonteTokens.muted,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        TextButton(
                          key: const Key('horizonte_inbox_undo_button'),
                          onPressed: _undoDismiss,
                          style: TextButton.styleFrom(
                            foregroundColor: HorizonteTokens.copper,
                            minimumSize: const Size(48, 40),
                          ),
                          child: Text(isPt ? 'Desfazer' : 'Undo'),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                const Divider(
                  color: HorizonteTokens.divider,
                  height: 1,
                  thickness: 1,
                ),
                AnimatedSwitcher(
                  duration: disableAnimations
                      ? Duration.zero
                      : HorizonteTokens.tabDuration,
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  child: filteredItems.isEmpty
                      ? Padding(
                          key: ValueKey('empty-$_filter-$_query'),
                          padding: const EdgeInsets.symmetric(vertical: 32),
                          child: Column(
                            children: [
                              Text(
                                emptyLabel,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: HorizonteTokens.muted,
                                  fontSize: 15,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        )
                      : Column(
                          key: ValueKey(
                            'items-$_filter-$_query-${_dismissedIds.length}',
                          ),
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < filteredItems.length; i++) ...[
                              _InboxItemRow(
                                item: filteredItems[i],
                                isPt: isPt,
                                onDismiss: () => _dismissItem(filteredItems[i]),
                              ),
                              if (i < filteredItems.length - 1)
                                const Divider(
                                  color: HorizonteTokens.divider,
                                  height: 1,
                                  thickness: 1,
                                ),
                            ],
                          ],
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final recorder = widget.runRecorder;
    if (recorder == null) {
      return _buildBody(context);
    }
    return ListenableBuilder(
      listenable: recorder,
      builder: (context, _) => _buildBody(context),
    );
  }
}

class _InboxItemRow extends StatelessWidget {
  const _InboxItemRow({
    required this.item,
    required this.isPt,
    required this.onDismiss,
  });

  final HorizonteInboxItem item;
  final bool isPt;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final stages = item.stages;
    if (item.content case final content?) {
      return Padding(
        key: ValueKey<String>('horizonte_inbox_item_${item.id}'),
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              item.subtitle,
              style: const TextStyle(
                color: HorizonteTokens.muted,
                fontSize: 14,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 4),
            content,
          ],
        ),
      );
    }
    return InkWell(
      key: ValueKey<String>('horizonte_inbox_item_${item.id}'),
      onTap: item.onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (item.leading case final leading?) ...[
                  leading,
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: const TextStyle(
                          color: HorizonteTokens.ivory,
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.1,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.subtitle,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: HorizonteTokens.muted,
                          fontSize: 14,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                if (item.time case final time?)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 12),
                    child: Text(
                      time,
                      style: const TextStyle(
                        color: HorizonteTokens.muted,
                        fontSize: 13,
                      ),
                    ),
                  ),
                if (item.dismissible)
                  IconButton(
                    key: ValueKey<String>('horizonte_inbox_dismiss_${item.id}'),
                    tooltip: isPt ? 'Dispensar' : 'Dismiss',
                    onPressed: onDismiss,
                    constraints:
                        const BoxConstraints(minWidth: 48, minHeight: 48),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: HorizonteTokens.muted,
                      size: 18,
                    ),
                  ),
              ],
            ),
            if (stages != null) ...[
              const SizedBox(height: 12),
              EventTrailIndicator(
                stages: stages,
                activeIndex: item.activeStage,
                activeColor: HorizonteTokens.copper,
                inactiveColor: HorizonteTokens.divider,
              ),
            ],
            if (item.evidenceLabels.isNotEmpty) ...[
              const SizedBox(height: 12),
              ConstellationLinks(
                centerLabel: item.evidenceCenterLabel ?? item.title,
                labels: item.evidenceLabels,
                height: 140,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
      backgroundColor: HorizonteTokens.surface,
      selectedColor: HorizonteTokens.copper,
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      side: BorderSide(
        color: selected ? HorizonteTokens.copper : HorizonteTokens.divider,
      ),
      labelStyle: TextStyle(
        color: selected ? HorizonteTokens.bg : HorizonteTokens.ivory,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
        fontSize: 14,
      ),
      showCheckmark: false,
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );
  }
}
