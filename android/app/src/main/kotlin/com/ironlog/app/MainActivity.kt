package com.ironlog.app

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
  private var authSyncChannel: MethodChannel? = null
  private var pendingAuthCallbackUri: String? = null

  private fun forwardAuthIntent(intent: Intent?) {
    val data = intent?.data ?: return
    if (data.scheme == "com.ironlog.app" && data.host == "auth") {
      val uriStr = data.toString()
      val ch = authSyncChannel
      if (ch != null) {
        ch.invokeMethod("onOAuthRedirect", uriStr)
      } else {
        pendingAuthCallbackUri = uriStr
      }
    }
  }

  override fun onNewIntent(intent: Intent) {
    super.onNewIntent(intent)
    setIntent(intent)
    forwardAuthIntent(intent)
  }

  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    forwardAuthIntent(intent)
    flutterEngine.platformViewsController.registry.registerViewFactory(
      "com.ironlog.app/anatomy_3d_view",
      AnatomicalFilamentFactory(flutterEngine.dartExecutor.binaryMessenger),
    )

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

    val syncCh = MethodChannel(
      flutterEngine.dartExecutor.binaryMessenger,
      "com.ironlog.app/daily_sync",
    )
    authSyncChannel = syncCh
    syncCh.setMethodCallHandler { call, result ->
      when (call.method) {
        "scheduleNoonSync" -> {
          val enabled = call.argument<Boolean>("enabled") ?: true
          DailySyncSchedulerNative.scheduleDailyNoonSync(this, enabled)
          result.success(null)
        }
        "consumeDueSyncFlagMs" -> {
          result.success(DailySyncSchedulerNative.consumeDueFlagMs(this))
        }
        "consumePendingAuthUri" -> {
          val pending = pendingAuthCallbackUri
          pendingAuthCallbackUri = null
          result.success(pending)
        }
        "openExternalUrl" -> {
          val url = call.argument<String>("url")
          if (url.isNullOrBlank()) {
            result.success(false)
          } else {
            try {
              val viewIntent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
              viewIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
              startActivity(viewIntent)
              result.success(true)
            } catch (_: Throwable) {
              result.success(false)
            }
          }
        }
        else -> result.notImplemented()
      }
    }
  }
}
