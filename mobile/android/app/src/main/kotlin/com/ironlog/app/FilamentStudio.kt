package com.ironlog.app

import android.content.Context
import com.google.android.filament.ColorGrading
import com.google.android.filament.Colors
import com.google.android.filament.Engine
import com.google.android.filament.Filament
import com.google.android.filament.IndirectLight
import com.google.android.filament.LightManager
import com.google.android.filament.ToneMapper
import com.google.android.filament.View as FilamentView
import com.google.android.filament.gltfio.FilamentInstance
import com.google.android.filament.gltfio.Gltfio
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

  /** Reads model files away from the main thread. */
  val ioExecutor = Executors.newSingleThreadExecutor()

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
  fun configureView(engine: Engine, view: FilamentView): ColorGrading {
    view.isShadowingEnabled = false
    view.antiAliasing = FilamentView.AntiAliasing.FXAA
    // Disable heavy mobile SSAO so all Android GPUs compile shaders fast without black/blank frames.
    view.ambientOcclusionOptions = view.ambientOcclusionOptions.apply { enabled = false }
    val grading = ColorGrading.Builder().toneMapper(ToneMapper.Linear()).build(engine)
    view.colorGrading = grading
    return grading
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
