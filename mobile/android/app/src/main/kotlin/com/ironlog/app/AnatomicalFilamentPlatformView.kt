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
import com.google.android.filament.Filament
import com.google.android.filament.IndirectLight
import com.google.android.filament.LightManager
import com.google.android.filament.Renderer
import com.google.android.filament.Scene
import com.google.android.filament.Skybox
import com.google.android.filament.SwapChain
import com.google.android.filament.ToneMapper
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
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.max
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

    /** Long lens, so the body keeps the proportions of the reference pictures. */
    private const val FOV_Y_DEG = 18.0

    private const val MIN_ZOOM = 0.70f
    private const val MAX_ZOOM = 3.40f

    /** How far around the finger a muscle still counts. */
    private const val TOUCH_RADIUS_DP = 12f

    // Studio light, relative to the viewer: x to the right, y up, z towards the viewer.
    // Filament supports a single directional light, so the softer second light from the
    // right is part of the ambient light (spherical harmonics, 3 bands).
    private val KEY_LIGHT_FROM = floatArrayOf(-0.300587f, 0.500978f, 0.811584f)
    private const val KEY_LIGHT_INTENSITY = 1.507964f
    private val AMBIENT_LIGHT = floatArrayOf(
      0.355f, 0.034006f, 0.150478f, 0.071413f, 0.026785f, 0.05644f, 0.035874f, 0.118524f, 0.010873f,
    )

    /** Natural white; only used until the first colours arrive from Dart. */
    private val PLAIN_MATERIAL = doubleArrayOf(1.6, 1.576, 1.5392, 0.0, 0.0, 0.0)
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
  private var indirectLight: IndirectLight? = null
  private var skybox: Skybox? = null
  private var colorGrading: ColorGrading? = null
  private var swapChain: SwapChain? = null
  private var asset: FilamentAsset? = null

  private val readyRenderables = IntArray(128)
  private var currentBodyModel: String = "male"
  private var clearBgColor: Int = Color.parseColor("#0D1219")

  /** Per material: linear red, green, blue factor, then linear red, green, blue glow. */
  private var materialColors: Map<String, DoubleArray> = emptyMap()

  private var loadGeneration: Int = 0
  private var asyncLoadingAsset: FilamentAsset? = null
  private var asyncLoadingBodyModel: String = "male"
  private var modelLoaded: Boolean = false
  private var lastErrorMessage: String? = null
  private var disposed: Boolean = false

  // Camera spherical orbit state (degrees + zoom)
  private var modelCenter = floatArrayOf(0f, 0.92f, 0f)
  private var modelHalfWidth = 0.52f
  private var modelHalfHeight = 0.99f
  private var viewAspect = 1.0
  private var baseDistance = 7.1f

  private var yawDeg = 0f
  private var targetYawDeg = 0f
  private var pitchDeg = 0f
  private var targetPitchDeg = 0f
  private var zoomFactor = 1.0f
  private var targetZoomFactor = 1.0f
  private var focusPoint = floatArrayOf(0f, 0.92f, 0f)
  private var targetFocusPoint = floatArrayOf(0f, 0.92f, 0f)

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
          targetZoomFactor = (targetZoomFactor * detector.scaleFactor).coerceIn(MIN_ZOOM, MAX_ZOOM)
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
    // Light values are used as they are, so colours sent from Dart arrive unchanged on screen.
    camera.setExposure(1.0f)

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

    colorGrading = ColorGrading.Builder().toneMapper(ToneMapper.Linear()).build(engine)
    filamentView.colorGrading = colorGrading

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
        viewAspect = w.toDouble() / h.toDouble()
        camera.setProjection(FOV_Y_DEG, viewAspect, 0.05, 50.0, Camera.Fov.VERTICAL)
        fitModelIntoView()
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
              if (!isDragging && !multiTouchActive && elapsed < 500L) {
                reportTap(event.x, event.y)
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
    indirectLight = IndirectLight.Builder()
      .irradiance(3, FloatArray(27) { AMBIENT_LIGHT[it / 3] })
      .intensity(1.0f)
      .build(engine)
    scene.indirectLight = indirectLight

    keyLightEntity = engine.entityManager.create()
    LightManager.Builder(LightManager.Type.DIRECTIONAL)
      .color(1.0f, 1.0f, 1.0f)
      .intensity(KEY_LIGHT_INTENSITY)
      .direction(-KEY_LIGHT_FROM[0], -KEY_LIGHT_FROM[1], -KEY_LIGHT_FROM[2])
      .castShadows(false)
      .build(engine, keyLightEntity)
    scene.addEntity(keyLightEntity)
    lightEntities.add(keyLightEntity)
  }

  /** Turns the studio light with the camera, so the body is lit the same from every side. */
  private fun updateStudioLightDirections(yawRad: Double, pitchRad: Double) {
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
    indirectLight?.setRotation(axes)

    val lm = engine.lightManager
    val li = if (keyLightEntity != 0) lm.getInstance(keyLightEntity) else 0
    if (li != 0) {
      val from = FloatArray(3) { i ->
        KEY_LIGHT_FROM[0] * axes[i] + KEY_LIGHT_FROM[1] * axes[3 + i] + KEY_LIGHT_FROM[2] * axes[6 + i]
      }
      lm.setDirection(li, -from[0], -from[1], -from[2])
    }
  }

  private fun applyInitialState(params: Map<String, Any?>) {
    val initialYaw = (params["initialYaw"] as? Number)?.toFloat() ?: 0f
    yawDeg = initialYaw
    targetYawDeg = initialYaw
    updateStateFromParams(params, forceReloadModel = true)
  }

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

    val rawMaterials = params["materials"] as? Map<*, *>
    if (rawMaterials != null) {
      val parsed = HashMap<String, DoubleArray>()
      for ((name, values) in rawMaterials) {
        if (name is String && values is DoubleArray && values.size == 6) {
          parsed[name] = values
        }
      }
      materialColors = parsed
    }

    if (forceReloadModel || requestedModel != currentBodyModel || (asset == null && asyncLoadingAsset == null)) {
      currentBodyModel = requestedModel
      loadAssetAsync(requestedModel)
    } else {
      asset?.let { applyMaterialColors(it) }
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
      val loaded = assetLoader.createAsset(buffer)
      if (loaded == null) {
        reportModelError("Filament could not parse $bodyModel.glb")
        return
      }
      applyMaterialColors(loaded)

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
    modelHalfWidth = (if (box.halfExtentX.isFinite()) box.halfExtentX else 0.52f).coerceIn(0.2f, 1.2f)
    modelHalfHeight = (if (box.halfExtentY.isFinite()) box.halfExtentY else 0.99f).coerceIn(0.45f, 2.2f)
    modelCenter = floatArrayOf(cx, cy, cz)
    fitModelIntoView()
    focusPoint = modelCenter.copyOf()
    targetFocusPoint = modelCenter.copyOf()
    updateCameraPoseNow()
  }

  /** Distance at which the whole body fits, also in a narrow view. */
  private fun fitModelIntoView() {
    val halfHeight = max(modelHalfHeight.toDouble(), modelHalfWidth / viewAspect)
    baseDistance = (halfHeight / tan(Math.toRadians(FOV_Y_DEG * 0.5)) * 1.14).toFloat()
  }

  private fun finalizeLoadedAsset(loaded: FilamentAsset, bodyModel: String) {
    if (disposed) return
    asset = loaded

    // Ensure all remaining entities are in the scene
    populateReadyRenderables(loaded)
    scene.addEntities(loaded.entities)

    applyBoundingBoxFraming(loaded)
    updateClearColor()
    applyMaterialColors(loaded)
    modelLoaded = true
    lastErrorMessage = null
    channel.invokeMethod("onModelLoaded", mapOf("bodyModel" to bodyModel))
  }

  /** Dart decides the colour of every part; this only hands the values to the materials. */
  private fun applyMaterialColors(target: FilamentAsset) {
    val instance = target.instance ?: return
    for (mi in instance.materialInstances) {
      val c = materialColors[mi.name] ?: materialColors["body_mat_base"] ?: PLAIN_MATERIAL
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

  /**
   * Tells Dart where the body was tapped and how the camera stood. Dart finds the muscle with a
   * light copy of the model, so this never depends on reading back from the graphics driver.
   */
  private fun reportTap(touchX: Float, touchY: Float) {
    if (disposed || !modelLoaded) return
    val viewW = textureView.width
    val viewH = textureView.height
    if (viewW <= 0 || viewH <= 0) return
    channel.invokeMethod(
      "onTap",
      mapOf(
        "x" to touchX.toDouble(),
        "y" to touchY.toDouble(),
        "width" to viewW.toDouble(),
        "height" to viewH.toDouble(),
        "touchRadius" to (TOUCH_RADIUS_DP * context.resources.displayMetrics.density).toDouble(),
        "yaw" to yawDeg.toDouble(),
        "pitch" to pitchDeg.toDouble(),
        "distance" to (baseDistance / zoomFactor).toDouble(),
        "focusX" to focusPoint[0].toDouble(),
        "focusY" to focusPoint[1].toDouble(),
        "focusZ" to focusPoint[2].toDouble(),
        "fovY" to FOV_Y_DEG,
      ),
    )
  }

  private fun updateCameraPoseNow() {
    val yawRad = yawDeg * PI / 180.0
    val pitchRad = pitchDeg * PI / 180.0
    val dist = (baseDistance / zoomFactor).toDouble()

    val cosPitch = cos(pitchRad)
    val eyeX = focusPoint[0] + dist * cosPitch * sin(yawRad)
    val eyeY = focusPoint[1] + dist * sin(pitchRad)
    val eyeZ = focusPoint[2] + dist * cosPitch * cos(yawRad)

    updateStudioLightDirections(yawRad, pitchRad)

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
        targetYawDeg = when (call.argument<String>("preset")) {
          "back" -> 180f
          "left" -> 90f
          "right" -> -90f
          else -> 0f
        }
        targetPitchDeg = 0f
        targetZoomFactor = 1.0f
        targetFocusPoint = modelCenter.copyOf()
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
            targetZoomFactor = zoom.coerceIn(MIN_ZOOM, MAX_ZOOM)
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
          targetZoomFactor = absolute.coerceIn(MIN_ZOOM, MAX_ZOOM)
        } else if (delta != null) {
          targetZoomFactor = (targetZoomFactor + delta).coerceIn(MIN_ZOOM, MAX_ZOOM)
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

      colorGrading?.let { cg ->
        filamentView.colorGrading = null
        engine.destroyColorGrading(cg)
        colorGrading = null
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
