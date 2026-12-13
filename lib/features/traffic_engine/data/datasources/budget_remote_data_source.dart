// PENDIENTE (Carlos): sincronización con Supabase. Ver docs/04_PENDIENTE_SUPABASE.md
//
// Este contrato define lo que el SyncWorker necesita del lado remoto.
// La app funciona 100 % offline sin implementarlo (ADR-001): Drift es la
// única fuente de verdad y las filas quedan con is_synced = false hasta
// que exista esta implementación.

import '../../../../core/database/app_database.dart';

abstract class BudgetRemoteDataSource {
  /// Sube (upsert) ciclos a la tabla `budget_cycles` de Supabase.
  Future<void> pushCycles(List<CycleRow> cycles);

  /// Descarga ciclos modificados después de [since] (last-write-wins).
  Future<List<CycleRow>> pullCyclesSince(DateTime since);
}