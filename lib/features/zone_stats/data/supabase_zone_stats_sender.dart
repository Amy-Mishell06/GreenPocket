import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/zone_total.dart';

/// Envía los totales con la función `submit_zone_totals` de Supabase (C13).
/// La función exige sesión y acepta hasta 200 filas por llamada.
class SupabaseZoneStatsSender implements IZoneStatsSender {
  final SupabaseClient _client;

  static const int _batch = 200;

  SupabaseZoneStatsSender(this._client);

  @override
  Future<int> submit(List<ZoneTotal> totals) async {
    var saved = 0;
    for (var i = 0; i < totals.length; i += _batch) {
      final chunk = totals.sublist(
        i,
        i + _batch > totals.length ? totals.length : i + _batch,
      );
      final result = await _client.rpc<dynamic>(
        'submit_zone_totals',
        params: {'reports': [for (final t in chunk) t.toJson()]},
      );
      if (result is int) saved += result;
    }
    return saved;
  }
}
