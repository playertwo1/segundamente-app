/// Card data is written by the model, so a field can come with an unexpected
/// type (a number where text was asked, `lat` as an integer, a null item).
/// These readers turn it into something showable instead of breaking the card.
library;

String? cardText(Object? value) {
  if (value == null || value is Map || value is List) return null;
  return value is String ? value : value.toString();
}

num? cardNumber(Object? value) {
  final number = switch (value) {
    final num n => n,
    final String s => num.tryParse(s.trim().replaceAll(',', '.')),
    _ => null,
  };
  return number == null || !number.isFinite ? null : number;
}

double? cardDouble(Object? value) => cardNumber(value)?.toDouble();

bool? cardBool(Object? value) => switch (value) {
      final bool b => b,
      'true' => true,
      'false' => false,
      _ => null,
    };

List<dynamic>? cardList(Object? value) => value is List ? value : null;

Map<String, dynamic>? cardMap(Object? value) => value is Map
    ? {
        for (final entry in value.entries)
          if (entry.key != null) entry.key.toString(): entry.value,
      }
    : null;

/// The items of [value] that are maps.
List<Map<String, dynamic>> cardMaps(Object? value) =>
    (cardList(value) ?? const []).map(cardMap).nonNulls.toList();

/// The items of [value] that can be shown as text.
List<String> cardTexts(Object? value) =>
    (cardList(value) ?? const []).map(cardText).nonNulls.toList();
