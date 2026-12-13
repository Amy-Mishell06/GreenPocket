import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables.dart';

part 'leak_zones_dao.g.dart';

@DriftAccessor(tables: [LeakZones])
class LeakZonesDao extends DatabaseAccessor<AppDatabase>
    with _$LeakZonesDaoMixin {
  LeakZonesDao(super.attachedDatabase);

  Stream<List<LeakZoneRow>> watchAll() =>
      (select(leakZones)..where((z) => z.deletedAt.isNull())).watch();

  Future<List<LeakZoneRow>> getAll() =>
      (select(leakZones)..where((z) => z.deletedAt.isNull())).get();

  Future<void> upsert(LeakZonesCompanion zone) =>
      into(leakZones).insertOnConflictUpdate(zone);

  // ---- Para la sincronización con Supabase (pendiente, ver docs/04) ----

  Future<List<LeakZoneRow>> getUnsynced() =>
      (select(leakZones)..where((z) => z.isSynced.equals(false))).get();

  Future<void> markSynced(List<String> ids) =>
      (update(leakZones)..where((z) => z.id.isIn(ids)))
          .write(const LeakZonesCompanion(isSynced: Value(true)));
}