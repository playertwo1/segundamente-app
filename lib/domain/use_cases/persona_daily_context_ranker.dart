import 'package:memex/agent/conversation_voice.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/persona_daily_message.dart';
import 'package:memex/domain/models/timeline_card_model.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/use_cases/todo_schedule_calculator.dart';

/// Deterministic candidate ranking, cooldown deduplication, and why-now prompt
/// builder for daily persona contextual nudges.
class PersonaDailyContextRanker {
  const PersonaDailyContextRanker._();

  /// Cooldown window during which an unchanged item will not be nudged again.
  static const Duration cooldownWindow = Duration(days: 7);

  /// Minimum relevance score required to send a contextual nudge instead of
  /// falling back to a short natural greeting.
  static const int minRelevanceScore = 30;

  /// Minimum character count for a timeline note to be eligible.
  static const int minNoteLength = 12;

  /// Maximum summary length passed into the prompt.
  static const int maxSummaryLength = 240;

  /// Stalled threshold (days) for undated open commitments.
  static const int stalledCommitmentDays = 3;

  /// Returns true when [candidate] was already nudged within [cooldownWindow]
  /// and has not been updated since that nudge.
  static bool isExcludedByCooldown({
    required PersonaDailyContextCandidate candidate,
    required List<PersonaDailyNudgedEntry> recentNudges,
    required DateTime now,
  }) {
    final candidateUpdatedAt = candidate.effectiveUpdatedAt;
    for (final entry in recentNudges) {
      if (entry.factId != candidate.factId) continue;
      if (now.difference(entry.nudgedAt) < cooldownWindow &&
          !candidateUpdatedAt.isAfter(entry.updatedAt)) {
        return true;
      }
    }
    return false;
  }

  /// Prunes expired cooldown entries outside [cooldownWindow] and records a
  /// new nudge for [factId].
  static List<PersonaDailyNudgedEntry> pruneAndRecordNudge(
    List<PersonaDailyNudgedEntry> existing, {
    required String factId,
    required DateTime updatedAt,
    required DateTime nudgedAt,
  }) {
    final retained = <PersonaDailyNudgedEntry>[];
    for (final entry in existing) {
      if (entry.factId.isEmpty || entry.factId == factId) continue;
      if (nudgedAt.difference(entry.nudgedAt) < cooldownWindow) {
        retained.add(entry);
      }
    }
    retained.add(
      PersonaDailyNudgedEntry(
        factId: factId,
        updatedAt: updatedAt,
        nudgedAt: nudgedAt,
      ),
    );
    return List.unmodifiable(retained);
  }

  /// Deterministically scores and selects the best unseen note or open
  /// commitment candidate, or returns `null` if no candidate meets
  /// [minRelevanceScore].
  static PersonaDailyContextCandidate? selectBestCandidate({
    required List<TimelineCardModel> cards,
    required List<TodoItem> todos,
    required List<PersonaDailyNudgedEntry> recentNudges,
    required DateTime now,
  }) {
    final activeNudgesByFactId = <String, PersonaDailyNudgedEntry>{};
    for (final entry in recentNudges) {
      if (entry.factId.isEmpty) continue;
      if (now.difference(entry.nudgedAt) < cooldownWindow) {
        final previous = activeNudgesByFactId[entry.factId];
        if (previous == null || entry.nudgedAt.isAfter(previous.nudgedAt)) {
          activeNudgesByFactId[entry.factId] = entry;
        }
      }
    }

    final scored = <PersonaDailyContextCandidate>[];

    for (final card in cards) {
      final candidate = _scoreCard(
        card,
        activeNudgesByFactId: activeNudgesByFactId,
        now: now,
      );
      if (candidate != null && candidate.score >= minRelevanceScore) {
        scored.add(candidate);
      }
    }

    for (final todo in todos) {
      final candidate = _scoreCommitment(
        todo,
        activeNudgesByFactId: activeNudgesByFactId,
        now: now,
      );
      if (candidate != null && candidate.score >= minRelevanceScore) {
        scored.add(candidate);
      }
    }

    if (scored.isEmpty) return null;

    scored.sort((a, b) {
      final scoreCmp = b.score.compareTo(a.score);
      if (scoreCmp != 0) return scoreCmp;

      if (a.kind != b.kind) {
        return a.kind == PersonaDailyContextKind.commitment ? -1 : 1;
      }

      final updatedCmp = b.effectiveUpdatedAt.compareTo(a.effectiveUpdatedAt);
      if (updatedCmp != 0) return updatedCmp;

      return a.factId.compareTo(b.factId);
    });

    return scored.first;
  }

  /// Builds the localized LLM prompt with candidate age and explicit
  /// [whyNowSignal], instructing the persona to stay concise (max 2 sentences)
  /// and briefly state why the item is worth revisiting now.
  static String buildContextPrompt({
    required CharacterModel character,
    required PersonaDailyContextCandidate candidate,
    required String languageCode,
    required DateTime now,
  }) {
    final isPortuguese = languageCode.toLowerCase().startsWith('pt');
    final ageLabel = formatCandidateAge(
      timestamp: candidate.timestamp,
      now: now,
      isPortuguese: isPortuguese,
    );
    final signal = (candidate.whyNowSignal ?? '').trim().isNotEmpty
        ? candidate.whyNowSignal!.trim()
        : (candidate.kind == PersonaDailyContextKind.commitment
            ? 'open_commitment'
            : 'recent_note');
    final reasonDescription = describeWhyNowSignal(
      signal,
      isPortuguese: isPortuguese,
    );
    final isCommitment = candidate.kind == PersonaDailyContextKind.commitment;
    final title =
        (candidate.title ?? '').trim().isEmpty ? '-' : candidate.title!.trim();

    if (isPortuguese) {
      final itemNoun = isCommitment ? 'compromisso em aberto' : 'anotação';
      return 'Você é ${character.name}. Escreva uma única mensagem curta e natural (máximo 2 frases) para puxar assunto hoje sobre este $itemNoun do usuário, explicando brevemente por que vale revisitar este item agora e fazendo uma pergunta concreta sem inventar fatos:\n'
          'Tipo: $itemNoun\n'
          'Título: $title\n'
          'Resumo: ${candidate.summary}\n'
          'Idade do item: $ageLabel\n'
          'Sinal de relevância agora (whyNowSignal=$signal): $reasonDescription\n'
          'Cite o item de forma clara, diga em poucas palavras por que ele importa agora e inclua um convite breve para revisitar.\n'
          '\n'
          '$conversationVoiceRules'
          'Escreva a mensagem em português do Brasil.';
    }

    final itemNoun = isCommitment ? 'open commitment' : 'note';
    return 'You are ${character.name}. Write a single short, natural message (max 2 sentences) to start a conversation today about this user $itemNoun, briefly stating why this item is worth revisiting now and asking a concrete question without inventing facts:\n'
        'Type: $itemNoun\n'
        'Title: $title\n'
        'Summary: ${candidate.summary}\n'
        'Item age: $ageLabel\n'
        'Why-now signal (whyNowSignal=$signal): $reasonDescription\n'
        'Name the item clearly, explain briefly why it matters now, and include a brief invitation to revisit it.\n'
        '\n'
        '$conversationVoiceRules'
        'Write the message in English.';
  }

  /// Formats candidate age relative to [now] in Portuguese or English.
  static String formatCandidateAge({
    required DateTime timestamp,
    required DateTime now,
    required bool isPortuguese,
  }) {
    final rawDiff = now.difference(timestamp);
    final diff = rawDiff.isNegative ? Duration.zero : rawDiff;
    final days = diff.inDays;
    if (days == 0) {
      final hours = diff.inHours;
      if (hours <= 0) {
        return isPortuguese ? 'hoje' : 'today';
      }
      if (hours == 1) {
        return isPortuguese ? 'há 1 hora' : '1 hour ago';
      }
      return isPortuguese ? 'há $hours horas' : '$hours hours ago';
    }
    if (days == 1) {
      return isPortuguese ? 'há 1 dia' : '1 day ago';
    }
    return isPortuguese ? 'há $days dias' : '$days days ago';
  }

  /// Maps a deterministic [whyNowSignal] key to a short human-readable rationale.
  static String describeWhyNowSignal(
    String signal, {
    required bool isPortuguese,
  }) {
    if (isPortuguese) {
      return switch (signal) {
        'open_commitment_due_today' =>
          'Compromisso em aberto com prazo para hoje.',
        'open_commitment_overdue' =>
          'Compromisso em aberto com prazo vencido que ainda não foi concluído.',
        'open_commitment_due_soon' =>
          'Compromisso em aberto com prazo nos próximos dias.',
        'stalled_commitment' =>
          'Compromisso em aberto parado há alguns dias sem conclusão.',
        'open_commitment_recent' =>
          'Compromisso em aberto registrado recentemente.',
        'open_commitment_upcoming' =>
          'Compromisso em aberto se aproximando do prazo.',
        'recent_update' =>
          'Anotação atualizada ou revisitada recentemente pelo usuário.',
        'open_question' =>
          'Anotação recente que contém uma pergunta ou decisão em aberto.',
        'recent_note' => 'Anotação recente ainda não retomada.',
        'revisit_note' => 'Anotação da última semana que vale retomar agora.',
        _ => 'Item relevante para revisitar hoje.',
      };
    }

    return switch (signal) {
      'open_commitment_due_today' => 'Open commitment due today.',
      'open_commitment_overdue' =>
        'Open commitment past its due date and still unfinished.',
      'open_commitment_due_soon' =>
        'Open commitment with an upcoming deadline in the next few days.',
      'stalled_commitment' =>
        'Open commitment that has been stalled for several days.',
      'open_commitment_recent' => 'Recently recorded open commitment.',
      'open_commitment_upcoming' => 'Open commitment approaching its deadline.',
      'recent_update' => 'Note recently updated or revisited by the user.',
      'open_question' => 'Recent note containing an open question or decision.',
      'recent_note' => 'Recent unseen note not yet revisited.',
      'revisit_note' => 'Note from the past week worth revisiting now.',
      _ => 'Relevant item worth revisiting today.',
    };
  }

  static PersonaDailyContextCandidate? _scoreCard(
    TimelineCardModel card, {
    required Map<String, PersonaDailyNudgedEntry> activeNudgesByFactId,
    required DateTime now,
  }) {
    if (card.id.isEmpty) return null;
    final normalizedStatus = card.status.trim().toLowerCase();
    if (normalizedStatus == 'failed' || normalizedStatus == 'deleted') {
      return null;
    }

    final trimmedRaw = (card.rawText ?? '').trim();
    final trimmedTitle = (card.title ?? '').trim();
    final content = trimmedRaw.isNotEmpty ? trimmedRaw : trimmedTitle;
    if (content.length < minNoteLength) return null;

    final previousNudge = activeNudgesByFactId[card.id];
    final wasUpdatedAfterNudge = previousNudge != null &&
        card.timestamp.isAfter(previousNudge.updatedAt);
    if (previousNudge != null && !wasUpdatedAfterNudge) {
      return null;
    }

    final rawAge = now.difference(card.timestamp);
    final age = rawAge.isNegative ? Duration.zero : rawAge;
    final ageHours = age.inHours;
    final ageDays = age.inDays;

    int score;
    if (ageHours <= 24) {
      score = 75;
    } else if (ageDays <= 3) {
      score = 60;
    } else if (ageDays <= 7) {
      score = 45;
    } else if (ageDays <= 14) {
      score = 32;
    } else {
      score = 15;
    }

    final hasOpenQuestion = content.contains('?');
    if (wasUpdatedAfterNudge) {
      score += 15;
    } else if (previousNudge == null) {
      score += 5;
    }
    if (hasOpenQuestion && ageDays <= 14) {
      score += 8;
    }

    final String whyNowSignal;
    if (wasUpdatedAfterNudge) {
      whyNowSignal = 'recent_update';
    } else if (hasOpenQuestion) {
      whyNowSignal = 'open_question';
    } else if (ageDays <= 3) {
      whyNowSignal = 'recent_note';
    } else {
      whyNowSignal = 'revisit_note';
    }

    final summary = content.length > maxSummaryLength
        ? content.substring(0, maxSummaryLength)
        : content;

    return PersonaDailyContextCandidate(
      factId: card.id,
      title: trimmedTitle.isNotEmpty ? trimmedTitle : null,
      summary: summary,
      timestamp: card.timestamp,
      updatedAt: card.timestamp,
      kind: PersonaDailyContextKind.note,
      whyNowSignal: whyNowSignal,
      score: score,
      hasCardOrigin: true,
    );
  }

  static PersonaDailyContextCandidate? _scoreCommitment(
    TodoItem item, {
    required Map<String, PersonaDailyNudgedEntry> activeNudgesByFactId,
    required DateTime now,
  }) {
    if (item.done || item.isTombstoned) return null;
    final text = item.text.trim();
    if (text.length < 3) return null;

    if (item.snoozedUntil != null) {
      final snoozedUntil = DateTime.tryParse(item.snoozedUntil!);
      if (snoozedUntil != null && snoozedUntil.isAfter(now)) {
        return null;
      }
    }

    final factId = 'todo:${item.id}';
    final createdAt = DateTime.tryParse(item.createdAt) ?? now;
    // Encode TodoItem.version monotonically so edits invalidate cooldown.
    final updatedAt = createdAt.add(Duration(milliseconds: item.version));

    final previousNudge = activeNudgesByFactId[factId];
    final wasUpdatedAfterNudge =
        previousNudge != null && updatedAt.isAfter(previousNudge.updatedAt);
    if (previousNudge != null && !wasUpdatedAfterNudge) {
      return null;
    }

    final tzName = item.timeZone.isNotEmpty ? item.timeZone : todoTimeZone;
    final status = TodoScheduleCalculator.statusFor(
      dueDate: item.dueDate,
      now: now,
      timeZone: tzName,
      dueTime: item.dueTime,
    );

    final rawAge = now.difference(createdAt);
    final ageDays = rawAge.isNegative ? 0 : rawAge.inDays;

    int score;
    String whyNowSignal;

    switch (status) {
      case TodoDateStatus.today:
        score = 95;
        whyNowSignal = 'open_commitment_due_today';
        break;
      case TodoDateStatus.overdue:
        score = 90;
        whyNowSignal = 'open_commitment_overdue';
        break;
      case TodoDateStatus.upcoming:
        final daysUntilDue = _daysUntilDue(item.dueDate, now, tzName);
        if (daysUntilDue != null && daysUntilDue <= 3) {
          score = 80;
          whyNowSignal = 'open_commitment_due_soon';
        } else if (daysUntilDue != null && daysUntilDue <= 7) {
          score = 45;
          whyNowSignal = 'open_commitment_upcoming';
        } else {
          score = 20;
          whyNowSignal = 'open_commitment_upcoming';
        }
        break;
      case TodoDateStatus.noDate:
        if (ageDays >= stalledCommitmentDays && ageDays <= 30) {
          score = 70;
          whyNowSignal = 'stalled_commitment';
        } else if (ageDays < stalledCommitmentDays) {
          score = 65;
          whyNowSignal = 'open_commitment_recent';
        } else {
          score = 25;
          whyNowSignal = 'stalled_commitment';
        }
        break;
    }

    score += switch (item.priority) {
      TodoPriority.urgent => 10,
      TodoPriority.high => 6,
      TodoPriority.normal => 0,
      TodoPriority.low => -5,
    };

    if (previousNudge == null) {
      score += 5;
    } else if (wasUpdatedAfterNudge) {
      score += 8;
    }

    final dueSuffix = item.dueDate != null
        ? ' (${item.dueDate}${item.dueTime != null ? ' ${item.dueTime}' : ''})'
        : '';
    final fullSummary = '$text$dueSuffix';
    final summary = fullSummary.length > maxSummaryLength
        ? fullSummary.substring(0, maxSummaryLength)
        : fullSummary;

    return PersonaDailyContextCandidate(
      factId: factId,
      title: text,
      summary: summary,
      timestamp: createdAt,
      updatedAt: updatedAt,
      kind: PersonaDailyContextKind.commitment,
      whyNowSignal: whyNowSignal,
      score: score,
      hasCardOrigin: false,
    );
  }

  static int? _daysUntilDue(String? dueDate, DateTime now, String timeZone) {
    if (dueDate == null) return null;
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(dueDate);
    if (match == null) return null;
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    final dueUtc = DateTime.utc(year, month, day);
    if (dueUtc.year != year || dueUtc.month != month || dueUtc.day != day) {
      return null;
    }
    final localNow = TodoScheduleCalculator.dateTimeInTimeZone(now, timeZone);
    final todayUtc = DateTime.utc(localNow.year, localNow.month, localNow.day);
    return dueUtc.difference(todayUtc).inDays;
  }
}
