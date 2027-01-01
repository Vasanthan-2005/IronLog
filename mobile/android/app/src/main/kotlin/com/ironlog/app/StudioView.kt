package com.ironlog.app

import android.content.Context
import android.hardware.display.DisplayManager
import android.view.Choreographer
import android.view.Display
import android.view.Surface
import com.google.android.filament.Camera
import com.google.android.filament.Engine
import com.google.android.filament.IndirectLight
import com.google.android.filament.Renderer
import com.google.android.filament.Skybox
import com.google.android.filament.SwapChain
import com.google.android.filament.SwapChainFlags
import com.google.android.filament.View as FilamentView
import com.google.android.filament.Viewport
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.view.TextureRegistry
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

/**
 * Opens and closes the 3D views for Dart. A view draws into a Flutter texture, so to Flutter it is
 * just a picture: it scrolls, fades and clips like one, and touches stay with Dart.
 */
internal class StudioPlugin(
  private val context: Context,
  private val messenger: BinaryMessenger,
  private val textures: TextureRegistry,
) : MethodChannel.MethodCallHandler {
  private val views = HashMap<Long, StudioView>()

  init {
    MethodChannel(messenger, "com.ironlog.app/studio").setMethodCallHandler(this)
  }

  override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
    when (call.method) {
      "create" -> {
        try {
          val target = textures.createSurfaceProducer(TextureRegistry.SurfaceLifecycle.resetInBackground)
          val params = call.argument<Map<String, Any?>>("params") ?: emptyMap()
          val view = when (call.argument<String>("kind")) {
            "motion" -> ExerciseMotionView(context, messenger, target)
            else -> AnatomyView(context, messenger, target)
          }
          views[target.id()] = view
          view.open(call.argument<Int>("width") ?: 1, call.argument<Int>("height") ?: 1, params)
          result.success(target.id())
        } catch (t: Throwable) {
          result.error("studio", t.message, null)
        }
      }

      "resize" -> {
        views[call.argument<Number>("id")?.toLong()]
          ?.resize(call.argument<Int>("width") ?: 1, call.argument<Int>("height") ?: 1)
        result.success(null)
      }

      "dispose" -> {
        views.remove((call.arguments as? Number)?.toLong())?.close()
        result.success(null)
      }

      // Left over from before a restart of the Dart side
      "disposeAll" -> {
        views.values.forEach { it.close() }
        views.clear()
        result.success(null)
      }

      else -> result.notImplemented()
    }
  }
}

/**
 * A Filament picture inside a Flutter texture: surface, camera, light and the loop that draws only
 * when something changed. Functions marked "main thread" are called by [StudioPlugin]; everything
 * else runs on the thread of [FilamentStudio].
 *
 * The camera follows the finger through [OrbitCamera], once for every picture of the screen, and
 * [pace] sees to it that the device can keep that up.
 */
internal abstract class StudioView(
  protected val context: Context,
  messenger: BinaryMessenger,
  private val target: TextureRegistry.SurfaceProducer,
  private val pace: StudioPace,
) {
  private companion object {
    /** Frames drawn after the last change, so nothing keeps the graphics chip busy in a still view. */
    const val SETTLE_FRAMES = 4

    /** After so many frames the first of them is on the screen. */
    const val SEEN_FRAMES = 3

    /** How often to look up the rate of the screen while something moves. */
    const val LOOK_UP_NANOS = 500_000_000L
  }

  protected val channel = MethodChannel(messenger, "com.ironlog.app/studio_${target.id()}")

  protected lateinit var studio: FilamentStudio.Shared
  protected val engine: Engine get() = studio.engine
  protected lateinit var filamentView: FilamentView
  protected lateinit var camera: Camera
  private lateinit var renderer: Renderer
  private var cameraEntity = 0
  protected var ambientLight: IndirectLight? = null
  protected var keyLight = 0
  private var skybox: Skybox? = null
  private var swapChain: SwapChain? = null
  private var shownShare = 0f
  private val display: Display? by lazy {
    (context.getSystemService(Context.DISPLAY_SERVICE) as? DisplayManager)?.getDisplay(Display.DEFAULT_DISPLAY)
  }

  protected var viewAspect = 1.0
  protected var backgroundColor = 0xFF0D1219.toInt()
    private set

  /** On screen and in front. */
  protected var active = true
    private set
  protected var closed = false
    private set
  private var opened = false

  private var width = 1
  private var height = 1

  private var framesToDraw = SETTLE_FRAMES
  private var looping = false
  private var lastFrameNanos = 0L
  private var lastDrawNanos = 0L
  private var lastLookUpNanos = 0L
  private var framesUntilSeen = 0
  private var messageWhenSeen: Pair<String, Any?>? = null

  private val frameCallback = Choreographer.FrameCallback { now -> onFrame(now) }

  // ---- Main thread

  fun open(width: Int, height: Int, params: Map<String, Any?>) {
    channel.setMethodCallHandler { call, result ->
      val method = call.method
      val arguments = call.arguments
      FilamentStudio.handler.post {
        if (opened && !closed) {
          try {
            if (!onFinger(method, arguments)) onCall(method, arguments)
            wake()
          } catch (t: Throwable) {
            fail(t, "The 3D view could not be updated")
          }
        }
      }
      result.success(null)
    }
    target.setCallback(object : TextureRegistry.SurfaceProducer.Callback {
      override fun onSurfaceAvailable() = connect()

      override fun onSurfaceCleanup() {
        // Flutter takes the surface away as soon as this returns.
        val done = CountDownLatch(1)
        FilamentStudio.handler.post {
          dropSwapChain()
          done.countDown()
        }
        done.await(1, TimeUnit.SECONDS)
      }
    })
    FilamentStudio.handler.post {
      try {
        studio = FilamentStudio.acquire()
        setUp()
        opened = true
        onOpen(params)
        wake()
      } catch (t: Throwable) {
        fail(t, "The 3D view could not be started")
      }
    }
    this.width = width.coerceAtLeast(1)
    this.height = height.coerceAtLeast(1)
    target.setSize(this.width, this.height)
    connect()
  }

  fun resize(width: Int, height: Int) {
    val w = width.coerceAtLeast(1)
    val h = height.coerceAtLeast(1)
    if (w == this.width && h == this.height) return
    this.width = w
    this.height = h
    target.setSize(w, h)
    connect()
  }

  private fun connect() {
    val surface = target.surface
    val w = width
    val h = height
    FilamentStudio.handler.post { useSurface(surface, w, h) }
  }

  fun close() {
    channel.setMethodCallHandler(null)
    FilamentStudio.handler.post {
      if (!closed) {
        closed = true
        Choreographer.getInstance().removeFrameCallback(frameCallback)
        try {
          if (opened) {
            onClose()
            tearDown()
          }
        } catch (_: Throwable) {
          // Closing never disturbs the page that is left.
        }
        if (::studio.isInitialized) FilamentStudio.release()
      }
      FilamentStudio.mainHandler.post { target.release() }
    }
  }

  // ---- What a view adds

  protected abstract fun onOpen(params: Map<String, Any?>)
  protected abstract fun onCall(method: String, arguments: Any?)
  protected abstract fun onClose()

  protected abstract val orbit: OrbitCamera

  /** Something is still on its way to the graphics chip, which says nothing about its speed. */
  protected abstract val loading: Boolean

  /** Moves everything on; returns whether it has to be called again even if nothing is drawn. */
  protected abstract fun step(dt: Double): Boolean
  protected open fun onActive() {}
  protected open fun onAspect() {}

  /** One finger does the same in every view. */
  private fun onFinger(method: String, arguments: Any?): Boolean {
    val map = arguments as? Map<*, *>
    fun number(key: String) = (map?.get(key) as? Number)?.toDouble() ?: 0.0
    when (method) {
      "turn" -> orbit.turn(number("dx"), number("dy"))
      "swipe" -> orbit.swipe(number("dx"), number("dy"))
      "hold" -> orbit.hold()
      else -> return false
    }
    return true
  }

  // ---- Scene

  private fun setUp() {
    renderer = engine.createRenderer()
    filamentView = engine.createView()
    cameraEntity = engine.entityManager.create()
    camera = engine.createCamera(cameraEntity)
    // Light values are used as they are, so colours sent from Dart arrive unchanged on screen.
    camera.setExposure(1.0f)
    filamentView.camera = camera
    FilamentStudio.configureView(studio, filamentView)
    useShare(1f)
  }

  protected fun setBackground(argb: Int) {
    if (argb == backgroundColor && skybox != null) return
    backgroundColor = argb
    val old = skybox
    skybox = FilamentStudio.createBackdrop(engine, renderer, argb)
    filamentView.scene?.skybox = skybox
    old?.let { engine.destroySkybox(it) }
    redraw()
  }

  /** The colour behind the scene belongs to the view, also when the scene is shared. */
  protected fun showBackdrop() {
    filamentView.scene?.skybox = skybox
  }

  private fun tearDown() {
    dropSwapChain()
    filamentView.scene?.let { if (it.skybox === skybox) it.skybox = null }
    filamentView.scene = null
    skybox?.let { engine.destroySkybox(it) }
    skybox = null
    filamentView.colorGrading = null
    engine.destroyRenderer(renderer)
    engine.destroyView(filamentView)
    engine.destroyCameraComponent(cameraEntity)
    engine.entityManager.destroy(cameraEntity)
    engine.flush()
  }

  private fun useSurface(surface: Surface, w: Int, h: Int) {
    if (closed || !opened) return
    try {
      dropSwapChain()
      if (!surface.isValid) return
      swapChain = engine.createSwapChain(surface, SwapChainFlags.CONFIG_DEFAULT)
      filamentView.viewport = Viewport(0, 0, w, h)
      viewAspect = w.toDouble() / h.toDouble()
      camera.setProjection(FilamentStudio.FOV_Y_DEG, viewAspect, 0.05, 80.0, Camera.Fov.VERTICAL)
      onAspect()
      redraw()
    } catch (t: Throwable) {
      fail(t, "The 3D view could not be shown")
    }
  }

  private fun dropSwapChain() {
    val old = swapChain ?: return
    swapChain = null
    engine.destroySwapChain(old)
    engine.flushAndWait()
  }

  /** Draws with this share of the full resolution from now on. */
  private fun useShare(share: Float) {
    if (share == shownShare) return
    shownShare = share
    filamentView.dynamicResolutionOptions = FilamentView.DynamicResolutionOptions().apply {
      enabled = share < 1f
      homogeneousScaling = true
      minScale = share
      maxScale = share
      quality = FilamentView.QualityLevel.LOW
    }
  }

  // ---- Loop

  /** Something visible changed. */
  protected fun redraw() {
    framesToDraw = SETTLE_FRAMES
    wake()
  }

  protected fun wake() {
    if (looping || closed) return
    looping = true
    lastFrameNanos = 0L
    lastDrawNanos = 0L
    lastLookUpNanos = 0L
    Choreographer.getInstance().postFrameCallback(frameCallback)
  }

  protected fun changeActive(value: Boolean) {
    if (value == active) return
    active = value
    if (value) {
      onActive()
      redraw()
    } else {
      tellNow()
    }
  }

  private fun onFrame(now: Long) {
    if (closed) return
    if (now - lastLookUpNanos > LOOK_UP_NANOS) {
      lastLookUpNanos = now
      display?.let { pace.useScreen(it.refreshRate) }
    }
    // How many pictures of the screen this one lasts
    val due = if (orbit.moving) pace.every else pace.everyWhilePlaying
    if (due > 1 && lastFrameNanos != 0L && now - lastFrameNanos < (due - 0.5) * pace.periodNanos) {
      Choreographer.getInstance().postFrameCallback(frameCallback)
      return
    }
    val since = if (lastFrameNanos == 0L) pace.periodNanos else (now - lastFrameNanos).toDouble()
    val dt = (since / 1e9).coerceIn(0.001, 0.1)
    lastFrameNanos = now
    var again = false
    try {
      again = step(dt)
      if (active && framesToDraw > 0) {
        if (swapChain == null) {
          framesToDraw = 1 // waits for the surface, which wakes the loop
        } else {
          val moves = again && !loading
          useShare(if (moves) pace.share else 1f)
          val drawn = draw(now)
          if (moves && lastDrawNanos != 0L) pace.watch(now - lastDrawNanos, due, drawn) else pace.pause()
          lastDrawNanos = if (moves) now else 0L
          if (drawn) {
            framesToDraw--
            if (framesUntilSeen > 0 && --framesUntilSeen == 0) tellNow()
          }
          again = again || framesToDraw > 0
        }
      }
    } catch (t: Throwable) {
      fail(t, "The 3D view could not be drawn")
    }
    if (again && !closed) Choreographer.getInstance().postFrameCallback(frameCallback) else looping = false
  }

  private fun draw(now: Long): Boolean {
    if (!renderer.beginFrame(swapChain ?: return false, now)) return false
    renderer.render(filamentView)
    renderer.endFrame()
    return true
  }

  // ---- Messages to Dart

  /** Once the scene as it is now is on the screen: until then Dart keeps a picture in front of it. */
  protected fun tellWhenSeen(method: String, arguments: Any?) {
    messageWhenSeen = method to arguments
    framesUntilSeen = SEEN_FRAMES
    // Nothing is drawn while another page covers this one.
    if (active) redraw() else tellNow()
  }

  private fun tellNow() {
    val (method, arguments) = messageWhenSeen ?: return
    messageWhenSeen = null
    framesUntilSeen = 0
    tell(method, arguments)
  }

  protected fun tell(method: String, arguments: Any?) {
    FilamentStudio.mainHandler.post { channel.invokeMethod(method, arguments) }
  }

  protected fun fail(t: Throwable, fallback: String) {
    tell("onModelError", mapOf("message" to (t.message ?: fallback)))
  }
}
