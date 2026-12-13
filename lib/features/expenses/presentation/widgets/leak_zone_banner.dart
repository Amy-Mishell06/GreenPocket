import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/design_system.dart';
import '../../domain/entities/leak_zone.dart';

/// Alerta preventiva: el usuario está en una Zona de Fuga (Innovación 3).
class LeakZoneBanner extends StatelessWidget {
  final LeakZone zone;

  const LeakZoneBanner({super.key, required this.zone});

  @override
  Widget build(BuildContext context) {
    return NeoCard(
      backgroundColor: AppColors.statusRedBg,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: AppColors.inkBorder, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Estás en una Zona de Fuga',
                    style: AppTextStyles.button),
                Text(
                  'Aquí rompiste tu margen ${zone.hitCount} veces. '
                  'Piénsalo dos veces antes de comprar.',
                  style: AppTextStyles.label.copyWith(color: AppColors.inkBorder),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}