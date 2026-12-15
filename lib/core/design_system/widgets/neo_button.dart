import 'package:material_ui/material_ui.dart';

import '../app_colors.dart';
import '../app_text_styles.dart';

/// Botón que se "hunde" como una pieza física al presionarlo.
class NeoButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed; // null = botón deshabilitado
  /// null = AppColors.statusGreenAccent de la paleta activa (claro u oscuro).
  final Color? backgroundColor;
  final IconData? icon;

  /// Alternativa a [icon] para logos (p. ej. el de Google en SVG).
  final Widget? leading;

  const NeoButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.backgroundColor,
    this.icon,
    this.leading,
  });

  @override
  State<NeoButton> createState() => _NeoButtonState();
}

class _NeoButtonState extends State<NeoButton> {
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null;

  void _setPressed(bool value) {
    if (!_enabled || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final double shadow = _pressed ? 1 : 4; // sombra 4 → 1
    final double shift = _pressed ? 3 : 0;  // se mueve 3px

    return Semantics(
      button: true,
      enabled: _enabled,
      child: GestureDetector(
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: widget.onPressed,
        child: Opacity(
          opacity: _enabled ? 1 : 0.5,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 90),
            curve: Curves.easeOut,
            transform: Matrix4.translationValues(shift, shift, 0),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: widget.backgroundColor ?? AppColors.statusGreenAccent,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.inkBorder, width: 2.2),
              boxShadow: [
                BoxShadow(
                  color: AppColors.inkBorder,
                  offset: Offset(shadow, shadow),
                  blurRadius: 0,
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.leading != null) ...[
                  SizedBox.square(dimension: 20, child: widget.leading),
                  const SizedBox(width: 10),
                ] else if (widget.icon != null) ...[
                  Icon(widget.icon, size: 20, color: AppColors.inkBorder),
                  const SizedBox(width: 8),
                ],
                // Si no cabe (dos botones en una fila en pantallas angostas),
                // la letra se achica en vez de cortarse con "…".
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      widget.label,
                      style: AppTextStyles.button,
                      maxLines: 1,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}