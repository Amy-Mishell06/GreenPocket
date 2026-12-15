import 'package:material_ui/material_ui.dart';

import '../app_colors.dart';
import '../app_text_styles.dart';

/// Píldora seleccionable neo-brutalista (categorías, modos, atajos).
class NeoChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;
  /// null = AppColors.statusGreenAccent de la paleta activa (claro u oscuro).
  final Color? selectedColor;

  const NeoChip({
    super.key,
    required this.label,
    required this.selected,
    this.onTap,
    this.icon,
    this.selectedColor,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: selected
                ? selectedColor ?? AppColors.statusGreenAccent
                : AppColors.surfaceCard,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: AppColors.inkBorder, width: 2),
            boxShadow: selected
                ? null
                : [
                    BoxShadow(
                      color: AppColors.inkBorder,
                      offset: Offset(2, 2),
                      blurRadius: 0,
                    ),
                  ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: AppColors.inkBorder),
                const SizedBox(width: 6),
              ],
              Text(label, style: AppTextStyles.button.copyWith(fontSize: 13)),
            ],
          ),
        ),
      ),
    );
  }
}