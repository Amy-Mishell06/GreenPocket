import 'dart:async';

import 'package:flutter/foundation.dart';

/// Cuenta con sesión abierta en este teléfono (A8). `null` = sin cuenta.
///
/// Los repositorios la consultan para guardar y leer solo los datos de esa
/// cuenta. Al cambiar (iniciar o cerrar sesión) los streams se rehacen solos.
class OwnerScope extends ValueNotifier<String?> {
  OwnerScope([super.ownerId]);

  String? get ownerId => value;

  /// Stream de [build] para la cuenta actual que se vuelve a crear cada vez
  /// que cambia la cuenta. Así los providers no tienen que enterarse.
  Stream<T> watch<T>(Stream<T> Function(String? ownerId) build) {
    late final StreamController<T> controller;
    StreamSubscription<T>? inner;

    void subscribe() {
      inner?.cancel();
      inner = build(value).listen(controller.add, onError: controller.addError);
    }

    controller = StreamController<T>(
      onListen: () {
        subscribe();
        addListener(subscribe);
      },
      onCancel: () async {
        removeListener(subscribe);
        await inner?.cancel();
      },
    );
    return controller.stream;
  }
}