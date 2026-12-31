package com.memexlab.memex.agentbackground;

import android.app.AlarmManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.Build;
import android.util.Log;
import androidx.work.Data;
import androidx.work.ExistingWorkPolicy;
import androidx.work.ListenableWorker;
import androidx.work.OneTimeWorkRequest;
import androidx.work.OutOfQuotaPolicy;
import androidx.work.WorkManager;
import java.util.Map;

/**
 * Starts a background Dart task at a time the person chose.
 *
 * <p>WorkManager alone is not enough: when the app goes unused for a day Android moves it to a rare
 * standby bucket and holds delayed jobs until the app is opened. An alarm that is allowed while
 * idle still fires, and starts the same Dart task as an expedited job. The tasks do not repeat what
 * they already sent, so their WorkManager jobs stay as a backup.
 */
public final class TaskAlarmReceiver extends BroadcastReceiver {
  private static final String TAG = "TaskAlarm";
  private static final String ACTION_FIRE_PREFIX = "com.memexlab.memex.task_alarm.FIRE.";
  // Dart task name -> epoch milliseconds.
  private static final String PREFS = "task_alarms";
  // Same names as the workmanager plugin.
  private static final String WORKER_CLASS = "dev.fluttercommunity.workmanager.BackgroundWorker";
  private static final String WORKER_TASK_KEY = "dev.fluttercommunity.workmanager.DART_TASK";

  static void schedule(Context context, String task, long triggerAtMillis) {
    prefs(context).edit().putLong(task, triggerAtMillis).apply();
    arm(context, task, triggerAtMillis);
  }

  static void cancel(Context context, String task) {
    prefs(context).edit().remove(task).apply();
    context.getSystemService(AlarmManager.class).cancel(fireIntent(context, task));
  }

  @Override
  public void onReceive(Context context, Intent intent) {
    String action = intent.getAction();
    if (action != null && action.startsWith(ACTION_FIRE_PREFIX)) {
      startDartTask(context, action.substring(ACTION_FIRE_PREFIX.length()));
      return;
    }
    // Reboot or app update: alarms are gone. One already in the past fires right away.
    for (Map.Entry<String, ?> entry : prefs(context).getAll().entrySet()) {
      if (entry.getValue() instanceof Long) {
        arm(context, entry.getKey(), (Long) entry.getValue());
      }
    }
  }

  private static void arm(Context context, String task, long triggerAtMillis) {
    AlarmManager alarms = context.getSystemService(AlarmManager.class);
    PendingIntent intent = fireIntent(context, task);
    // Exact only when the person already allowed it for task reminders; never asked for here.
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()) {
      try {
        alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, intent);
        return;
      } catch (SecurityException e) {
        Log.w(TAG, "Exact alarm refused, using an approximate one", e);
      }
    }
    alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, intent);
  }

  private static void startDartTask(Context context, String task) {
    try {
      Class<? extends ListenableWorker> worker =
          Class.forName(WORKER_CLASS).asSubclass(ListenableWorker.class);
      OneTimeWorkRequest.Builder request =
          new OneTimeWorkRequest.Builder(worker)
              .setInputData(new Data.Builder().putString(WORKER_TASK_KEY, task).build());
      // Before Android 12 an expedited job needs a foreground notification the worker does not have.
      if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
        request.setExpedited(OutOfQuotaPolicy.RUN_AS_NON_EXPEDITED_WORK_REQUEST);
      }
      WorkManager.getInstance(context)
          .enqueueUniqueWork(task + "_alarm", ExistingWorkPolicy.KEEP, request.build());
    } catch (ClassNotFoundException e) {
      Log.e(TAG, "WorkManager worker not found", e);
    }
  }

  private static PendingIntent fireIntent(Context context, String task) {
    // The task is in the action, so each task has its own alarm.
    return PendingIntent.getBroadcast(
        context,
        0,
        new Intent(context, TaskAlarmReceiver.class).setAction(ACTION_FIRE_PREFIX + task),
        PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
  }

  private static SharedPreferences prefs(Context context) {
    return context.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
  }
}
