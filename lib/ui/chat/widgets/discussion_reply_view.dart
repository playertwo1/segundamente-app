import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/discussion_segment.dart';
import 'package:memex/domain/use_cases/persona_reply_segments.dart';
import 'package:memex/ui/chat/widgets/chat_message_entrance.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/character_avatar.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/utils/mention_parser.dart';
import 'package:memex/utils/user_storage.dart';

final RegExp _completeSpeakerLabel = RegExp(
  r'^[ \t]*(?:\*\*([^*\n:]{1,130}):\*\*|\*\*([^*\n:]{1,130})\*\*[ \t]*:'
  r'|([^*\n:]{1,130}):)[ \t]*',
);
final RegExp _replyArrowPattern = RegExp('→|->');
final RegExp _trailingDashPattern = RegExp(r'^(.+?)\s+-$');

/// Hides an incomplete trailing speaker label (such as `**Lia → Ru`) while
/// a reply is still streaming so raw markup does not flash before the body.
String stripIncompleteTrailingPersonaLabel(
  String text,
  Iterable<String> personaNames,
) {
  if (text.isEmpty) return text;
  final personaKeys = {
    for (final name in personaNames)
      if (name.trim().isNotEmpty) foldPtAscii(name.trim()),
  };
  if (personaKeys.isEmpty) return text;

  final lastNewline = text.lastIndexOf('\n');
  final lastLine = text.substring(lastNewline + 1);
  final trimmed = lastLine.trimLeft();
  if (trimmed.isEmpty) return text;

  final completeMatch = _completeSpeakerLabel.firstMatch(lastLine);
  if (completeMatch != null) {
    final rawLabel = (completeMatch.group(1) ??
            completeMatch.group(2) ??
            completeMatch.group(3))!
        .trim();
    final parts = rawLabel.split(_replyArrowPattern);
    if (parts.length <= 2) {
      final speakerKey = foldPtAscii(parts.first.trim());
      if (personaKeys.contains(speakerKey)) {
        final remainder = lastLine.substring(completeMatch.end).trim();
        if (remainder.isNotEmpty) return text;
        return _dropLastLine(text, lastNewline);
      }
    }
  }

  if (trimmed == '*' || trimmed == '**') {
    return _dropLastLine(text, lastNewline);
  }

  if (trimmed.startsWith('**')) {
    var body = trimmed.substring(2);
    final closingBold = body.indexOf('**');
    if (closingBold != -1) {
      final afterBold = body.substring(closingBold + 2).trim();
      // `**Heading** followed by text` is regular bold text, not a label.
      if (afterBold.isNotEmpty && !afterBold.startsWith(':')) {
        return text;
      }
      body = body.substring(0, closingBold);
    } else {
      body = body.replaceFirst(RegExp(r'[:*\s]+$'), '');
    }
    if (_matchesPersonaLabelPrefix(body, personaKeys, requireArrow: false)) {
      return _dropLastLine(text, lastNewline);
    }
    final dashMatch = _trailingDashPattern.firstMatch(body);
    if (dashMatch != null &&
        personaKeys.contains(foldPtAscii(dashMatch.group(1)!.trim()))) {
      return _dropLastLine(text, lastNewline);
    }
  }

  if (trimmed.contains('→') || trimmed.contains('->')) {
    final cleaned = trimmed.replaceFirst(RegExp(r'[:\s]+$'), '');
    if (_matchesPersonaLabelPrefix(cleaned, personaKeys, requireArrow: true)) {
      return _dropLastLine(text, lastNewline);
    }
  }

  final dashMatch = _trailingDashPattern.firstMatch(trimmed);
  if (dashMatch != null &&
      personaKeys.contains(foldPtAscii(dashMatch.group(1)!.trim()))) {
    return _dropLastLine(text, lastNewline);
  }

  return text;
}

String _dropLastLine(String text, int lastNewline) {
  if (lastNewline <= 0) return '';
  return text.substring(0, lastNewline).trimRight();
}

bool _matchesPersonaLabelPrefix(
  String candidate,
  Set<String> personaKeys, {
  required bool requireArrow,
}) {
  final parts = candidate.split(_replyArrowPattern);
  if (parts.length > 2) return false;
  if (parts.length == 1) {
    if (requireArrow) return false;
    final speakerPrefix = foldPtAscii(parts[0].trim());
    return speakerPrefix.isEmpty ||
        personaKeys.any((key) => key.startsWith(speakerPrefix));
  }
  final speakerKey = foldPtAscii(parts[0].trim());
  if (!personaKeys.contains(speakerKey)) return false;
  final targetPrefix =
      foldPtAscii(parts[1].replaceFirst(RegExp(r'[:*\s]+$'), '').trim());
  return targetPrefix.isEmpty ||
      personaKeys.any((key) => key.startsWith(targetPrefix));
}

/// Resolves the chronological segments to render for an AI reply.
///
/// Uses [storedSegments] when present (never duplicating [text]); otherwise
/// parses [text] with [splitPersonaReply], hiding any incomplete trailing
/// persona label while [isStreaming] is true.
List<DiscussionSegment> resolveDisplaySegments({
  required String text,
  required List<DiscussionSegment>? storedSegments,
  required bool isStreaming,
  required List<CharacterModel> personas,
}) {
  if (storedSegments != null && storedSegments.isNotEmpty) {
    return storedSegments;
  }
  final personaNames = personas.map((c) => c.name);
  final visibleText = isStreaming
      ? stripIncompleteTrailingPersonaLabel(text, personaNames)
      : text;
  if (visibleText.trim().isEmpty) return const [];

  final idsByKey = <String, Set<String>>{};
  for (final persona in personas) {
    final key = foldPtAscii(persona.name.trim());
    if (key.isEmpty) continue;
    idsByKey.putIfAbsent(key, () => <String>{}).add(persona.id);
  }

  final raw = splitPersonaReply(visibleText, personaNames);
  final segments = <DiscussionSegment>[];
  final lastByNameKey = <String, String>{};
  for (final part in raw) {
    final id = 's${segments.length}';
    final name = part.persona;
    final key = name == null ? null : foldPtAscii(name.trim());
    final ids = key == null ? null : idsByKey[key];
    final replyKey =
        part.replyTo == null ? null : foldPtAscii(part.replyTo!.trim());
    segments.add(
      DiscussionSegment(
        id: id,
        text: part.text,
        authorId: ids != null && ids.length == 1 ? ids.first : null,
        authorName: name,
        replyTo: replyKey == null ? null : lastByNameKey[replyKey],
      ),
    );
    if (key != null) lastByNameKey[key] = id;
  }
  return segments;
}

/// Synthesizes plain copyable text when a message only has structured segments.
String plainTextFromDiscussionSegments(List<DiscussionSegment> segments) {
  return segments
      .map((s) =>
          s.authorName == null ? s.text : '**${s.authorName}:** ${s.text}')
      .join('\n\n');
}

/// Extracts up to two uppercase initials for deleted/unmatched persona avatars.
String initialsForPersonaName(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) {
    return parts.first.characters.first.toUpperCase();
  }
  return '${parts.first.characters.first}${parts.last.characters.first}'
      .toUpperCase();
}

/// Circular initials avatar shown when a saved segment author is no longer in
/// the active persona catalog.
class DiscussionInitialsAvatar extends StatelessWidget {
  const DiscussionInitialsAvatar({
    super.key,
    required this.name,
    this.size = 40,
  });

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.iconBgLight,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.divider),
      ),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.25,
        child: Text(
          initialsForPersonaName(name),
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: HorizonteTokens.copperSoft,
            height: 1,
          ),
        ),
      ),
    );
  }
}

/// Renders one AI reply's [segments] in chronological order with optional
/// [artifactsSection] right after the first central block (or at the top when
/// there is no central block).
class DiscussionReplySegmentsView extends StatefulWidget {
  const DiscussionReplySegmentsView({
    super.key,
    required this.segments,
    required this.personas,
    required this.isStreaming,
    this.animateEntrance = false,
    required this.markdownStyleSheet,
    this.artifactsSection,
  });

  final List<DiscussionSegment> segments;
  final List<CharacterModel> personas;
  final bool isStreaming;
  final bool animateEntrance;
  final MarkdownStyleSheet markdownStyleSheet;
  final Widget? artifactsSection;

  @override
  State<DiscussionReplySegmentsView> createState() =>
      _DiscussionReplySegmentsViewState();
}

class _DiscussionReplySegmentsViewState
    extends State<DiscussionReplySegmentsView> {
  final Map<String, GlobalKey> _segmentKeys = {};
  String? _flashingSegmentId;
  Timer? _flashTimer;

  @override
  void dispose() {
    _flashTimer?.cancel();
    super.dispose();
  }

  GlobalKey _keyFor(String segmentId) =>
      _segmentKeys.putIfAbsent(segmentId, GlobalKey.new);

  CharacterModel? _resolvePersona(DiscussionSegment segment) {
    if (!segment.isPersona) return null;
    final authorId = segment.authorId;
    if (authorId != null && authorId.isNotEmpty) {
      return widget.personas.where((c) => c.id == authorId).firstOrNull;
    }
    final name = segment.authorName?.trim();
    if (name == null || name.isEmpty) return null;
    final key = foldPtAscii(name);
    final matches = widget.personas
        .where((c) => foldPtAscii(c.name.trim()) == key)
        .toList();
    return matches.length == 1 ? matches.first : null;
  }

  String _speakerKey(DiscussionSegment segment) {
    if (!segment.isPersona) return '__central__';
    final authorId = segment.authorId;
    if (authorId != null && authorId.isNotEmpty) return 'id:$authorId';
    return 'name:${foldPtAscii(segment.authorName!.trim())}';
  }

  String _displayName(DiscussionSegment segment, CharacterModel? persona) {
    if (!segment.isPersona) return 'Segunda Mente';
    final personaName = persona?.name.trim();
    if (personaName != null && personaName.isNotEmpty) return personaName;
    return segment.authorName!;
  }

  Future<void> _jumpToSegment(String targetId) async {
    final targetContext = _segmentKeys[targetId]?.currentContext;
    if (targetContext == null) return;
    final reduce = MediaQuery.disableAnimationsOf(context);
    await Scrollable.ensureVisible(
      targetContext,
      alignment: 0.3,
      duration: reduce ? Duration.zero : const Duration(milliseconds: 300),
    );
    if (!mounted) return;
    _flashTimer?.cancel();
    setState(() => _flashingSegmentId = targetId);
    _flashTimer = Timer(
      reduce
          ? const Duration(milliseconds: 150)
          : const Duration(milliseconds: 650),
      () {
        if (mounted) {
          setState(() => _flashingSegmentId = null);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final segments = widget.segments;
    final firstCentralIndex = segments.indexWhere((s) => !s.isPersona);
    final artifacts = widget.artifactsSection;

    final speakerCounts = <String, int>{};
    final indexById = <String, int>{};
    for (var i = 0; i < segments.length; i++) {
      final seg = segments[i];
      indexById[seg.id] = i;
      final key = _speakerKey(seg);
      speakerCounts[key] = (speakerCounts[key] ?? 0) + 1;
    }

    final personaIndices = <String, int>{};
    final children = <Widget>[];
    if (firstCentralIndex == -1 && artifacts != null) {
      children.add(artifacts);
    }

    for (var i = 0; i < segments.length; i++) {
      final seg = segments[i];
      final persona = _resolvePersona(seg);
      final speakerName = _displayName(seg, persona);
      final speakerKey = _speakerKey(seg);

      DiscussionSegment? targetSegment;
      var showReplyingTo = false;
      final replyToId = seg.replyTo;
      if (replyToId != null) {
        final targetIndex = indexById[replyToId];
        if (targetIndex != null && targetIndex < i) {
          targetSegment = segments[targetIndex];
          final repeatedAuthor = (speakerCounts[speakerKey] ?? 0) > 1;
          showReplyingTo = targetIndex != i - 1 || repeatedAuthor;
        }
      }

      final targetName = targetSegment == null
          ? null
          : _displayName(targetSegment, _resolvePersona(targetSegment));

      final hasPreviousContent =
          i > 0 || (firstCentralIndex == -1 && artifacts != null);

      final personaOccurrence =
          seg.isPersona ? (personaIndices[speakerKey] ?? 0) : 0;
      if (seg.isPersona) {
        personaIndices[speakerKey] = personaOccurrence + 1;
      }

      children.add(
        _buildSegmentItem(
          segment: seg,
          persona: persona,
          speakerName: speakerName,
          targetSegment: showReplyingTo ? targetSegment : null,
          targetName: showReplyingTo ? targetName : null,
          topPadding: hasPreviousContent ? 20.0 : 0.0,
          personaOccurrence: personaOccurrence,
        ),
      );

      if (i == firstCentralIndex && artifacts != null) {
        children.add(artifacts);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }

  Widget _buildSegmentItem({
    required DiscussionSegment segment,
    required CharacterModel? persona,
    required String speakerName,
    required DiscussionSegment? targetSegment,
    required String? targetName,
    required double topPadding,
    required int personaOccurrence,
  }) {
    final l10n = UserStorage.l10n;
    final isFlashing = _flashingSegmentId == segment.id;
    final reduce = MediaQuery.disableAnimationsOf(context);

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          speakerName,
          style: const TextStyle(
            fontSize: 13,
            height: 1.3,
            fontWeight: FontWeight.w600,
            color: HorizonteTokens.copperSoft,
          ),
        ),
        if (targetSegment != null && targetName != null)
          _ReplyingToOriginButton(
            label: l10n.chatReplyingTo(targetName),
            semanticLabel:
                l10n.chatReplyingToSemantics(speakerName, targetName),
            onTap: () => _jumpToSegment(targetSegment.id),
          )
        else
          const SizedBox(height: 6),
        MarkdownBody(
          data: segment.text,
          selectable: true,
          softLineBreak: true,
          styleSheet: widget.markdownStyleSheet,
        ),
      ],
    );

    final highlighted = AnimatedContainer(
      key: _keyFor(segment.id),
      duration: reduce ? Duration.zero : const Duration(milliseconds: 220),
      padding: isFlashing
          ? const EdgeInsets.symmetric(horizontal: 8, vertical: 6)
          : EdgeInsets.zero,
      decoration: BoxDecoration(
        color: isFlashing ? AppColors.chatFlashPersona : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: segment.isPersona
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(
                  child: persona != null
                      ? CharacterAvatar(
                          avatar: persona.avatar,
                          name: speakerName,
                          size: 40,
                          backgroundColor: AppColors.iconBgLight,
                        )
                      : DiscussionInitialsAvatar(
                          name: speakerName,
                          size: 40,
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(child: body),
              ],
            )
          : body,
    );

    final padded = Padding(
      padding: EdgeInsets.only(top: topPadding),
      child: highlighted,
    );

    if (!segment.isPersona) return padded;

    // The name, not the ID: personas may load while the reply streams, and a
    // key that changed then would replay the entrance.
    final stableAuthorKey =
        segment.authorName ?? segment.authorId ?? segment.id;
    return ChatMessageEntrance(
      key: ValueKey(
        personaOccurrence == 0
            ? 'chat_persona_reply_$stableAuthorKey'
            : 'chat_persona_reply_${stableAuthorKey}_$personaOccurrence',
      ),
      animate: widget.animateEntrance,
      alignment: Alignment.topLeft,
      duration: HorizonteTokens.actionDuration,
      child: padded,
    );
  }
}

class _ReplyingToOriginButton extends StatelessWidget {
  const _ReplyingToOriginButton({
    required this.label,
    required this.semanticLabel,
    required this.onTap,
  });

  final String label;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            widthFactor: 1.0,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.reply_rounded,
                    size: 14,
                    color: HorizonteTokens.muted,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      label,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.3,
                        color: HorizonteTokens.muted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
