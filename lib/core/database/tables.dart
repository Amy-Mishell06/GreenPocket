import 'package:drift/drift.dart';

/// Columnas de control para la sincronización con Supabase (ADR-001).
/// - `createdAt` / `updatedAt`: last-write-wins al resolver conflictos.
/// - `deletedAt`: borrado lógico (nunca se borra una fila que ya se subió).
/// - `isSynced`: false = cambio local pendiente de subir.
mixin SyncColumns on Table {
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  BoolColumn get isSynced => boolean().withDefault(const Constant(false))();
}

/// Ciclo de presupuesto (semanal, quincenal o mensual).
@DataClassName('CycleRow')
class BudgetCycles extends Table with SyncColumns {
  /// UUID v4 generado en el cliente.
  TextColumn get id => text()();

  /// Presupuesto total del ciclo, en centavos.
  IntColumn get budgetCents => integer()();
  DateTimeColumn get startDate => dateTime()();
  DateTimeColumn get endDate => dateTime()();

  /// soft | express | weekend (ver CompensationMode).
  TextColumn get compensationMode =>
      text().withDefault(const Constant('soft'))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Gasto registrado (manual, voz u OCR).
@DataClassName('ExpenseRow')
class Expenses extends Table with SyncColumns {
  TextColumn get id => text()();
  TextColumn get cycleId => text().references(BudgetCycles, #id)();

  /// Monto en centavos (evita errores de redondeo con double).
  IntColumn get amountCents => integer()();

  /// Clave de ExpenseCategory (food, transport, ...).
  TextColumn get category => text()();
  TextColumn get description => text().withDefault(const Constant(''))();

  /// manual | voice | ocr
  TextColumn get source => text().withDefault(const Constant('manual'))();
  DateTimeColumn get spentAt => dateTime()();

  /// Ubicación opcional (Zonas de Fuga).
  RealColumn get latitude => real().nullable()();
  RealColumn get longitude => real().nullable()();

  /// true si este gasto hizo que el día superara la cuota segura.
  BoolColumn get brokeMargin => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Ubicación donde el usuario rompe su margen repetidamente.
@DataClassName('LeakZoneRow')
class LeakZones extends Table with SyncColumns {
  TextColumn get id => text()();
  RealColumn get latitude => real()();
  RealColumn get longitude => real()();
  RealColumn get radiusMeters => real().withDefault(const Constant(100))();
  IntColumn get hitCount => integer().withDefault(const Constant(0))();
  DateTimeColumn get lastHitAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}