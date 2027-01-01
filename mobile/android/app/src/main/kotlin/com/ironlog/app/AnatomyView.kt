package com.ironlog.app

import android.content.Context
import com.google.android.filament.Scene
import com.google.android.filament.gltfio.FilamentAsset
import com.google.android.filament.gltfio.ResourceLoader
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.view.TextureRegistry
import java.nio.ByteBuffer
import kotlin.math.atan2
import kotlin.math.cos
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
) : StudioView(context, messenger, target, PACE) {

  private companion object {
    val PACE = StudioPace()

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

  /** Looks at a place in the room: the middle of the body, or a muscle. */
  override val orbit = OrbitCamera(lowest = -45.0, highest = 58.0)
  override val loading: Boolean get() = !loaded

  override fun onOpen(params: Map<String, Any?>) {
    scene = engine.createScene()
    loader = ResourceLoader(engine)
    ambientLight = FilamentStudio.createAmbientLight(engine)
    scene.indirectLight = ambientLight
    keyLight = FilamentStudio.createKeyLight(engine)
    scene.addEntity(keyLight)
    filamentView.scene = scene
    orbit.jump((params["initialYaw"] as? Number)?.toDouble() ?: 0.0, 0.0)
    updateState(params)
  }

  override fun onClose() {
    loadGeneration++
    leaveBody()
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
    leaveBody()
    studio.bodies[model]?.let { body ->
      asset = body
      frame(body)
      finish(body)
      return
    }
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

  /** A finished body stays ready for the next view, one that is still loading is given up. */
  private fun leaveBody() {
    val body = asset
    asset = null
    if (body != null) scene.removeEntities(body.entities)
    if (uploading) {
      uploading = false
      loader.asyncCancelLoad()
      body?.let(studio.assets::destroyAsset)
    }
    loader.evictResourceData()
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
    if (studio.bodies[bodyModel] !== body) {
      // Only one is kept: with its texture a body takes about 40 MB.
      studio.bodies.values.forEach(studio.assets::destroyAsset)
      studio.bodies.clear()
      studio.bodies[bodyModel] = body
    }
    scene.addEntities(body.entities)
    paint(body)
    loaded = true
    tellWhenSeen("onModelLoaded", mapOf("bodyModel" to bodyModel))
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
    for (i in 0..2) orbit.place[i].jump(modelCenter[i].toDouble())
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
    val moved = orbit.step(dt)
    if (moved) {
      aimed = false
      redraw()
    }
    if (!aimed) aimCamera()
    return uploading || moved
  }

  private val distance: Double get() = baseDistance / orbit.zoom.value

  private fun aimCamera() {
    aimed = true
    val yaw = Math.toRadians(orbit.yaw.value)
    val pitch = Math.toRadians(orbit.pitch.value)
    val (x, y, z) = orbit.place.map { it.value }
    FilamentStudio.turnLight(engine, ambientLight, keyLight, yaw, pitch)
    camera.lookAt(
      x + distance * cos(pitch) * sin(yaw),
      y + distance * sin(pitch),
      z + distance * cos(pitch) * cos(yaw),
      x,
      y,
      z,
      0.0,
      1.0,
      0.0,
    )
  }

  /** What the camera moves towards: a place in the room, or the middle of the body. */
  private fun lookAt(place: DoubleArray? = null) {
    for (i in 0..2) orbit.place[i].target = place?.get(i) ?: modelCenter[i].toDouble()
  }

  /** Two fingers also move the body, by shares of the height of the view. */
  private fun move(dx: Double, dy: Double) {
    val height = 2 * baseDistance / orbit.zoom.target * tan(Math.toRadians(FilamentStudio.FOV_Y_DEG * 0.5))
    val yaw = Math.toRadians(orbit.yaw.value)
    val pitch = Math.toRadians(orbit.pitch.value)
    val right = -dx * height
    val up = dy * height
    orbit.place[0].target += right * cos(yaw) - up * sin(yaw) * sin(pitch)
    orbit.place[1].target += up * cos(pitch)
    orbit.place[2].target += -right * sin(yaw) - up * cos(yaw) * sin(pitch)
  }

  /** The closer the camera is, the further it may look away from the middle. The whole body is always in the middle. */
  private fun keepInView() {
    val share = (orbit.zoom.target - 1).coerceIn(0.0, 1.0)
    for ((i, half) in floatArrayOf(modelHalfWidth, modelHalfHeight, modelHalfWidth).withIndex()) {
      val place = orbit.place[i]
      place.target = place.target.coerceIn(modelCenter[i] - half * share, modelCenter[i] + half * share)
    }
  }

  /** Answers with how the camera stands, so Dart can find the muscle under the finger. */
  private fun reportTap(at: Map<*, *>) {
    if (!loaded) return
    tell(
      "onTap",
      at + mapOf(
        "yaw" to orbit.yaw.value,
        "pitch" to orbit.pitch.value,
        "distance" to distance,
        "focusX" to orbit.place[0].value,
        "focusY" to orbit.place[1].value,
        "focusZ" to orbit.place[2].value,
        "fovY" to FilamentStudio.FOV_Y_DEG,
      ),
    )
  }

  // ---- Calls from Dart

  override fun onCall(method: String, arguments: Any?) {
    val map = arguments as? Map<*, *> ?: emptyMap<String, Any?>()
    fun number(key: String) = (map[key] as? Number)?.toDouble()
    when (method) {
      "setState" -> {
        @Suppress("UNCHECKED_CAST")
        updateState(map as Map<String, Any?>)
      }

      "setActive" -> changeActive(arguments == true)
      "tap" -> reportTap(map)
      "zoom" -> {
        orbit.pinch(number("scale") ?: 1.0)
        move(number("dx") ?: 0.0, number("dy") ?: 0.0)
        keepInView()
      }

      "setCameraPreset" -> {
        val yaw = when (map["preset"]) {
          "back" -> 180.0
          "left" -> 90.0
          "right" -> -90.0
          else -> 0.0
        }
        orbit.goTo(yaw, pitchDeg = 0.0, zoomFactor = 1.0)
        lookAt()
      }

      "focusRegion" -> {
        val x = number("targetX")
        val y = number("targetY")
        val z = number("targetZ")
        if (x != null && y != null && z != null) {
          val dx = number("dirX") ?: 0.0
          val dy = number("dirY") ?: 0.06
          val dz = number("dirZ") ?: 1.0
          val level = sqrt(dx * dx + dz * dz).coerceAtLeast(1e-4)
          orbit.goTo(
            Math.toDegrees(atan2(dx, dz)),
            Math.toDegrees(atan2(dy, level)),
            number("zoom") ?: orbit.zoom.target,
          )
          lookAt(doubleArrayOf(x, y, z))
        } else {
          orbit.zoomTo(1.0)
          lookAt()
        }
      }

      "adjustZoom" -> {
        orbit.zoomTo(orbit.zoom.target + (number("delta") ?: 0.0))
        keepInView()
      }
    }
  }
}
