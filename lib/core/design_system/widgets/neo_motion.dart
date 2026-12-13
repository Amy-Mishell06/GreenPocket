import 'package:material_ui/material_ui.dart';

/// Microanimaciones del sistema de diseño. Todas respetan "reducir
/// movimiento" del sistema: con esa opción activa no hay animación.
abstract final class NeoMotion {
  static const fast = Duration(milliseconds: 120);
  static const medium = Duration(milliseconds: 260);
  static const slow = Duration(milliseconds: 420);

  /// [d], o cero si el usuario pidió reducir el movimiento.
  static Duration of(BuildContext context, Duration d) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false ? Duration.zero : d;
}

/// Aparece subiendo un poco y desvaneciéndose. [index] escalona la entrada
/// en listas (máximo 8 pasos, para que nada tarde en verse).
class FadeSlideIn extends StatelessWidget {
  final Widget child;
  final int index;
  final double offset;

  const FadeSlideIn({super.key, required this.child, this.index = 0, this.offset = 14});

  @override
  Widget build(BuildContext context) {
    final duration = NeoMotion.of(context, NeoMotion.slow);
    if (duration == Duration.zero) return child;
    final delay = 0.09 * index.clamp(0, 8);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration + Duration(milliseconds: (delay * 1000).round()),
      curve: Interval(delay / (delay + 0.42), 1, curve: Curves.easeOutCubic),
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, offset * (1 - t)), child: child),
      ),
      child: child,
    );
  }
}

/// Se encoge un poco mientras se presiona: respuesta táctil visual para
/// tarjetas y píldoras que se pueden tocar.
class NeoPressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;

  const NeoPressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.pressedScale = 0.96,
  });

  @override
  State<NeoPressable> createState() => _NeoPressableState();
}

class _NeoPressableState extends State<NeoPressable> {
  bool _pressed = false;

  void _set(bool v) {
    if (widget.onTap == null || _pressed == v) return;
    setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1,
        duration: NeoMotion.of(context, NeoMotion.fast),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Muestra un monto que "cuenta" hasta su nuevo valor cuando cambia.
class CountUpText extends StatefulWidget {
  final double value;
  final String Function(double) format;
  final TextStyle? style;

  const CountUpText({super.key, required this.value, required this.format, this.style});

  @override
  State<CountUpText> createState() => _CountUpTextState();
}

class _CountUpTextState extends State<CountUpText> {
  late double _from = widget.value;

  @override
  void didUpdateWidget(CountUpText old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _from = old.value;
  }

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: _from, end: widget.value),
      duration: NeoMotion.of(context, const Duration(milliseconds: 600)),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text(
        widget.format(v),
        style: widget.style?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
        semanticsLabel: widget.format(widget.value),
      ),
    );
  }
}
