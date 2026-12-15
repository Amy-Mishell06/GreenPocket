import 'package:material_ui/material_ui.dart';

import '../app_colors.dart';

/// Contenedor base neo-brutalista: borde de 2px + sombra sólida desplazada.
/// Usar para Hero Card, banners de compensación y tarjetas de resumen.
class NeoCard extends StatelessWidget {
  final Widget child;
  /// null = AppColors.surfaceCard de la paleta activa (claro u oscuro).
  final Color? backgroundColor;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final double shadowOffset;

  const NeoCard({
    super.key,
    required this.child,
    this.backgroundColor,
    this.padding = const EdgeInsets.all(18),
    this.borderRadius = 20,
    this.shadowOffset = 4,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      // Si cambia el color (Verde → Rojo), la transición es suave.
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor ?? AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: AppColors.inkBorder, width: 2.2),
        boxShadow: [
          BoxShadow(
            color: AppColors.inkBorder,
            offset: Offset(shadowOffset, shadowOffset),
            blurRadius: 0, // Sombra sólida sin difuminado
          ),
        ],
      ),
      child: child,
    );
  }
}