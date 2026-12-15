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

/// Compromiso fijo de un ciclo (suscripción, pasaje…), apartado al iniciar (v3).
@DataClassName('CommitmentRow')
class CycleCommitments extends Table with SyncColumns {
  TextColumn get id => text()();
  TextColumn get cycleId => text().references(BudgetCycles, #id)();
  TextColumn get title => text()();

  /// Monto del ciclo (frecuencia once) o de cada vez que se paga, en centavos.
  IntColumn get amountCents => integer()();

  /// Se mantiene para filas y respaldos viejos: true = [frequency] daily.
  BoolColumn get isDaily => boolean().withDefault(const Constant(false))();

  /// once | daily | weekdays | weekly | perWeek (v7, C9, ver
  /// CommitmentFrequency).
  TextColumn get frequency => text().withDefault(const Constant('once'))();

  /// Días por semana cuando [frequency] es perWeek (v7, C9).
  IntColumn get timesPerWeek => integer().withDefault(const Constant(3))();

  /// Ícono del catálogo (spotify, netflix, bus…); null = genérico.
  TextColumn get iconKey => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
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

  /// student | professional | freelance (ver UserProfile). Null en ciclos
  /// creados antes de la versión 2 del esquema.
  TextColumn get profile => text().nullable()();

  /// Total apartado para compromisos fijos, en centavos (v3). Se calcula al
  /// crear el ciclo a partir de [CycleCommitments].
  IntColumn get reservedCents => integer().withDefault(const Constant(0))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();

  /// Cuenta dueña de la fila (v5, A8). Null = datos sin cuenta (invitado).
  TextColumn get ownerId => text().nullable()();

  /// savings | nextDays (v6, A6, ver LeftoverMode): destino de lo que
  /// sobra cada día. Los ciclos anteriores quedan en savings.
  TextColumn get leftoverMode =>
      text().withDefault(const Constant('savings'))();

  /// Meta de ahorro apartada al inicio, en centavos (v7, A7).
  IntColumn get savingsGoalCents =>
      integer().withDefault(const Constant(0))();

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

  /// expense | income (v4, A5). Un ingreso suma al dinero disponible.
  TextColumn get kind => text().withDefault(const Constant('expense'))();

  /// Cuenta dueña de la fila (v5, A8). Null = datos sin cuenta (invitado).
  TextColumn get ownerId => text().nullable()();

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

  /// Cuenta dueña de la fila (v5, A8). Null = datos sin cuenta (invitado).
  TextColumn get ownerId => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}