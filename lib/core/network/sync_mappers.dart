import 'package:drift/drift.dart';

import '../database/app_database.dart';

/// Conversión entre las filas de Drift y las de Supabase (docs/04, sección 4).
///
/// - Nunca se envían `is_synced` ni `owner_id`: no existen en el servidor.
///   `user_id` lo pone Postgres con `auth.uid()`.
/// - `start_date` / `end_date` viajan como `yyyy-MM-dd`; el resto de fechas
///   como ISO-8601 en UTC.
/// - Cada mapa trae siempre las mismas llaves (PostgREST lo exige al subir
///   varias filas a la vez).
class SyncMappers {
  SyncMappers._();

  static String day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static String utc(DateTime d) => d.toUtc().toIso8601String();
  static String? utcOrNull(DateTime? d) => d == null ? null : utc(d);

  static DateTime parseDay(Object? v) {
    final d = DateTime.parse(v as String);
    return DateTime(d.year, d.month, d.day);
  }

  static DateTime parseTime(Object? v) => DateTime.parse(v as String).toLocal();
  static DateTime? parseTimeOrNull(Object? v) =>
      v == null ? null : parseTime(v);

  static int _int(Object? v) => (v as num).toInt();
  static double _double(Object? v) => (v as num).toDouble();
  static double? _doubleOrNull(Object? v) => (v as num?)?.toDouble();

  // ---- budget_cycles ----

  static Map<String, dynamic> cycleToRemote(CycleRow r) => {
    'id': r.id,
    'budget_cents': r.budgetCents,
    'start_date': day(r.startDate),
    'end_date': day(r.endDate),
    'compensation_mode': r.compensationMode,
    'profile': r.profile,
    'reserved_cents': r.reservedCents,
    'leftover_mode': r.leftoverMode,
    'savings_goal_cents': r.savingsGoalCents,
    'is_active': r.isActive,
    'created_at': utc(r.createdAt),
    'updated_at': utc(r.updatedAt),
    'deleted_at': utcOrNull(r.deletedAt),
  };

  static BudgetCyclesCompanion cycleFromRemote(
    Map<String, dynamic> m,
    String ownerId,
  ) => BudgetCyclesCompanion(
    id: Value(m['id'] as String),
    budgetCents: Value(_int(m['budget_cents'])),
    startDate: Value(parseDay(m['start_date'])),
    endDate: Value(parseDay(m['end_date'])),
    compensationMode: Value(m['compensation_mode'] as String? ?? 'soft'),
    profile: Value(m['profile'] as String?),
    reservedCents: Value(_int(m['reserved_cents'] ?? 0)),
    leftoverMode: Value(m['leftover_mode'] as String? ?? 'savings'),
    savingsGoalCents: Value(_int(m['savings_goal_cents'] ?? 0)),
    isActive: Value(m['is_active'] as bool? ?? true),
    ownerId: Value(ownerId),
    createdAt: Value(parseTime(m['created_at'])),
    updatedAt: Value(parseTime(m['updated_at'])),
    deletedAt: Value(parseTimeOrNull(m['deleted_at'])),
    isSynced: const Value(true),
  );

  // ---- cycle_commitments ----

  static Map<String, dynamic> commitmentToRemote(CommitmentRow r) => {
    'id': r.id,
    'cycle_id': r.cycleId,
    'title': r.title,
    'amount_cents': r.amountCents,
    'is_daily': r.isDaily,
    'frequency': r.frequency,
    'times_per_week': r.timesPerWeek,
    'icon_key': r.iconKey,
    'created_at': utc(r.createdAt),
    'updated_at': utc(r.updatedAt),
    'deleted_at': utcOrNull(r.deletedAt),
  };

  static CycleCommitmentsCompanion commitmentFromRemote(
    Map<String, dynamic> m,
  ) => CycleCommitmentsCompanion(
    id: Value(m['id'] as String),
    cycleId: Value(m['cycle_id'] as String),
    title: Value(m['title'] as String),
    amountCents: Value(_int(m['amount_cents'])),
    isDaily: Value(m['is_daily'] as bool? ?? false),
    frequency: Value(m['frequency'] as String? ?? 'once'),
    timesPerWeek: Value(_int(m['times_per_week'] ?? 3)),
    iconKey: Value(m['icon_key'] as String?),
    createdAt: Value(parseTime(m['created_at'])),
    updatedAt: Value(parseTime(m['updated_at'])),
    deletedAt: Value(parseTimeOrNull(m['deleted_at'])),
    isSynced: const Value(true),
  );

  // ---- expenses ----

  static Map<String, dynamic> expenseToRemote(ExpenseRow r) => {
    'id': r.id,
    'cycle_id': r.cycleId,
    'amount_cents': r.amountCents,
    'category': r.category,
    'description': r.description,
    'source': r.source,
    'kind': r.kind,
    'spent_at': utc(r.spentAt),
    'latitude': r.latitude,
    'longitude': r.longitude,
    'broke_margin': r.brokeMargin,
    'created_at': utc(r.createdAt),
    'updated_at': utc(r.updatedAt),
    'deleted_at': utcOrNull(r.deletedAt),
  };

  static ExpensesCompanion expenseFromRemote(
    Map<String, dynamic> m,
    String ownerId,
  ) => ExpensesCompanion(
    id: Value(m['id'] as String),
    cycleId: Value(m['cycle_id'] as String),
    amountCents: Value(_int(m['amount_cents'])),
    category: Value(m['category'] as String),
    description: Value(m['description'] as String? ?? ''),
    source: Value(m['source'] as String? ?? 'manual'),
    kind: Value(m['kind'] as String? ?? 'expense'),
    spentAt: Value(parseTime(m['spent_at'])),
    latitude: Value(_doubleOrNull(m['latitude'])),
    longitude: Value(_doubleOrNull(m['longitude'])),
    brokeMargin: Value(m['broke_margin'] as bool? ?? false),
    ownerId: Value(ownerId),
    createdAt: Value(parseTime(m['created_at'])),
    updatedAt: Value(parseTime(m['updated_at'])),
    deletedAt: Value(parseTimeOrNull(m['deleted_at'])),
    isSynced: const Value(true),
  );

  // ---- leak_zones ----

  static Map<String, dynamic> leakZoneToRemote(LeakZoneRow r) => {
    'id': r.id,
    'latitude': r.latitude,
    'longitude': r.longitude,
    'radius_meters': r.radiusMeters,
    'hit_count': r.hitCount,
    'last_hit_at': utc(r.lastHitAt),
    'created_at': utc(r.createdAt),
    'updated_at': utc(r.updatedAt),
    'deleted_at': utcOrNull(r.deletedAt),
  };

  static LeakZonesCompanion leakZoneFromRemote(
    Map<String, dynamic> m,
    String ownerId,
  ) => LeakZonesCompanion(
    id: Value(m['id'] as String),
    latitude: Value(_double(m['latitude'])),
    longitude: Value(_double(m['longitude'])),
    radiusMeters: Value(_double(m['radius_meters'] ?? 100)),
    hitCount: Value(_int(m['hit_count'] ?? 0)),
    lastHitAt: Value(parseTime(m['last_hit_at'])),
    ownerId: Value(ownerId),
    createdAt: Value(parseTime(m['created_at'])),
    updatedAt: Value(parseTime(m['updated_at'])),
    deletedAt: Value(parseTimeOrNull(m['deleted_at'])),
    isSynced: const Value(true),
  );
}
