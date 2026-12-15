import 'package:drift/drift.dart';

/// Filtro por dueño de la fila (A8): cada cuenta ve solo sus datos.
/// `null` = datos creados sin cuenta (modo invitado).
Expression<bool> ownedBy(GeneratedColumn<String> column, String? ownerId) =>
    ownerId == null ? column.isNull() : column.equals(ownerId);