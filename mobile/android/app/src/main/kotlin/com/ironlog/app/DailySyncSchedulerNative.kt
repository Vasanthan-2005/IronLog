package com.ironlog.app

import android.app.AlarmManager
import android.app.PendingIntent
import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import java.util.Calendar
import java.util.concurrent.atomic.AtomicBoolean

object DailySyncSchedulerNative {
  private const val PREFS_NAME = "ironlog_daily_sync_prefs"
  private const val KEY_AUTO_SYNC_ENABLED = "auto_sync_noon_enabled"
  private const val KEY_SYNC_DUE_SINCE_MS = "sync_due_since_ms"
  private const val ALARM_REQUEST_CODE = 9601
  private const val JOB_ID = 9602
  private const val OPEN_APP_DELAY_MS = 60_000L
  private const val ACTION_NOON_SYNC = "com.ironlog.app.ACTION_DAILY_NOON_SYNC"

  private val bgRunning = AtomicBoolean(false)

  /// The open app sends its changes itself. A second engine next to it would only slow it down.
  @Volatile var isAppOpen = false

  fun computeNextNoonMillis(nowMs: Long = System.currentTimeMillis()): Long {
    val cal = Calendar.getInstance().apply {
      timeInMillis = nowMs
      set(Calendar.HOUR_OF_DAY, 12)
      set(Calendar.MINUTE, 0)
      set(Calendar.SECOND, 0)
      set(Calendar.MILLISECOND, 0)
    }
    if (cal.timeInMillis <= nowMs + 1000L) {
      cal.add(Calendar.DAY_OF_YEAR, 1)
    }
    return cal.timeInMillis
  }

  fun cancelLegacyNoonAlarm(context: Context) {
    val appCtx = context.applicationContext
    val alarmManager =
      appCtx.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
    val pi = PendingIntent.getBroadcast(
      appCtx,
      ALARM_REQUEST_CODE,
      Intent(appCtx, DailySyncAlarmReceiver::class.java).apply {
        action = ACTION_NOON_SYNC
      },
      PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )
    alarmManager?.cancel(pi)
  }

  /// Event-driven connectivity-triggered sync: removes the fixed 12 PM schedule dependency.
  fun scheduleEventSyncJob(context: Context, enabled: Boolean) {
    val appCtx = context.applicationContext
    val prefs = appCtx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    prefs.edit().putBoolean(KEY_AUTO_SYNC_ENABLED, enabled).apply()
    cancelLegacyNoonAlarm(appCtx)

    if (!enabled) {
      cancelConnectedJob(appCtx)
      return
    }

    val scheduler =
      appCtx.getSystemService(Context.JOB_SCHEDULER_SERVICE) as? JobScheduler ?: return
    val component = ComponentName(appCtx, DailySyncJobService::class.java)
    val builder = JobInfo.Builder(JOB_ID, component)
      .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
      .setPersisted(true)
    if (isAppOpen) builder.setMinimumLatency(OPEN_APP_DELAY_MS)
    scheduler.schedule(builder.build())
  }

  fun scheduleDailyNoonSync(context: Context, enabled: Boolean) {
    scheduleEventSyncJob(context, enabled)
  }

  fun markDueAndScheduleConnectedJob(context: Context) {
    val appCtx = context.applicationContext
    val prefs = appCtx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    if (!prefs.getBoolean(KEY_AUTO_SYNC_ENABLED, true)) return

    prefs.edit().putLong(KEY_SYNC_DUE_SINCE_MS, System.currentTimeMillis()).apply()
    scheduleEventSyncJob(appCtx, true)
  }

  fun cancelConnectedJob(context: Context) {
    val scheduler =
      context.applicationContext.getSystemService(Context.JOB_SCHEDULER_SERVICE) as? JobScheduler
    scheduler?.cancel(JOB_ID)
  }

  fun consumeDueFlagMs(context: Context): Long {
    val prefs =
      context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    val due = prefs.getLong(KEY_SYNC_DUE_SINCE_MS, 0L)
    if (due > 0L) {
      prefs.edit().remove(KEY_SYNC_DUE_SINCE_MS).apply()
    }
    return due
  }

  fun runHeadlessDartSync(
    context: Context,
    onDone: (tryAgain: Boolean) -> Unit,
  ) {
    if (!bgRunning.compareAndSet(false, true)) {
      onDone(false)
      return
    }
    val mainHandler = Handler(Looper.getMainLooper())
    mainHandler.post {
      var engine: FlutterEngine? = null
      try {
        val loader = FlutterInjector.instance().flutterLoader()
        if (!loader.initialized()) {
          loader.startInitialization(context.applicationContext)
          loader.ensureInitializationComplete(context.applicationContext, null)
        }
        engine = FlutterEngine(context.applicationContext)
        val channel = MethodChannel(
          engine.dartExecutor.binaryMessenger,
          "com.ironlog.app/daily_sync_bg",
        )
        channel.setMethodCallHandler { call, result ->
          if (call.method == "bgSyncDone") {
            val ok = call.argument<Boolean>("ok") ?: false
            val tryAgain = call.argument<Boolean>("tryAgain") ?: false
            if (ok) {
              consumeDueFlagMs(context)
            }
            result.success(null)
            bgRunning.set(false)
            onDone(tryAgain)
            mainHandler.post {
              engine?.destroy()
            }
          } else {
            result.notImplemented()
          }
        }
        val entrypoint = DartExecutor.DartEntrypoint(
          loader.findAppBundlePath(),
          "dailySyncBackgroundMain",
        )
        engine.dartExecutor.executeDartEntrypoint(entrypoint)
      } catch (_: Throwable) {
        engine?.destroy()
        bgRunning.set(false)
        onDone(true)
      }
    }
  }
}

class DailySyncAlarmReceiver : BroadcastReceiver() {
  override fun onReceive(context: Context, intent: Intent) {
    DailySyncSchedulerNative.markDueAndScheduleConnectedJob(context)
  }
}

class DailySyncBootReceiver : BroadcastReceiver() {
  override fun onReceive(context: Context, intent: Intent) {
    DailySyncSchedulerNative.cancelLegacyNoonAlarm(context)
    val prefs = context.applicationContext.getSharedPreferences(
      "ironlog_daily_sync_prefs",
      Context.MODE_PRIVATE,
    )
    if (prefs.getBoolean("auto_sync_noon_enabled", true)) {
      DailySyncSchedulerNative.scheduleEventSyncJob(context, true)
    }
  }
}

class DailySyncJobService : JobService() {
  override fun onStartJob(params: JobParameters): Boolean {
    if (DailySyncSchedulerNative.isAppOpen) {
      jobFinished(params, true) // Later, in case the app is closed before everything is sent.
      return true
    }
    DailySyncSchedulerNative.runHeadlessDartSync(applicationContext) { tryAgain ->
      jobFinished(params, tryAgain)
    }
    return true
  }

  override fun onStopJob(params: JobParameters): Boolean = true
}
