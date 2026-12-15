import 'package:drift/drift.dart';

import '../app_database.dart';
import '../owner_filter.dart';
import '../tables.dart';

part 'leak_zones_dao.g.dart';

@DriftAccessor(tables: [LeakZones])
class LeakZonesDao extends DatabaseAccessor<AppDatabase>
    with _$LeakZonesDaoMixin {
  LeakZonesDao(super.attachedDatabase);

  /// Zonas de [ownerId]; null = datos sin cuenta (A8).
  Stream<List<LeakZoneRow>> watchAll({String? ownerId}) => (select(leakZones)
        ..where((z) => z.deletedAt.isNull() & ownedBy(z.ownerId, ownerId)))
      .watch();

  Future<List<LeakZoneRow>> getAll({String? ownerId}) => (select(leakZones)
        ..where((z) => z.deletedAt.isNull() & ownedBy(z.ownerId, ownerId)))
      .get();

  Future<void> upsert(LeakZonesCompanion zone) =>
      into(leakZones).insertOnConflictUpdate(zone);

  // ---- Para la sincronización con Supabase (SyncWorker, ver docs/04) ----

  Future<List<LeakZoneRow>> getUnsynced() =>
      (select(leakZones)..where((z) => z.isSynced.equals(false))).get();

  Future<void> markSynced(List<String> ids) =>
      (update(leakZones)..where((z) => z.id.isIn(ids)))
          .write(const LeakZonesCompanion(isSynced: Value(true)));
}