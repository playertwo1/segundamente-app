// Standalone entry point for the transparent-memory prototype (PR #15).
//
//   flutter run --flavor globalDev -t lib/ui/memory_review/memory_review_prototype_main.dart
//
// It runs only fictitious data, touches no real memory and is not part of the
// app navigation.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'package:memex/ui/memory_review/view_models/memory_review_viewmodel.dart';
import 'package:memex/ui/memory_review/widgets/memory_review_screen.dart';

void main() {
  final vm = MemoryReviewViewModel(
    store: InMemoryMemoryReviewStore(sampleMemoryReviewItems()),
    scopes: sampleMemoryScopes,
  );
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en'), Locale('pt')],
      home: MemoryReviewScreen(viewModel: vm),
    ),
  );
}
