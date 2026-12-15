import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/constants/traffic_thresholds.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/database/daos/leak_zones_dao.dart';
import '../../../../core/session/owner_scope.dart';
import '../../../../core/utils/geo_utils.dart';
import '../../domain/entities/leak_zone.dart';
import '../../domain/repositories/i_leak_zone_repository.dart';
import '../models/leak_zone_model.dart';

/// Zonas de Fuga de la cuenta con sesión ([OwnerScope], A8).
class LeakZoneRepositoryImpl implements ILeakZoneRepository {
  final LeakZonesDao _dao;
  final Uuid _uuid;
  final OwnerScope _scope;

  LeakZoneRepositoryImpl(
    this._dao, {
    Uuid uuid = const Uuid(),
    OwnerScope? scope,
  }) : _uuid = uuid,
       _scope = scope ?? OwnerScope();

  @override
  Stream<List<LeakZone>> watchZones() => _scope.watch(
    (ownerId) => _dao
        .watchAll(ownerId: ownerId)
        .map((rows) => rows.map((r) => r.toEntity()).toList()),
  );

  @override
  Future<List<LeakZone>> getZones() async =>
      (await _dao.getAll(ownerId: _scope.ownerId))
          .map((r) => r.toEntity())
          .toList();

  @override
  Future<LeakZone> createZone(GeoPoint center, int hitCount) async {
    final now = DateTime.now();
    final zone = LeakZone(
      id: _uuid.v4(),
      latitude: center.latitude,
      longitude: center.longitude,
      radiusMeters: TrafficThresholds.leakZoneRadiusMeters,
      hitCount: hitCount,
      lastHitAt: now,
    );
    await _dao.upsert(LeakZonesCompanion.insert(
      id: zone.id,
      latitude: zone.latitude,
      longitude: zone.longitude,
      radiusMeters: Value(zone.radiusMeters),
      hitCount: Value(zone.hitCount),
      lastHitAt: now,
      createdAt: Value(now),
      updatedAt: Value(now),
      isSynced: const Value(false),
      ownerId: Value(_scope.ownerId),
    ));
    return zone;
  }

  @override
  Future<LeakZone> registerHit(LeakZone zone) async {
    final now = DateTime.now();
    final updated = LeakZone(
      id: zone.id,
      latitude: zone.latitude,
      longitude: zone.longitude,
      radiusMeters: zone.radiusMeters,
      hitCount: zone.hitCount + 1,
      lastHitAt: now,
    );
    await _dao.upsert(LeakZonesCompanion(
      id: Value(updated.id),
      latitude: Value(updated.latitude),
      longitude: Value(updated.longitude),
      radiusMeters: Value(updated.radiusMeters),
      hitCount: Value(updated.hitCount),
      lastHitAt: Value(now),
      updatedAt: Value(now),
      isSynced: const Value(false),
    ));
    return updated;
  }
}