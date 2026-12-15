import 'dart:async';

import 'owner_scope.dart';

/// Une la sesión con los datos locales (A8):
/// - al iniciar sesión, lo registrado sin cuenta pasa a esa cuenta;
/// - al cerrar sesión, la app vuelve a mostrar solo los datos sin cuenta.
class OwnerSession {
  final OwnerScope scope;
  final Future<void> Function(String ownerId) claimGuestData;

  StreamSubscription<String?>? _sub;

  OwnerSession({required this.scope, required this.claimGuestData});

  /// [initial]: cuenta con sesión al abrir la app (o null).
  /// [changes]: id de la cuenta cada vez que se inicia o cierra sesión.
  Future<void> start({
    required String? initial,
    required Stream<String?> changes,
  }) async {
    await _apply(initial);
    _sub ??= changes.listen((ownerId) => _apply(ownerId));
  }

  Future<void> _apply(String? ownerId) async {
    if (ownerId != null) await claimGuestData(ownerId);
    scope.value = ownerId;
  }

  Future<void> dispose() async => _sub?.cancel();
}