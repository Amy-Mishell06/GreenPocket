// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'leak_zones_dao.dart';

// ignore_for_file: type=lint
mixin _$LeakZonesDaoMixin on DatabaseAccessor<AppDatabase> {
  $LeakZonesTable get leakZones => attachedDatabase.leakZones;
  LeakZonesDaoManager get managers => LeakZonesDaoManager(this);
}

class LeakZonesDaoManager {
  final _$LeakZonesDaoMixin _db;
  LeakZonesDaoManager(this._db);
  $$LeakZonesTableTableManager get leakZones =>
      $$LeakZonesTableTableManager(_db.attachedDatabase, _db.leakZones);
}
