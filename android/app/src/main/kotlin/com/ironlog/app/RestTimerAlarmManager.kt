package com.ironlog.app

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat

object RestTimerAlarmManager {
  private const val PREFS_NAME = "ironlog_rest_timer_prefs"
  private const val CHANNEL_ID = "ironlog_rest_complete_v2"
  private const val NOTIFICATION_ID = 9401
  private const val ALARM_REQUEST_CODE = 9402
  private const val ACTION_REST_COMPLETE = "com.ironlog.app.ACTION_REST_COMPLETE"
  private const val ACTION_DISMISS_REST_NOTIF = "com.ironlog.app.ACTION_DISMISS_REST_NOTIF"

  private const val KEY_TARGET_AT_MS = "target_at_ms"
  private const val KEY_EXERCISE_NAME = "exercise_name"
  private const val KEY_SOUND_ENABLED = "sound_enabled"
  private const val KEY_VIBRATE_ENABLED = "vibrate_enabled"
  private const val KEY_NOTIF_ENABLED = "notif_enabled"
  private const val KEY_SOUND_KEY = "sound_key"
  private const val KEY_VIBRATE_PATTERN = "vibrate_pattern"
  private const val KEY_VOLUME = "volume"
  private const val KEY_LAST_FIRED_TARGET_MS = "last_fired_target_ms"
  private const val KEY_FIRED_UNCONSUMED_MS = "fired_unconsumed_ms"

  private val dedupLock = Any()
  @Volatile
  private var activePlayer: MediaPlayer? = null

  @Volatile
  private var prSoundGeneration: Long = 0L

  fun scheduleRestAlarm(
    context: Context,
    targetAtMs: Long,
    exerciseName: String,
    soundEnabled: Boolean,
    vibrateEnabled: Boolean,
    notifEnabled: Boolean,
    soundKey: String,
    vibratePattern: String,
    volume: Int,
  ) {
    val appCtx = context.applicationContext
    val prefs = appCtx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    prefs.edit()
      .putLong(KEY_TARGET_AT_MS, targetAtMs)
      .putString(KEY_EXERCISE_NAME, exerciseName)
      .putBoolean(KEY_SOUND_ENABLED, soundEnabled)
      .putBoolean(KEY_VIBRATE_ENABLED, vibrateEnabled)
      .putBoolean(KEY_NOTIF_ENABLED, notifEnabled)
      .putString(KEY_SOUND_KEY, soundKey)
      .putString(KEY_VIBRATE_PATTERN, vibratePattern)
      .putInt(KEY_VOLUME, volume.coerceIn(0, 100))
      .apply()

    val alarmManager =
      appCtx.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
    val pi = buildAlarmPendingIntent(appCtx, targetAtMs)

    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
      if (alarmManager.canScheduleExactAlarms()) {
        alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, targetAtMs, pi)
      } else {
        alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, targetAtMs, pi)
      }
    } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
      alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, targetAtMs, pi)
    } else {
      alarmManager.setExact(AlarmManager.RTC_WAKEUP, targetAtMs, pi)
    }
  }

  fun cancelRestAlarm(context: Context) {
    val appCtx = context.applicationContext
    val alarmManager =
      appCtx.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
    alarmManager?.cancel(buildAlarmPendingIntent(appCtx, 0L))

    appCtx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
      .edit()
      .remove(KEY_TARGET_AT_MS)
      .apply()

    val nm =
      appCtx.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
    nm?.cancel(NOTIFICATION_ID)
    stopSoundPlayback()
  }

  fun markTargetHandled(context: Context, targetAtMs: Long): Boolean {
    if (targetAtMs <= 0L) return true
    synchronized(dedupLock) {
      val prefs =
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
      val lastFired = prefs.getLong(KEY_LAST_FIRED_TARGET_MS, -1L)
      if (lastFired == targetAtMs) {
        return false
      }
      prefs.edit()
        .putLong(KEY_LAST_FIRED_TARGET_MS, targetAtMs)
        .remove(KEY_TARGET_AT_MS)
        .apply()
      return true
    }
  }

  fun consumeFiredTargetMs(context: Context): Long {
    synchronized(dedupLock) {
      val prefs =
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
      val fired = prefs.getLong(KEY_FIRED_UNCONSUMED_MS, -1L)
      if (fired > 0L) {
        prefs.edit().remove(KEY_FIRED_UNCONSUMED_MS).apply()
      }
      return fired
    }
  }

  fun canScheduleExactAlarms(context: Context): Boolean {
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
    val am = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
    return am?.canScheduleExactAlarms() == true
  }

  fun areNotificationsEnabled(context: Context): Boolean {
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
      val granted = ContextCompat.checkSelfPermission(
        context,
        android.Manifest.permission.POST_NOTIFICATIONS,
      ) == PackageManager.PERMISSION_GRANTED
      if (!granted) return false
    }
    val nm =
      context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
    return nm?.areNotificationsEnabled() != false
  }

  fun openExactAlarmSettings(context: Context) {
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
      val intent = Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
        data = Uri.parse("package:${context.packageName}")
        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
      }
      try {
        context.startActivity(intent)
      } catch (_: Exception) {
        // Ignore on OEM ROMs lacking exact alarm settings screen.
      }
    }
  }

  fun openAppNotificationSettings(context: Context) {
    val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
      Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
        putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
      }
    } else {
      Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
        data = Uri.parse("package:${context.packageName}")
        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
      }
    }
    try {
      context.startActivity(intent)
    } catch (_: Exception) {
      // Ignore settings redirect failures.
    }
  }

  fun onAlarmTriggered(context: Context, intentTargetMs: Long) {
    val appCtx = context.applicationContext
    val prefs = appCtx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    val storedTarget = prefs.getLong(KEY_TARGET_AT_MS, -1L)
    val effectiveTarget = if (intentTargetMs > 0L) intentTargetMs else storedTarget

    if (!markTargetHandled(appCtx, effectiveTarget)) {
      return
    }
    if (effectiveTarget > 0L) {
      prefs.edit().putLong(KEY_FIRED_UNCONSUMED_MS, effectiveTarget).apply()
    }

    val exerciseName = prefs.getString(KEY_EXERCISE_NAME, "") ?: ""
    val soundEnabled = prefs.getBoolean(KEY_SOUND_ENABLED, true)
    val vibrateEnabled = prefs.getBoolean(KEY_VIBRATE_ENABLED, true)
    val notifEnabled = prefs.getBoolean(KEY_NOTIF_ENABLED, true)
    val soundKey = prefs.getString(KEY_SOUND_KEY, "cling") ?: "cling"
    val vibratePattern = prefs.getString(KEY_VIBRATE_PATTERN, "pulse") ?: "pulse"
    val volume = prefs.getInt(KEY_VOLUME, 85)

    fireCompletionAlert(
      context = appCtx,
      exerciseName = exerciseName,
      soundEnabled = soundEnabled,
      vibrateEnabled = vibrateEnabled,
      notifEnabled = notifEnabled,
      soundKey = soundKey,
      vibratePattern = vibratePattern,
      volume = volume,
    )
  }

  fun restoreAfterBoot(context: Context) {
    val appCtx = context.applicationContext
    val prefs = appCtx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    val targetAtMs = prefs.getLong(KEY_TARGET_AT_MS, -1L)
    if (targetAtMs <= System.currentTimeMillis()) {
      prefs.edit().remove(KEY_TARGET_AT_MS).apply()
      return
    }
    scheduleRestAlarm(
      context = appCtx,
      targetAtMs = targetAtMs,
      exerciseName = prefs.getString(KEY_EXERCISE_NAME, "") ?: "",
      soundEnabled = prefs.getBoolean(KEY_SOUND_ENABLED, true),
      vibrateEnabled = prefs.getBoolean(KEY_VIBRATE_ENABLED, true),
      notifEnabled = prefs.getBoolean(KEY_NOTIF_ENABLED, true),
      soundKey = prefs.getString(KEY_SOUND_KEY, "cling") ?: "cling",
      vibratePattern = prefs.getString(KEY_VIBRATE_PATTERN, "pulse") ?: "pulse",
      volume = prefs.getInt(KEY_VOLUME, 85),
    )
  }

  fun fireCompletionAlert(
    context: Context,
    exerciseName: String,
    soundEnabled: Boolean,
    vibrateEnabled: Boolean,
    notifEnabled: Boolean,
    soundKey: String,
    vibratePattern: String,
    volume: Int,
  ) {
    if (soundEnabled) {
      playSound(context, soundKey, volume)
    }
    if (vibrateEnabled) {
      triggerVibration(context, vibratePattern)
    }
    if (notifEnabled) {
      showLockScreenNotification(context, exerciseName)
    }
  }

  fun playSound(context: Context, soundKey: String, volumePercent: Int) {
    try {
      stopSoundPlayback()
      val resId = when (soundKey.lowercase()) {
        "bell" -> R.raw.rest_bell
        "chime" -> R.raw.rest_chime
        else -> R.raw.rest_cling
      }
      val player = MediaPlayer()
      activePlayer = player
      player.setAudioAttributes(
        AudioAttributes.Builder()
          .setUsage(AudioAttributes.USAGE_ALARM)
          .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
          .build(),
      )
      val afd = context.resources.openRawResourceFd(resId)
      player.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
      afd.close()

      val vol = (volumePercent.coerceIn(0, 100) / 100f)
      player.setVolume(vol, vol)
      player.setOnCompletionListener { mp ->
        if (activePlayer === mp) activePlayer = null
        try {
          mp.release()
        } catch (_: Exception) {
          // Ignore release failures.
        }
      }
      player.setOnErrorListener { mp, _, _ ->
        if (activePlayer === mp) activePlayer = null
        try {
          mp.release()
        } catch (_: Exception) {
          // Ignore release failures.
        }
        true
      }
      player.prepare()
      player.start()
    } catch (_: Exception) {
      // Fail safely on audio hardware restrictions.
    }
  }

  /**
   * Plays a motivational multi-harmonic PR/achievement fanfare via PCM AudioTrack.
   * Supports four distinct sound profiles:
   * - "victory"    (Epic & Inspiring ascending major fanfare)
   * - "power_up"   (Energetic fast electric synth arpeggio)
   * - "beast_mode" (Intense sub punch + power chord stab)
   * - "champion"   (Cinematic wide uplifting chord fanfare)
   */
  fun playPrChime(
    context: Context,
    soundKey: String = "champion",
    volumePercent: Int = 85,
  ) {
    val safeVol = (volumePercent.coerceIn(0, 100) / 100f)
    if (safeVol <= 0.01f) return
    val normalizedKey = soundKey.trim().lowercase()
    val gen = ++prSoundGeneration
    Thread {
      var track: AudioTrack? = null
      try {
        val sampleRate = 44100
        data class ToneStep(
          val freqs: DoubleArray,
          val durSec: Double,
          val waveform: String = "chime",
          val gain: Double = 0.56,
        )

        val steps: List<ToneStep> = when (normalizedKey) {
          "victory" -> listOf(
            ToneStep(doubleArrayOf(392.00, 783.99), 0.11, "brass", 0.52),
            ToneStep(doubleArrayOf(523.25, 261.63), 0.11, "brass", 0.54),
            ToneStep(doubleArrayOf(659.25, 329.63), 0.13, "brass", 0.56),
            ToneStep(doubleArrayOf(783.99, 392.00), 0.14, "brass", 0.58),
            ToneStep(doubleArrayOf(1046.50, 783.99, 523.25), 0.44, "brass", 0.62),
          )
          "power_up" -> listOf(
            ToneStep(doubleArrayOf(587.33), 0.075, "synth", 0.55),
            ToneStep(doubleArrayOf(739.99), 0.075, "synth", 0.55),
            ToneStep(doubleArrayOf(880.00), 0.08, "synth", 0.57),
            ToneStep(doubleArrayOf(1174.66), 0.09, "synth", 0.59),
            ToneStep(doubleArrayOf(1479.98, 739.99), 0.11, "synth", 0.60),
            ToneStep(doubleArrayOf(1760.00, 1174.66, 880.00), 0.28, "synth", 0.62),
          )
          "beast_mode" -> listOf(
            ToneStep(doubleArrayOf(82.41, 164.81, 246.94), 0.14, "power", 0.68),
            ToneStep(doubleArrayOf(98.00, 196.00, 293.66), 0.13, "power", 0.68),
            ToneStep(doubleArrayOf(123.47, 246.94, 369.99), 0.14, "power", 0.70),
            ToneStep(doubleArrayOf(164.81, 329.63, 493.88, 659.25), 0.44, "power", 0.72),
          )
          else -> listOf(
            ToneStep(doubleArrayOf(349.23, 174.61), 0.13, "cinematic", 0.52),
            ToneStep(doubleArrayOf(440.00, 220.00), 0.13, "cinematic", 0.54),
            ToneStep(doubleArrayOf(523.25, 261.63), 0.15, "cinematic", 0.56),
            ToneStep(doubleArrayOf(659.25, 329.63), 0.16, "cinematic", 0.58),
            ToneStep(doubleArrayOf(698.46, 523.25, 880.00, 1046.50), 0.52, "cinematic", 0.64),
          )
        }

        val totalSamples = steps.sumOf { (it.durSec * sampleRate).toInt() }
        val pcm = ShortArray(totalSamples)
        var cursor = 0
        for (idx in steps.indices) {
          val step = steps[idx]
          val len = (step.durSec * sampleRate).toInt().coerceAtMost(totalSamples - cursor)
          val isLast = idx == steps.lastIndex
          for (i in 0 until len) {
            val t = i.toDouble() / sampleRate
            val progress = i.toDouble() / len.coerceAtLeast(1)
            val attack = kotlin.math.min(1.0, t / 0.012)
            val decay = kotlin.math.exp(-progress * (if (isLast) 2.3 else 3.2))
            val env = attack * decay
            var mix = 0.0
            for (freq in step.freqs) {
              val twoPiF = 2.0 * Math.PI * freq
              mix += when (step.waveform) {
                "synth" -> (
                  0.65 * kotlin.math.sin(twoPiF * t) +
                    0.25 * kotlin.math.sin(twoPiF * 2.0 * t) +
                    0.12 * kotlin.math.sin(twoPiF * 3.0 * t)
                  )
                "power" -> (
                  0.58 * kotlin.math.sin(twoPiF * t) +
                    0.30 * kotlin.math.tanh(1.8 * kotlin.math.sin(twoPiF * t)) +
                    0.16 * kotlin.math.sin(twoPiF * 2.0 * t)
                  )
                "cinematic" -> (
                  0.66 * kotlin.math.sin(twoPiF * t) +
                    0.22 * kotlin.math.sin(twoPiF * 2.0 * t) +
                    0.12 * kotlin.math.sin(twoPiF * 1.5 * t)
                  )
                else -> (
                  0.68 * kotlin.math.sin(twoPiF * t) +
                    0.24 * kotlin.math.sin(twoPiF * 2.0 * t) +
                    0.10 * kotlin.math.sin(twoPiF * 3.0 * t)
                  )
              }
            }
            val normMix = mix / step.freqs.size.coerceAtLeast(1)
            val sample = (normMix * env * safeVol * Short.MAX_VALUE * step.gain)
              .toInt()
              .coerceIn(Short.MIN_VALUE.toInt(), Short.MAX_VALUE.toInt())
              .toShort()
            pcm[cursor + i] = sample
          }
          cursor += len
        }
        if (gen != prSoundGeneration) return@Thread

        val minBuf = AudioTrack.getMinBufferSize(
          sampleRate,
          AudioFormat.CHANNEL_OUT_MONO,
          AudioFormat.ENCODING_PCM_16BIT,
        )
        track = AudioTrack.Builder()
          .setAudioAttributes(
            AudioAttributes.Builder()
              .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
              .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
              .build(),
          )
          .setAudioFormat(
            AudioFormat.Builder()
              .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
              .setSampleRate(sampleRate)
              .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
              .build(),
          )
          .setTransferMode(AudioTrack.MODE_STATIC)
          .setBufferSizeInBytes(kotlin.math.max(minBuf, pcm.size * 2))
          .build()
        track.write(pcm, 0, pcm.size)
        track.play()
        val waitMs = ((totalSamples.toDouble() / sampleRate) * 1000).toLong() + 120L
        var elapsed = 0L
        while (elapsed < waitMs && gen == prSoundGeneration) {
          Thread.sleep(50L)
          elapsed += 50L
        }
        try {
          track.stop()
        } catch (_: Exception) {}
        track.release()
      } catch (_: Exception) {
        try {
          track?.release()
        } catch (_: Exception) {}
        if (gen == prSoundGeneration) {
          playSound(context, "chime", volumePercent)
        }
      }
    }.start()
  }

  private fun stopSoundPlayback() {
    val existing = activePlayer
    activePlayer = null
    if (existing != null) {
      try {
        if (existing.isPlaying) existing.stop()
        existing.release()
      } catch (_: Exception) {
        // Ignore cleanup exceptions.
      }
    }
  }

  fun triggerVibration(context: Context, pattern: String) {
    try {
      val vibrator: Vibrator? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
          val vm =
            context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
          vm?.defaultVibrator
        } else {
          @Suppress("DEPRECATION")
          context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
      if (vibrator == null || !vibrator.hasVibrator()) return

      if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
        val effect = when (pattern.lowercase()) {
          "tick" ->
            VibrationEffect.createOneShot(32L, VibrationEffect.DEFAULT_AMPLITUDE)
          "milestone" ->
            VibrationEffect.createWaveform(longArrayOf(0L, 55L, 55L, 95L), -1)
          "short" ->
            VibrationEffect.createOneShot(140L, VibrationEffect.DEFAULT_AMPLITUDE)
          "strong" ->
            VibrationEffect.createWaveform(
              longArrayOf(0L, 180L, 80L, 180L, 80L, 260L),
              -1,
            )
          "pulse", "timer" ->
            VibrationEffect.createWaveform(
              longArrayOf(0L, 100L, 70L, 120L, 70L, 170L),
              -1,
            )
          else ->
            VibrationEffect.createOneShot(60L, VibrationEffect.DEFAULT_AMPLITUDE)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
          val attrs = VibrationAttributes.Builder()
            .setUsage(VibrationAttributes.USAGE_ALARM)
            .build()
          vibrator.vibrate(effect, attrs)
        } else {
          @Suppress("DEPRECATION")
          val audioAttrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
          @Suppress("DEPRECATION")
          vibrator.vibrate(effect, audioAttrs)
        }
      } else {
        @Suppress("DEPRECATION")
        when (pattern.lowercase()) {
          "tick" -> vibrator.vibrate(32L)
          "milestone" -> vibrator.vibrate(longArrayOf(0L, 55L, 55L, 95L), -1)
          "short" -> vibrator.vibrate(140L)
          "strong" -> vibrator.vibrate(longArrayOf(0L, 180L, 80L, 180L, 80L, 260L), -1)
          "pulse", "timer" ->
            vibrator.vibrate(longArrayOf(0L, 100L, 70L, 120L, 70L, 170L), -1)
          else -> vibrator.vibrate(60L)
        }
      }
    } catch (_: Exception) {
      // Ignore hardware vibrator issues gracefully.
    }
  }

  fun showLockScreenNotification(context: Context, exerciseName: String) {
    val nm =
      context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
        ?: return
    ensureChannel(nm)

    val launchIntent = context.packageManager.getLaunchIntentForPackage(context.packageName)?.apply {
      flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
    } ?: Intent(context, MainActivity::class.java).apply {
      flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
    }
    val openPending = PendingIntent.getActivity(
      context,
      9403,
      launchIntent,
      PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    val dismissIntent = Intent(context, RestTimerActionReceiver::class.java).apply {
      action = ACTION_DISMISS_REST_NOTIF
    }
    val dismissPending = PendingIntent.getBroadcast(
      context,
      9404,
      dismissIntent,
      PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    val bodyText = if (exerciseName.isNotBlank()) {
      "Your rest period is over for $exerciseName. Get ready for your next set."
    } else {
      "Your rest period is over. Get ready for your next set."
    }

    val notification = NotificationCompat.Builder(context, CHANNEL_ID)
      .setSmallIcon(R.mipmap.ic_launcher)
      .setContentTitle("Rest Complete!")
      .setContentText(bodyText)
      .setStyle(NotificationCompat.BigTextStyle().bigText(bodyText))
      .setCategory(NotificationCompat.CATEGORY_ALARM)
      .setPriority(NotificationCompat.PRIORITY_HIGH)
      .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
      .setAutoCancel(true)
      .setSilent(true)
      .setContentIntent(openPending)
      .addAction(0, "Open", openPending)
      .addAction(0, "Dismiss", dismissPending)
      .build()

    nm.notify(NOTIFICATION_ID, notification)
  }

  fun dismissNotification(context: Context) {
    val nm =
      context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
    nm?.cancel(NOTIFICATION_ID)
    stopSoundPlayback()
  }

  private fun ensureChannel(nm: NotificationManager) {
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
    if (nm.getNotificationChannel(CHANNEL_ID) != null) return
    val channel = NotificationChannel(
      CHANNEL_ID,
      "Rest Timer Completion",
      NotificationManager.IMPORTANCE_HIGH,
    ).apply {
      description = "Alerts when your rest period finishes, including on the lock screen."
      lockscreenVisibility = Notification.VISIBILITY_PUBLIC
      setSound(null, null)
      enableVibration(false)
      setShowBadge(true)
    }
    nm.createNotificationChannel(channel)
  }

  private fun buildAlarmPendingIntent(context: Context, targetAtMs: Long): PendingIntent {
    val intent = Intent(context, RestTimerAlarmReceiver::class.java).apply {
      action = ACTION_REST_COMPLETE
      putExtra(KEY_TARGET_AT_MS, targetAtMs)
    }
    return PendingIntent.getBroadcast(
      context,
      ALARM_REQUEST_CODE,
      intent,
      PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )
  }
}

class RestTimerAlarmReceiver : BroadcastReceiver() {
  override fun onReceive(context: Context, intent: Intent?) {
    val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
    val wakeLock = pm?.newWakeLock(
      PowerManager.PARTIAL_WAKE_LOCK,
      "ironlog:RestTimerAlarmWakeLock",
    )
    wakeLock?.acquire(4500L)
    try {
      val targetAtMs = intent?.getLongExtra("target_at_ms", -1L) ?: -1L
      RestTimerAlarmManager.onAlarmTriggered(context, targetAtMs)
    } finally {
      if (wakeLock?.isHeld == true) {
        wakeLock.release()
      }
    }
  }
}

class RestTimerActionReceiver : BroadcastReceiver() {
  override fun onReceive(context: Context, intent: Intent?) {
    RestTimerAlarmManager.dismissNotification(context)
  }
}

class RestTimerBootReceiver : BroadcastReceiver() {
  override fun onReceive(context: Context, intent: Intent?) {
    if (intent?.action == Intent.ACTION_BOOT_COMPLETED) {
      RestTimerAlarmManager.restoreAfterBoot(context)
    }
  }
}
