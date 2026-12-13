import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/design_system.dart';
import '../../domain/entities/traffic_status.dart';

/// Une el estado de dominio (Dart puro) con los colores del sistema de diseño.
extension TrafficStatusUi on TrafficStatus {
  FinancialStatus get _ui => switch (this) {
        TrafficStatus.green => FinancialStatus.green,
        TrafficStatus.yellow => FinancialStatus.yellow,
        TrafficStatus.red => FinancialStatus.red,
      };

  Color get background => _ui.background;
  Color get accent => _ui.accent;
}