import 'package:material_ui/material_ui.dart';

import 'design_system.dart';

/// Pantalla temporal para probar el sistema de diseño.
/// Cuando exista la pantalla real (con TrafficEngineProvider), se puede borrar.
class DesignPreviewScreen extends StatefulWidget {
  const DesignPreviewScreen({super.key});

  @override
  State<DesignPreviewScreen> createState() => _DesignPreviewScreenState();
}

class _DesignPreviewScreenState extends State<DesignPreviewScreen> {
  FinancialStatus _status = FinancialStatus.green;

  void _nextStatus() {
    setState(() {
      final values = FinancialStatus.values;
      _status = values[(_status.index + 1) % values.length];
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('GreenPocket')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            // Hero Card: estado + disponible seguro hoy
            NeoCard(
              backgroundColor: _status.background,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _StatusPill(status: _status),
                  const SizedBox(height: 14),
                  Text('Disponible seguro hoy', style: AppTextStyles.label),
                  const SizedBox(height: 4),
                  Text('\$12.50', style: AppTextStyles.heroAmount),
                  const SizedBox(height: 4),
                  Text('Quedan 9 días del ciclo', style: AppTextStyles.body),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Tarjeta del Colchón Verde
            NeoCard(
              backgroundColor: AppColors.cushionPurple,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Ahorro Base', style: AppTextStyles.title),
                  Text('\$34.00', style: AppTextStyles.amount),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Tarjeta neutra (ejemplo de movimiento)
            NeoCard(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Almuerzo', style: AppTextStyles.body),
                      Text('Hoy, 13:20', style: AppTextStyles.label),
                    ],
                  ),
                  Text('-\$3.25', style: AppTextStyles.amount),
                ],
              ),
            ),
            const SizedBox(height: 28),

            NeoButton(
              label: 'Cambiar estado',
              icon: Icons.sync,
              onPressed: _nextStatus,
            ),
            const SizedBox(height: 16),
            const NeoButton(
              label: 'Botón deshabilitado',
              onPressed: null,
              backgroundColor: AppColors.surfaceCard,
            ),
          ],
        ),
      ),
    );
  }
}

/// Píldora con el nombre del estado y su color de acento.
class _StatusPill extends StatelessWidget {
  final FinancialStatus status;
  const _StatusPill({required this.status});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: status.accent,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.inkBorder, width: 2),
      ),
      child: Text('Estado ${status.label}', style: AppTextStyles.button.copyWith(fontSize: 13)),
    );
  }
}