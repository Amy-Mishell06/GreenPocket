import 'package:lottie/lottie.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/design_system.dart';

/// Splash de 1.6 s: Mochi cae con rebote, aparece su sombra sólida, saluda
/// y el título entra desde abajo. Avisa con [onFinished] al terminar; la
/// decisión de a dónde ir la toma quien lo muestra (ver `_AppGate`).
///
/// Marcadores del Lottie: `entrada` (0–0.4 s), `saludo` (0.4–1.0 s) y
/// `espera` (1.0–1.6 s).
class SplashScreen extends StatefulWidget {
  final VoidCallback onFinished;

  const SplashScreen({super.key, required this.onFinished});

  static const String asset = 'assets/animations/mochi_splash.json';

  /// Duración de la animación y tiempo mínimo en pantalla.
  static const Duration duration = Duration(milliseconds: 1600);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: SplashScreen.duration,
  )..addStatusListener(_onStatus);

  /// El título entra durante el saludo (0.4 s → 0.76 s).
  late final Animation<double> _title = CurvedAnimation(
    parent: _ctrl,
    curve: const Interval(0.25, 0.475, curve: Curves.easeOutCubic),
  );

  bool _started = false;
  bool _reducedMotion = false;

  void _onStatus(AnimationStatus status) {
    // Con animaciones reducidas el final lo marca el temporizador.
    if (status == AnimationStatus.completed && !_reducedMotion) {
      widget.onFinished();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // Con animaciones reducidas: se muestra el ícono quieto un momento.
    _reducedMotion = MediaQuery.disableAnimationsOf(context);
    if (_reducedMotion) {
      _ctrl.value = 1;
      Future<void>.delayed(const Duration(milliseconds: 500), () {
        if (mounted) widget.onFinished();
      });
    } else {
      // Respaldo: si el Lottie no avisa que cargó, arranca igual.
      Future<void>.delayed(_loadTimeout, _play);
    }
  }

  static const Duration _loadTimeout = Duration(milliseconds: 800);

  /// Arranca cuando el Lottie ya cargó y se pintó un cuadro: así la caída
  /// se ve completa aunque el primer arranque de la app vaya lento.
  void _onLoaded(LottieComposition _) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _play());
  }

  void _play() {
    if (!mounted || _reducedMotion || _ctrl.isAnimating || _ctrl.isCompleted) {
      return;
    }
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  // El Lottie (600×660) deja arriba la zona por donde cae el ícono; el
  // conjunto se sube para que el ícono y el título queden centrados.
  static const double _lottieWidth = 240;
  static const double _lift = 48;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundCanvas,
      body: Semantics(
        label: 'GreenPocket',
        child: Center(
          child: Transform.translate(
            offset: const Offset(0, -_lift),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(
                  child: Lottie.asset(
                    SplashScreen.asset,
                    controller: _ctrl,
                    onLoaded: _onLoaded,
                    width: _lottieWidth,
                    height: _lottieWidth * 660 / 600,
                    fit: BoxFit.contain,
                  ),
                ),
                const SizedBox(height: 20),
                AnimatedBuilder(
                  animation: _title,
                  builder: (context, child) => Opacity(
                    opacity: _title.value,
                    child: Transform.translate(
                      offset: Offset(0, 40 * (1 - _title.value)),
                      child: child,
                    ),
                  ),
                  child: const _TitlePill(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TitlePill extends StatelessWidget {
  const _TitlePill();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.statusGreenAccent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.inkBorder, width: 2.5),
          boxShadow: const [
            BoxShadow(color: AppColors.inkBorder, offset: Offset(4, 4)),
          ],
        ),
        child: Text(
          'GreenPocket',
          style: AppTextStyles.title.copyWith(
            fontSize: 26,
            color: AppColors.inkBorder,
          ),
        ),
      ),
    );
  }
}
