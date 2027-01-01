package com.ironlog.app

import kotlin.math.abs
import kotlin.math.exp
import kotlin.math.hypot

// How the 3D views move, without anything of Android or the graphics engine.

/**
 * A number on its way to another one, like a weight that a spring pulls there without swinging. It
 * starts, runs and stops softly. A finger is reported twice in one picture and not at all in the
 * next; here it still moves on by nearly the same amount in both.
 */
internal class Follower(start: Double, private val precision: Double) {
  var value = start
    private set
  var target = start
  private var speed = 0.0

  val moving: Boolean get() = value != target || speed != 0.0

  /** Returns whether it moved. After about 5 / [pull] seconds it has arrived. */
  fun step(dt: Double, pull: Double): Boolean {
    if (!moving) return false
    val away = value - target
    val push = speed + pull * away
    val left = exp(-pull * dt)
    value = target + (away + push * dt) * left
    speed = (speed - pull * push * dt) * left
    if (abs(value - target) < precision && abs(speed) < precision * pull) jump(target)
    return true
  }

  fun jump(to: Double) {
    value = to
    target = to
    speed = 0.0
  }
}

/** Where the camera of a view stands, and how it gets to where a finger or a button wants it. */
internal class OrbitCamera(private val lowest: Double, private val highest: Double) {
  companion object {
    const val MIN_ZOOM = 0.70
    const val MAX_ZOOM = 3.40

    /** Degrees for a drag that is as long as the view is high. */
    const val YAW_PER_HEIGHT = 240.0
    const val PITCH_PER_HEIGHT = 160.0

    /** A finger is followed closely, a button sets off a calm movement. */
    const val FINGER_PULL = 42.0
    const val BUTTON_PULL = 13.0

    /** How soon a swipe comes to rest, how fast it may be, and when it is over (degrees per second). */
    const val FRICTION = 3.8
    const val FASTEST = 1000.0
    const val SLOWEST = 3.0
  }

  val yaw = Follower(0.0, 0.01)
  val pitch = Follower(0.0, 0.01)
  val zoom = Follower(1.0, 0.0003)

  /** What the camera looks at, or how far it was moved to the side: the view decides. */
  val place = Array(3) { Follower(0.0, 0.0003) }

  private val parts = arrayOf(yaw, pitch, zoom, *place)
  private var pull = BUTTON_PULL
  private var spin = 0.0
  private var tilt = 0.0

  private val swiped: Boolean get() = spin != 0.0 || tilt != 0.0

  /** Whether the next picture will be another one. */
  val moving: Boolean get() = swiped || parts.any { it.moving }

  /** Returns whether the camera moved. */
  fun step(dt: Double): Boolean {
    if (swiped) {
      val left = exp(-FRICTION * dt)
      val way = (1 - left) / FRICTION
      yaw.target += spin * way
      pitch.target = (pitch.target + tilt * way).coerceIn(lowest, highest)
      spin *= left
      tilt *= left
      if (hypot(spin, tilt) < SLOWEST) stopSwipe()
    }
    var moved = false
    for (part in parts) if (part.step(dt, pull)) moved = true
    return moved
  }

  fun jump(yawDeg: Double, pitchDeg: Double) {
    stopSwipe()
    yaw.jump(yawDeg)
    pitch.jump(pitchDeg.coerceIn(lowest, highest))
  }

  /** A calm movement, the shortest way round. The rest is set by the caller. */
  fun goTo(yawDeg: Double, pitchDeg: Double, zoomFactor: Double = zoom.target) {
    stopSwipe()
    pull = BUTTON_PULL
    yaw.target = yaw.value + (((yawDeg - yaw.value + 180) % 360 + 360) % 360 - 180)
    pitch.target = pitchDeg.coerceIn(lowest, highest)
    zoomTo(zoomFactor)
  }

  fun zoomTo(factor: Double) {
    pull = BUTTON_PULL
    zoom.target = factor.coerceIn(MIN_ZOOM, MAX_ZOOM)
  }

  /** One finger, by shares of the height of the view. */
  fun turn(dx: Double, dy: Double) {
    takeOver()
    yaw.target -= dx * YAW_PER_HEIGHT
    pitch.target = (pitch.target + dy * PITCH_PER_HEIGHT).coerceIn(lowest, highest)
  }

  /** The finger left with this speed, in heights of the view per second. */
  fun swipe(dx: Double, dy: Double) {
    takeOver()
    spin = (-dx * YAW_PER_HEIGHT).coerceIn(-FASTEST, FASTEST)
    tilt = (dy * PITCH_PER_HEIGHT).coerceIn(-FASTEST / 2, FASTEST / 2)
  }

  /** Two fingers. */
  fun pinch(scale: Double) {
    takeOver()
    zoom.target = (zoom.target * scale).coerceIn(MIN_ZOOM, MAX_ZOOM)
  }

  /** A finger was put down: everything stays where it is. */
  fun hold() {
    stopSwipe()
    for (part in parts) part.jump(part.value)
  }

  private fun takeOver() {
    if (swiped || pull != FINGER_PULL) hold()
    pull = FINGER_PULL
  }

  private fun stopSwipe() {
    spin = 0.0
    tilt = 0.0
  }
}

/**
 * Keeps movements even on every device. One that does not keep up with its screen gives up
 * sharpness, but only while something moves: a view that stands still is always drawn in full
 * resolution. Screens with more than 75 pictures a second may at last use every second one, so
 * nothing ever gets slower than about 45. When it runs well for a while, more is tried again.
 *
 * Kept from one view to the next.
 */
internal class StudioPace {
  /** Share of the full resolution, and for how many pictures of the screen one of the view lasts. */
  private class Step(val share: Float, val every: Int)

  private companion object {
    val USUAL = arrayOf(Step(1f, 1), Step(0.8f, 1), Step(0.65f, 1), Step(0.5f, 1))
    val FAST = arrayOf(Step(1f, 1), Step(0.8f, 1), Step(0.65f, 1), Step(0.8f, 2), Step(0.5f, 2))

    /** The first pictures of a movement, when the device only just speeds up, and after a change. */
    const val SKIPPED = 8
    const val SKIPPED_AFTER_CHANGE = 2

    /** Pictures that are looked at together, and how many of them may be late. */
    const val WATCHED = 30
    const val TOO_MANY_LATE = 9
    const val FEW_LATE = 2

    /** Good rounds before more is tried; twice as many each time that was too much. */
    const val PATIENCE = 20
    const val MOST_PATIENCE = 320

    /** So few late pictures are enough to see that it was too much. */
    const val LATE_WHILE_TRYING = 3
  }

  private var steps = USUAL
  private var step = 0
  private var screenRate = 60f
  private var seen = -SKIPPED
  private var late = 0
  private var goodRounds = 0
  private var patience = PATIENCE
  private var trying = false

  /** Of the full resolution, while something moves. */
  val share: Float get() = steps[step].share

  /** One picture for so many of the screen, while the camera moves. */
  val every: Int get() = steps[step].every

  /** The same for a demonstration that just plays: 60 a second are enough and spare the battery. */
  val everyWhilePlaying: Int get() = maxOf(every, (screenRate / 59f).toInt())

  val periodNanos: Double get() = 1e9 / screenRate

  /** The screen may change how often it shows a picture at any time. */
  fun useScreen(rate: Float) {
    val sane = if (rate.isFinite() && rate >= 24f) rate else 60f
    if (abs(sane - screenRate) < 1f) return
    screenRate = sane
    val fits = if (sane > 75f) FAST else USUAL
    if (fits !== steps) {
      steps = fits
      step = minOf(step, 2)
    }
    pause()
  }

  /** What was drawn before does not count any more: the movement ended or something was loaded. */
  fun pause() {
    seen = -SKIPPED
    late = 0
  }

  /** One picture of a movement: how long after the one before, and for how many it should last. */
  fun watch(sinceLastNanos: Long, due: Int, drawn: Boolean) {
    if (++seen <= 0) return
    if (!drawn || sinceLastNanos > (due + 0.5) * periodNanos) late++
    if (late >= (if (trying) LATE_WHILE_TRYING else TOO_MANY_LATE)) {
      if (trying) patience = minOf(2 * patience, MOST_PATIENCE)
      trying = false
      return change(minOf(step + 1, steps.lastIndex))
    }
    if (seen < WATCHED) return
    trying = false
    goodRounds = if (late <= FEW_LATE) goodRounds + 1 else 0
    if (step > 0 && goodRounds >= patience) {
      trying = true
      return change(step - 1)
    }
    seen = 0
    late = 0
  }

  private fun change(to: Int) {
    step = to
    goodRounds = 0
    seen = -SKIPPED_AFTER_CHANGE
    late = 0
  }
}
