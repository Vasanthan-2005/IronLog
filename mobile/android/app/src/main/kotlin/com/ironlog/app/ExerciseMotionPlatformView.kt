package com.ironlog.app

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Color
import android.os.Handler
import android.os.Looper
import android.view.Choreographer
import android.view.MotionEvent
import android.view.ScaleGestureDetector
import android.view.Surface
import android.view.TextureView
import android.view.View
import android.view.ViewConfiguration
import android.widget.FrameLayout
import com.google.android.filament.Camera
import com.google.android.filament.ColorGrading
import com.google.android.filament.Colors
import com.google.android.filament.Engine
import com.google.android.filament.IndirectLight
import com.google.android.filament.MaterialInstance
import com.google.android.filament.Renderer
import com.google.android.filament.Scene
import com.google.android.filament.Skybox
import com.google.android.filament.SwapChain
import com.google.android.filament.View as FilamentView
import com.google.android.filament.Viewport
import com.google.android.filament.android.UiHelper
import com.google.android.filament.gltfio.AssetLoader
import com.google.android.filament.gltfio.FilamentAsset
import com.google.android.filament.gltfio.ResourceLoader
import com.google.android.filament.gltfio.UbershaderProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.lang.ref.SoftReference
import java.nio.ByteBuffer
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.exp
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sqrt
import kotlin.math.tan

class ExerciseMotionFactory(
  private val messenger: BinaryMessenger,
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
  override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
    @Suppress("UNCHECKED_CAST")
    val params = args as? Map<String, Any?> ?: emptyMap()
    return ExerciseMotionPlatformView(context, messenger, viewId, params)
  }
}

/**
 * Plays one exercise as a real 3D scene: the rigged athlete, the equipment, soft contact shadows and
 * a camera that can be turned freely. The movement itself comes from [ExerciseMotionClip]; Dart
 * chooses the exercise, the athlete and the colours and shows the controls.
 */
class ExerciseMotionPlatformView(
  private val context: Context,
  messenger: BinaryMessenger,
  viewId: Int,
  initialParams: Map<String, Any?>,
) : PlatformView, MethodChannel.MethodCallHandler {

  private companion object {
    const val ASSETS = "assets/exercise3d"
    const val MIN_ZOOM = 0.70f
    const val MAX_ZOOM = 3.40f
    const val FRAME_MARGIN = 1.06

    /** Frames drawn after the last change, so nothing keeps the graphics chip busy in a paused view. */
    const val SETTLE_FRAMES = 4

    const val PROGRESS_INTERVAL_S = 0.05

    /** Equipment that is drawn without a shadow of its own has no size entry in the catalogue. */
    val NO_BOXES = emptyMap<String, FloatArray>()

    /** The recorded movements are shared by all views and dropped when memory gets short. */
    var motionData = SoftReference<ByteBuffer>(null)

    /** Where a body darkens the ground: two joints, thickness of the part, radius, strength. */
    val BODY_SHADOWS = arrayOf(
      BodyShadow("foot.L", "toe.L", 0.05f, 0.15f, 0.75f),
      BodyShadow("foot.R", "toe.R", 0.05f, 0.15f, 0.75f),
      BodyShadow("lowerleg01.L", "foot.L", 0.06f, 0.15f, 0.35f),
      BodyShadow("lowerleg01.R", "foot.R", 0.06f, 0.15f, 0.35f),
      BodyShadow("upperleg01.L", "lowerleg01.L", 0.08f, 0.18f, 0.35f),
      BodyShadow("upperleg01.R", "lowerleg01.R", 0.08f, 0.18f, 0.35f),
      BodyShadow("root", "spine04", 0.11f, 0.24f, 0.50f),
      BodyShadow("spine03", "spine01", 0.11f, 0.25f, 0.50f),
      BodyShadow("head", "head", 0.10f, 0.16f, 0.40f),
      BodyShadow("lowerarm01.L", "wrist.L", 0.04f, 0.12f, 0.30f),
      BodyShadow("lowerarm01.R", "wrist.R", 0.04f, 0.12f, 0.30f),
      BodyShadow("wrist.L", "finger3-1.L", 0.03f, 0.10f, 0.40f),
      BodyShadow("wrist.R", "finger3-1.R", 0.03f, 0.10f, 0.40f),
    )
  }

  private class BodyShadow(
    val from: String,
    val to: String,
    val thickness: Float,
    val radius: Float,
    val strength: Float,
  )

  /** What Dart asked for. */
  private class Exercise(
    val key: String,
    val bodyModel: String,
    val offset: Int,
    val timeline: ExerciseMotionTimeline,
    val box: FloatArray,
    val yaw: Float,
    val pitch: Float,
    val ground: Float,
    /** For swimming: the athlete takes the shoes off. */
    val barefoot: Boolean,
    val joints: List<String>,
    val pieces: List<String>,
    val pieceBoxes: Map<String, FloatArray>,
  )

  private class Athlete(
    val bodyModel: String,
    val asset: FilamentAsset,
    val joints: IntArray,
    val rest: Array<FloatArray>,
    /** For every entry of BODY_SHADOWS the two joints it lies between. */
    val shadowJoints: List<Pair<Int, Int>>,
  )

  private class Piece(val asset: FilamentAsset, val material: MaterialInstance?) {
    val place = FloatArray(16)
    var shown = false
  }

  private val mainHandler = Handler(Looper.getMainLooper())
  private val channel = MethodChannel(messenger, "com.ironlog.app/exercise_motion_$viewId")

  private val containerView: FrameLayout
  private val textureView: TextureView
  private val uiHelper: UiHelper
  private val engine: Engine
  private val renderer: Renderer
  private val scene: Scene
  private val filamentView: FilamentView
  private val cameraEntity: Int
  private val camera: Camera
  private val materialProvider: UbershaderProvider
  private val assetLoader: AssetLoader
  private val athleteLoader: ResourceLoader
  private val pieceLoader: ResourceLoader
  private var keyLight = 0
  private var ambientLight: IndirectLight? = null
  private var skybox: Skybox? = null
  private var colorGrading: ColorGrading? = null
  private var swapChain: SwapChain? = null

  private var athlete: Athlete? = null
  private var uploading: Athlete? = null
  private val pieceFiles = HashMap<String, ByteBuffer>()
  private val pieces = HashMap<String, Piece>()
  private val shadows = ArrayList<Piece>()
  private val readyRenderables = IntArray(128)

  private var wanted: Exercise? = null
  private var exercise: Exercise? = null
  private var clip: ExerciseMotionClip? = null
  private var clipPieces: List<Piece> = emptyList()
  private var clipPieceNames: List<String> = emptyList()

  private var backgroundColor = Color.parseColor("#0D1219")
  private var materialColors: Map<String, DoubleArray> = emptyMap()
  private var floorColor = doubleArrayOf(0.35, 0.42, 0.60, 0.30)
  private var shadowStrength = 1f

  private var loadGeneration = 0
  private var loaded = false
  private var lastErrorMessage: String? = null
  private var disposed = false

  // Clock
  private var position = 0.0
  private var speed = 1.0
  private var playing = true
  private var active = true
  private var sinceProgress = 0.0
  private var poseDirty = true

  // Camera
  private val framing = OrbitFraming()
  private val shownBox = FloatArray(6)
  private var viewAspect = 1.0
  private var yawDeg = 0f
  private var targetYawDeg = 0f
  private var pitchDeg = 0f
  private var targetPitchDeg = 0f
  private var zoomFactor = 1f
  private var targetZoomFactor = 1f
  private var panX = 0f
  private var panY = 0f
  private var targetPanX = 0f
  private var targetPanY = 0f

  private var framesToDraw = SETTLE_FRAMES
  private var lastFrameNanos = 0L

  // Touch
  private val touchSlop: Float
  private var downX = 0f
  private var downY = 0f
  private var lastX = 0f
  private var lastY = 0f
  private var isDragging = false
  private var multiTouch = false
  private val scaleDetector: ScaleGestureDetector

  private val matrix = FloatArray(16)
  private val matrixB = FloatArray(16)
  private val triple = FloatArray(3)
  private val shadeColor = doubleArrayOf(1.0, 1.0, 1.0, 0.0)

  private val frameCallback = object : Choreographer.FrameCallback {
    override fun doFrame(frameTimeNanos: Long) {
      if (disposed) return
      Choreographer.getInstance().postFrameCallback(this)
      val dt = if (lastFrameNanos == 0L) {
        0.016
      } else {
        ((frameTimeNanos - lastFrameNanos) / 1e9).coerceIn(0.001, 0.1)
      }
      lastFrameNanos = frameTimeNanos
      stepUpload()
      if (!active || !containerView.isShown) return
      stepClock(dt)
      stepCamera(dt.toFloat())
      if (poseDirty) applyPose()
      if (framesToDraw > 0 && draw(frameTimeNanos)) framesToDraw--
    }
  }

  init {
    FilamentStudio.ensureInit()

    touchSlop = ViewConfiguration.get(context).scaledTouchSlop.toFloat()
    textureView = createTouchView()
    containerView = FrameLayout(context).apply {
      setBackgroundColor(backgroundColor)
      addView(
        textureView,
        FrameLayout.LayoutParams(
          FrameLayout.LayoutParams.MATCH_PARENT,
          FrameLayout.LayoutParams.MATCH_PARENT,
        ),
      )
      addOnLayoutChangeListener { _, left, top, right, bottom, oldLeft, oldTop, oldRight, oldBottom ->
        if (disposed) return@addOnLayoutChangeListener
        val w = (right - left).coerceAtLeast(1)
        val h = (bottom - top).coerceAtLeast(1)
        if (w != oldRight - oldLeft || h != oldBottom - oldTop) uiHelper.setDesiredSize(w, h)
      }
    }

    scaleDetector = ScaleGestureDetector(
      context,
      object : ScaleGestureDetector.SimpleOnScaleGestureListener() {
        private var focusX = 0f
        private var focusY = 0f

        override fun onScaleBegin(detector: ScaleGestureDetector): Boolean {
          focusX = detector.focusX
          focusY = detector.focusY
          return true
        }

        override fun onScale(detector: ScaleGestureDetector): Boolean {
          multiTouch = true
          targetZoomFactor = (targetZoomFactor * detector.scaleFactor).coerceIn(MIN_ZOOM, MAX_ZOOM)
          zoomFactor = targetZoomFactor
          moveView(detector.focusX - focusX, detector.focusY - focusY)
          focusX = detector.focusX
          focusY = detector.focusY
          touch()
          return true
        }
      },
    )

    engine = Engine.create()
    renderer = engine.createRenderer()
    scene = engine.createScene()
    filamentView = engine.createView()
    cameraEntity = engine.entityManager.create()
    camera = engine.createCamera(cameraEntity)
    // Light values are used as they are, so colours sent from Dart arrive unchanged on screen.
    camera.setExposure(1.0f)

    materialProvider = UbershaderProvider(engine)
    assetLoader = AssetLoader(engine, materialProvider, engine.entityManager)
    athleteLoader = ResourceLoader(engine)
    pieceLoader = ResourceLoader(engine)

    filamentView.scene = scene
    filamentView.camera = camera
    colorGrading = FilamentStudio.configureView(engine, filamentView)
    ambientLight = FilamentStudio.createAmbientLight(engine)
    scene.indirectLight = ambientLight
    keyLight = FilamentStudio.createKeyLight(engine)
    scene.addEntity(keyLight)

    uiHelper = UiHelper(UiHelper.ContextErrorPolicy.DONT_CHECK)
    uiHelper.isOpaque = true
    uiHelper.renderCallback = object : UiHelper.RendererCallback {
      override fun onNativeWindowChanged(surface: Surface) {
        if (disposed) return
        try {
          swapChain?.let { engine.destroySwapChain(it) }
          swapChain = engine.createSwapChain(surface)
          touch()
        } catch (t: Throwable) {
          reportError(t.message ?: "Failed to attach 3D graphics surface")
        }
      }

      override fun onDetachedFromSurface() {
        if (disposed) return
        try {
          swapChain?.let {
            engine.destroySwapChain(it)
            engine.flushAndWait()
          }
        } catch (_: Throwable) {
          // The surface is gone either way.
        }
        swapChain = null
      }

      override fun onResized(width: Int, height: Int) {
        if (disposed) return
        val w = width.coerceAtLeast(1)
        val h = height.coerceAtLeast(1)
        filamentView.viewport = Viewport(0, 0, w, h)
        viewAspect = w.toDouble() / h.toDouble()
        camera.setProjection(FilamentStudio.FOV_Y_DEG, viewAspect, 0.05, 80.0, Camera.Fov.VERTICAL)
        touch()
      }
    }
    uiHelper.attachTo(textureView)

    channel.setMethodCallHandler(this)
    updateClearColor()
    updateState(initialParams)
    Choreographer.getInstance().postFrameCallback(frameCallback)
  }

  /** Something visible changed: draw again. */
  private fun touch() {
    framesToDraw = SETTLE_FRAMES
  }

  // ---- State from Dart

  private fun updateState(params: Map<String, Any?>) {
    (params["backgroundColor"] as? Number)?.toInt()?.let {
      if (it != backgroundColor || skybox == null) {
        backgroundColor = it
        containerView.setBackgroundColor(it)
        updateClearColor()
      }
    }
    FilamentStudio.parseMaterialColors(params["materials"])?.let { materialColors = it }
    (params["floorColor"] as? DoubleArray)?.let { if (it.size == 4) floorColor = it }
    (params["shadowStrength"] as? Number)?.let { shadowStrength = it.toFloat() }
    (params["speed"] as? Number)?.let { speed = it.toDouble().coerceIn(0.05, 4.0) }
    (params["playing"] as? Boolean)?.let { playing = it }
    (params["active"] as? Boolean)?.let { active = it }
    (params["position"] as? Number)?.let { position = it.toDouble().coerceIn(0.0, 1.0) }

    val next = parseExercise(params)
    val now = wanted
    if (next != null && (now == null || now.key != next.key || now.bodyModel != next.bodyModel || lastErrorMessage != null)) {
      if (now != null && now.key != next.key) position = 0.0
      wanted = next
      load(next)
    } else {
      athlete?.let { paint(it.asset) }
      poseDirty = true
    }
    touch()
  }

  private fun parseExercise(params: Map<String, Any?>): Exercise? {
    val key = params["exercise"] as? String ?: return null
    val offset = (params["offset"] as? Number)?.toInt() ?: return null
    val box = (params["box"] as? DoubleArray)?.takeIf { it.size == 6 } ?: return null
    val boxes = params["pieceBoxes"] as? Map<*, *>
    return Exercise(
      key = key,
      bodyModel = if ((params["bodyModel"] as? String)?.lowercase() == "female") "female" else "male",
      offset = offset,
      timeline = ExerciseMotionTimeline(
        params["timing"] as? DoubleArray,
        (params["loopSeconds"] as? Number)?.toDouble() ?: 0.0,
      ),
      box = FloatArray(6) { box[it].toFloat() },
      yaw = (params["yaw"] as? Number)?.toFloat() ?: 30f,
      pitch = (params["pitch"] as? Number)?.toFloat() ?: 6f,
      ground = (params["ground"] as? Number)?.toFloat() ?: 0f,
      barefoot = params["barefoot"] == true,
      joints = (params["joints"] as? List<*>)?.filterIsInstance<String>() ?: return null,
      pieces = (params["pieces"] as? List<*>)?.filterIsInstance<String>() ?: return null,
      pieceBoxes = boxes?.entries?.mapNotNull { (name, value) ->
        if (name is String && value is DoubleArray && value.size == 6) {
          name to FloatArray(6) { value[it].toFloat() }
        } else {
          null
        }
      }?.toMap() ?: NO_BOXES,
    )
  }

  private fun updateClearColor() {
    val r = FilamentStudio.srgbToLinear(Color.red(backgroundColor) / 255f)
    val g = FilamentStudio.srgbToLinear(Color.green(backgroundColor) / 255f)
    val b = FilamentStudio.srgbToLinear(Color.blue(backgroundColor) / 255f)
    renderer.clearOptions = Renderer.ClearOptions().apply {
      setClearColor(r.toDouble(), g.toDouble(), b.toDouble(), 1.0)
      clear = true
      discard = true
    }
    skybox?.let { old ->
      scene.skybox = null
      engine.destroySkybox(old)
    }
    skybox = Skybox.Builder().color(r, g, b, 1.0f).build(engine)
    scene.skybox = skybox
  }

  private fun paint(asset: FilamentAsset) {
    val instance = asset.instance ?: return
    // Shoes, eyes and hair keep the colours of their pictures.
    FilamentStudio.paint(instance) { name ->
      materialColors[name] ?: if (name.startsWith("prop_")) null else materialColors["body_mat_base"]
    }
  }

  private fun reportError(message: String) {
    lastErrorMessage = message
    loaded = false
    if (!disposed) channel.invokeMethod("onModelError", mapOf("message" to message))
  }

  // ---- Loading

  private fun load(next: Exercise) {
    val generation = ++loadGeneration
    loaded = false
    lastErrorMessage = null
    val needsAthlete = athlete?.bodyModel != next.bodyModel
    val knownFiles = pieceFiles.keys.toSet()
    FilamentStudio.ioExecutor.execute {
      try {
        val motions = motionData.get() ?: FilamentStudio.readAsset(context, "$ASSETS/motions.bin").also {
          motionData = SoftReference(it)
        }
        val newClip = ExerciseMotionClip(motions, next.offset, next.joints.size, next.timeline.isLoop)
        val names = newClip.props.map { next.pieces[it.piece] }.toSet() + setOf("soft_floor", "soft_shadow")
        val files = names.filterNot { it in knownFiles }.associateWith {
          FilamentStudio.readAsset(context, "$ASSETS/gym/$it.glb")
        }
        val athleteFile = if (needsAthlete) {
          FilamentStudio.readAsset(context, "$ASSETS/athlete_${next.bodyModel}.glb")
        } else {
          null
        }
        mainHandler.post {
          if (disposed || generation != loadGeneration) return@post
          try {
            pieceFiles.putAll(files)
            install(next, newClip, athleteFile)
          } catch (t: Throwable) {
            reportError(t.message ?: "Failed to prepare the 3D demonstration")
          }
        }
      } catch (t: Throwable) {
        mainHandler.post {
          if (!disposed && generation == loadGeneration) {
            reportError(t.message ?: "Failed to load the 3D demonstration")
          }
        }
      }
    }
  }

  private fun install(next: Exercise, newClip: ExerciseMotionClip, athleteFile: ByteBuffer?) {
    // The equipment of the previous exercise leaves the picture
    for (piece in pieces.values) hide(piece)

    val firstExercise = exercise == null
    exercise = next
    clip = newClip
    clipPieceNames = newClip.props.map { next.pieces[it.piece] }
    clipPieces = newClip.props.mapIndexed { i, p -> piece("${clipPieceNames[i]}#${p.copy}", clipPieceNames[i]) }
    clipPieces.forEach(::show)
    if (firstExercise) {
      yawDeg = next.yaw
      pitchDeg = next.pitch
    }
    resetCamera(next.yaw, next.pitch)
    next.box.copyInto(shownBox)
    poseDirty = true

    if (athleteFile == null) {
      athlete?.let { if (uploading == null) dress(it) }
      finishLoading()
      return
    }

    athleteLoader.asyncCancelLoad()
    athleteLoader.evictResourceData()
    uploading = null
    athlete?.let { old ->
      scene.removeEntities(old.asset.entities)
      assetLoader.destroyAsset(old.asset)
      athlete = null
    }
    val asset = assetLoader.createAsset(athleteFile)
    if (asset == null) {
      reportError("The ${next.bodyModel} athlete could not be read")
      return
    }
    val tm = engine.transformManager
    val joints = IntArray(next.joints.size) { asset.getFirstEntityByName(next.joints[it]) }
    val rest = Array(joints.size) { i ->
      FloatArray(16).also { m ->
        if (joints[i] != 0 && tm.hasComponent(joints[i])) tm.getTransform(tm.getInstance(joints[i]), m) else joints[i] = 0
      }
    }
    val entityOf = { name: String -> joints.getOrElse(next.joints.indexOf(name)) { 0 } }
    val body = Athlete(next.bodyModel, asset, joints, rest, BODY_SHADOWS.map { entityOf(it.from) to entityOf(it.to) })
    athlete = body
    paint(asset)
    // Muscles move far away from the standing rest pose, whose size is all the engine knows.
    val rm = engine.renderableManager
    for (entity in asset.renderableEntities) {
      if (rm.hasComponent(entity)) rm.setCulling(rm.getInstance(entity), false)
    }
    if (athleteLoader.asyncBeginLoad(asset)) {
      asset.releaseSourceData()
      uploading = body
    } else {
      athleteLoader.loadResources(asset)
      asset.releaseSourceData()
      scene.addEntities(asset.entities)
      dress(body)
      finishLoading()
    }
  }

  private fun stepUpload() {
    val body = uploading ?: return
    try {
      athleteLoader.asyncUpdateLoad()
      while (true) {
        val count = body.asset.popRenderables(readyRenderables)
        if (count <= 0) break
        scene.addEntities(readyRenderables.copyOf(count))
        dress(body)
        touch()
      }
      if (athleteLoader.asyncGetLoadProgress() >= 1.0f) {
        uploading = null
        scene.addEntities(body.asset.entities)
        dress(body)
        finishLoading()
      }
    } catch (t: Throwable) {
      uploading = null
      reportError(t.message ?: "Failed while preparing the athlete")
    }
  }

  /** The file contains shoes and bare feet; only one of them is in the picture. */
  private fun dress(body: Athlete) {
    val barefoot = exercise?.barefoot == true
    val shoes = body.asset.getFirstEntityByName("shoes")
    val feet = body.asset.getFirstEntityByName("feet")
    if (shoes == 0 || feet == 0) return
    scene.remove(if (barefoot) shoes else feet)
    scene.addEntity(if (barefoot) feet else shoes)
  }

  private fun finishLoading() {
    if (disposed) return
    loaded = true
    lastErrorMessage = null
    poseDirty = true
    touch()
    channel.invokeMethod(
      "onModelLoaded",
      mapOf("exercise" to exercise?.key, "bodyModel" to exercise?.bodyModel),
    )
  }

  private fun piece(key: String, file: String): Piece {
    return pieces.getOrPut(key) {
      val bytes = pieceFiles[file] ?: error("Equipment $file is missing")
      val asset = assetLoader.createAsset(bytes.duplicate().apply { rewind() })
        ?: error("Equipment $file could not be read")
      pieceLoader.loadResources(asset)
      pieceLoader.evictResourceData()
      asset.releaseSourceData()
      Piece(asset, asset.instance?.materialInstances?.firstOrNull())
    }
  }

  private fun show(piece: Piece) {
    if (piece.shown) return
    piece.shown = true
    scene.addEntities(piece.asset.entities)
  }

  private fun hide(piece: Piece) {
    if (!piece.shown) return
    piece.shown = false
    scene.removeEntities(piece.asset.entities)
  }

  // ---- Movement

  private fun stepClock(dt: Double) {
    val timeline = exercise?.timeline ?: return
    if (!playing || !loaded) return
    position += dt * speed / timeline.seconds
    if (position >= 1.0) position -= floor(position)
    poseDirty = true
    touch()
    sinceProgress += dt
    if (sinceProgress >= PROGRESS_INTERVAL_S) reportProgress()
  }

  private fun reportProgress() {
    sinceProgress = 0.0
    channel.invokeMethod("onProgress", position)
  }

  private fun applyPose() {
    val exercise = exercise ?: return
    val clip = clip ?: return
    val body = athlete ?: return
    poseDirty = false
    clip.seek(exercise.timeline.phaseAt(position))

    val tm = engine.transformManager
    clip.hips(triple)
    for (j in body.joints.indices) {
      val entity = body.joints[j]
      if (entity == 0) continue
      val rest = body.rest[j]
      val x = if (j == 0) triple[0] else rest[12]
      val y = if (j == 0) triple[1] else rest[13]
      val z = if (j == 0) triple[2] else rest[14]
      if (!clip.joint(j, x, y, z, matrix)) {
        rest.copyInto(matrix)
        matrix[12] = x
        matrix[13] = y
        matrix[14] = z
      }
      tm.setTransform(tm.getInstance(entity), matrix)
    }
    for (i in clipPieces.indices) {
      val piece = clipPieces[i]
      clip.prop(i, piece.place)
      tm.setTransform(tm.getInstance(piece.asset.root), piece.place)
    }
    body.asset.instance?.animator?.updateBoneMatrices()
    layGround(exercise, body)
  }

  // ---- Floor and contact shadows

  private fun layGround(exercise: Exercise, body: Athlete) {
    val disc = piece("soft_floor", "soft_floor")
    show(disc)
    val reach = max(exercise.box[3], exercise.box[5]) * 1.25f + 0.55f
    placeDisc(disc, exercise.box[0], -0.004f, exercise.box[2], reach, reach, floorColor)
    setDrawOrder(disc, 2)

    val tm = engine.transformManager
    var used = 0
    for ((n, part) in BODY_SHADOWS.withIndex()) {
      val (from, to) = body.shadowJoints[n]
      if (from == 0 || to == 0) continue
      tm.getWorldTransform(tm.getInstance(from), matrix)
      tm.getWorldTransform(tm.getInstance(to), matrixB)
      val height = max(0f, (matrix[13] + matrixB[13]) / 2 - part.thickness - exercise.ground)
      val radius = part.radius + height * 0.22f
      shade(
        used++,
        (matrix[12] + matrixB[12]) / 2,
        (matrix[14] + matrixB[14]) / 2,
        radius,
        radius,
        part.strength * exp(-height / 0.32f),
        exercise.ground,
      )
    }
    for (i in clipPieces.indices) {
      val box = exercise.pieceBoxes[clipPieceNames[i]] ?: continue
      val m = clipPieces[i].place
      var minX = Float.MAX_VALUE
      var maxX = -Float.MAX_VALUE
      var minY = Float.MAX_VALUE
      var minZ = Float.MAX_VALUE
      var maxZ = -Float.MAX_VALUE
      for (c in 0..7) {
        val x = box[if (c and 1 == 0) 0 else 3]
        val y = box[if (c and 2 == 0) 1 else 4]
        val z = box[if (c and 4 == 0) 2 else 5]
        val wx = m[0] * x + m[4] * y + m[8] * z + m[12]
        val wy = m[1] * x + m[5] * y + m[9] * z + m[13]
        val wz = m[2] * x + m[6] * y + m[10] * z + m[14]
        minX = min(minX, wx)
        maxX = max(maxX, wx)
        minY = min(minY, wy)
        minZ = min(minZ, wz)
        maxZ = max(maxZ, wz)
      }
      val height = max(0f, minY - exercise.ground)
      val strength = 0.55f * exp(-height / 0.30f)
      if (strength < 0.02f) continue
      val spread = 0.10f + height * 0.2f
      shade(
        used++,
        (minX + maxX) / 2,
        (minZ + maxZ) / 2,
        (maxX - minX) / 2 + spread,
        (maxZ - minZ) / 2 + spread,
        strength,
        exercise.ground,
      )
    }
    for (i in used until shadows.size) hide(shadows[i])
  }

  private fun shade(index: Int, x: Float, z: Float, rx: Float, rz: Float, strength: Float, ground: Float) {
    while (shadows.size <= index) {
      shadows.add(piece("soft_shadow#${shadows.size}", "soft_shadow").also { setDrawOrder(it, 3) })
    }
    val disc = shadows[index]
    show(disc)
    shadeColor[3] = (strength * shadowStrength).coerceIn(0f, 1f).toDouble()
    placeDisc(disc, x, ground + 0.0005f * (index + 1), z, rx, rz, shadeColor)
  }

  private fun placeDisc(disc: Piece, x: Float, y: Float, z: Float, rx: Float, rz: Float, color: DoubleArray) {
    val m = disc.place
    m.fill(0f)
    m[0] = rx
    m[5] = 1f
    m[10] = rz
    m[12] = x
    m[13] = y
    m[14] = z
    m[15] = 1f
    val tm = engine.transformManager
    tm.setTransform(tm.getInstance(disc.asset.root), m)
    disc.material?.setParameter(
      "baseColorFactor",
      Colors.RgbaType.LINEAR,
      color[0].toFloat(),
      color[1].toFloat(),
      color[2].toFloat(),
      color[3].toFloat(),
    )
  }

  /** The floor lies below the shadows, and both below everything else that is see-through. */
  private fun setDrawOrder(disc: Piece, order: Int) {
    val rm = engine.renderableManager
    for (entity in disc.asset.renderableEntities) {
      if (rm.hasComponent(entity)) rm.setPriority(rm.getInstance(entity), order)
    }
  }

  // ---- Camera

  private fun resetCamera(yaw: Float, pitch: Float) {
    targetYawDeg = yaw
    targetPitchDeg = pitch
    targetZoomFactor = 1f
    targetPanX = 0f
    targetPanY = 0f
    touch()
  }

  private fun stepCamera(dt: Float) {
    val alpha = 1f - exp(-9f * dt)
    val turn = ((targetYawDeg - yawDeg + 540f) % 360f + 360f) % 360f - 180f
    val moving = abs(turn) > 0.02f || abs(targetPitchDeg - pitchDeg) > 0.02f ||
      abs(targetZoomFactor - zoomFactor) > 0.0005f ||
      abs(targetPanX - panX) > 0.0005f || abs(targetPanY - panY) > 0.0005f
    if (moving) {
      yawDeg += turn * alpha
      pitchDeg += (targetPitchDeg - pitchDeg) * alpha
      zoomFactor += (targetZoomFactor - zoomFactor) * alpha
      panX += (targetPanX - panX) * alpha
      panY += (targetPanY - panY) * alpha
      touch()
    }
    if (framesToDraw > 0 && exercise != null) aimCamera()
  }

  private fun aimCamera() {
    framing.fit(
      shownBox,
      yawDeg.toDouble(),
      pitchDeg.toDouble(),
      FilamentStudio.FOV_Y_DEG,
      viewAspect,
      FRAME_MARGIN,
    )
    val axes = framing.axes
    val distance = framing.distance / zoomFactor
    val at = DoubleArray(3) { framing.target[it] + panX * axes[it] + panY * axes[3 + it] }
    val eye = DoubleArray(3) { at[it] + distance * axes[6 + it] }
    camera.lookAt(eye[0], eye[1], eye[2], at[0], at[1], at[2], 0.0, 1.0, 0.0)
    FilamentStudio.turnLight(engine, ambientLight, keyLight, yawDeg * PI / 180, pitchDeg * PI / 180)

    // A wall would hide the athlete when looked at from behind.
    for (i in clipPieces.indices) {
      if (!clipPieceNames[i].startsWith("wall")) continue
      val m = clipPieces[i].place
      val inFront = (eye[0] - m[12]) * m[8] + (eye[1] - m[13]) * m[9] + (eye[2] - m[14]) * m[10]
      if (inFront > 0) show(clipPieces[i]) else hide(clipPieces[i])
    }
  }

  /** Shifts the picture with two fingers; only useful when zoomed in. */
  private fun moveView(dx: Float, dy: Float) {
    val h = textureView.height
    if (h <= 0) return
    val worldPerPixel = 2 * framing.distance / zoomFactor * tan(FilamentStudio.FOV_Y_DEG * PI / 360) / h
    val limit = max(0.25f, max(shownBox[3], max(shownBox[4], shownBox[5])))
    targetPanX = (targetPanX - dx * worldPerPixel.toFloat()).coerceIn(-limit, limit)
    targetPanY = (targetPanY + dy * worldPerPixel.toFloat()).coerceIn(-limit, limit)
    panX = targetPanX
    panY = targetPanY
  }

  @SuppressLint("ClickableViewAccessibility")
  private fun createTouchView(): TextureView {
    return TextureView(context).apply {
      isOpaque = true
      setOnTouchListener { v, event ->
        if (disposed) return@setOnTouchListener false
        scaleDetector.onTouchEvent(event)
        when (event.actionMasked) {
          MotionEvent.ACTION_DOWN -> {
            v.parent?.requestDisallowInterceptTouchEvent(true)
            downX = event.x
            downY = event.y
            lastX = event.x
            lastY = event.y
            isDragging = false
            multiTouch = false
          }

          MotionEvent.ACTION_POINTER_DOWN -> multiTouch = true

          MotionEvent.ACTION_MOVE -> {
            if (!multiTouch && event.pointerCount == 1) {
              if (!isDragging) {
                val dx = event.x - downX
                val dy = event.y - downY
                isDragging = sqrt(dx * dx + dy * dy) > touchSlop
              }
              if (isDragging) {
                targetYawDeg -= (event.x - lastX) * 0.42f
                targetPitchDeg = (targetPitchDeg + (event.y - lastY) * 0.30f).coerceIn(-12f, 72f)
                yawDeg = targetYawDeg
                pitchDeg = targetPitchDeg
                touch()
              }
            }
            lastX = event.x
            lastY = event.y
          }

          MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
            v.parent?.requestDisallowInterceptTouchEvent(false)
            if (isDragging || multiTouch) channel.invokeMethod("onCameraMoved", null)
            isDragging = false
            multiTouch = false
          }
        }
        true
      }
    }
  }

  private fun draw(frameTimeNanos: Long): Boolean {
    val target = swapChain ?: return false
    if (!uiHelper.isReadyToRender) return false
    if (!renderer.beginFrame(target, frameTimeNanos)) return false
    renderer.render(filamentView)
    renderer.endFrame()
    return true
  }

  // ---- Calls from Dart

  override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
    if (disposed) {
      result.success(null)
      return
    }
    when (call.method) {
      "setState" -> {
        @Suppress("UNCHECKED_CAST")
        updateState(call.arguments as? Map<String, Any?> ?: emptyMap())
        result.success(mapOf("loaded" to loaded, "error" to lastErrorMessage))
      }

      "setPlaying" -> {
        playing = call.arguments == true
        reportProgress()
        result.success(null)
      }

      "setSpeed" -> {
        speed = ((call.arguments as? Number)?.toDouble() ?: 1.0).coerceIn(0.05, 4.0)
        result.success(null)
      }

      "setActive" -> {
        active = call.arguments == true
        touch()
        result.success(null)
      }

      "seek" -> {
        position = ((call.arguments as? Number)?.toDouble() ?: 0.0).coerceIn(0.0, 1.0)
        poseDirty = true
        touch()
        result.success(null)
      }

      "setCamera" -> {
        val yaw = call.argument<Number>("yaw")?.toFloat() ?: exercise?.yaw ?: 0f
        val pitch = call.argument<Number>("pitch")?.toFloat() ?: exercise?.pitch ?: 0f
        resetCamera(yaw, pitch)
        result.success(null)
      }

      "adjustZoom" -> {
        val delta = (call.arguments as? Number)?.toFloat() ?: 0f
        targetZoomFactor = (targetZoomFactor + delta).coerceIn(MIN_ZOOM, MAX_ZOOM)
        touch()
        result.success(null)
      }

      else -> result.notImplemented()
    }
  }

  override fun getView(): View = containerView

  override fun dispose() {
    if (disposed) return
    disposed = true
    loadGeneration++

    Choreographer.getInstance().removeFrameCallback(frameCallback)
    channel.setMethodCallHandler(null)

    try {
      athleteLoader.asyncCancelLoad()
    } catch (_: Throwable) {}
    try {
      uiHelper.detach()
    } catch (_: Throwable) {}
    try {
      engine.flushAndWait()
    } catch (_: Throwable) {}

    try {
      uploading = null
      athlete?.let {
        scene.removeEntities(it.asset.entities)
        assetLoader.destroyAsset(it.asset)
      }
      athlete = null
      clipPieces = emptyList()
      for (piece in pieces.values) {
        hide(piece)
        assetLoader.destroyAsset(piece.asset)
      }
      pieces.clear()
      shadows.clear()
      pieceFiles.clear()

      scene.remove(keyLight)
      engine.destroyEntity(keyLight)
      engine.entityManager.destroy(keyLight)

      skybox?.let {
        scene.skybox = null
        engine.destroySkybox(it)
      }
      ambientLight?.let {
        scene.indirectLight = null
        engine.destroyIndirectLight(it)
      }
      colorGrading?.let {
        filamentView.colorGrading = null
        engine.destroyColorGrading(it)
      }

      athleteLoader.evictResourceData()
      athleteLoader.destroy()
      pieceLoader.evictResourceData()
      pieceLoader.destroy()
      assetLoader.destroy()
      materialProvider.destroyMaterials()
      materialProvider.destroy()

      swapChain?.let { engine.destroySwapChain(it) }
      swapChain = null

      engine.destroyRenderer(renderer)
      engine.destroyView(filamentView)
      engine.destroyScene(scene)
      engine.destroyCameraComponent(cameraEntity)
      engine.entityManager.destroy(cameraEntity)
      engine.flushAndWait()
      engine.destroy()
    } catch (_: Throwable) {}
  }
}
