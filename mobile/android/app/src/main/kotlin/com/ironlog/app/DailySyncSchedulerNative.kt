package com.ironlog.app

import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Handler
import android.os.Looper
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.atomic.AtomicBoolean

/**
 * What the app does while it is closed: send waiting changes once there is a connection, and
 * finish a workout that was forgotten. Both start the same Dart code without a screen.
 */
object DailySyncSchedulerNative {
  private const val PREFS_NAME = "ironlog_daily_sync_prefs"
  private const val KEY_AUTO_SYNC_ENABLED = "auto_sync_noon_enabled"
  private const val SYNC_JOB_ID = 9602
  const val WORKOUT_END_JOB_ID = 9603
  private const val OPEN_APP_DELAY_MS = 60_000L
  private const val WORKOUT_END_WINDOW_MS = 10 * 60_000L

  private val bgRunning = AtomicBoolean(false)

  /** The open app sends its changes itself. A second engine next to it would only slow it down. */
  @Volatile var isAppOpen = false

  private fun prefs(context: Context): SharedPreferences =
    context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

  private fun scheduler(context: Context): JobScheduler? =
    context.applicationContext.getSystemService(Context.JOB_SCHEDULER_SERVICE) as? JobScheduler

  private fun job(context: Context, id: Int) =
    JobInfo.Builder(id, ComponentName(context.applicationContext, DailySyncJobService::class.java))
      .setPersisted(true) // Also after a restart of the phone.

  fun scheduleEventSyncJob(context: Context, enabled: Boolean) {
    prefs(context).edit().putBoolean(KEY_AUTO_SYNC_ENABLED, enabled).apply()
    val scheduler = scheduler(context) ?: return
    if (!enabled) {
      scheduler.cancel(SYNC_JOB_ID)
      return
    }
    val builder = job(context, SYNC_JOB_ID).setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
    if (isAppOpen) builder.setMinimumLatency(OPEN_APP_DELAY_MS)
    scheduler.schedule(builder.build())
  }

  fun scheduleEventSyncJobIfEnabled(context: Context) {
    if (prefs(context).getBoolean(KEY_AUTO_SYNC_ENABLED, true)) scheduleEventSyncJob(context, true)
  }

  /**
   * Looks at the workout under way at [atMs], or not any more if that is null. Android may run
   * this later to save power; the end of the workout does not depend on when it runs.
   */
  fun scheduleWorkoutEndJob(context: Context, atMs: Long?) {
    val scheduler = scheduler(context) ?: return
    if (atMs == null) {
      scheduler.cancel(WORKOUT_END_JOB_ID)
      return
    }
    val delay = maxOf(0L, atMs - System.currentTimeMillis())
    scheduler.schedule(
      job(context, WORKOUT_END_JOB_ID)
        .setMinimumLatency(delay)
        .setOverrideDeadline(delay + WORKOUT_END_WINDOW_MS)
        .build(),
    )
  }

  /** Runs `dailySyncBackgroundMain`. False if it is running already; [onDone] is not called then. */
  fun runHeadlessDartSync(context: Context, onDone: (tryAgain: Boolean) -> Unit): Boolean {
    if (!bgRunning.compareAndSet(false, true)) return false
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
            val tryAgain = call.argument<Boolean>("tryAgain") ?: false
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
    return true
  }
}

/** The scheduled workout end needs nothing here: Android keeps it over a restart itself. */
class DailySyncBootReceiver : BroadcastReceiver() {
  override fun onReceive(context: Context, intent: Intent) {
    DailySyncSchedulerNative.scheduleEventSyncJobIfEnabled(context)
  }
}

class DailySyncJobService : JobService() {
  override fun onStartJob(params: JobParameters): Boolean {
    if (DailySyncSchedulerNative.isAppOpen) {
      // The open app does both itself. Later, in case it is closed before it is done.
      jobFinished(params, true)
      return true
    }
    val isWorkoutEnd = params.jobId == DailySyncSchedulerNative.WORKOUT_END_JOB_ID
    val isStarted = DailySyncSchedulerNative.runHeadlessDartSync(applicationContext) { tryAgain ->
      if (isWorkoutEnd && tryAgain) {
        // The workout is finished but not sent: that waits for a connection.
        DailySyncSchedulerNative.scheduleEventSyncJobIfEnabled(applicationContext)
      }
      jobFinished(params, tryAgain && !isWorkoutEnd)
    }
    if (!isStarted) jobFinished(params, isWorkoutEnd)
    return true
  }

  override fun onStopJob(params: JobParameters): Boolean = true
}
