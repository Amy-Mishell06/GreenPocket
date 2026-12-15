import 'package:supabase_flutter/supabase_flutter.dart';

/// El servidor rechazó las filas (una restricción, RLS…). Reintentarlas igual
/// no sirve; otros errores (sin internet, tiempo agotado) sí se reintentan.
class SyncRejected implements Exception {
  final String message;
  const SyncRejected(this.message);

  @override
  String toString() => 'SyncRejected: $message';
}

/// Lo que el SyncWorker necesita del servidor (en pruebas, un falso).
abstract class ISyncRemote {
  /// Sube filas con `upsert(onConflict: 'id')`. Lanza [SyncRejected] si el
  /// servidor no las acepta.
  Future<void> upsert(String table, List<Map<String, dynamic>> rows);

  /// Filas con `updated_at` posterior a [since] (todas si es null), en orden
  /// de `updated_at` y luego `id`.
  Future<List<Map<String, dynamic>>> fetchChanges(
    String table, {
    String? since,
    required int offset,
    required int limit,
  });
}

class SupabaseSyncRemote implements ISyncRemote {
  final SupabaseClient _client;
  SupabaseSyncRemote(this._client);

  @override
  Future<void> upsert(String table, List<Map<String, dynamic>> rows) async {
    try {
      await _client.from(table).upsert(rows, onConflict: 'id');
    } on PostgrestException catch (e) {
      throw SyncRejected('${e.code ?? ''} ${e.message}'.trim());
    }
  }

  @override
  Future<List<Map<String, dynamic>>> fetchChanges(
    String table, {
    String? since,
    required int offset,
    required int limit,
  }) async {
    var query = _client.from(table).select();
    if (since != null) query = query.gt('updated_at', since);
    try {
      return await query
          .order('updated_at', ascending: true)
          .order('id', ascending: true)
          .range(offset, offset + limit - 1);
    } on PostgrestException catch (e) {
      throw SyncRejected('${e.code ?? ''} ${e.message}'.trim());
    }
  }
}
