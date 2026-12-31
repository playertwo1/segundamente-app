import 'package:memex/agent/voice_composer.dart';

/// Pure scheduling and local fallback helpers for daily persona messages.
class PersonaDailyScheduler {
  const PersonaDailyScheduler._();

  static const Duration minimumWorkDelay = Duration(minutes: 1);

  /// Formats [localNow] as `YYYY-MM-DD` in local calendar coordinates.
  static String formatLocalDateKey(DateTime localNow) {
    final year = localNow.year.toString().padLeft(4, '0');
    final month = localNow.month.toString().padLeft(2, '0');
    final day = localNow.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  /// Stable deduplication key per profile and local calendar day.
  static String profileDateKey(String userId, DateTime localNow) {
    return '$userId:${formatLocalDateKey(localNow)}';
  }

  /// Stable episode/turn ID used for idempotent history writes.
  static String episodeId(String userId, DateTime localNow) {
    return 'daily_persona:${profileDateKey(userId, localNow)}';
  }

  /// Target local [DateTime] for [localNow]'s calendar day.
  static DateTime scheduledDateTimeForDate(
    DateTime localNow,
    int hour,
    int minute,
  ) {
    return DateTime(
      localNow.year,
      localNow.month,
      localNow.day,
      hour.clamp(0, 23),
      minute.clamp(0, 59),
    );
  }

  /// Whether today's local scheduled time has arrived or passed.
  static bool isDueToday(DateTime localNow, int hour, int minute) {
    final target = scheduledDateTimeForDate(localNow, hour, minute);
    return !localNow.isBefore(target);
  }

  /// Computes the delay until the next scheduled evaluation.
  ///
  /// Never schedules past-day backlog; if today is already due or handled,
  /// targets tomorrow at `(hour, minute)`.
  static Duration nextTriggerDelay(
    DateTime localNow,
    int hour,
    int minute, {
    required bool alreadyHandledToday,
  }) {
    final todayTarget = scheduledDateTimeForDate(localNow, hour, minute);
    final nextTarget = (!alreadyHandledToday && localNow.isBefore(todayTarget))
        ? todayTarget
        : DateTime(
            localNow.year,
            localNow.month,
            localNow.day + 1,
            hour.clamp(0, 23),
            minute.clamp(0, 59),
          );
    final delta = nextTarget.difference(localNow);
    return delta < minimumWorkDelay ? minimumWorkDelay : delta;
  }

  /// Number of greeting variations per language.
  static const int greetingVariationCount = 6;

  /// Brief local greeting used when no context is eligible, AI fails, or
  /// network/companion services are unavailable. It invents no reason or
  /// memory and promises nothing. The variation is picked from the local
  /// calendar day of [date] plus a stable offset from the persona's name, so
  /// the day's greeting never repeats the previous day's, and personas
  /// differ on the same day.
  ///
  /// When [characterId] belongs to the F21 voice pilot and the pilot is active
  /// for [languageCode] (PT-BR), emits a short, question-free fallback line
  /// calibrated to that persona's voice rules instead of the generic template.
  static String localFallbackGreeting({
    required String characterName,
    required String languageCode,
    required DateTime date,
    String? characterId,
    bool? pilotVoiceEnabled,
  }) {
    final trimmedName = characterName.trim();
    final isPortuguese = languageCode.toLowerCase().startsWith('pt');
    final index = (_localDayNumber(date) + _nameOffset(trimmedName)) %
        greetingVariationCount;
    if (isPortuguese &&
        characterId != null &&
        VoiceComposer.isActiveFor(
          characterId: characterId,
          enabled: pilotVoiceEnabled,
          languageCode: languageCode,
        )) {
      final pilotLines = _pilotPtGreetings[characterId];
      if (pilotLines != null && pilotLines.isNotEmpty) {
        return pilotLines[index % pilotLines.length];
      }
    }
    return isPortuguese
        ? _ptGreeting(index, trimmedName)
        : _enGreeting(index, trimmedName);
  }

  /// Whole calendar days from 1970-01-01 to [date]'s local Y-M-D. Counting
  /// through `DateTime.utc` keeps DST shifts from changing the count.
  static int _localDayNumber(DateTime date) {
    final utcMidnight = DateTime.utc(date.year, date.month, date.day);
    return utcMidnight.millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
  }

  /// Stable offset derived from the name's code units. `String.hashCode` is
  /// not stable across runs, so it is not used here.
  static int _nameOffset(String name) {
    var hash = 0;
    for (final unit in name.codeUnits) {
      hash = (hash * 31 + unit) & 0x3fffffff;
    }
    return hash;
  }

  static const Map<String, List<String>> _pilotPtGreetings = {
    'amigo_bar': [
      'Passando só pra marcar ponto na mesa. Se pintar história, tô por aí.',
      'Café coado e conversa fiada não faltam por aqui hoje.',
      'Mais um dia de expediente no mundo. A cadeira tá livre quando quiser.',
      'Balcão aberto, zero sermão no cardápio de hoje.',
      'Tô encostado por aqui. Se o dia render causo, manda.',
      'Sem pressa nem discurso por aqui. Quando der vontade, puxa assunto.',
    ],
    'advogado_diabo': [
      'Consenso fácil costuma esconder um ponto fraco. Traga a tese quando quiser.',
      'Silêncio não prova acerto. Quando houver tese para testar, estou por aqui.',
      'A primeira resposta raramente resiste ao exame. O contraditório segue aberto.',
      'Certeza sem objeção envelhece mal. Se quiser ouvir o outro lado, basta trazer.',
      'Concordância automática não ajuda ninguém. Fico à disposição para o debate.',
      'Boa parte dos erros nasce do óbvio. Quando quiser questionar algo, apareça.',
    ],
    'escuta_atenta': [
      'Passando em silêncio por aqui hoje.',
      'Sem pressa, o espaço segue aberto quando quiser falar.',
      'Por perto hoje, se der vontade de conversar.',
      'Acompanho no seu ritmo, sem necessidade de responder agora.',
      'Um aceno tranquilo para o seu dia.',
      'Quando quiser dividir alguma coisa, sigo ouvindo.',
    ],
    'calmo_crise': [
      'Escolhe uma prioridade agora. O resto espera.',
      'Resolve o menor bloco primeiro. Deixa o secundário para depois.',
      'Fecha o que está aberto hoje. Adia o que não vence agora.',
      'Tira um item da frente agora. O que sobrar fica para mais tarde.',
      'Define o próximo passo simples. O restante aguarda sem pressa.',
      'Começa pelo essencial de hoje. O paralelo fica para depois.',
    ],
    'provocador_criativo': [
      'Troca a caneca de mão hoje. Cada gole só vale com a mão errada.',
      'Muda uma cadeira de lugar por cinco minutos. Só pode sentar nela de lado.',
      'Batiza a primeira porta de hoje com nome de planeta. Fala o nome baixo.',
      'Conta três objetos da mesma cor no cômodo. O quarto fica proibido.',
      'Atravessa um corredor em câmera lenta hoje. Proibido explicar o motivo.',
      'Bebe água olhando pro teto uma vez hoje. Sem piscar até o último gole.',
    ],
  };

  static String _ptGreeting(int index, String name) {
    final who = name.isEmpty ? '' : ', aqui é $name';
    return switch (index) {
      0 => 'Oi$who! Tudo bem por aí hoje?',
      1 => 'Oi$who! Como está o seu dia até agora?',
      2 => 'Ei$who! Como você está hoje?',
      3 => 'Oi$who! Alguma novidade por aí hoje?',
      4 => 'Olá$who! Como estão as coisas hoje?',
      _ => 'Oi$who! O que tem ocupado a sua cabeça hoje?',
    };
  }

  static String _enGreeting(int index, String name) {
    final who = name.isEmpty ? '' : ', this is $name';
    return switch (index) {
      0 => 'Hi$who! How are you doing today?',
      1 => 'Hi$who! How is your day going so far?',
      2 => 'Hey$who! How are you holding up today?',
      3 => 'Hi$who! Anything new on your side today?',
      4 => 'Hello$who! How are things going today?',
      _ => 'Hey$who! What has been on your mind today?',
    };
  }
}
