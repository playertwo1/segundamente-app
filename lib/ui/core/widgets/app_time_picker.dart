import 'package:flutter/material.dart';

/// [showTimePicker] that types hours in the same format it displays.
///
/// Flutter draws the picker in the locale's format (24 h in Portuguese) but
/// reads typed hours by the system setting. With the phone on 12 h that
/// rejects 13–23 and turns a typed 06 into 18, so both must agree.
Future<TimeOfDay?> showAppTimePicker({
  required BuildContext context,
  required TimeOfDay initialTime,
}) {
  final localeUses24h = hourFormat(
        of: MaterialLocalizations.of(context).timeOfDayFormat(),
      ) !=
      HourFormat.h;
  return showTimePicker(
    context: context,
    initialTime: initialTime,
    builder: (context, child) => localeUses24h
        ? MediaQuery(
            data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
            child: child!,
          )
        : child!,
  );
}
