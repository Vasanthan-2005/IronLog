package com.ironlog.app

import android.content.Context
import android.graphics.Color
import android.os.Handler
import android.os.HandlerThread
import android.os.Looper
import android.os.Process
import com.google.android.filament.ColorGrading
import com.google.android.filament.Colors
import com.google.android.filament.Engine
import com.google.android.filament.Filament
import com.google.android.filament.IndirectLight
import com.google.android.filament.LightManager
import com.google.android.filament.Renderer
import com.google.android.filament.Skybox
import com.google.android.filament.ToneMapper
import com.google.android.filament.View as FilamentView
import com.google.android.filament.gltfio.AssetLoader
import com.google.android.filament.gltfio.FilamentAsset
import com.google.android.filament.gltfio.FilamentInstance
import com.google.android.filament.gltfio.Gltfio
import com.google.android.filament.gltfio.UbershaderProvider
import io.flutter.FlutterInjector
import java.nio.ByteBuffer
import java.util.concurrent.Executors
import kotlin.math.cos
import kotlin.math.pow
import kotlin.math.sin

/**
 * Light, lens and colour rules shared by all 3D views, so a body looks the same in the muscle map
 * and in the exercise demonstrations.
 */
internal object FilamentStudio {
  @Volatile
  private var initialized = false

  /** Reads and parses model files. */
  val ioExecutor = Executors.newSingleThreadExecutor()

  /**
   * Everything that touches Filament runs on this thread. The app's own drawing and touch handling
   * live on the main thread and are never held up by a 3D view, not even while a model is loaded.
   */
  val handler: Handler by lazy {
    HandlerThread("ironlog-3d", Process.THREAD_PRIORITY_DISPLAY).apply { start() }.let { Handler(it.looper) }
  }

  val mainHandler = Handler(Looper.getMainLooper())

  /** How long the engine and its models stay ready after the last 3D view has closed. */
  private const val KEEP_MS = 90_000L

  private var shared: Shared? = null
  private var users = 0
  private val closeShared = Runnable { closeIfUnused() }

  /**
   * One engine for all 3D views. Starting an engine, building its materials and reading a body take
   * most of the time until the first picture, so they are kept while the user goes from one
   * exercise to the next. Only used on [handler].
   */
  class Shared {
    val engine: Engine = Engine.create()
    val materials = UbershaderProvider(engine)
    val assets = AssetLoader(engine, materials, engine.entityManager)
    val grading: ColorGrading = ColorGrading.Builder().toneMapper(ToneMapper.Linear()).build(engine)

    /** The standing body that was shown last, ready to be shown again at once. */
    val bodies = HashMap<String, FilamentAsset>()

    /** Closed together with the engine, before it. */
    var onClose: (() -> Unit)? = null

    fun close() {
      onClose?.invoke()
      onClose = null
      bodies.values.forEach(assets::destroyAsset)
      bodies.clear()
      engine.destroyColorGrading(grading)
      assets.destroy()
      materials.destroyMaterials()
      materials.destroy()
      engine.flushAndWait()
      engine.destroy()
    }
  }

  fun acquire(): Shared {
    ensureInit()
    handler.removeCallbacks(closeShared)
    val studio = shared ?: Shared().also { shared = it }
    users++
    return studio
  }

  fun release() {
    users--
    handler.removeCallbacks(closeShared)
    if (users <= 0) handler.postDelayed(closeShared, KEEP_MS)
  }

  private fun closeIfUnused() {
    if (users > 0) return
    try {
      shared?.close()
    } catch (_: Throwable) {
      // The memory comes back with the process.
    }
    shared = null
  }

  /** The device is short of memory: gives back what no open view needs. Called on the main thread. */
  fun trim() {
    if (initialized) handler.post(closeShared)
  }

  /** Long lens, so the body keeps the proportions of the reference pictures. */
  const val FOV_Y_DEG = 18.0

  // Studio light, relative to the viewer: x to the right, y up, z towards the viewer.
  // Filament supports a single directional light, so the softer second light from the
  // right is part of the ambient light (spherical harmonics, 3 bands).
  private val KEY_LIGHT_FROM = floatArrayOf(-0.300587f, 0.500978f, 0.811584f)
  private const val KEY_LIGHT_INTENSITY = 1.507964f
  private val AMBIENT_LIGHT = floatArrayOf(
    0.355f, 0.034006f, 0.150478f, 0.071413f, 0.026785f, 0.05644f, 0.035874f, 0.118524f, 0.010873f,
  )

  fun ensureInit() {
    if (!initialized) {
      synchronized(this) {
        if (!initialized) {
          Filament.init()
          Gltfio.init()
          initialized = true
        }
      }
    }
  }

  fun srgbToLinear(c: Float): Float {
    return if (c <= 0.04045f) c / 12.92f else ((c + 0.055) / 1.055).pow(2.4).toFloat()
  }

  /** Content of a file from the Flutter assets, ready to hand to Filament. */
  fun readAsset(context: Context, path: String): ByteBuffer {
    val lookupKey = FlutterInjector.instance().flutterLoader().getLookupKeyForAsset(path)
    val bytes = context.assets.open(lookupKey).use { it.readBytes() }
    return ByteBuffer.allocateDirect(bytes.size).apply {
      put(bytes)
      rewind()
    }
  }

  /** Picture settings that keep the colours sent from Dart unchanged on screen. */
  fun configureView(studio: Shared, view: FilamentView) {
    view.isShadowingEnabled = false
    view.antiAliasing = FilamentView.AntiAliasing.FXAA
    // Disable heavy mobile SSAO so all Android GPUs compile shaders fast without black/blank frames.
    view.ambientOcclusionOptions = view.ambientOcclusionOptions.apply { enabled = false }
    view.colorGrading = studio.grading
  }

  /** The same colour everywhere behind the scene. */
  fun createBackdrop(engine: Engine, renderer: Renderer, argb: Int): Skybox {
    val r = srgbToLinear(Color.red(argb) / 255f)
    val g = srgbToLinear(Color.green(argb) / 255f)
    val b = srgbToLinear(Color.blue(argb) / 255f)
    renderer.clearOptions = Renderer.ClearOptions().apply {
      setClearColor(r.toDouble(), g.toDouble(), b.toDouble(), 1.0)
      clear = true
      discard = true
    }
    return Skybox.Builder().color(r, g, b, 1.0f).build(engine)
  }

  fun createAmbientLight(engine: Engine): IndirectLight {
    return IndirectLight.Builder()
      .irradiance(3, FloatArray(27) { AMBIENT_LIGHT[it / 3] })
      .intensity(1.0f)
      .build(engine)
  }

  fun createKeyLight(engine: Engine): Int {
    val entity = engine.entityManager.create()
    LightManager.Builder(LightManager.Type.DIRECTIONAL)
      .color(1.0f, 1.0f, 1.0f)
      .intensity(KEY_LIGHT_INTENSITY)
      .direction(-KEY_LIGHT_FROM[0], -KEY_LIGHT_FROM[1], -KEY_LIGHT_FROM[2])
      .castShadows(false)
      .build(engine, entity)
    return entity
  }

  /** Turns the studio light with the camera, so the body is lit the same from every side. */
  fun turnLight(engine: Engine, ambient: IndirectLight?, keyLight: Int, yawRad: Double, pitchRad: Double) {
    val sinYaw = sin(yawRad).toFloat()
    val cosYaw = cos(yawRad).toFloat()
    val sinPitch = sin(pitchRad).toFloat()
    val cosPitch = cos(pitchRad).toFloat()
    // To the right, up, and towards the viewer, in world space
    val axes = floatArrayOf(
      cosYaw, 0f, -sinYaw,
      -sinYaw * sinPitch, cosPitch, -cosYaw * sinPitch,
      sinYaw * cosPitch, sinPitch, cosYaw * cosPitch,
    )
    ambient?.setRotation(axes)

    val lm = engine.lightManager
    val li = if (keyLight != 0) lm.getInstance(keyLight) else 0
    if (li != 0) {
      val from = FloatArray(3) { i ->
        KEY_LIGHT_FROM[0] * axes[i] + KEY_LIGHT_FROM[1] * axes[3 + i] + KEY_LIGHT_FROM[2] * axes[6 + i]
      }
      lm.setDirection(li, -from[0], -from[1], -from[2])
    }
  }

  /** Colours from Dart: per material linear red, green, blue factor, then linear red, green, blue glow. */
  fun parseMaterialColors(raw: Any?): Map<String, DoubleArray>? {
    val map = raw as? Map<*, *> ?: return null
    val parsed = HashMap<String, DoubleArray>()
    for ((name, values) in map) {
      if (name is String && values is DoubleArray && values.size == 6) {
        parsed[name] = values
      }
    }
    return parsed
  }

  /** Dart decides the colour of every part; this only hands the values to the materials. */
  fun paint(instance: FilamentInstance, colorOf: (String) -> DoubleArray?) {
    for (mi in instance.materialInstances) {
      val c = colorOf(mi.name) ?: continue
      if (mi.material.hasParameter("baseColorFactor")) {
        mi.setParameter(
          "baseColorFactor",
          Colors.RgbaType.LINEAR,
          c[0].toFloat(),
          c[1].toFloat(),
          c[2].toFloat(),
          1.0f,
        )
      }
      if (mi.material.hasParameter("emissiveFactor")) {
        mi.setParameter(
          "emissiveFactor",
          Colors.RgbType.LINEAR,
          c[3].toFloat(),
          c[4].toFloat(),
          c[5].toFloat(),
        )
      }
    }
  }
}
