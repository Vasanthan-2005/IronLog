package com.ironlog.app

import android.content.Context
import com.google.android.filament.Colors
import com.google.android.filament.MaterialInstance
import com.google.android.filament.Scene
import com.google.android.filament.gltfio.FilamentAsset
import com.google.android.filament.gltfio.ResourceLoader
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.view.TextureRegistry
import java.lang.ref.SoftReference
import java.nio.ByteBuffer
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.exp
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min
import kotlin.math.tan

/** What Dart asked for. */
internal class MotionRequest(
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

/** Colours that change with the theme and the muscles. */
internal class MotionLook {
  var materials: Map<String, DoubleArray> = emptyMap()
  var floor = doubleArrayOf(0.35, 0.42, 0.60, 0.30)
  var shadowStrength = 1f
}

/**
 * The athletes, the equipment and the floor. Belongs to the shared engine and outlives the single
 * view, so going to the next exercise, to full screen and back shows the athlete at once. Shows one
 * exercise at a time: that of its [owner].
 */
internal class MotionStage private constructor(
  private val context: Context,
  private val studio: FilamentStudio.Shared,
) {
  companion object {
    private const val ASSETS = "assets/exercise3d"

    /** Pieces of equipment that stay ready although the present exercise does not use them. */
    private const val MOST_PIECES = 60

    /** The recorded movements, dropped when memory gets short. */
    private var motionData = SoftReference<ByteBuffer>(null)

    private var current: MotionStage? = null

    fun of(context: Context, studio: FilamentStudio.Shared): MotionStage {
      return current ?: MotionStage(context.applicationContext, studio).also { stage ->
        current = stage
        studio.onClose = {
          stage.close()
          current = null
        }
      }
    }

    /** Where a body darkens the ground: two joints, thickness of the part, radius, strength. */
    private val BODY_SHADOWS = arrayOf(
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

  private class Athlete(
    val asset: FilamentAsset,
    val joints: IntArray,
    val rest: Array<FloatArray>,
    /** For every entry of BODY_SHADOWS the two joints it lies between. */
    val shadowJoints: List<Pair<Int, Int>>,
  ) {
    var shown = false
  }

  class Piece(val asset: FilamentAsset, val material: MaterialInstance?) {
    val place = FloatArray(16)
    var shown = false
  }

  private val engine = studio.engine
  val scene: Scene = engine.createScene()
  val ambientLight = FilamentStudio.createAmbientLight(engine)
  val keyLight = FilamentStudio.createKeyLight(engine)

  private val athleteLoader = ResourceLoader(engine)
  private val pieceLoader = ResourceLoader(engine)
  private val athletes = HashMap<String, Athlete>()
  private var athlete: Athlete? = null
  private var uploading: Athlete? = null
  private val uploadQueue = IntArray(128)

  /** In the order of their last use. */
  private val pieces = LinkedHashMap<String, Piece>(32, 0.75f, true)
  private val files = HashMap<String, ByteBuffer>()
  private val shadows = ArrayList<Piece>()

  private var exercise: MotionRequest? = null
  private var clip: ExerciseMotionClip? = null
  private var clipPieces: List<Piece> = emptyList()
  private var clipPieceNames: List<String> = emptyList()
  private var look = MotionLook()

  /** The view whose exercise is in the scene. */
  var owner: ExerciseMotionView? = null
    private set
  val views = ArrayList<ExerciseMotionView>()
  val ready: Boolean get() = athlete != null && uploading == null

  private val matrix = FloatArray(16)
  private val matrixB = FloatArray(16)
  private val triple = FloatArray(3)
  private val shadeColor = doubleArrayOf(1.0, 1.0, 1.0, 0.0)

  init {
    scene.indirectLight = ambientLight
    scene.addEntity(keyLight)
  }

  // ---- Loading

  /** Reads what is still missing for an exercise and then puts it on the stage for [view]. */
  fun load(view: ExerciseMotionView, next: MotionRequest, isWanted: () -> Boolean, onError: (Throwable) -> Unit) {
    val needsAthlete = next.bodyModel !in athletes
    val known = files.keys.toSet()
    val built = pieces.keys.toSet()
    FilamentStudio.ioExecutor.execute {
      try {
        val motions = motionData.get() ?: FilamentStudio.readAsset(context, "$ASSETS/motions.bin").also {
          motionData = SoftReference(it)
        }
        val newClip = ExerciseMotionClip(motions, next.offset, next.joints.size, next.timeline.isLoop)
        val names = newClip.props
          .filterNot { "${next.pieces[it.piece]}#${it.copy}" in built }
          .map { next.pieces[it.piece] }.toSet() + setOf("soft_floor", "soft_shadow")
        val newFiles = names.filterNot { it in known }.associateWith {
          FilamentStudio.readAsset(context, "$ASSETS/gym/$it.glb")
        }
        val athleteFile =
          if (needsAthlete) FilamentStudio.readAsset(context, "$ASSETS/athlete_${next.bodyModel}.glb") else null
        FilamentStudio.handler.post {
          if (!isWanted()) return@post
          try {
            files.putAll(newFiles)
            install(view, next, newClip, athleteFile)
          } catch (t: Throwable) {
            onError(t)
          }
        }
      } catch (t: Throwable) {
        FilamentStudio.handler.post { if (isWanted()) onError(t) }
      }
    }
  }

  private fun install(view: ExerciseMotionView, next: MotionRequest, newClip: ExerciseMotionClip, athleteFile: ByteBuffer?) {
    // The equipment of the previous exercise leaves the picture
    for (piece in pieces.values) hide(piece)
    clipPieces = emptyList()

    val names = newClip.props.map { next.pieces[it.piece] }
    val placed = newClip.props.mapIndexed { i, p -> piece("${names[i]}#${p.copy}", names[i]) }
    clip = newClip
    exercise = next
    clipPieceNames = names
    clipPieces = placed
    placed.forEach(::show)
    tidy()
    owner = view

    var body = athletes[next.bodyModel]
    // Another body that is still being prepared is not wanted any more
    uploading?.let { if (it !== body) discard(it) }
    val isNew = body == null
    if (body == null) {
      body = readAthlete(
        next,
        athleteFile ?: FilamentStudio.readAsset(context, "$ASSETS/athlete_${next.bodyModel}.glb"),
      )
      athletes[next.bodyModel] = body
    }
    if (athlete !== body) {
      athlete?.let(::hide)
      athlete = body
    }
    if (isNew) {
      if (athleteLoader.asyncBeginLoad(body.asset)) {
        uploading = body
      } else {
        athleteLoader.loadResources(body.asset)
      }
      body.asset.releaseSourceData()
    }
    if (uploading == null) dress(body)
    view.onStage(next)
    if (uploading == null) view.onReady()
  }

  private fun readAthlete(next: MotionRequest, file: ByteBuffer): Athlete {
    val asset = studio.assets.createAsset(file) ?: error("The ${next.bodyModel} athlete could not be read")
    val tm = engine.transformManager
    val joints = IntArray(next.joints.size) { asset.getFirstEntityByName(next.joints[it]) }
    val rest = Array(joints.size) { i ->
      FloatArray(16).also { m ->
        if (joints[i] != 0 && tm.hasComponent(joints[i])) tm.getTransform(tm.getInstance(joints[i]), m) else joints[i] = 0
      }
    }
    // Muscles move far away from the standing rest pose, whose size is all the engine knows.
    val rm = engine.renderableManager
    for (entity in asset.renderableEntities) {
      if (rm.hasComponent(entity)) rm.setCulling(rm.getInstance(entity), false)
    }
    val entityOf = { name: String -> joints.getOrElse(next.joints.indexOf(name)) { 0 } }
    return Athlete(asset, joints, rest, BODY_SHADOWS.map { entityOf(it.from) to entityOf(it.to) })
  }

  /** Hands the pictures of a new body to the graphics chip bit by bit; true while there is more. */
  fun stepUpload(): Boolean {
    val body = uploading ?: return false
    try {
      athleteLoader.asyncUpdateLoad()
      while (body.asset.popRenderables(uploadQueue) > 0) {
        // The whole body appears at once when it is finished.
      }
      if (athleteLoader.asyncGetLoadProgress() < 1.0f) return true
      uploading = null
      dress(body)
      owner?.onReady()
    } catch (t: Throwable) {
      discard(body)
      throw t
    }
    return false
  }

  private fun discard(body: Athlete) {
    if (uploading === body) {
      athleteLoader.asyncCancelLoad()
      athleteLoader.evictResourceData()
      uploading = null
    }
    hide(body)
    if (athlete === body) athlete = null
    athletes.values.remove(body)
    studio.assets.destroyAsset(body.asset)
  }

  /** The file contains shoes and bare feet; only one of them is in the picture. */
  private fun dress(body: Athlete) {
    if (!body.shown) scene.addEntities(body.asset.entities)
    body.shown = true
    val barefoot = exercise?.barefoot == true
    val shoes = body.asset.getFirstEntityByName("shoes")
    val feet = body.asset.getFirstEntityByName("feet")
    if (shoes == 0 || feet == 0) return
    scene.remove(if (barefoot) shoes else feet)
    if (!scene.hasEntity(if (barefoot) feet else shoes)) scene.addEntity(if (barefoot) feet else shoes)
  }

  private fun hide(body: Athlete) {
    if (body.shown) scene.removeEntities(body.asset.entities)
    body.shown = false
  }

  private fun piece(key: String, file: String): Piece {
    pieces[key]?.let { return it }
    val bytes = files[file] ?: FilamentStudio.readAsset(context, "$ASSETS/gym/$file.glb")
    val asset = studio.assets.createAsset(bytes.duplicate().apply { rewind() })
      ?: error("Equipment $file could not be read")
    pieceLoader.loadResources(asset)
    pieceLoader.evictResourceData()
    asset.releaseSourceData()
    return Piece(asset, asset.instance?.materialInstances?.firstOrNull()).also { pieces[key] = it }
  }

  /** Gives back the files, and equipment that has not been used for a long time. */
  private fun tidy() {
    files.keys.retainAll(setOf("soft_floor", "soft_shadow"))
    var extra = pieces.size - MOST_PIECES
    val all = pieces.entries.iterator()
    while (extra > 0 && all.hasNext()) {
      val (key, piece) = all.next()
      if (piece.shown || key.startsWith("soft_")) continue
      all.remove()
      studio.assets.destroyAsset(piece.asset)
      extra--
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

  /** Another view takes over when the one on the stage closes. */
  fun leave(view: ExerciseMotionView) {
    views.remove(view)
    if (owner !== view) return
    owner = null
    views.lastOrNull { it.wantsStage }?.enter()
  }

  private fun close() {
    uploading?.let(::discard)
    for (body in athletes.values) {
      hide(body)
      studio.assets.destroyAsset(body.asset)
    }
    athletes.clear()
    for (piece in pieces.values) {
      hide(piece)
      studio.assets.destroyAsset(piece.asset)
    }
    pieces.clear()
    shadows.clear()
    files.clear()
    scene.remove(keyLight)
    engine.destroyEntity(keyLight)
    engine.entityManager.destroy(keyLight)
    scene.indirectLight = null
    engine.destroyIndirectLight(ambientLight)
    athleteLoader.evictResourceData()
    athleteLoader.destroy()
    pieceLoader.evictResourceData()
    pieceLoader.destroy()
    engine.destroyScene(scene)
  }

  // ---- Colours, floor and movement

  fun paint(look: MotionLook) {
    this.look = look
    val exercise = exercise ?: return
    athlete?.asset?.instance?.let { instance ->
      // Shoes, eyes and hair keep the colours of their pictures.
      FilamentStudio.paint(instance) { name ->
        look.materials[name] ?: if (name.startsWith("prop_")) null else look.materials["body_mat_base"]
      }
    }
    val disc = piece("soft_floor", "soft_floor")
    show(disc)
    val reach = max(exercise.box[3], exercise.box[5]) * 1.25f + 0.55f
    placeDisc(disc, exercise.box[0], -0.004f, exercise.box[2], reach, reach, look.floor)
    setDrawOrder(disc, 2)
  }

  fun pose(position: Double) {
    val exercise = exercise ?: return
    val clip = clip ?: return
    val body = athlete ?: return
    clip.seek(exercise.timeline.phaseAt(position))

    val tm = engine.transformManager
    // Places of the whole body are worked out once, not again after every joint.
    tm.openLocalTransformTransaction()
    try {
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
    } finally {
      tm.commitLocalTransformTransaction()
    }
    body.asset.instance?.animator?.updateBoneMatrices()
    layShadows(exercise, body)
  }

  /** A wall would hide the athlete when looked at from behind. */
  fun clearSight(eyeX: Double, eyeY: Double, eyeZ: Double) {
    for (i in clipPieces.indices) {
      if (!clipPieceNames[i].startsWith("wall")) continue
      val m = clipPieces[i].place
      val inFront = (eyeX - m[12]) * m[8] + (eyeY - m[13]) * m[9] + (eyeZ - m[14]) * m[10]
      if (inFront > 0) show(clipPieces[i]) else hide(clipPieces[i])
    }
  }

  private fun layShadows(exercise: MotionRequest, body: Athlete) {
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
    shadeColor[3] = (strength * look.shadowStrength).coerceIn(0f, 1f).toDouble()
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
}

/**
 * Plays one exercise as a real 3D scene: the rigged athlete, the equipment, soft contact shadows and
 * a camera that can be turned freely. The movement itself comes from [ExerciseMotionClip]; Dart
 * chooses the exercise, the athlete and the colours, shows the controls and passes on touches.
 */
internal class ExerciseMotionView(
  context: Context,
  messenger: BinaryMessenger,
  target: TextureRegistry.SurfaceProducer,
) : StudioView(context, messenger, target) {

  private companion object {
    const val MIN_ZOOM = 0.70f
    const val MAX_ZOOM = 3.40f
    const val FRAME_MARGIN = 1.06
    const val PROGRESS_INTERVAL_S = 0.05
  }

  private lateinit var stage: MotionStage
  private var wanted: MotionRequest? = null
  private var exercise: MotionRequest? = null
  private var loadGeneration = 0
  private var loaded = false
  private var failed = false
  private val look = MotionLook()

  // Clock
  private var position = 0.0
  private var speed = 1.0
  private var playing = true
  private var sinceProgress = 0.0
  private var poseDirty = true

  // Camera
  private val framing = OrbitFraming()
  private var aimed = false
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

  val wantsStage: Boolean get() = active && !closed && wanted != null
  private val onStage: Boolean get() = stage.owner === this

  override fun onOpen(params: Map<String, Any?>) {
    stage = MotionStage.of(context, studio)
    stage.views.add(this)
    filamentView.scene = stage.scene
    ambientLight = stage.ambientLight
    keyLight = stage.keyLight
    updateState(params)
  }

  override fun onClose() {
    loadGeneration++
    stage.leave(this)
  }

  override fun onActive() {
    if (!onStage) enter()
  }

  override fun onAspect() {
    aimed = false
  }

  /** Brings the exercise of this view (back) onto the stage. */
  fun enter() {
    val next = wanted ?: return
    val generation = ++loadGeneration
    failed = false
    stage.load(
      this,
      next,
      isWanted = { !closed && generation == loadGeneration },
      onError = {
        loaded = false
        failed = true
        fail(it, "Failed to load the 3D demonstration")
      },
    )
  }

  /** The stage shows this exercise from now on, though the athlete may still be on the way. */
  fun onStage(next: MotionRequest) {
    if (exercise == null) {
      yawDeg = next.yaw
      pitchDeg = next.pitch
    }
    if (exercise?.key != next.key) resetCamera(next.yaw, next.pitch)
    exercise = next
    aimed = false
    showBackdrop()
    wake()
  }

  fun onReady() {
    loaded = true
    stage.paint(look)
    poseDirty = true
    aimed = false
    redraw()
    tell("onModelLoaded", mapOf("exercise" to exercise?.key, "bodyModel" to exercise?.bodyModel))
  }

  // ---- State from Dart

  private fun updateState(params: Map<String, Any?>) {
    (params["backgroundColor"] as? Number)?.toInt()?.let(::setBackground)
    FilamentStudio.parseMaterialColors(params["materials"])?.let { look.materials = it }
    (params["floorColor"] as? DoubleArray)?.let { if (it.size == 4) look.floor = it }
    (params["shadowStrength"] as? Number)?.let { look.shadowStrength = it.toFloat() }
    (params["speed"] as? Number)?.let { speed = it.toDouble().coerceIn(0.05, 4.0) }
    (params["playing"] as? Boolean)?.let { playing = it }

    val next = parseRequest(params)
    val now = wanted
    if (next != null && (now == null || now.key != next.key || now.bodyModel != next.bodyModel || failed)) {
      if (now != null && now.key != next.key) position = 0.0
      wanted = next
      loaded = false
      enter()
    } else if (loaded && onStage) {
      stage.paint(look)
      poseDirty = true
    }
    redraw()
  }

  private fun parseRequest(params: Map<String, Any?>): MotionRequest? {
    val key = params["exercise"] as? String ?: return null
    val offset = (params["offset"] as? Number)?.toInt() ?: return null
    val box = (params["box"] as? DoubleArray)?.takeIf { it.size == 6 } ?: return null
    val boxes = params["pieceBoxes"] as? Map<*, *>
    return MotionRequest(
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
      }?.toMap() ?: emptyMap(),
    )
  }

  // ---- Loop

  override fun step(dt: Double): Boolean {
    val waiting = onStage && stage.stepUpload()
    if (!active || !loaded || !onStage) return waiting
    if (playing) stepClock(dt)
    val moving = stepCamera(dt.toFloat())
    if (poseDirty) {
      poseDirty = false
      stage.pose(position)
    }
    if (!aimed) aimCamera()
    return waiting || playing || moving
  }

  private fun stepClock(dt: Double) {
    val timeline = exercise?.timeline ?: return
    position += dt * speed / timeline.seconds
    if (position >= 1.0) position -= floor(position)
    poseDirty = true
    redraw()
    sinceProgress += dt
    if (sinceProgress >= PROGRESS_INTERVAL_S) reportProgress()
  }

  private fun reportProgress() {
    sinceProgress = 0.0
    tell("onProgress", position)
  }

  // ---- Camera

  private fun resetCamera(yaw: Float, pitch: Float) {
    targetYawDeg = yaw
    targetPitchDeg = pitch
    targetZoomFactor = 1f
    targetPanX = 0f
    targetPanY = 0f
    redraw()
  }

  private fun stepCamera(dt: Float): Boolean {
    val alpha = 1f - exp(-9f * dt)
    val turn = ((targetYawDeg - yawDeg + 540f) % 360f + 360f) % 360f - 180f
    val moving = abs(turn) > 0.02f || abs(targetPitchDeg - pitchDeg) > 0.02f ||
      abs(targetZoomFactor - zoomFactor) > 0.0005f ||
      abs(targetPanX - panX) > 0.0005f || abs(targetPanY - panY) > 0.0005f
    if (!moving) return false
    yawDeg += turn * alpha
    pitchDeg += (targetPitchDeg - pitchDeg) * alpha
    zoomFactor += (targetZoomFactor - zoomFactor) * alpha
    panX += (targetPanX - panX) * alpha
    panY += (targetPanY - panY) * alpha
    aimed = false
    redraw()
    return true
  }

  private fun aimCamera() {
    val box = exercise?.box ?: return
    aimed = true
    framing.fit(box, yawDeg.toDouble(), pitchDeg.toDouble(), FilamentStudio.FOV_Y_DEG, viewAspect, FRAME_MARGIN)
    val axes = framing.axes
    val distance = framing.distance / zoomFactor
    val at = DoubleArray(3) { framing.target[it] + panX * axes[it] + panY * axes[3 + it] }
    val eye = DoubleArray(3) { at[it] + distance * axes[6 + it] }
    camera.lookAt(eye[0], eye[1], eye[2], at[0], at[1], at[2], 0.0, 1.0, 0.0)
    FilamentStudio.turnLight(engine, ambientLight, keyLight, yawDeg * PI / 180, pitchDeg * PI / 180)
    stage.clearSight(eye[0], eye[1], eye[2])
  }

  /** Touches arrive as shares of the height of the view. */
  private fun turn(dx: Float, dy: Float) {
    targetYawDeg -= dx * 240f
    targetPitchDeg = (targetPitchDeg + dy * 160f).coerceIn(-12f, 72f)
    yawDeg = targetYawDeg
    pitchDeg = targetPitchDeg
    aimed = false
    redraw()
  }

  /** Two fingers: closer or further, and to the side; the latter is only useful when zoomed in. */
  private fun zoomAndMove(scale: Float, dx: Float, dy: Float) {
    targetZoomFactor = (targetZoomFactor * scale).coerceIn(MIN_ZOOM, MAX_ZOOM)
    zoomFactor = targetZoomFactor
    val box = exercise?.box ?: return
    val worldPerHeight = (2 * framing.distance / zoomFactor * tan(FilamentStudio.FOV_Y_DEG * PI / 360)).toFloat()
    val limit = max(0.25f, max(box[3], max(box[4], box[5])))
    targetPanX = (targetPanX - dx * worldPerHeight).coerceIn(-limit, limit)
    targetPanY = (targetPanY + dy * worldPerHeight).coerceIn(-limit, limit)
    panX = targetPanX
    panY = targetPanY
    aimed = false
    redraw()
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

      "setPlaying" -> {
        playing = arguments == true
        reportProgress()
      }

      "setSpeed" -> speed = ((arguments as? Number)?.toDouble() ?: 1.0).coerceIn(0.05, 4.0)
      "setActive" -> changeActive(arguments == true)
      "seek" -> {
        position = ((arguments as? Number)?.toDouble() ?: 0.0).coerceIn(0.0, 1.0)
        poseDirty = true
        redraw()
      }

      "setCamera" -> resetCamera(
        number("yaw") ?: exercise?.yaw ?: 0f,
        number("pitch") ?: exercise?.pitch ?: 0f,
      )

      "turn" -> turn(number("dx") ?: 0f, number("dy") ?: 0f)
      "zoom" -> zoomAndMove(number("scale") ?: 1f, number("dx") ?: 0f, number("dy") ?: 0f)
    }
  }
}
