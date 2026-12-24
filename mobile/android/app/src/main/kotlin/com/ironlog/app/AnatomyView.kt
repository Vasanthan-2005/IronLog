package com.ironlog.app

import android.content.Context
import com.google.android.filament.Scene
import com.google.android.filament.gltfio.FilamentAsset
import com.google.android.filament.gltfio.ResourceLoader
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.view.TextureRegistry
import java.nio.ByteBuffer
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.max
import kotlin.math.sin
import kotlin.math.sqrt
import kotlin.math.tan

/**
 * The standing body with one colour per muscle. Dart decides the colours and finds the tapped
 * muscle with a light copy of the model, so nothing is ever read back from the graphics driver.
 */
internal class AnatomyView(
  context: Context,
  messenger: BinaryMessenger,
  target: TextureRegistry.SurfaceProducer,
) : StudioView(context, messenger, target) {

  private companion object {
    const val MIN_ZOOM = 0.70f
    const val MAX_ZOOM = 3.40f

    /** Natural white; only used until the first colours arrive from Dart. */
    val PLAIN_MATERIAL = doubleArrayOf(1.6, 1.576, 1.5392, 0.0, 0.0, 0.0)
  }

  private lateinit var scene: Scene
  private lateinit var loader: ResourceLoader
  private var asset: FilamentAsset? = null
  private var uploading = false
  private var loaded = false
  private var bodyModel = ""
  private var loadGeneration = 0
  private val ready = IntArray(128)
  private var materialColors: Map<String, DoubleArray> = emptyMap()

  private var modelCenter = floatArrayOf(0f, 0.92f, 0f)
  private var modelHalfWidth = 0.52f
  private var modelHalfHeight = 0.99f
  private var baseDistance = 7.1f

  private var aimed = false
  private var yawDeg = 0f
  private var targetYawDeg = 0f
  private var pitchDeg = 0f
  private var targetPitchDeg = 0f
  private var zoomFactor = 1f
  private var targetZoomFactor = 1f
  private val focus = floatArrayOf(0f, 0.92f, 0f)
  private var targetFocus = floatArrayOf(0f, 0.92f, 0f)

  override fun onOpen(params: Map<String, Any?>) {
    scene = engine.createScene()
    loader = ResourceLoader(engine)
    ambientLight = FilamentStudio.createAmbientLight(engine)
    scene.indirectLight = ambientLight
    keyLight = FilamentStudio.createKeyLight(engine)
    scene.addEntity(keyLight)
    filamentView.scene = scene
    yawDeg = (params["initialYaw"] as? Number)?.toFloat() ?: 0f
    targetYawDeg = yawDeg
    updateState(params)
  }

  override fun onClose() {
    loadGeneration++
    dropBody()
    loader.destroy()
    scene.remove(keyLight)
    engine.destroyEntity(keyLight)
    engine.entityManager.destroy(keyLight)
    scene.indirectLight = null
    ambientLight?.let { engine.destroyIndirectLight(it) }
    filamentView.scene = null
    engine.destroyScene(scene)
  }

  override fun onAspect() = fitModelIntoView()

  // ---- State and loading

  private fun updateState(params: Map<String, Any?>) {
    (params["backgroundColor"] as? Number)?.toInt()?.let(::setBackground)
    FilamentStudio.parseMaterialColors(params["materials"])?.let { materialColors = it }
    val model = if ((params["bodyModel"] as? String)?.lowercase() == "female") "female" else "male"
    if (model != bodyModel) {
      bodyModel = model
      load(model)
    } else {
      asset?.let(::paint)
    }
    redraw()
  }

  private fun load(model: String) {
    val generation = ++loadGeneration
    loaded = false
    FilamentStudio.ioExecutor.execute {
      val file = runCatching { FilamentStudio.readAsset(context, "assets/anatomy/$model.glb") }
      FilamentStudio.handler.post {
        if (closed || generation != loadGeneration) return@post
        try {
          install(file.getOrThrow())
          wake()
        } catch (t: Throwable) {
          bodyModel = ""
          fail(t, "Failed to load the $model anatomy model")
        }
      }
    }
  }

  private fun install(file: ByteBuffer) {
    dropBody()
    val body = studio.assets.createAsset(file) ?: error("The anatomy model could not be read")
    asset = body
    paint(body)
    frame(body)
    if (loader.asyncBeginLoad(body)) {
      uploading = true
      body.releaseSourceData()
    } else {
      loader.loadResources(body)
      body.releaseSourceData()
      finish(body)
    }
  }

  private fun dropBody() {
    if (uploading) loader.asyncCancelLoad()
    loader.evictResourceData()
    uploading = false
    asset?.let {
      scene.removeEntities(it.entities)
      studio.assets.destroyAsset(it)
    }
    asset = null
  }

  private fun stepUpload() {
    val body = asset ?: return
    loader.asyncUpdateLoad()
    while (body.popRenderables(ready) > 0) {
      // The whole body appears at once when it is finished.
    }
    if (loader.asyncGetLoadProgress() >= 1.0f) {
      uploading = false
      finish(body)
    }
  }

  private fun finish(body: FilamentAsset) {
    scene.addEntities(body.entities)
    paint(body)
    loaded = true
    redraw()
    tell("onModelLoaded", mapOf("bodyModel" to bodyModel))
  }

  private fun paint(body: FilamentAsset) {
    val instance = body.instance ?: return
    FilamentStudio.paint(instance) { name ->
      materialColors[name] ?: materialColors["body_mat_base"] ?: PLAIN_MATERIAL
    }
  }

  // ---- Camera

  private fun frame(body: FilamentAsset) {
    val box = body.boundingBox
    val center = box.center
    val half = box.halfExtent
    fun sane(value: Float, otherwise: Float) = if (value.isFinite()) value else otherwise
    modelHalfWidth = sane(half[0], 0.52f).coerceIn(0.2f, 1.2f)
    modelHalfHeight = sane(half[1], 0.99f).coerceIn(0.45f, 2.2f)
    modelCenter = floatArrayOf(sane(center[0], 0f), sane(center[1], 0.92f), sane(center[2], 0f))
    modelCenter.copyInto(focus)
    targetFocus = modelCenter.copyOf()
    fitModelIntoView()
  }

  /** Distance at which the whole body fits, also in a narrow view. */
  private fun fitModelIntoView() {
    val halfHeight = max(modelHalfHeight.toDouble(), modelHalfWidth / viewAspect)
    baseDistance = (halfHeight / tan(Math.toRadians(FilamentStudio.FOV_Y_DEG * 0.5)) * 1.14).toFloat()
    aimed = false
  }

  override fun step(dt: Double): Boolean {
    if (uploading) stepUpload()
    if (!active) return uploading
    val moving = stepCamera(dt.toFloat())
    if (!aimed) aimCamera()
    return uploading || moving
  }

  private fun stepCamera(dt: Float): Boolean {
    val turn = ((targetYawDeg - yawDeg + 540f) % 360f + 360f) % 360f - 180f
    var moving = abs(turn) > 0.02f || abs(targetPitchDeg - pitchDeg) > 0.02f ||
      abs(targetZoomFactor - zoomFactor) > 0.0005f
    for (i in 0..2) moving = moving || abs(targetFocus[i] - focus[i]) > 0.0005f
    if (!moving) return false
    val alpha = 1f - exp(-10f * dt)
    // The shortest way round, so front <-> back spins smoothly
    yawDeg += turn * alpha
    pitchDeg += (targetPitchDeg - pitchDeg) * alpha
    zoomFactor += (targetZoomFactor - zoomFactor) * alpha
    for (i in 0..2) focus[i] += (targetFocus[i] - focus[i]) * alpha
    aimed = false
    redraw()
    return true
  }

  private fun aimCamera() {
    aimed = true
    val yaw = yawDeg * PI / 180.0
    val pitch = pitchDeg * PI / 180.0
    val distance = (baseDistance / zoomFactor).toDouble()
    FilamentStudio.turnLight(engine, ambientLight, keyLight, yaw, pitch)
    camera.lookAt(
      focus[0] + distance * cos(pitch) * sin(yaw),
      focus[1] + distance * sin(pitch),
      focus[2] + distance * cos(pitch) * cos(yaw),
      focus[0].toDouble(),
      focus[1].toDouble(),
      focus[2].toDouble(),
      0.0,
      1.0,
      0.0,
    )
  }

  /** Answers with how the camera stands, so Dart can find the muscle under the finger. */
  private fun reportTap(at: Map<*, *>) {
    if (!loaded) return
    tell(
      "onTap",
      at + mapOf(
        "yaw" to yawDeg.toDouble(),
        "pitch" to pitchDeg.toDouble(),
        "distance" to (baseDistance / zoomFactor).toDouble(),
        "focusX" to focus[0].toDouble(),
        "focusY" to focus[1].toDouble(),
        "focusZ" to focus[2].toDouble(),
        "fovY" to FilamentStudio.FOV_Y_DEG,
      ),
    )
  }

  // ---- Calls from Dart

  override fun onCall(method: String, arguments: Any?) {
    val map = arguments as? Map<*, *> ?: emptyMap<String, Any?>()
    fun number(key: String) = (map[key] as? Number)?.toFloat()
    when (method) {
      "setState" -> {
        @Suppress("UNCHECKED_CAST")
        updateState(map as Map<String, Any?>)
      }

      "setActive" -> changeActive(arguments == true)
      "tap" -> reportTap(map)
      "turn" -> {
        targetYawDeg -= (number("dx") ?: 0f) * 240f
        targetPitchDeg = (targetPitchDeg + (number("dy") ?: 0f) * 160f).coerceIn(-45f, 58f)
        yawDeg = targetYawDeg
        pitchDeg = targetPitchDeg
        aimed = false
        redraw()
      }

      "zoom" -> {
        targetZoomFactor = (targetZoomFactor * (number("scale") ?: 1f)).coerceIn(MIN_ZOOM, MAX_ZOOM)
        zoomFactor = targetZoomFactor
        aimed = false
        redraw()
      }

      "setCameraPreset" -> {
        targetYawDeg = when (map["preset"]) {
          "back" -> 180f
          "left" -> 90f
          "right" -> -90f
          else -> 0f
        }
        targetPitchDeg = 0f
        targetZoomFactor = 1f
        targetFocus = modelCenter.copyOf()
        redraw()
      }

      "focusRegion" -> {
        val x = number("targetX")
        val y = number("targetY")
        val z = number("targetZ")
        if (x != null && y != null && z != null) {
          val dx = (number("dirX") ?: 0f).toDouble()
          val dy = (number("dirY") ?: 0.06f).toDouble()
          val dz = (number("dirZ") ?: 1f).toDouble()
          targetFocus = floatArrayOf(x, y, z)
          targetYawDeg = (atan2(dx, dz) * 180.0 / PI).toFloat()
          val level = sqrt(dx * dx + dz * dz).coerceAtLeast(1e-4)
          targetPitchDeg = (atan2(dy, level) * 180.0 / PI).toFloat().coerceIn(-45f, 58f)
          number("zoom")?.let { targetZoomFactor = it.coerceIn(MIN_ZOOM, MAX_ZOOM) }
        } else {
          targetFocus = modelCenter.copyOf()
          targetZoomFactor = 1f
        }
        redraw()
      }

      "adjustZoom" -> {
        targetZoomFactor = (targetZoomFactor + (number("delta") ?: 0f)).coerceIn(MIN_ZOOM, MAX_ZOOM)
        redraw()
      }
    }
  }
}
