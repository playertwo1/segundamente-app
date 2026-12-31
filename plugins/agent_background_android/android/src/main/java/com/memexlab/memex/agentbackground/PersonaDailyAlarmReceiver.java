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

/**
 * Wakes the daily persona message at its time.
 *
 * <p>WorkManager alone is not enough: when the app goes unused for a day Android moves it to a rare
 * standby bucket and holds the delayed job until the app is opened. An alarm that is allowed while
 * idle still fires, and starts the same Dart task as an expedited job. The Dart service sends at
 * most one message a day, so the delayed WorkManager job stays as a backup.
 */
public final class PersonaDailyAlarmReceiver extends BroadcastReceiver {
  private static final String TAG = "PersonaDailyAlarm";
  private static final String ACTION_FIRE = "com.memexlab.memex.persona_daily.FIRE";
  private static final String PREFS = "persona_daily_alarm";
  private static final String KEY_TRIGGER_AT = "triggerAtMillis";
  // Same names as persona_daily_message_service.dart and the workmanager plugin.
  private static final String DART_TASK = "persona_daily_message";
  private static final String UNIQUE_WORK = "persona_daily_message_alarm";
  private static final String WORKER_CLASS = "dev.fluttercommunity.workmanager.BackgroundWorker";
  private static final String WORKER_TASK_KEY = "dev.fluttercommunity.workmanager.DART_TASK";

  static void schedule(Context context, long triggerAtMillis) {
    prefs(context).edit().putLong(KEY_TRIGGER_AT, triggerAtMillis).apply();
    arm(context, triggerAtMillis);
  }

  static void cancel(Context context) {
    prefs(context).edit().remove(KEY_TRIGGER_AT).apply();
    context.getSystemService(AlarmManager.class).cancel(fireIntent(context));
  }

  @Override
  public void onReceive(Context context, Intent intent) {
    if (ACTION_FIRE.equals(intent.getAction())) {
      startDartTask(context);
      return;
    }
    // Reboot or app update: alarms are gone. One already in the past fires right away.
    long triggerAt = prefs(context).getLong(KEY_TRIGGER_AT, 0);
    if (triggerAt > 0) {
      arm(context, triggerAt);
    }
  }

  private static void arm(Context context, long triggerAtMillis) {
    AlarmManager alarms = context.getSystemService(AlarmManager.class);
    PendingIntent intent = fireIntent(context);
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

  private static void startDartTask(Context context) {
    try {
      Class<? extends ListenableWorker> worker =
          Class.forName(WORKER_CLASS).asSubclass(ListenableWorker.class);
      OneTimeWorkRequest.Builder request =
          new OneTimeWorkRequest.Builder(worker)
              .setInputData(new Data.Builder().putString(WORKER_TASK_KEY, DART_TASK).build());
      // Before Android 12 an expedited job needs a foreground notification the worker does not have.
      if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
        request.setExpedited(OutOfQuotaPolicy.RUN_AS_NON_EXPEDITED_WORK_REQUEST);
      }
      WorkManager.getInstance(context)
          .enqueueUniqueWork(UNIQUE_WORK, ExistingWorkPolicy.KEEP, request.build());
    } catch (ClassNotFoundException e) {
      Log.e(TAG, "WorkManager worker not found", e);
    }
  }

  private static PendingIntent fireIntent(Context context) {
    return PendingIntent.getBroadcast(
        context,
        0,
        new Intent(context, PersonaDailyAlarmReceiver.class).setAction(ACTION_FIRE),
        PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
  }

  private static SharedPreferences prefs(Context context) {
    return context.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
  }
}
