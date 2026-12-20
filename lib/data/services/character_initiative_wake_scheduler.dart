import 'package:flutter/foundation.dart';
import 'package:workmanager/workmanager.dart';

abstract class CharacterInitiativeWakeScheduler {
  Future<void> schedule({required DateTime wakeAt});

  Future<void> cancel();
}

class WorkmanagerCharacterInitiativeWakeScheduler
    implements CharacterInitiativeWakeScheduler {
  WorkmanagerCharacterInitiativeWakeScheduler({
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  static const String uniqueName = 'character_initiative_wake';
  static const String taskName = 'characterInitiativeWakeTask';
  static const String tag = 'character_initiative';

  @visibleForTesting
  static const ExistingWorkPolicy existingWorkPolicy = ExistingWorkPolicy.replace;

  final DateTime Function() _clock;

  @override
  Future<void> schedule({required DateTime wakeAt}) async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return;
    }

    final rawDelay = wakeAt.difference(_clock());
    final initialDelay = rawDelay.isNegative ? Duration.zero : rawDelay;

    await Workmanager().registerOneOffTask(
      uniqueName,
      taskName,
      inputData: const {'source': tag},
      initialDelay: initialDelay,
      constraints: Constraints(
        networkType: NetworkType.notRequired,
        requiresBatteryNotLow: false,
        requiresCharging: false,
        requiresDeviceIdle: false,
        requiresStorageNotLow: false,
      ),
      existingWorkPolicy: existingWorkPolicy,
      tag: tag,
    );
    debugPrint(
      'Character initiative wake scheduled (delay: ${initialDelay.inSeconds}s)',
    );
  }

  @override
  Future<void> cancel() {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return Future.value();
    }
    return Workmanager().cancelByUniqueName(uniqueName);
  }
}

class NoopCharacterInitiativeWakeScheduler
    implements CharacterInitiativeWakeScheduler {
  const NoopCharacterInitiativeWakeScheduler();

  @override
  Future<void> schedule({required DateTime wakeAt}) async {}

  @override
  Future<void> cancel() async {}
}
