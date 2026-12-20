import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/character_initiative_service.dart';
import 'package:memex/data/services/character_initiative_wake_scheduler.dart';
import 'package:memex/data/services/character_service.dart';
import 'package:memex/data/services/file_logger_service.dart';
import 'package:memex/data/services/local_task_executor.dart';
import 'package:memex/data/services/sqlite_busy_retry.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/user_storage.dart';

class CharacterInitiativeBackgroundWorker {
  static const Duration _maxRunDuration = Duration(seconds: 25);
  static const Duration _defaultRetryDelay = Duration(minutes: 15);
  static const int _databaseMaxAttempts = 3;

  static bool isInitiativeWakeTask(String taskName) {
    return taskName == WorkmanagerCharacterInitiativeWakeScheduler.taskName ||
        taskName == WorkmanagerCharacterInitiativeWakeScheduler.uniqueName;
  }

  static Future<bool> run({
    Future<String?> Function()? getUserId,
    Future<CharacterModel?> Function(String userId)? getPrimaryCompanion,
    Future<void> Function(String userId)? initializeTaskQueue,
    LocalTaskExecutor? executor,
    CharacterInitiativeWakeScheduler? scheduler,
    Duration maxRunDuration = _maxRunDuration,
    Duration databaseRetryDelay = const Duration(milliseconds: 300),
    DateTime Function()? clock,
  }) async {
    WidgetsFlutterBinding.ensureInitialized();
    await setupLogger();
    final logger = getLogger('CharacterInitiativeBackgroundWorker');

    try {
      await UserStorage.initL10n();
      final userId = await (getUserId ?? UserStorage.getUserId)();
      if (userId == null || userId.isEmpty) {
        logger.info('Skipping character initiative wake: no active user.');
        return true;
      }

      final primaryCompanion = await (getPrimaryCompanion ??
          CharacterService.instance.getPrimaryCompanion)(userId);
      if (primaryCompanion == null || !primaryCompanion.enabled) {
        logger.info(
          'Skipping character initiative wake: primary companion not enabled.',
        );
        return true;
      }

      final taskExecutor = executor ?? LocalTaskExecutor.instance;
      final wakeScheduler =
          scheduler ?? WorkmanagerCharacterInitiativeWakeScheduler();
      final now = (clock ?? DateTime.now)();

      final result = await SqliteBusyRetry.run(
        operation: 'character initiative wake',
        logger: logger,
        maxAttempts: _databaseMaxAttempts,
        retryDelay: databaseRetryDelay,
        action: () async {
          if (initializeTaskQueue != null) {
            await initializeTaskQueue(userId);
          } else {
            await MemexRouter.ensureTaskQueueInitializedForBackgroundTask(
              userId,
              executor: taskExecutor,
            );
          }
          return taskExecutor.drainAvailableTasks(
            userId: userId,
            maxDuration: maxRunDuration,
            stopWhenDone: true,
            taskTypes: const {CharacterInitiativeService.taskType},
          );
        },
      );

      if (result.snapshot.hasActiveTasks) {
        final retryDelay = result.nextRunnableDelay ?? _defaultRetryDelay;
        await wakeScheduler.schedule(wakeAt: now.add(retryDelay));
      }

      logger.info(
        'Character initiative wake finished. '
        'active=${result.snapshot.total}, timedOut=${result.timedOut}, '
        'deferred=${result.deferredToAnotherOwner}',
      );
      return true;
    } catch (e, stackTrace) {
      logger.severe('Character initiative wake failed', e, stackTrace);
      return false;
    } finally {
      await FileLoggerService.instance.dispose();
    }
  }
}
