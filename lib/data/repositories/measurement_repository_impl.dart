import 'dart:io';

import 'package:drift/drift.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/services/sync_outbox_writer.dart';
import 'package:ironlog/domain/entities/measurement_models.dart';
import 'package:ironlog/domain/repositories/repositories.dart';
import 'package:uuid/uuid.dart';

class MeasurementRepositoryImpl implements MeasurementRepository {
  MeasurementRepositoryImpl(this._db);

  final AppDatabase _db;
  static const _uuid = Uuid();

  @override
  Stream<List<BodyMeasurementEntity>> watchMeasurements() {
    return (_db.select(_db.bodyMeasurements)
          ..orderBy([(t) => OrderingTerm.desc(t.measuredAtMs)]))
        .watch()
        .map((rows) => rows.map(_mapMeasurement).toList());
  }

  @override
  Future<BodyMeasurementEntity> saveMeasurement(
    BodyMeasurementEntity entity,
  ) async {
    if (!entity.hasAnyMetric) {
      throw const ValidationFailure(
        'Enter at least one body measurement value before saving.',
      );
    }

    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final id = entity.id.isEmpty ? _uuid.v4() : entity.id;
    final created = entity.createdAtMs == 0 ? now : entity.createdAtMs;

    await _db
        .into(_db.bodyMeasurements)
        .insertOnConflictUpdate(
          BodyMeasurementsCompanion(
            id: Value(id),
            measuredAtMs: Value(entity.measuredAtMs),
            bodyWeightGrams: Value(entity.bodyWeightGrams),
            bodyFatBasisPoints: Value(entity.bodyFatBasisPoints),
            neckMm: Value(entity.neckMm),
            shouldersMm: Value(entity.shouldersMm),
            chestMm: Value(entity.chestMm),
            leftBicepsMm: Value(entity.leftBicepsMm),
            rightBicepsMm: Value(entity.rightBicepsMm),
            leftForearmMm: Value(entity.leftForearmMm),
            rightForearmMm: Value(entity.rightForearmMm),
            waistMm: Value(entity.waistMm),
            abdomenMm: Value(entity.abdomenMm),
            hipsMm: Value(entity.hipsMm),
            leftThighMm: Value(entity.leftThighMm),
            rightThighMm: Value(entity.rightThighMm),
            leftCalfMm: Value(entity.leftCalfMm),
            rightCalfMm: Value(entity.rightCalfMm),
            notes: Value(entity.notes.trim()),
            createdAtMs: Value(created),
            updatedAtMs: Value(now),
          ),
        );

    // Keep user profile current bodyweight synchronized with the latest measured weight,
    // without touching historical completed workouts' bodyweight snapshots.
    if (entity.bodyWeightGrams != null) {
      final latestBwRow =
          await (_db.select(_db.bodyMeasurements)
                ..where((t) => t.bodyWeightGrams.isNotNull())
                ..orderBy([
                  (t) => OrderingTerm.desc(t.measuredAtMs),
                  (t) => OrderingTerm.desc(t.updatedAtMs),
                ])
                ..limit(1))
              .getSingleOrNull();
      final latestWeight = latestBwRow?.bodyWeightGrams;
      if (latestWeight != null) {
        await (_db.update(_db.userProfiles)
              ..where((t) => t.id.equals(AppDatabase.defaultProfileId)))
            .write(
              UserProfilesCompanion(
                currentWeightGrams: Value(latestWeight),
                updatedAtMs: Value(now),
              ),
            );
      }
    }

    final row = await (_db.select(
      _db.bodyMeasurements,
    )..where((t) => t.id.equals(id))).getSingle();
    final saved = _mapMeasurement(row);
    final measuredLocal = DateTime.fromMillisecondsSinceEpoch(
      saved.measuredAtMs,
      isUtc: true,
    ).toLocal();
    final dateKey =
        '${measuredLocal.year.toString().padLeft(4, '0')}-${measuredLocal.month.toString().padLeft(2, '0')}-${measuredLocal.day.toString().padLeft(2, '0')}';
    await SyncOutboxWriter(_db).enqueueUpsert(
      entityType: 'body_measurement',
      entityId: saved.id,
      payload: SyncOutboxWriter.serializeBodyMeasurement(saved),
      recordUpdatedAtMs: saved.updatedAtMs,
    );
    await SyncOutboxWriter(_db).enqueueUpsert(
      entityType: 'daily_activity',
      entityId: dateKey,
      payload: {
        'dateKey': dateKey,
        'bodyWeightGrams': saved.bodyWeightGrams,
        'notes': saved.notes,
      },
      recordUpdatedAtMs: saved.updatedAtMs,
    );
    return saved;
  }

  @override
  Future<void> deleteMeasurement(String measurementId) async {
    await (_db.delete(
      _db.bodyMeasurements,
    )..where((t) => t.id.equals(measurementId))).go();
    await SyncOutboxWriter(_db).enqueueDelete(
      entityType: 'body_measurement',
      entityId: measurementId,
    );
  }

  @override
  Stream<List<ProgressPhotoEntity>> watchPhotos() {
    return (_db.select(_db.progressPhotos)
          ..orderBy([(t) => OrderingTerm.desc(t.takenAtMs)]))
        .watch()
        .map((rows) => rows.map(_mapPhoto).toList());
  }

  @override
  Future<ProgressPhotoEntity> savePhoto(ProgressPhotoEntity photo) async {
    if (photo.filePath.trim().isEmpty) {
      throw const ValidationFailure('Photo file path is required.');
    }
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final id = photo.id.isEmpty ? _uuid.v4() : photo.id;
    final created = photo.createdAtMs == 0 ? now : photo.createdAtMs;

    await _db
        .into(_db.progressPhotos)
        .insertOnConflictUpdate(
          ProgressPhotosCompanion(
            id: Value(id),
            measurementId: Value(photo.measurementId),
            takenAtMs: Value(photo.takenAtMs),
            poseCategory: Value(photo.poseCategory),
            filePath: Value(photo.filePath),
            notes: Value(photo.notes.trim()),
            createdAtMs: Value(created),
            updatedAtMs: Value(now),
          ),
        );

    final row = await (_db.select(
      _db.progressPhotos,
    )..where((t) => t.id.equals(id))).getSingle();
    return _mapPhoto(row);
  }

  @override
  Future<void> replacePhotoFile({
    required String photoId,
    required String newFilePath,
  }) async {
    final existing = await (_db.select(
      _db.progressPhotos,
    )..where((t) => t.id.equals(photoId))).getSingleOrNull();
    if (existing == null) return;

    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await (_db.update(
      _db.progressPhotos,
    )..where((t) => t.id.equals(photoId))).write(
      ProgressPhotosCompanion(
        filePath: Value(newFilePath),
        updatedAtMs: Value(now),
      ),
    );
    await _safeDeleteLocalFile(existing.filePath);
  }

  @override
  Future<void> deletePhoto(String photoId) async {
    final existing = await (_db.select(
      _db.progressPhotos,
    )..where((t) => t.id.equals(photoId))).getSingleOrNull();
    if (existing == null) return;

    await (_db.delete(
      _db.progressPhotos,
    )..where((t) => t.id.equals(photoId))).go();
    await _safeDeleteLocalFile(existing.filePath);
  }

  Future<void> _safeDeleteLocalFile(String path) async {
    try {
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // File may already be missing on disk; DB cleanup must still succeed.
    }
  }

  BodyMeasurementEntity _mapMeasurement(BodyMeasurement row) {
    return BodyMeasurementEntity(
      id: row.id,
      measuredAtMs: row.measuredAtMs,
      bodyWeightGrams: row.bodyWeightGrams,
      bodyFatBasisPoints: row.bodyFatBasisPoints,
      neckMm: row.neckMm,
      shouldersMm: row.shouldersMm,
      chestMm: row.chestMm,
      leftBicepsMm: row.leftBicepsMm,
      rightBicepsMm: row.rightBicepsMm,
      leftForearmMm: row.leftForearmMm,
      rightForearmMm: row.rightForearmMm,
      waistMm: row.waistMm,
      abdomenMm: row.abdomenMm,
      hipsMm: row.hipsMm,
      leftThighMm: row.leftThighMm,
      rightThighMm: row.rightThighMm,
      leftCalfMm: row.leftCalfMm,
      rightCalfMm: row.rightCalfMm,
      notes: row.notes,
      createdAtMs: row.createdAtMs,
      updatedAtMs: row.updatedAtMs,
    );
  }

  ProgressPhotoEntity _mapPhoto(ProgressPhoto row) {
    return ProgressPhotoEntity(
      id: row.id,
      measurementId: row.measurementId,
      takenAtMs: row.takenAtMs,
      poseCategory: row.poseCategory,
      filePath: row.filePath,
      notes: row.notes,
      createdAtMs: row.createdAtMs,
      updatedAtMs: row.updatedAtMs,
    );
  }
}
