package com.ironlog.app

import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin
import kotlin.math.sqrt
import kotlin.math.tan

/**
 * One recorded movement from `motions.bin`: the turns of all joints, the path of the hips and the
 * path of every piece of equipment. Has no Android or Filament types, so it can be tested anywhere.
 *
 * Layout (little endian): frames and pieces (u16 each); one byte per joint (0 rest pose, 1 constant,
 * 2 animated); the turns as quaternions x y z w (i16 / 32767); hips (u16 flag, then f32 x y z once or
 * per frame); per piece: name number, copy, flags (u16 each; 1 position, 2 turn, 8 size animated,
 * 4 size given), position (f32), turn (i16) and size (f32), each once or per frame.
 */
internal class ExerciseMotionClip(
  source: ByteBuffer,
  offset: Int,
  jointCount: Int,
  private val loop: Boolean,
) {
  class Prop(
    val piece: Int,
    val copy: Int,
    val positions: FloatArray,
    val turns: FloatArray,
    val sizes: FloatArray?,
  )

  val frames: Int
  val props: List<Prop>

  /** Where the clip ends in the file. */
  val end: Int

  private val turns: Array<FloatArray?>
  private val hips: FloatArray

  // The two recorded moments around the current phase and how far between them it lies.
  private var from = 0
  private var to = 0
  private var blend = 0f
  private val q = FloatArray(4)
  private val v = FloatArray(3)

  init {
    val d = source.duplicate().order(ByteOrder.LITTLE_ENDIAN)
    d.position(offset)
    frames = d.number()
    val propCount = d.number()
    val flags = ByteArray(jointCount).also { d.get(it) }
    turns = Array(jointCount) { j ->
      when (flags[j].toInt()) {
        0 -> null
        1 -> d.quaternions(1)
        else -> d.quaternions(frames)
      }
    }
    hips = d.floats(if (d.number() != 0) 3 * frames else 3)
    props = List(propCount) {
      val piece = d.number()
      val copy = d.number()
      val animated = d.number()
      Prop(
        piece = piece,
        copy = copy,
        positions = d.floats(if (animated and 1 != 0) 3 * frames else 3),
        turns = d.quaternions(if (animated and 2 != 0) frames else 1),
        sizes = if (animated and 4 != 0) d.floats(if (animated and 8 != 0) 3 * frames else 3) else null,
      )
    }
    end = d.position()
    seek(0.0)
  }

  /** Chooses the moment to read: 0 start … 1 end position, or once around an endless movement. */
  fun seek(phase: Double) {
    val x = if (loop) (phase - floor(phase)) * frames else phase.coerceIn(0.0, 1.0) * (frames - 1)
    val whole = floor(x).toInt()
    blend = (x - whole).toFloat()
    if (loop) {
      from = whole % frames
      to = (whole + 1) % frames
    } else {
      from = min(whole, frames - 1)
      to = min(whole + 1, frames - 1)
    }
  }

  /** The turn of a joint at the given place as a column-major 4x4 matrix; false = rest pose. */
  fun joint(index: Int, x: Float, y: Float, z: Float, out: FloatArray): Boolean {
    val t = turns[index] ?: return false
    readTurn(t)
    compose(x, y, z, 1f, 1f, 1f, out)
    return true
  }

  fun hips(out: FloatArray) = readTriple(hips, out)

  /** Place, turn and size of a piece of equipment as a column-major 4x4 matrix. */
  fun prop(index: Int, out: FloatArray) {
    val p = props[index]
    readTurn(p.turns)
    var sx = 1f
    var sy = 1f
    var sz = 1f
    if (p.sizes != null) {
      readTriple(p.sizes, v)
      sx = v[0]
      sy = v[1]
      sz = v[2]
    }
    readTriple(p.positions, v)
    compose(v[0], v[1], v[2], sx, sy, sz, out)
  }

  private fun readTriple(a: FloatArray, out: FloatArray) {
    val i = if (a.size == 3) 0 else 3 * from
    val k = if (a.size == 3) 0 else 3 * to
    for (n in 0..2) out[n] = a[i + n] + (a[k + n] - a[i + n]) * blend
  }

  private fun readTurn(a: FloatArray) {
    val i = if (a.size == 4) 0 else 4 * from
    val k = if (a.size == 4) 0 else 4 * to
    val dot = a[i] * a[k] + a[i + 1] * a[k + 1] + a[i + 2] * a[k + 2] + a[i + 3] * a[k + 3]
    val sign = if (dot < 0f) -1f else 1f
    var length = 0f
    for (n in 0..3) {
      q[n] = a[i + n] + (sign * a[k + n] - a[i + n]) * blend
      length += q[n] * q[n]
    }
    val scale = 1f / sqrt(length)
    for (n in 0..3) q[n] *= scale
  }

  private fun compose(x: Float, y: Float, z: Float, sx: Float, sy: Float, sz: Float, m: FloatArray) {
    val a = q[0]
    val b = q[1]
    val c = q[2]
    val w = q[3]
    m[0] = (1 - 2 * (b * b + c * c)) * sx
    m[1] = 2 * (a * b + c * w) * sx
    m[2] = 2 * (a * c - b * w) * sx
    m[3] = 0f
    m[4] = 2 * (a * b - c * w) * sy
    m[5] = (1 - 2 * (a * a + c * c)) * sy
    m[6] = 2 * (b * c + a * w) * sy
    m[7] = 0f
    m[8] = 2 * (a * c + b * w) * sz
    m[9] = 2 * (b * c - a * w) * sz
    m[10] = (1 - 2 * (a * a + b * b)) * sz
    m[11] = 0f
    m[12] = x
    m[13] = y
    m[14] = z
    m[15] = 1f
  }

  private fun ByteBuffer.number(): Int = short.toInt() and 0xFFFF
  private fun ByteBuffer.floats(n: Int) = FloatArray(n) { float }
  private fun ByteBuffer.quaternions(n: Int) = FloatArray(4 * n) { short / 32767f }
}

/** The clock of a demonstration: which phase of the movement belongs to which moment. */
internal class ExerciseMotionTimeline(parts: DoubleArray?, private val loopSeconds: Double) {
  // Hold the start, move, hold the end, return
  private val parts = if (parts != null && parts.size == 4) parts else doubleArrayOf(0.35, 1.2, 0.35, 1.6)

  val isLoop = loopSeconds > 0.0
  val seconds = if (isLoop) loopSeconds else this.parts.sum()

  /** Phase (0 start … 1 end position) at a position (0 … 1) within one repetition. */
  fun phaseAt(position: Double): Double {
    if (isLoop) return position - floor(position)
    var t = position.coerceIn(0.0, 1.0) * seconds
    if (t < parts[0]) return 0.0
    t -= parts[0]
    if (t < parts[1]) return ease(t / parts[1])
    t -= parts[1]
    if (t < parts[2]) return 1.0
    t -= parts[2]
    return 1.0 - ease(min(1.0, t / parts[3]))
  }

  private fun ease(x: Double) = x * x * (3 - 2 * x)
}

/** Finds the place of the camera from which a box just fills the picture. */
internal class OrbitFraming {
  /** To the right, up, and towards the viewer, in world space. */
  val axes = DoubleArray(9)

  /** The point in the middle of the picture. */
  val target = DoubleArray(3)

  var distance = 0.0
    private set

  private val corners = Array(8) { DoubleArray(3) }

  /** [box] = middle x y z, half size x y z. */
  fun fit(box: FloatArray, yawDeg: Double, pitchDeg: Double, fovYDeg: Double, aspect: Double, margin: Double) {
    val yaw = yawDeg * PI / 180
    val pitch = pitchDeg * PI / 180
    val cy = cos(yaw)
    val sy = sin(yaw)
    val cp = cos(pitch)
    val sp = sin(pitch)
    axes[0] = cy
    axes[1] = 0.0
    axes[2] = -sy
    axes[3] = -sy * sp
    axes[4] = cp
    axes[5] = -cy * sp
    axes[6] = sy * cp
    axes[7] = sp
    axes[8] = cy * cp

    for (i in 0..7) {
      val x = (if (i and 1 == 0) -1 else 1) * box[3].toDouble()
      val y = (if (i and 2 == 0) -1 else 1) * box[4].toDouble()
      val z = (if (i and 4 == 0) -1 else 1) * box[5].toDouble()
      for (r in 0..2) corners[i][r] = axes[3 * r] * x + axes[3 * r + 1] * y + axes[3 * r + 2] * z
    }

    val tanY = tan(fovYDeg * PI / 360) / margin
    val tanX = tanY * aspect
    var offsetX = 0.0
    var offsetY = 0.0
    var d = 0.0
    repeat(8) {
      d = 0.0
      for (c in corners) {
        d = max(d, c[2] + max(abs(c[0] - offsetX) / tanX, abs(c[1] - offsetY) / tanY))
      }
      var left = Double.MAX_VALUE
      var right = -Double.MAX_VALUE
      var bottom = Double.MAX_VALUE
      var top = -Double.MAX_VALUE
      for (c in corners) {
        val depth = d - c[2]
        left = min(left, (c[0] - offsetX) / depth)
        right = max(right, (c[0] - offsetX) / depth)
        bottom = min(bottom, (c[1] - offsetY) / depth)
        top = max(top, (c[1] - offsetY) / depth)
      }
      offsetX += (left + right) / 2 * d * 0.8
      offsetY += (bottom + top) / 2 * d * 0.8
    }
    distance = d
    for (k in 0..2) target[k] = box[k] + offsetX * axes[k] + offsetY * axes[3 + k]
  }
}
