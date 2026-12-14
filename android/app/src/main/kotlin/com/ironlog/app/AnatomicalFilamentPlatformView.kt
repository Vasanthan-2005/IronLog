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
import com.google.android.filament.Box
import com.google.android.filament.Camera
import com.google.android.filament.Colors
import com.google.android.filament.Engine
import com.google.android.filament.Filament
import com.google.android.filament.IndirectLight
import com.google.android.filament.LightManager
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
import com.google.android.filament.gltfio.Gltfio
import com.google.android.filament.gltfio.ResourceLoader
import com.google.android.filament.gltfio.UbershaderProvider
import io.flutter.FlutterInjector
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.nio.ByteBuffer
import java.util.concurrent.Executors
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin
import kotlin.math.sqrt
import kotlin.math.tan

class AnatomicalFilamentFactory(
  private val messenger: BinaryMessenger,
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
  override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
    @Suppress("UNCHECKED_CAST")
    val params = args as? Map<String, Any?> ?: emptyMap()
    return AnatomicalFilamentPlatformView(context, messenger, viewId, params)
  }
}

class AnatomicalFilamentPlatformView(
  private val context: Context,
  messenger: BinaryMessenger,
  viewId: Int,
  initialParams: Map<String, Any?>,
) : PlatformView, MethodChannel.MethodCallHandler {

  companion object {
    @Volatile
    private var filamentInitialized = false

    private val ioExecutor = Executors.newSingleThreadExecutor()

    private fun ensureFilamentInit() {
      if (!filamentInitialized) {
        synchronized(this) {
          if (!filamentInitialized) {
            Filament.init()
            Gltfio.init()
            filamentInitialized = true
          }
        }
      }
    }

    private fun srgbToLinear(c: Float): Float {
      return if (c <= 0.04045f) {
        c / 12.92f
      } else {
        Math.pow(((c + 0.055f) / 1.055f).toDouble(), 2.4).toFloat()
      }
    }

    private fun srgbColorToLinearRgb(r: Int, g: Int, b: Int): FloatArray {
      return floatArrayOf(
        srgbToLinear(r / 255f),
        srgbToLinear(g / 255f),
        srgbToLinear(b / 255f),
      )
    }

    private fun argbToLinearRgb(argb: Int): FloatArray {
      return floatArrayOf(
        srgbToLinear(Color.red(argb) / 255f),
        srgbToLinear(Color.green(argb) / 255f),
        srgbToLinear(Color.blue(argb) / 255f),
      )
    }

    private fun lerp(a: Float, b: Float, t: Float): Float = a + (b - a) * t

    private fun lerpColor3(c0: FloatArray, c1: FloatArray, t: Float): FloatArray {
      return floatArrayOf(
        lerp(c0[0], c1[0], t),
        lerp(c0[1], c1[1], t),
        lerp(c0[2], c1[2], t),
      )
    }

    // Realistic warm anatomical muscle/ivory bone finish & deep athletic charcoal apparel
    private val INACTIVE_MUSCLE = srgbColorToLinearRgb(152, 134, 130)
    private val CONTEXT_MUSCLE = srgbColorToLinearRgb(136, 120, 117)
    private val CONTEXT_BONE = srgbColorToLinearRgb(186, 178, 168)
    private val CONTEXT_TENDON = srgbColorToLinearRgb(198, 188, 176)
    private val CONTEXT_CARTILAGE = srgbColorToLinearRgb(166, 160, 152)
    private val SHORTS_CHARCOAL = srgbColorToLinearRgb(30, 36, 48)
    private val HAIR_CHARCOAL = srgbColorToLinearRgb(48, 52, 62)

    // Progressive activation palette: Low -> Light Yellow/Orange, Moderate -> Orange, High -> Red
    private val HEAT_LOW = srgbColorToLinearRgb(252, 211, 77)
    private val HEAT_MID = srgbColorToLinearRgb(251, 146, 60)
    private val HEAT_HIGH = srgbColorToLinearRgb(239, 68, 68)

    // Subtle cool-neutral dim when a specific muscle is focused/selected
    private const val DIM_INACTIVE_MULTIPLIER = 0.72f
    private const val FOV_Y_DEG = 34.0
  }

  private val mainHandler = Handler(Looper.getMainLooper())
  private val channel = MethodChannel(messenger, "com.ironlog.app/anatomy_3d_$viewId")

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
  private val resourceLoader: ResourceLoader
  private val lightEntities = mutableListOf<Int>()
  private var keyLightEntity: Int = 0
  private var fillLightEntity: Int = 0
  private var rimLightEntity: Int = 0
  private var indirectLight: IndirectLight? = null
  private var skybox: Skybox? = null
  private var swapChain: SwapChain? = null
  private var asset: FilamentAsset? = null

  private val readyRenderables = IntArray(128)
  private val entityNodeNames = HashMap<Int, String>()
  private val entitySubKeys = HashMap<Int, String>()
  private val subKeyMaterials = HashMap<String, MutableList<MaterialInstance>>()

  private var currentBodyModel: String = "male"
  private var activations: Map<String, Float> = emptyMap()
  private var secondarySubKeys: Set<String> = emptySet()
  private var selectedSubKey: String? = null
  private var clearBgColor: Int = Color.parseColor("#0D1219")
  private var heatLowColorRgb: FloatArray = HEAT_LOW
  private var heatMidColorRgb: FloatArray = HEAT_MID
  private var heatHighColorRgb: FloatArray = HEAT_HIGH
  private var inactiveMuscleRgb: FloatArray = INACTIVE_MUSCLE
  private var contextMuscleRgb: FloatArray = CONTEXT_MUSCLE

  private var loadGeneration: Int = 0
  private var asyncLoadingAsset: FilamentAsset? = null
  private var asyncLoadingBodyModel: String = "male"
  private var modelLoaded: Boolean = false
  private var lastErrorMessage: String? = null
  private var disposed: Boolean = false

  // Camera spherical orbit state (degrees + zoom)
  private var modelCenter = floatArrayOf(0f, 0.92f, 0f)
  private var baseDistance = 3.25f

  private var yawDeg = 16f
  private var targetYawDeg = 16f
  private var pitchDeg = 6f
  private var targetPitchDeg = 6f
  private var zoomFactor = 1.0f
  private var targetZoomFactor = 1.0f
  private var focusPoint = floatArrayOf(0f, 0.92f, 0f)
  private var targetFocusPoint = floatArrayOf(0f, 0.92f, 0f)

  // Current rendered eye position kept in sync for exact raycast picking
  private var currentEyePos = doubleArrayOf(0.0, 0.92, 3.25)

  // Touch & gesture state
  private val touchSlop: Float
  private var downX = 0f
  private var downY = 0f
  private var lastX = 0f
  private var lastY = 0f
  private var downTimeMs = 0L
  private var isDragging = false
  private var multiTouchActive = false
  private val scaleDetector: ScaleGestureDetector

  private var lastFrameNanos = 0L
  private val frameCallback = object : Choreographer.FrameCallback {
    override fun doFrame(frameTimeNanos: Long) {
      if (disposed) return
      Choreographer.getInstance().postFrameCallback(this)
      stepAsyncResourceUpload()
      stepCameraAnimation(frameTimeNanos)
      renderFrame(frameTimeNanos)
    }
  }

  init {
    ensureFilamentInit()

    touchSlop = ViewConfiguration.get(context).scaledTouchSlop.toFloat()
    textureView = createTouchTextureView()
    containerView = FrameLayout(context).apply {
      setBackgroundColor(clearBgColor)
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
        val oldW = oldRight - oldLeft
        val oldH = oldBottom - oldTop
        if (w != oldW || h != oldH) {
          uiHelper.setDesiredSize(w, h)
        }
      }
    }

    scaleDetector = ScaleGestureDetector(
      context,
      object : ScaleGestureDetector.SimpleOnScaleGestureListener() {
        override fun onScale(detector: ScaleGestureDetector): Boolean {
          multiTouchActive = true
          targetZoomFactor = (targetZoomFactor * detector.scaleFactor).coerceIn(0.70f, 3.40f)
          zoomFactor = targetZoomFactor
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
    camera.setExposure(11.5f, 1.0f / 125.0f, 100.0f)

    materialProvider = UbershaderProvider(engine)
    assetLoader = AssetLoader(engine, materialProvider, engine.entityManager)
    resourceLoader = ResourceLoader(engine)

    filamentView.scene = scene
    filamentView.camera = camera
    filamentView.isShadowingEnabled = false
    filamentView.antiAliasing = FilamentView.AntiAliasing.FXAA
    // Disable heavy mobile SSAO so all Android GPUs compile shaders fast without black/blank frames.
    filamentView.ambientOcclusionOptions = filamentView.ambientOcclusionOptions.apply {
      enabled = false
    }

    setupStudioLighting()

    uiHelper = UiHelper(UiHelper.ContextErrorPolicy.DONT_CHECK)
    uiHelper.isOpaque = true
    uiHelper.renderCallback = object : UiHelper.RendererCallback {
      override fun onNativeWindowChanged(surface: Surface) {
        if (disposed) return
        try {
          swapChain?.let { engine.destroySwapChain(it) }
          swapChain = engine.createSwapChain(surface)
        } catch (t: Throwable) {
          reportModelError(t.message ?: "Failed to attach 3D graphics surface")
        }
      }

      override fun onDetachedFromSurface() {
        if (disposed) return
        try {
          swapChain?.let {
            engine.destroySwapChain(it)
            engine.flushAndWait()
          }
          swapChain = null
        } catch (_: Throwable) {
          swapChain = null
        }
      }

      override fun onResized(width: Int, height: Int) {
        if (disposed) return
        val w = width.coerceAtLeast(1)
        val h = height.coerceAtLeast(1)
        filamentView.viewport = Viewport(0, 0, w, h)
        val aspect = w.toDouble() / h.toDouble()
        camera.setProjection(FOV_Y_DEG, aspect, 0.05, 50.0, Camera.Fov.VERTICAL)
      }
    }
    uiHelper.attachTo(textureView)

    channel.setMethodCallHandler(this)

    applyInitialState(initialParams)
    updateCameraPoseNow()
    Choreographer.getInstance().postFrameCallback(frameCallback)
  }

  @SuppressLint("ClickableViewAccessibility")
  private fun createTouchTextureView(): TextureView {
    return TextureView(context).apply {
      isOpaque = true
      setOnTouchListener { v, event ->
        if (disposed) return@setOnTouchListener false
        try {
          scaleDetector.onTouchEvent(event)
          when (event.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
              v.parent?.requestDisallowInterceptTouchEvent(true)
              downX = event.x
              downY = event.y
              lastX = event.x
              lastY = event.y
              downTimeMs = System.currentTimeMillis()
              isDragging = false
              multiTouchActive = event.pointerCount > 1
            }

            MotionEvent.ACTION_POINTER_DOWN -> {
              multiTouchActive = true
            }

            MotionEvent.ACTION_MOVE -> {
              if (!scaleDetector.isInProgress && !multiTouchActive && event.pointerCount == 1) {
                val dx = event.x - lastX
                val dy = event.y - lastY
                if (!isDragging) {
                  val totalDist = sqrt(
                    (event.x - downX) * (event.x - downX) +
                      (event.y - downY) * (event.y - downY),
                  )
                  if (totalDist > touchSlop) {
                    isDragging = true
                  }
                }
                if (isDragging) {
                  targetYawDeg -= dx * 0.42f
                  targetPitchDeg = (targetPitchDeg + dy * 0.30f).coerceIn(-45f, 58f)
                  yawDeg = targetYawDeg
                  pitchDeg = targetPitchDeg
                }
              }
              lastX = event.x
              lastY = event.y
            }

            MotionEvent.ACTION_UP -> {
              v.parent?.requestDisallowInterceptTouchEvent(false)
              val elapsed = System.currentTimeMillis() - downTimeMs
              if (!isDragging && !multiTouchActive && elapsed < 320L) {
                performRayPick(event.x, event.y)
              }
              isDragging = false
              multiTouchActive = false
            }

            MotionEvent.ACTION_CANCEL -> {
              v.parent?.requestDisallowInterceptTouchEvent(false)
              isDragging = false
              multiTouchActive = false
            }
          }
          true
        } catch (_: Throwable) {
          false
        }
      }
    }
  }

  private fun setupStudioLighting() {
    // Pure neutral uniform spherical ambient irradiance so Front, Back, and Side share exact surface tone.
    indirectLight = IndirectLight.Builder()
      .irradiance(1, floatArrayOf(1.0f, 1.0f, 1.0f))
      .intensity(26000f)
      .build(engine)
    scene.indirectLight = indirectLight

    // Camera-synchronized sculpting key light (pure neutral white)
    keyLightEntity = engine.entityManager.create()
    LightManager.Builder(LightManager.Type.DIRECTIONAL)
      .color(1.0f, 1.0f, 1.0f)
      .intensity(62000f)
      .direction(-0.34f, -0.34f, -0.88f)
      .castShadows(false)
      .build(engine, keyLightEntity)
    scene.addEntity(keyLightEntity)
    lightEntities.add(keyLightEntity)

    // Balanced opposite-side fill light so lateral & posterior planes match front luminosity
    fillLightEntity = engine.entityManager.create()
    LightManager.Builder(LightManager.Type.DIRECTIONAL)
      .color(1.0f, 1.0f, 1.0f)
      .intensity(38000f)
      .direction(0.56f, -0.14f, -0.82f)
      .castShadows(false)
      .build(engine, fillLightEntity)
    scene.addEntity(fillLightEntity)
    lightEntities.add(fillLightEntity)

    // Soft rim edge light to separate anatomical silhouette cleanly against background
    rimLightEntity = engine.entityManager.create()
    LightManager.Builder(LightManager.Type.DIRECTIONAL)
      .color(1.0f, 1.0f, 1.0f)
      .intensity(14000f)
      .direction(0.0f, -0.42f, 0.91f)
      .castShadows(false)
      .build(engine, rimLightEntity)
    scene.addEntity(rimLightEntity)
    lightEntities.add(rimLightEntity)

    updateStudioLightDirections(yawDeg * PI / 180.0)
  }

  private fun updateStudioLightDirections(yawRad: Double) {
    val lm = engine.lightManager
    if (keyLightEntity != 0) {
      val li = lm.getInstance(keyLightEntity)
      if (li != 0) {
        val kAz = yawRad + 0.384 // +22 deg viewer-right
        val hScale = 0.940f
        lm.setDirection(
          li,
          (-hScale * sin(kAz)).toFloat(),
          -0.34f,
          (-hScale * cos(kAz)).toFloat(),
        )
      }
    }
    if (fillLightEntity != 0) {
      val li = lm.getInstance(fillLightEntity)
      if (li != 0) {
        val fAz = yawRad - 0.610 // -35 deg viewer-left
        val hScale = 0.990f
        lm.setDirection(
          li,
          (-hScale * sin(fAz)).toFloat(),
          -0.14f,
          (-hScale * cos(fAz)).toFloat(),
        )
      }
    }
    if (rimLightEntity != 0) {
      val li = lm.getInstance(rimLightEntity)
      if (li != 0) {
        val rAz = yawRad + PI
        val hScale = 0.907f
        lm.setDirection(
          li,
          (-hScale * sin(rAz)).toFloat(),
          -0.42f,
          (-hScale * cos(rAz)).toFloat(),
        )
      }
    }
  }

  private fun applyInitialState(params: Map<String, Any?>) {
    val preset = (params["initialCameraPreset"] as? String)?.lowercase()
    val defaultYaw = when (preset) {
      "back" -> 180f
      "left" -> 90f
      "right" -> -90f
      "front" -> 0f
      else -> 16f
    }
    val initialYaw = (params["initialYaw"] as? Number)?.toFloat() ?: defaultYaw
    val initialPitch = (params["initialPitch"] as? Number)?.toFloat() ?: if (preset != null) 4f else 6f
    yawDeg = initialYaw
    targetYawDeg = initialYaw
    pitchDeg = initialPitch
    targetPitchDeg = initialPitch
    updateStateFromParams(params, forceReloadModel = true)
  }

  @Suppress("UNCHECKED_CAST")
  private fun updateStateFromParams(params: Map<String, Any?>, forceReloadModel: Boolean = false) {
    val requestedModel = ((params["bodyModel"] as? String) ?: "male").lowercase().let {
      if (it == "female") "female" else "male"
    }

    val rawBg = (params["backgroundColor"] as? Number)?.toInt()
    if (rawBg != null) {
      clearBgColor = rawBg
      containerView.setBackgroundColor(rawBg)
      updateClearColor()
    }

    (params["heatLowColor"] as? Number)?.toInt()?.let {
      heatLowColorRgb = argbToLinearRgb(it)
    }
    (params["heatMidColor"] as? Number)?.toInt()?.let {
      heatMidColorRgb = argbToLinearRgb(it)
    }
    (params["heatHighColor"] as? Number)?.toInt()?.let {
      heatHighColorRgb = argbToLinearRgb(it)
    }
    (params["inactiveColor"] as? Number)?.toInt()?.let {
      inactiveMuscleRgb = argbToLinearRgb(it)
    }
    (params["contextColor"] as? Number)?.toInt()?.let {
      contextMuscleRgb = argbToLinearRgb(it)
    }

    val rawActivations = params["activations"] as? Map<*, *>
    if (rawActivations != null) {
      val parsed = HashMap<String, Float>()
      for ((k, v) in rawActivations) {
        if (k is String && v is Number) {
          parsed[k] = v.toFloat().coerceIn(0f, 1f)
        }
      }
      activations = parsed
    }

    val rawSecondary = params["secondarySubKeys"] as? List<*>
    if (rawSecondary != null) {
      secondarySubKeys = rawSecondary.filterIsInstance<String>().toSet()
    }

    if (params.containsKey("selectedSubKey")) {
      selectedSubKey = params["selectedSubKey"] as? String
    }

    if (forceReloadModel || requestedModel != currentBodyModel || (asset == null && asyncLoadingAsset == null)) {
      currentBodyModel = requestedModel
      loadAssetAsync(requestedModel)
    } else if (modelLoaded) {
      applyMaterialHighlighting()
    }
  }

  private fun updateClearColor() {
    val r = srgbToLinear(Color.red(clearBgColor) / 255f)
    val g = srgbToLinear(Color.green(clearBgColor) / 255f)
    val b = srgbToLinear(Color.blue(clearBgColor) / 255f)

    renderer.clearOptions = Renderer.ClearOptions().apply {
      setClearColor(r.toDouble(), g.toDouble(), b.toDouble(), 1.0)
      clear = true
      discard = true
    }

    skybox?.let { old ->
      scene.skybox = null
      engine.destroySkybox(old)
    }
    skybox = Skybox.Builder()
      .color(r, g, b, 1.0f)
      .build(engine)
    scene.skybox = skybox
  }

  private fun reportModelError(message: String) {
    lastErrorMessage = message
    modelLoaded = false
    if (!disposed) {
      channel.invokeMethod("onModelError", mapOf("message" to message))
    }
  }

  private fun loadAssetAsync(bodyModel: String) {
    val gen = ++loadGeneration
    modelLoaded = false
    lastErrorMessage = null
    val assetPath = "assets/anatomy/$bodyModel.glb"
    ioExecutor.execute {
      try {
        val flutterLoader = FlutterInjector.instance().flutterLoader()
        val lookupKey = flutterLoader.getLookupKeyForAsset(assetPath)
        val bytes = context.assets.open(lookupKey).use { it.readBytes() }
        val buffer = ByteBuffer.allocateDirect(bytes.size).apply {
          put(bytes)
          rewind()
        }
        mainHandler.post {
          if (disposed || gen != loadGeneration) return@post
          installLoadedBuffer(buffer, bodyModel)
        }
      } catch (t: Throwable) {
        mainHandler.post {
          if (!disposed && gen == loadGeneration) {
            reportModelError(t.message ?: "Failed to load $bodyModel anatomy model")
          }
        }
      }
    }
  }

  private fun installLoadedBuffer(buffer: ByteBuffer, bodyModel: String) {
    try {
      resourceLoader.asyncCancelLoad()
      resourceLoader.evictResourceData()
      asyncLoadingAsset = null

      asset?.let { old ->
        scene.removeEntities(old.entities)
        assetLoader.destroyAsset(old)
        asset = null
      }
      entityNodeNames.clear()
      entitySubKeys.clear()
      subKeyMaterials.clear()

      val loaded = assetLoader.createAsset(buffer)
      if (loaded == null) {
        reportModelError("Filament could not parse $bodyModel.glb")
        return
      }

      if (!resourceLoader.asyncBeginLoad(loaded)) {
        // Fallback to synchronous upload if async loader rejects the asset
        resourceLoader.loadResources(loaded)
        loaded.releaseSourceData()
        finalizeLoadedAsset(loaded, bodyModel)
        return
      }

      loaded.releaseSourceData()
      asset = loaded
      asyncLoadingAsset = loaded
      asyncLoadingBodyModel = bodyModel
      populateReadyRenderables(loaded)

      // Update camera framing immediately from GLB bounds
      applyBoundingBoxFraming(loaded)
    } catch (t: Throwable) {
      reportModelError(t.message ?: "Failed to initialize $bodyModel 3D anatomy")
    }
  }

  private fun stepAsyncResourceUpload() {
    val loading = asyncLoadingAsset ?: return
    if (disposed) return
    try {
      resourceLoader.asyncUpdateLoad()
      populateReadyRenderables(loading)
      if (resourceLoader.asyncGetLoadProgress() >= 1.0f) {
        asyncLoadingAsset = null
        finalizeLoadedAsset(loading, asyncLoadingBodyModel)
      }
    } catch (t: Throwable) {
      asyncLoadingAsset = null
      reportModelError(t.message ?: "Failed while uploading $asyncLoadingBodyModel GPU resources")
    }
  }

  private fun populateReadyRenderables(targetAsset: FilamentAsset) {
    val rm = engine.renderableManager
    while (true) {
      val count = targetAsset.popRenderables(readyRenderables)
      if (count <= 0) break
      val slice = readyRenderables.copyOf(count)
      for (entity in slice) {
        if (rm.hasComponent(entity)) {
          val ri = rm.getInstance(entity)
          rm.setScreenSpaceContactShadows(ri, false)
        }
      }
      scene.addEntities(slice)
    }
  }

  private fun applyBoundingBoxFraming(loaded: FilamentAsset) {
    val box = loaded.boundingBox
    val cx = if (box.centerX.isFinite()) box.centerX else 0f
    val cy = if (box.centerY.isFinite()) box.centerY else 0.92f
    val cz = if (box.centerZ.isFinite()) box.centerZ else 0f
    val halfY = (if (box.halfExtentY.isFinite()) box.halfExtentY else 0.90f).coerceIn(0.45f, 2.2f)
    modelCenter = floatArrayOf(cx, cy, cz)
    baseDistance = (halfY / tan(Math.toRadians(FOV_Y_DEG * 0.5))).toFloat() * 1.14f
    focusPoint = modelCenter.copyOf()
    targetFocusPoint = modelCenter.copyOf()
    updateCameraPoseNow()
  }

  private fun finalizeLoadedAsset(loaded: FilamentAsset, bodyModel: String) {
    if (disposed) return
    asset = loaded

    // Ensure all remaining entities are in the scene
    populateReadyRenderables(loaded)
    scene.addEntities(loaded.entities)

    // Index entities -> nodeName & subKey + MaterialInstances
    val rm = engine.renderableManager
    for (entity in loaded.entities) {
      val name = loaded.getName(entity)
      if (!name.isNullOrBlank()) {
        entityNodeNames[entity] = name
      }
      if (rm.hasComponent(entity)) {
        val ri = rm.getInstance(entity)
        val primCount = rm.getPrimitiveCount(ri)
        for (p in 0 until primCount) {
          val mi = rm.getMaterialInstanceAt(ri, p)
          val matName = mi.name
          if (matName.startsWith("muscle_mat_")) {
            val subKey = matName.removePrefix("muscle_mat_")
            entitySubKeys.putIfAbsent(entity, subKey)
            subKeyMaterials.getOrPut(subKey) { mutableListOf() }.add(mi)
          } else if (matName == "shorts_mat_glutes") {
            entitySubKeys.putIfAbsent(entity, "gluteus_maximus")
          } else if (matName == "bra_mat_chest") {
            entitySubKeys.putIfAbsent(entity, "chest_mid")
          }
        }
      }
    }

    val instance = loaded.instance
    if (instance != null) {
      for (mi in instance.materialInstances) {
        val matName = mi.name
        if (matName.startsWith("muscle_mat_")) {
          val subKey = matName.removePrefix("muscle_mat_")
          val list = subKeyMaterials.getOrPut(subKey) { mutableListOf() }
          if (!list.contains(mi)) {
            list.add(mi)
          }
        }
      }
    }

    applyBoundingBoxFraming(loaded)
    updateClearColor()
    applyMaterialHighlighting()
    modelLoaded = true
    lastErrorMessage = null
    channel.invokeMethod("onModelLoaded", mapOf("bodyModel" to bodyModel))
  }

  private fun applyMaterialHighlighting() {
    val activeSelection = selectedSubKey

    for ((subKey, materials) in subKeyMaterials) {
      val score = activations[subKey] ?: 0f
      val isSecondary = secondarySubKeys.contains(subKey)
      val isSelected = activeSelection != null && activeSelection == subKey
      val hasAnySelection = activeSelection != null

      val colorRgb: FloatArray
      val emissiveRgb: FloatArray

      if (subKey == "context_muscle") {
        val mult = if (hasAnySelection) DIM_INACTIVE_MULTIPLIER else 0.92f
        colorRgb = floatArrayOf(
          contextMuscleRgb[0] * mult,
          contextMuscleRgb[1] * mult,
          contextMuscleRgb[2] * mult,
        )
        emissiveRgb = floatArrayOf(0f, 0f, 0f)
      } else if (score > 0.01f) {
        val effectiveScore = if (isSecondary) (score * 0.72f).coerceIn(0.10f, 0.70f) else score.coerceIn(0.12f, 1.0f)
        val heatColor = when {
          effectiveScore < 0.42f -> lerpColor3(
            heatLowColorRgb,
            heatMidColorRgb,
            (effectiveScore / 0.42f).coerceIn(0f, 1f),
          )
          else -> lerpColor3(
            heatMidColorRgb,
            heatHighColorRgb,
            ((effectiveScore - 0.42f) / 0.58f).coerceIn(0f, 1f),
          )
        }
        // Translucent visual wash blended gently over anatomical muscle base so fiber shading
        // and muscle separation stay crisp instead of heavy opaque textures.
        val washAlpha = if (isSelected) 0.76f else (0.38f + effectiveScore * 0.34f).coerceIn(0.38f, 0.72f)
        val blended = lerpColor3(inactiveMuscleRgb, heatColor, washAlpha)
        val dimFactor = when {
          isSelected -> 1.04f
          hasAnySelection -> 0.58f
          else -> 1.0f
        }
        colorRgb = floatArrayOf(
          (blended[0] * dimFactor).coerceIn(0f, 1f),
          (blended[1] * dimFactor).coerceIn(0f, 1f),
          (blended[2] * dimFactor).coerceIn(0f, 1f),
        )
        val emBoost = when {
          isSelected -> 0.14f
          hasAnySelection -> effectiveScore * 0.02f
          else -> effectiveScore * 0.055f
        }
        emissiveRgb = floatArrayOf(
          heatColor[0] * emBoost,
          heatColor[1] * emBoost,
          heatColor[2] * emBoost,
        )
      } else {
        if (isSelected) {
          colorRgb = lerpColor3(inactiveMuscleRgb, heatLowColorRgb, 0.45f)
          emissiveRgb = floatArrayOf(
            heatMidColorRgb[0] * 0.16f,
            heatMidColorRgb[1] * 0.16f,
            heatMidColorRgb[2] * 0.16f,
          )
        } else {
          val mult = if (hasAnySelection) DIM_INACTIVE_MULTIPLIER else 1.0f
          colorRgb = floatArrayOf(
            inactiveMuscleRgb[0] * mult,
            inactiveMuscleRgb[1] * mult,
            inactiveMuscleRgb[2] * mult,
          )
          emissiveRgb = floatArrayOf(0f, 0f, 0f)
        }
      }

      for (mi in materials) {
        if (mi.material.hasParameter("baseColorFactor")) {
          mi.setParameter(
            "baseColorFactor",
            Colors.RgbaType.LINEAR,
            colorRgb[0],
            colorRgb[1],
            colorRgb[2],
            1.0f,
          )
        }
        if (mi.material.hasParameter("emissiveFactor")) {
          mi.setParameter(
            "emissiveFactor",
            Colors.RgbType.LINEAR,
            emissiveRgb[0],
            emissiveRgb[1],
            emissiveRgb[2],
          )
        }
      }
    }

    val instance = asset?.instance
    if (instance != null) {
      val mult = if (activeSelection != null) 0.85f else 1.0f
      for (mi in instance.materialInstances) {
        val matName = mi.name
        if (matName.startsWith("muscle_mat_")) continue

        if (matName == "shorts_mat_base" || matName == "bra_mat_base" || matName == "hair_mat_charcoal") {
          val baseRgb = if (matName == "hair_mat_charcoal") HAIR_CHARCOAL else SHORTS_CHARCOAL
          if (mi.material.hasParameter("baseColorFactor")) {
            mi.setParameter(
              "baseColorFactor",
              Colors.RgbaType.LINEAR,
              baseRgb[0] * mult,
              baseRgb[1] * mult,
              baseRgb[2] * mult,
              1.0f,
            )
          }
          if (mi.material.hasParameter("emissiveFactor")) {
            mi.setParameter("emissiveFactor", Colors.RgbType.LINEAR, 0f, 0f, 0f)
          }
          continue
        }

        if (matName == "bra_mat_chest") {
          val cMid = activations["chest_mid"] ?: 0f
          val cUp = activations["chest_upper"] ?: 0f
          val cLow = activations["chest_lower"] ?: 0f
          val chestScore = max(cMid, max(cUp, cLow))
          val chestSelected =
            activeSelection == "chest_mid" || activeSelection == "chest_upper" || activeSelection == "chest_lower"
          val chestSecondary =
            secondarySubKeys.contains("chest_mid") && !activations.containsKey("chest_mid")
          var rgb = SHORTS_CHARCOAL
          var em = floatArrayOf(0f, 0f, 0f)
          if (chestScore > 0.01f || chestSelected) {
            val eff = if (chestScore > 0.01f) {
              if (chestSecondary) (chestScore * 0.72f).coerceIn(0.10f, 0.72f) else chestScore
            } else {
              0.42f
            }
            val heatColor = when {
              eff < 0.38f -> lerpColor3(heatLowColorRgb, heatMidColorRgb, (eff / 0.38f).coerceIn(0f, 1f))
              else -> lerpColor3(heatMidColorRgb, heatHighColorRgb, ((eff - 0.38f) / 0.62f).coerceIn(0f, 1f))
            }
            rgb = lerpColor3(SHORTS_CHARCOAL, heatColor, 0.22f)
            val emScale = if (chestSelected) 0.12f else 0.055f * eff
            em = floatArrayOf(heatColor[0] * emScale, heatColor[1] * emScale, heatColor[2] * emScale)
          } else {
            rgb = floatArrayOf(
              SHORTS_CHARCOAL[0] * mult,
              SHORTS_CHARCOAL[1] * mult,
              SHORTS_CHARCOAL[2] * mult,
            )
          }
          if (mi.material.hasParameter("baseColorFactor")) {
            mi.setParameter("baseColorFactor", Colors.RgbaType.LINEAR, rgb[0], rgb[1], rgb[2], 1.0f)
          }
          if (mi.material.hasParameter("emissiveFactor")) {
            mi.setParameter("emissiveFactor", Colors.RgbType.LINEAR, em[0], em[1], em[2])
          }
          continue
        }

        if (matName == "shorts_mat_glutes") {
          val gMaxScore = activations["gluteus_maximus"] ?: 0f
          val gMedScore = activations["gluteus_medius"] ?: 0f
          val gluteScore = max(gMaxScore, gMedScore)
          val gluteSelected =
            activeSelection == "gluteus_maximus" || activeSelection == "gluteus_medius"
          val gluteSecondary =
            secondarySubKeys.contains("gluteus_maximus") && !activations.containsKey("gluteus_maximus")
          var rgb = SHORTS_CHARCOAL
          var em = floatArrayOf(0f, 0f, 0f)
          if (gluteScore > 0.01f || gluteSelected) {
            val eff = if (gluteScore > 0.01f) {
              if (gluteSecondary) (gluteScore * 0.72f).coerceIn(0.10f, 0.72f) else gluteScore
            } else {
              0.42f
            }
            val heatColor = when {
              eff < 0.38f -> lerpColor3(heatLowColorRgb, heatMidColorRgb, (eff / 0.38f).coerceIn(0f, 1f))
              else -> lerpColor3(heatMidColorRgb, heatHighColorRgb, ((eff - 0.38f) / 0.62f).coerceIn(0f, 1f))
            }
            rgb = lerpColor3(SHORTS_CHARCOAL, heatColor, 0.22f)
            val emScale = if (gluteSelected) 0.12f else 0.055f * eff
            em = floatArrayOf(heatColor[0] * emScale, heatColor[1] * emScale, heatColor[2] * emScale)
          } else {
            rgb = floatArrayOf(
              SHORTS_CHARCOAL[0] * mult,
              SHORTS_CHARCOAL[1] * mult,
              SHORTS_CHARCOAL[2] * mult,
            )
          }
          if (mi.material.hasParameter("baseColorFactor")) {
            mi.setParameter("baseColorFactor", Colors.RgbaType.LINEAR, rgb[0], rgb[1], rgb[2], 1.0f)
          }
          if (mi.material.hasParameter("emissiveFactor")) {
            mi.setParameter("emissiveFactor", Colors.RgbType.LINEAR, em[0], em[1], em[2])
          }
          continue
        }

        val rgb = when {
          matName.contains("bone", ignoreCase = true) -> CONTEXT_BONE
          matName.contains("tendon", ignoreCase = true) -> CONTEXT_TENDON
          matName.contains("cartilage", ignoreCase = true) -> CONTEXT_CARTILAGE
          else -> CONTEXT_MUSCLE
        }
        if (mi.material.hasParameter("baseColorFactor")) {
          mi.setParameter(
            "baseColorFactor",
            Colors.RgbaType.LINEAR,
            rgb[0] * mult,
            rgb[1] * mult,
            rgb[2] * mult,
            1.0f,
          )
        }
      }
    }
  }

  /**
   * Crash-proof mathematical 3D Ray-AABB muscle picking in world space.
   * Avoids GPU glReadPixels / View.pick native JNI instability across Android drivers.
   */
  private fun performRayPick(touchX: Float, touchY: Float) {
    if (disposed || !modelLoaded) return
    val currentAsset = asset ?: return
    val viewW = textureView.width.takeIf { it > 0 } ?: filamentView.viewport.width
    val viewH = textureView.height.takeIf { it > 0 } ?: filamentView.viewport.height
    if (viewW <= 0 || viewH <= 0) return

    val ndcX = (2.0 * touchX / viewW.toDouble()) - 1.0
    val ndcY = 1.0 - (2.0 * touchY / viewH.toDouble())
    val aspect = viewW.toDouble() / viewH.toDouble()

    val ex = currentEyePos[0]
    val ey = currentEyePos[1]
    val ez = currentEyePos[2]

    val fx = focusPoint[0].toDouble() - ex
    val fy = focusPoint[1].toDouble() - ey
    val fz = focusPoint[2].toDouble() - ez
    val fLen = sqrt(fx * fx + fy * fy + fz * fz).coerceAtLeast(1e-6)
    val fwdX = fx / fLen
    val fwdY = fy / fLen
    val fwdZ = fz / fLen

    // right = normalize(cross(forward, (0,1,0))) = (-fwdZ, 0, fwdX)
    var rx = -fwdZ
    var ry = 0.0
    var rz = fwdX
    val rLen = sqrt(rx * rx + rz * rz)
    if (rLen < 1e-5) {
      rx = 1.0
      ry = 0.0
      rz = 0.0
    } else {
      rx /= rLen
      rz /= rLen
    }

    // camUp = cross(right, forward)
    val ux = ry * fwdZ - rz * fwdY
    val uy = rz * fwdX - rx * fwdZ
    val uz = rx * fwdY - ry * fwdX

    val tanHalfY = tan(Math.toRadians(FOV_Y_DEG * 0.5))
    val tanHalfX = tanHalfY * aspect

    var dirX = fwdX + rx * (ndcX * tanHalfX) + ux * (ndcY * tanHalfY)
    var dirY = fwdY + ry * (ndcX * tanHalfX) + uy * (ndcY * tanHalfY)
    var dirZ = fwdZ + rz * (ndcX * tanHalfX) + uz * (ndcY * tanHalfY)
    val dLen = sqrt(dirX * dirX + dirY * dirY + dirZ * dirZ).coerceAtLeast(1e-6)
    dirX /= dLen
    dirY /= dLen
    dirZ /= dLen

    val rm = engine.renderableManager
    val tm = engine.transformManager
    val localBox = Box()
    val worldMat = FloatArray(16)

    var bestMuscleEntity = 0
    var bestMuscleT = Double.POSITIVE_INFINITY
    var bestContextT = Double.POSITIVE_INFINITY

    var bestNearEntity = 0
    var bestNearDist = Double.POSITIVE_INFINITY
    var bestNearT = Double.POSITIVE_INFINITY

    for (entity in currentAsset.entities) {
      if (!rm.hasComponent(entity)) continue
      val ri = rm.getInstance(entity)
      rm.getAxisAlignedBoundingBox(ri, localBox)
      if (localBox.isEmpty) continue

      val ti = tm.getInstance(entity)
      if (ti != 0) {
        tm.getWorldTransform(ti, worldMat)
      } else {
        setIdentityMatrix(worldMat)
      }

      val bounds = computeWorldAabb(localBox, worldMat)
      val subKey = entitySubKeys[entity]
      val isSelectableMuscle = subKey != null && subKey != "context_muscle"

      val tHit = intersectRayAabb(
        ex,
        ey,
        ez,
        dirX,
        dirY,
        dirZ,
        bounds[0],
        bounds[1],
        bounds[2],
        bounds[3],
        bounds[4],
        bounds[5],
      )

      if (tHit != null && tHit > 0.05) {
        if (isSelectableMuscle) {
          if (tHit < bestMuscleT) {
            bestMuscleT = tHit
            bestMuscleEntity = entity
          }
        } else if (tHit < bestContextT) {
          bestContextT = tHit
        }
      } else if (isSelectableMuscle) {
        // Forgiving soft-proximity fallback within 3.5cm around small muscles
        val cx = (bounds[0] + bounds[3]) * 0.5
        val cy = (bounds[1] + bounds[4]) * 0.5
        val cz = (bounds[2] + bounds[5]) * 0.5
        val proj = (cx - ex) * dirX + (cy - ey) * dirY + (cz - ez) * dirZ
        if (proj > 0.1) {
          val px = ex + dirX * proj
          val py = ey + dirY * proj
          val pz = ez + dirZ * proj
          val distToRay = sqrt(
            (cx - px) * (cx - px) +
              (cy - py) * (cy - py) +
              (cz - pz) * (cz - pz),
          )
          if (distToRay < 0.045 && (distToRay < bestNearDist - 0.005 || (abs(distToRay - bestNearDist) <= 0.005 && proj < bestNearT))) {
            bestNearDist = distToRay
            bestNearT = proj
            bestNearEntity = entity
          }
        }
      }
    }

    val chosenEntity = when {
      // Allow a ~3cm tolerance so surface muscles still pick cleanly near cartilage/tendon
      bestMuscleEntity != 0 && bestMuscleT <= bestContextT + 0.035 -> bestMuscleEntity
      bestContextT < Double.POSITIVE_INFINITY -> 0
      bestNearEntity != 0 -> bestNearEntity
      else -> 0
    }

    if (chosenEntity == 0) {
      channel.invokeMethod("onMuscleTapped", null)
      return
    }

    val subKey = entitySubKeys[chosenEntity]
    val nodeName = entityNodeNames[chosenEntity] ?: currentAsset.getName(chosenEntity)
    if (subKey == null || subKey == "context_muscle") {
      channel.invokeMethod("onMuscleTapped", null)
    } else {
      channel.invokeMethod(
        "onMuscleTapped",
        mapOf(
          "subKey" to subKey,
          "nodeName" to nodeName,
        ),
      )
    }
  }

  private fun setIdentityMatrix(m: FloatArray) {
    m.fill(0f)
    m[0] = 1f
    m[5] = 1f
    m[10] = 1f
    m[15] = 1f
  }

  private fun computeWorldAabb(localBox: Box, m: FloatArray): DoubleArray {
    val cx = localBox.centerX.toDouble()
    val cy = localBox.centerY.toDouble()
    val cz = localBox.centerZ.toDouble()
    val hx = localBox.halfExtentX.toDouble()
    val hy = localBox.halfExtentY.toDouble()
    val hz = localBox.halfExtentZ.toDouble()

    var minX = Double.POSITIVE_INFINITY
    var minY = Double.POSITIVE_INFINITY
    var minZ = Double.POSITIVE_INFINITY
    var maxX = Double.NEGATIVE_INFINITY
    var maxY = Double.NEGATIVE_INFINITY
    var maxZ = Double.NEGATIVE_INFINITY

    for (sx in -1..1 step 2) {
      val lx = cx + sx * hx
      for (sy in -1..1 step 2) {
        val ly = cy + sy * hy
        for (sz in -1..1 step 2) {
          val lz = cz + sz * hz
          // Column-major 4x4 transform
          val wx = m[0] * lx + m[4] * ly + m[8] * lz + m[12]
          val wy = m[1] * lx + m[5] * ly + m[9] * lz + m[13]
          val wz = m[2] * lx + m[6] * ly + m[10] * lz + m[14]
          if (wx < minX) minX = wx
          if (wy < minY) minY = wy
          if (wz < minZ) minZ = wz
          if (wx > maxX) maxX = wx
          if (wy > maxY) maxY = wy
          if (wz > maxZ) maxZ = wz
        }
      }
    }
    return doubleArrayOf(minX, minY, minZ, maxX, maxY, maxZ)
  }

  private fun intersectRayAabb(
    ox: Double,
    oy: Double,
    oz: Double,
    dx: Double,
    dy: Double,
    dz: Double,
    minX: Double,
    minY: Double,
    minZ: Double,
    maxX: Double,
    maxY: Double,
    maxZ: Double,
  ): Double? {
    var tMin = 0.0
    var tMax = Double.POSITIVE_INFINITY

    val origins = doubleArrayOf(ox, oy, oz)
    val dirs = doubleArrayOf(dx, dy, dz)
    val mins = doubleArrayOf(minX, minY, minZ)
    val maxs = doubleArrayOf(maxX, maxY, maxZ)

    for (axis in 0..2) {
      val dir = dirs[axis]
      if (abs(dir) < 1e-8) {
        if (origins[axis] < mins[axis] || origins[axis] > maxs[axis]) {
          return null
        }
      } else {
        var t1 = (mins[axis] - origins[axis]) / dir
        var t2 = (maxs[axis] - origins[axis]) / dir
        if (t1 > t2) {
          val tmp = t1
          t1 = t2
          t2 = tmp
        }
        tMin = max(tMin, t1)
        tMax = min(tMax, t2)
        if (tMin > tMax) return null
      }
    }
    return tMin
  }

  private fun updateCameraPoseNow() {
    val yawRad = yawDeg * PI / 180.0
    val pitchRad = pitchDeg * PI / 180.0
    val dist = (baseDistance / zoomFactor).toDouble()

    val cosPitch = cos(pitchRad)
    val eyeX = focusPoint[0] + dist * cosPitch * sin(yawRad)
    val eyeY = focusPoint[1] + dist * sin(pitchRad)
    val eyeZ = focusPoint[2] + dist * cosPitch * cos(yawRad)

    currentEyePos[0] = eyeX
    currentEyePos[1] = eyeY
    currentEyePos[2] = eyeZ

    updateStudioLightDirections(yawRad)

    camera.lookAt(
      eyeX,
      eyeY,
      eyeZ,
      focusPoint[0].toDouble(),
      focusPoint[1].toDouble(),
      focusPoint[2].toDouble(),
      0.0,
      1.0,
      0.0,
    )
  }

  private fun stepCameraAnimation(frameTimeNanos: Long) {
    val dt = if (lastFrameNanos == 0L) {
      0.016f
    } else {
      ((frameTimeNanos - lastFrameNanos) / 1_000_000_000f).coerceIn(0.001f, 0.05f)
    }
    lastFrameNanos = frameTimeNanos

    val alpha = 1f - Math.exp((-10.0 * dt)).toFloat()

    // Shortest-path yaw interpolation so Front <-> Back / Left <-> Right spins smoothly
    val deltaYaw = ((targetYawDeg - yawDeg + 540f) % 360f) - 180f
    yawDeg += deltaYaw * alpha
    pitchDeg += (targetPitchDeg - pitchDeg) * alpha
    zoomFactor += (targetZoomFactor - zoomFactor) * alpha

    for (i in 0..2) {
      focusPoint[i] += (targetFocusPoint[i] - focusPoint[i]) * alpha
    }

    updateCameraPoseNow()
  }

  private fun renderFrame(frameTimeNanos: Long) {
    val sc = swapChain ?: return
    if (!uiHelper.isReadyToRender) return
    if (renderer.beginFrame(sc, frameTimeNanos)) {
      renderer.render(filamentView)
      renderer.endFrame()
    }
  }

  override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
    if (disposed) {
      result.success(null)
      return
    }
    when (call.method) {
      "setState" -> {
        @Suppress("UNCHECKED_CAST")
        val args = call.arguments as? Map<String, Any?> ?: emptyMap()
        updateStateFromParams(args)
        result.success(
          mapOf(
            "loaded" to modelLoaded,
            "error" to lastErrorMessage,
          ),
        )
      }

      "setCameraPreset" -> {
        val preset = call.argument<String>("preset") ?: "reset"
        when (preset) {
          "front" -> {
            targetYawDeg = 0f
            targetPitchDeg = 4f
            targetZoomFactor = 1.0f
            targetFocusPoint = modelCenter.copyOf()
          }
          "back" -> {
            targetYawDeg = 180f
            targetPitchDeg = 4f
            targetZoomFactor = 1.0f
            targetFocusPoint = modelCenter.copyOf()
          }
          "left" -> {
            targetYawDeg = 90f
            targetPitchDeg = 4f
            targetZoomFactor = 1.0f
            targetFocusPoint = modelCenter.copyOf()
          }
          "right" -> {
            targetYawDeg = -90f
            targetPitchDeg = 4f
            targetZoomFactor = 1.0f
            targetFocusPoint = modelCenter.copyOf()
          }
          else -> {
            targetYawDeg = 16f
            targetPitchDeg = 6f
            targetZoomFactor = 1.0f
            targetFocusPoint = modelCenter.copyOf()
          }
        }
        result.success(null)
      }

      "focusRegion" -> {
        val tx = (call.argument<Number>("targetX"))?.toFloat()
        val ty = (call.argument<Number>("targetY"))?.toFloat()
        val tz = (call.argument<Number>("targetZ"))?.toFloat()
        val dx = (call.argument<Number>("dirX"))?.toFloat() ?: 0f
        val dy = (call.argument<Number>("dirY"))?.toFloat() ?: 0.06f
        val dz = (call.argument<Number>("dirZ"))?.toFloat() ?: 1f
        val zoom = (call.argument<Number>("zoom"))?.toFloat()

        if (tx != null && ty != null && tz != null) {
          targetFocusPoint = floatArrayOf(tx, ty, tz)
          targetYawDeg = (atan2(dx.toDouble(), dz.toDouble()) * 180.0 / PI).toFloat()
          val horiz = sqrt((dx * dx + dz * dz).toDouble()).coerceAtLeast(1e-4)
          targetPitchDeg = (atan2(dy.toDouble(), horiz) * 180.0 / PI)
            .toFloat()
            .coerceIn(-45f, 58f)
          if (zoom != null) {
            targetZoomFactor = zoom.coerceIn(0.70f, 3.40f)
          }
        } else {
          targetFocusPoint = modelCenter.copyOf()
          targetZoomFactor = 1.0f
        }
        result.success(null)
      }

      "adjustZoom" -> {
        val delta = call.argument<Number>("delta")?.toFloat()
        val absolute = call.argument<Number>("zoom")?.toFloat()
        if (absolute != null) {
          targetZoomFactor = absolute.coerceIn(0.70f, 3.40f)
        } else if (delta != null) {
          targetZoomFactor = (targetZoomFactor + delta).coerceIn(0.70f, 3.40f)
        }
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
      resourceLoader.asyncCancelLoad()
    } catch (_: Throwable) {}

    try {
      uiHelper.detach()
    } catch (_: Throwable) {}

    try {
      engine.flushAndWait()
    } catch (_: Throwable) {}

    try {
      asyncLoadingAsset = null
      asset?.let { loaded ->
        scene.removeEntities(loaded.entities)
        assetLoader.destroyAsset(loaded)
        asset = null
      }

      for (light in lightEntities) {
        scene.remove(light)
        engine.destroyEntity(light)
        engine.entityManager.destroy(light)
      }
      lightEntities.clear()

      skybox?.let { sb ->
        scene.skybox = null
        engine.destroySkybox(sb)
        skybox = null
      }

      indirectLight?.let { il ->
        scene.indirectLight = null
        engine.destroyIndirectLight(il)
        indirectLight = null
      }

      resourceLoader.evictResourceData()
      resourceLoader.destroy()
      assetLoader.destroy()
      materialProvider.destroyMaterials()
      materialProvider.destroy()

      swapChain?.let {
        engine.destroySwapChain(it)
        swapChain = null
      }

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
