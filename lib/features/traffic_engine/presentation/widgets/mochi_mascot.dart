import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/design_system.dart';
import '../../domain/entities/traffic_status.dart';
import 'status_ui.dart';

/// Estados de ánimo de Mochi, ligados al semáforo (ADR-004).
enum MochiMood {
  happy('¡Vas excelente! Sigue así.'),
  worried('Ojo, ya casi llegas al límite de hoy.'),
  alarmed('¡Te pasaste! Revisemos cómo compensar.');

  const MochiMood(this.phrase);
  final String phrase;

  static MochiMood fromStatus(TrafficStatus s) => switch (s) {
        TrafficStatus.green => MochiMood.happy,
        TrafficStatus.yellow => MochiMood.worried,
        TrafficStatus.red => MochiMood.alarmed,
      };
}

/// Mascota Mochi dibujada en Flutter (sin archivos externos).
///
/// PENDIENTE (ADR-004): cuando exista `assets/rive/mochi.riv`, reemplazar el
/// CustomPaint por un RiveAnimation con una máquina de estados cuyo input
/// numérico `mood` reciba `MochiMood.index` (0 feliz, 1 preocupado, 2 alarmado).
class MochiMascot extends StatelessWidget {
  final TrafficStatus status;
  final double size;
  final bool showPhrase;

  const MochiMascot({
    super.key,
    required this.status,
    this.size = 88,
    this.showPhrase = false,
  });

  @override
  Widget build(BuildContext context) {
    final mood = MochiMood.fromStatus(status);

    final face = TweenAnimationBuilder<double>(
      // La key hace que la animación de "rebote" se repita solo al cambiar
      // de estado: no hay bucles infinitos que gasten batería.
      key: ValueKey(mood),
      tween: Tween(begin: 0.8, end: 1),
      duration: const Duration(milliseconds: 550),
      curve: Curves.elasticOut,
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: Semantics(
        label: 'Mochi: ${mood.phrase}',
        child: CustomPaint(
          size: Size.square(size),
          painter: _MochiPainter(mood: mood, color: status.accent),
        ),
      ),
    );

    if (!showPhrase) return face;

    return Row(
      children: [
        face,
        const SizedBox(width: 12),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: NeoCard(
              key: ValueKey(mood),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              borderRadius: 14,
              shadowOffset: 2,
              child: Text(mood.phrase, style: AppTextStyles.body),
            ),
          ),
        ),
      ],
    );
  }
}

class _MochiPainter extends CustomPainter {
  final MochiMood mood;
  final Color color;

  _MochiPainter({required this.mood, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final center = Offset(s / 2, s / 2);
    final radius = s * 0.44;

    final ink = Paint()
      ..color = AppColors.inkBorder
      ..style = PaintingStyle.fill;
    final stroke = Paint()
      ..color = AppColors.inkBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.035
      ..strokeCap = StrokeCap.round;

    // Sombra sólida desplazada (sin blur) + cuerpo + borde.
    canvas.drawCircle(center + Offset(s * 0.04, s * 0.04), radius, ink);
    canvas.drawCircle(center, radius, Paint()..color = color);
    canvas.drawCircle(center, radius, stroke);

    final eyeY = s * 0.43;
    final leftEye = Offset(s * 0.36, eyeY);
    final rightEye = Offset(s * 0.64, eyeY);
    final mouthY = s * 0.64;

    switch (mood) {
      case MochiMood.happy:
        // Ojos cerrados felices (^ ^), mejillas y sonrisa.
        for (final eye in [leftEye, rightEye]) {
          canvas.drawArc(
            Rect.fromCenter(center: eye, width: s * 0.12, height: s * 0.1),
            math.pi, math.pi, false, stroke,
          );
        }
        final cheek = Paint()..color = AppColors.statusRedBg;
        canvas.drawOval(
            Rect.fromCenter(center: Offset(s * 0.27, s * 0.55), width: s * 0.1, height: s * 0.06), cheek);
        canvas.drawOval(
            Rect.fromCenter(center: Offset(s * 0.73, s * 0.55), width: s * 0.1, height: s * 0.06), cheek);
        canvas.drawArc(
          Rect.fromCenter(center: Offset(s / 2, mouthY - s * 0.04), width: s * 0.24, height: s * 0.16),
          0.15, math.pi - 0.3, false, stroke,
        );

      case MochiMood.worried:
        // Ojos en punto, cejas inclinadas y boca ondulada.
        for (final eye in [leftEye, rightEye]) {
          canvas.drawCircle(eye, s * 0.035, ink);
        }
        canvas.drawLine(Offset(s * 0.29, s * 0.33), Offset(s * 0.41, s * 0.36), stroke);
        canvas.drawLine(Offset(s * 0.71, s * 0.33), Offset(s * 0.59, s * 0.36), stroke);
        final wave = Path()
          ..moveTo(s * 0.38, mouthY)
          ..quadraticBezierTo(s * 0.44, mouthY - s * 0.04, s * 0.5, mouthY)
          ..quadraticBezierTo(s * 0.56, mouthY + s * 0.04, s * 0.62, mouthY);
        canvas.drawPath(wave, stroke);

      case MochiMood.alarmed:
        // Ojos grandes, boca abierta y gota de sudor.
        final white = Paint()..color = AppColors.surfaceCard;
        for (final eye in [leftEye, rightEye]) {
          canvas.drawCircle(eye, s * 0.075, white);
          canvas.drawCircle(eye, s * 0.075, stroke);
          canvas.drawCircle(eye, s * 0.03, ink);
        }
        final mouth = Rect.fromCenter(
            center: Offset(s / 2, mouthY + s * 0.02), width: s * 0.14, height: s * 0.12);
        canvas.drawOval(mouth, ink);
        final drop = Path()
          ..moveTo(s * 0.8, s * 0.22)
          ..quadraticBezierTo(s * 0.86, s * 0.32, s * 0.8, s * 0.35)
          ..quadraticBezierTo(s * 0.74, s * 0.32, s * 0.8, s * 0.22);
        canvas.drawPath(drop, Paint()..color = AppColors.surfaceCard);
        canvas.drawPath(drop, stroke..strokeWidth = s * 0.025);
    }
  }

  @override
  bool shouldRepaint(_MochiPainter old) => old.mood != mood || old.color != color;
}