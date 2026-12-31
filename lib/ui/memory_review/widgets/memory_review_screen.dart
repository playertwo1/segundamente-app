import 'package:flutter/material.dart';

import 'package:memex/domain/models/memory_review_item.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/editorial_scaffold.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/horizonte/motion/horizonte_palco_patterns.dart';
import 'package:memex/ui/memory_review/view_models/memory_review_viewmodel.dart';

/// Prototype strings (English and Portuguese only, D-012). A real feature
/// would move these to the ARB files; the prototype keeps them local so it
/// does not touch generated localization.
class MemoryReviewStrings {
  const MemoryReviewStrings(this.pt);

  factory MemoryReviewStrings.of(BuildContext context) =>
      MemoryReviewStrings(Localizations.localeOf(context).languageCode == 'pt');

  final bool pt;

  String get title => pt ? 'Revisar memória' : 'Review memory';
  String get prototype => pt
      ? 'Protótipo com dados fictícios. Nada é salvo na sua memória real.'
      : 'Prototype with fictitious data. Nothing is saved to your real memory.';
  String get declared => pt ? 'Declarada por você' : 'Declared by you';
  String get suggested => pt ? 'Sugerida' : 'Suggested';
  String get accept => pt ? 'Aceitar' : 'Accept';
  String get edit => pt ? 'Editar' : 'Edit';
  String get editFieldLabel => pt ? 'Texto da memória' : 'Memory text';
  String get discard => pt ? 'Descartar' : 'Discard';
  String get revoke => pt ? 'Revogar' : 'Revoke';
  String get keepMine => pt ? 'Manter a minha' : 'Keep mine';
  String get useThis => pt ? 'Usar esta' : 'Use this';
  String get save => pt ? 'Salvar' : 'Save';
  String get cancel => pt ? 'Cancelar' : 'Cancel';
  String get undo => pt ? 'Desfazer' : 'Undo';
  String get empty =>
      pt ? 'Nada para revisar aqui.' : 'Nothing to review here.';
  String get noEvidence => pt
      ? 'Sem evidência: não é usada pela persona.'
      : 'No evidence: not used by the persona.';
  String get sourceRemoved => pt
      ? 'Fonte removida: não é usada pela persona.'
      : 'Source removed: not used by the persona.';
  String origin(String label) => pt ? 'Origem: $label' : 'Source: $label';
  String reason(String r) => pt ? 'Motivo: $r' : 'Why: $r';
  String conflict(String declaredText) => pt
      ? 'Contradiz o que você declarou: "$declaredText"'
      : 'Contradicts what you declared: "$declaredText"';
  String date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
}

/// Prototype of the transparent-memory review (PR #15): memory items by scope,
/// with origin, date and reason, and individual review. Not wired into the
/// app navigation.
class MemoryReviewScreen extends StatefulWidget {
  const MemoryReviewScreen({super.key, required this.viewModel});

  final MemoryReviewViewModel viewModel;

  @override
  State<MemoryReviewScreen> createState() => _MemoryReviewScreenState();
}

class _MemoryReviewScreenState extends State<MemoryReviewScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.viewModel.load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = MemoryReviewStrings.of(context);
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        return EditorialScaffold(
          title: t.title,
          titleStyle: HorizonteTokens.displayStyle(fontSize: 22),
          subtitle: t.prototype,
          body: vm.isLoading
              ? const Center(
                  child: CircularProgressIndicator(
                    color: HorizonteTokens.copper,
                  ),
                )
              : DefaultTabController(
                  length: vm.scopes.length,
                  child: Column(
                    children: [
                      TabBar(
                        isScrollable: true,
                        tabAlignment: TabAlignment.start,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        labelColor: HorizonteTokens.copper,
                        unselectedLabelColor: HorizonteTokens.muted,
                        indicatorColor: HorizonteTokens.copper,
                        dividerColor: HorizonteTokens.divider,
                        tabs: [for (final s in vm.scopes) Tab(text: s.label)],
                      ),
                      Expanded(
                        child: TabBarView(
                          children: [
                            for (final s in vm.scopes)
                              _ScopeList(
                                  vm: vm,
                                  scope: s,
                                  t: t,
                                  key: Key('scope-${s.personaId}')),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
        );
      },
    );
  }
}

class _ScopeList extends StatelessWidget {
  const _ScopeList({
    super.key,
    required this.vm,
    required this.scope,
    required this.t,
  });

  final MemoryReviewViewModel vm;
  final MemoryScopeTab scope;
  final MemoryReviewStrings t;

  @override
  Widget build(BuildContext context) {
    final items = vm.itemsFor(scope.personaId);
    if (items.isEmpty) {
      return Center(
        child: Text(t.empty,
            style: const TextStyle(color: AppColors.textSecondary)),
      );
    }
    final divergences = {
      for (final d in vm.contextFor(scope.personaId).divergences)
        d.suggested.id: d.declared,
    };
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      children: [
        for (final item in items)
          _ItemRow(
            key: Key('item-${item.id}'),
            vm: vm,
            item: item,
            conflictWith: divergences[item.id],
            t: t,
          ),
      ],
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({
    super.key,
    required this.vm,
    required this.item,
    required this.conflictWith,
    required this.t,
  });

  final MemoryReviewViewModel vm;
  final MemoryReviewItem item;
  final MemoryReviewItem? conflictWith;
  final MemoryReviewStrings t;

  @override
  Widget build(BuildContext context) {
    final declared = item.isDeclared;
    final unusable = !declared && !item.hasEvidence;
    final lines = <String>[
      '${declared ? t.declared : t.suggested} · ${t.date(item.createdAt)}',
      if (!declared && item.sourceLabel != null && item.sourceAuthorized)
        t.origin(item.sourceLabel!),
      if (!declared && (item.reason ?? '').isNotEmpty && item.sourceAuthorized)
        t.reason(item.reason!),
      if (unusable) (item.sourceAuthorized ? t.noEvidence : t.sourceRemoved),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.divider)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            item.text,
            style: TextStyle(
              fontSize: 16,
              color: unusable ? AppColors.textTertiary : AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          for (final l in lines)
            Text(l,
                style: const TextStyle(
                    fontSize: 13, color: AppColors.textSecondary)),
          if (conflictWith != null) ...[
            const SizedBox(height: 8),
            Text(t.conflict(conflictWith!.text),
                key: Key('conflict-${item.id}'),
                style: const TextStyle(fontSize: 13, color: AppColors.warning)),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 148),
              child: BeforeAfterSplit(
                key: Key('before-after-${item.id}'),
                beforeLabel: t.declared,
                before: conflictWith!.text,
                afterLabel: t.suggested,
                after: item.text,
              ),
            ),
          ],
          const SizedBox(height: 6),
          Wrap(
            spacing: 4,
            children: [
              if (declared) ...[
                TextButton(
                  key: Key('edit-${item.id}'),
                  style: TextButton.styleFrom(
                    foregroundColor: HorizonteTokens.copper,
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: () => _edit(context),
                  child: Text(t.edit),
                ),
                TextButton(
                  key: Key('discard-${item.id}'),
                  style: TextButton.styleFrom(
                    foregroundColor: HorizonteTokens.muted,
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: () => _run(context, () => vm.discard(item.id)),
                  child: Text(t.revoke),
                ),
              ] else ...[
                if (conflictWith != null) ...[
                  TextButton(
                    key: Key('keep-${item.id}'),
                    style: TextButton.styleFrom(
                      foregroundColor: HorizonteTokens.ivory,
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: () => _run(context, () => vm.discard(item.id)),
                    child: Text(t.keepMine),
                  ),
                  TextButton(
                    key: Key('use-${item.id}'),
                    style: TextButton.styleFrom(
                      foregroundColor: HorizonteTokens.copper,
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: () =>
                        _run(context, () => vm.useSuggestionInstead(item.id)),
                    child: Text(t.useThis),
                  ),
                ] else ...[
                  if (!unusable)
                    TextButton(
                      key: Key('accept-${item.id}'),
                      style: TextButton.styleFrom(
                        foregroundColor: HorizonteTokens.copper,
                        minimumSize: const Size(48, 48),
                      ),
                      onPressed: () => _run(context, () => vm.accept(item.id)),
                      child: Text(t.accept),
                    ),
                  TextButton(
                    key: Key('discard-${item.id}'),
                    style: TextButton.styleFrom(
                      foregroundColor: HorizonteTokens.muted,
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: () => _run(context, () => vm.discard(item.id)),
                    child: Text(t.discard),
                  ),
                ],
              ],
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _run(
      BuildContext context, Future<void> Function() action) async {
    final messenger = ScaffoldMessenger.of(context);
    await action();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(item.text, maxLines: 1, overflow: TextOverflow.ellipsis),
        persist: false,
        action: SnackBarAction(label: t.undo, onPressed: vm.undo),
      ));
  }

  Future<void> _edit(BuildContext context) async {
    final saved = await showDialog<String>(
      context: context,
      builder: (_) => _EditDialog(initial: item.text, t: t),
    );
    if (saved != null) await vm.edit(item.id, saved);
  }
}

/// Owns its controller, so it is disposed with the dialog, after the exit
/// animation, and never while the field is still built.
class _EditDialog extends StatefulWidget {
  const _EditDialog({required this.initial, required this.t});

  final String initial;
  final MemoryReviewStrings t;

  @override
  State<_EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends State<_EditDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(widget.t.edit),
      content: TextField(
        key: const Key('edit-field'),
        controller: _controller,
        autofocus: true,
        decoration: InputDecoration(
          labelText: widget.t.editFieldLabel,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(widget.t.cancel),
        ),
        TextButton(
          key: const Key('edit-save'),
          onPressed: () => Navigator.pop(context, _controller.text),
          child: Text(widget.t.save),
        ),
      ],
    );
  }
}
