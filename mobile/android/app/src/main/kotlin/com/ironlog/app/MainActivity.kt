package com.ironlog.app

import android.Manifest
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.Network
import android.os.Build
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
  private var syncChannel: MethodChannel? = null

  private val connection = object : ConnectivityManager.NetworkCallback() {
    override fun onAvailable(network: Network) {
      runOnUiThread { syncChannel?.invokeMethod("online", null) }
    }
  }

  override fun onStart() {
    super.onStart()
    DailySyncSchedulerNative.isAppOpen = true
    try {
      getSystemService(ConnectivityManager::class.java)?.registerDefaultNetworkCallback(connection)
    } catch (_: RuntimeException) {
      // Too many listeners on this phone: the app then asks from time to time.
    }
  }

  override fun onStop() {
    DailySyncSchedulerNative.isAppOpen = false
    try {
      getSystemService(ConnectivityManager::class.java)?.unregisterNetworkCallback(connection)
    } catch (_: RuntimeException) {
      // It was not registered.
    }
    super.onStop()
  }

  override fun onTrimMemory(level: Int) {
    super.onTrimMemory(level)
    FilamentStudio.trim()
  }

  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    StudioPlugin(applicationContext, flutterEngine.dartExecutor.binaryMessenger, flutterEngine.renderer)

    MethodChannel(
      flutterEngine.dartExecutor.binaryMessenger,
      "com.ironlog.app/haptics",
    ).setMethodCallHandler { call, result ->
      if (call.method == "vibrate") {
        val pattern = call.argument<String>("pattern") ?: "set"
        RestTimerAlarmManager.triggerVibration(this, pattern)
        result.success(null)
      } else {
        result.notImplemented()
      }
    }

    MethodChannel(
      flutterEngine.dartExecutor.binaryMessenger,
      "com.ironlog.app/rest_timer",
    ).setMethodCallHandler { call, result ->
      when (call.method) {
        "scheduleRestAlarm" -> {
          val targetAtMs = (call.argument<Number>("targetAtMs"))?.toLong() ?: 0L
          val exerciseName = call.argument<String>("exerciseName") ?: ""
          val soundEnabled = call.argument<Boolean>("soundEnabled") ?: true
          val vibrateEnabled = call.argument<Boolean>("vibrateEnabled") ?: true
          val notifEnabled = call.argument<Boolean>("notifEnabled") ?: true
          val soundKey = call.argument<String>("soundKey") ?: "cling"
          val vibratePattern = call.argument<String>("vibratePattern") ?: "pulse"
          val volume = (call.argument<Number>("volume"))?.toInt() ?: 85
          if (targetAtMs > System.currentTimeMillis()) {
            RestTimerAlarmManager.scheduleRestAlarm(
              context = this,
              targetAtMs = targetAtMs,
              exerciseName = exerciseName,
              soundEnabled = soundEnabled,
              vibrateEnabled = vibrateEnabled,
              notifEnabled = notifEnabled,
              soundKey = soundKey,
              vibratePattern = vibratePattern,
              volume = volume,
            )
          }
          result.success(null)
        }

        "cancelRestAlarm" -> {
          RestTimerAlarmManager.cancelRestAlarm(this)
          result.success(null)
        }

        "markTargetHandled" -> {
          val targetAtMs = (call.argument<Number>("targetAtMs"))?.toLong() ?: -1L
          val shouldFireLocal = RestTimerAlarmManager.markTargetHandled(this, targetAtMs)
          result.success(shouldFireLocal)
        }

        "consumeFiredTargetMs" -> {
          result.success(RestTimerAlarmManager.consumeFiredTargetMs(this))
        }

        "fireCompletionAlert" -> {
          val exerciseName = call.argument<String>("exerciseName") ?: ""
          val soundEnabled = call.argument<Boolean>("soundEnabled") ?: true
          val vibrateEnabled = call.argument<Boolean>("vibrateEnabled") ?: true
          val notifEnabled = call.argument<Boolean>("notifEnabled") ?: true
          val soundKey = call.argument<String>("soundKey") ?: "cling"
          val vibratePattern = call.argument<String>("vibratePattern") ?: "pulse"
          val volume = (call.argument<Number>("volume"))?.toInt() ?: 85
          RestTimerAlarmManager.fireCompletionAlert(
            context = this,
            exerciseName = exerciseName,
            soundEnabled = soundEnabled,
            vibrateEnabled = vibrateEnabled,
            notifEnabled = notifEnabled,
            soundKey = soundKey,
            vibratePattern = vibratePattern,
            volume = volume,
          )
          result.success(null)
        }

        "playSound" -> {
          val soundKey = call.argument<String>("soundKey") ?: "cling"
          val volume = (call.argument<Number>("volume"))?.toInt() ?: 85
          RestTimerAlarmManager.playSound(this, soundKey, volume)
          result.success(null)
        }

        "playPrChime" -> {
          val soundKey = call.argument<String>("soundKey") ?: "champion"
          val volume = (call.argument<Number>("volume"))?.toInt() ?: 85
          RestTimerAlarmManager.playPrChime(this, soundKey, volume)
          result.success(null)
        }

        "testVibration" -> {
          val pattern = call.argument<String>("pattern") ?: "pulse"
          RestTimerAlarmManager.triggerVibration(this, pattern)
          result.success(null)
        }

        "testNotification" -> {
          val exerciseName = call.argument<String>("exerciseName") ?: "Bench Press"
          val soundEnabled = call.argument<Boolean>("soundEnabled") ?: true
          val vibrateEnabled = call.argument<Boolean>("vibrateEnabled") ?: true
          val soundKey = call.argument<String>("soundKey") ?: "cling"
          val vibratePattern = call.argument<String>("vibratePattern") ?: "pulse"
          val volume = (call.argument<Number>("volume"))?.toInt() ?: 85
          RestTimerAlarmManager.fireCompletionAlert(
            context = this,
            exerciseName = exerciseName,
            soundEnabled = soundEnabled,
            vibrateEnabled = vibrateEnabled,
            notifEnabled = true,
            soundKey = soundKey,
            vibratePattern = vibratePattern,
            volume = volume,
          )
          result.success(null)
        }

        "canScheduleExactAlarms" -> {
          result.success(RestTimerAlarmManager.canScheduleExactAlarms(this))
        }

        "requestExactAlarmPermission" -> {
          RestTimerAlarmManager.openExactAlarmSettings(this)
          result.success(null)
        }

        "areNotificationsEnabled" -> {
          result.success(RestTimerAlarmManager.areNotificationsEnabled(this))
        }

        "requestNotificationPermission" -> {
          if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(
              this,
              Manifest.permission.POST_NOTIFICATIONS,
            ) != PackageManager.PERMISSION_GRANTED
          ) {
            ActivityCompat.requestPermissions(
              this,
              arrayOf(Manifest.permission.POST_NOTIFICATIONS),
              9410,
            )
          } else if (!RestTimerAlarmManager.areNotificationsEnabled(this)) {
            RestTimerAlarmManager.openAppNotificationSettings(this)
          }
          result.success(null)
        }

        else -> result.notImplemented()
      }
    }

    val sync = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.ironlog.app/daily_sync")
    syncChannel = sync
    sync.setMethodCallHandler { call, result ->
      when (call.method) {
        "scheduleEventSync" -> {
          val enabled = call.argument<Boolean>("enabled") ?: true
          DailySyncSchedulerNative.scheduleEventSyncJob(this, enabled)
          result.success(null)
        }
        "scheduleNoonSync" -> {
          val enabled = call.argument<Boolean>("enabled") ?: true
          DailySyncSchedulerNative.scheduleEventSyncJob(this, enabled)
          result.success(null)
        }
        "consumeDueSyncFlagMs" -> {
          result.success(DailySyncSchedulerNative.consumeDueFlagMs(this))
        }
        else -> result.notImplemented()
      }
    }
  }
}
