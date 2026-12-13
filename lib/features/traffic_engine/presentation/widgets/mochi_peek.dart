import 'package:flutter/services.dart';
import 'package:lottie/lottie.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/entities/traffic_status.dart';
import '../mochi/mochi_director.dart';
import 'mochi_mood.dart';

/// Mochi asomándose por encima de una tarjeta, con la cara según el semáforo
/// (ADR-004).
///
/// Animación: `assets/animations/mochi_peek.json`, exportada desde el documento
/// `mochi_peek` de LottieFiles Creator SIN la tarjeta dibujada (la tarjeta real
/// es la Hero Card). Contrato de nombres con el archivo (ver [MochiRig]).
///
/// Para que la cabeza quede DETRÁS del borde de la tarjeta y las patitas
/// DELANTE, se pinta dos veces con el mismo controlador:
///   1. Cabeza, estrellas y accesorios (moneda, "!"), recortados en [restLine].
///   2. Solo las patitas, sin recorte (apoyadas sobre la tarjeta).
///
/// Cara por estado (cambia al instante con `ValueDelegate`, sin reiniciar):
///   Verde → feliz + estrellitas · Amarillo → preocupada (gota de sudor)
///   Rojo  → alarmada y se agacha detrás de la tarjeta, solo asoman los ojos.
///
/// Qué hace en cada momento lo decide un [MochiDirector] (prioridades, cola,
/// sin repetirse): este widget solo le pasa los eventos y juega lo que manda.
/// Sin bucles infinitos: entra, hace su [greeting] y se queda quieto.
class MochiPeek extends StatefulWidget {
  final TrafficStatus status;
  final double width;

  /// Lo que hace al aparecer y al tocarlo (balancearse, saludar, celebrar…).
  final MochiGreeting greeting;

  /// Cara a usar en vez de la del semáforo (p. ej. preocupado, no alarmado,
  /// al cerrar un ciclo pasado de presupuesto).
  final MochiMood? mood;

  /// Lo que anuncia el lector de pantalla (por defecto, la frase del ánimo).
  final String? semanticsLabel;

  /// Último gasto registrado: Mochi reacciona cuando cambia su `id`
  /// (no al construirse, para no repetir un gasto viejo).
  final ExpenseRegistered? lastExpense;

  const MochiPeek({
    super.key,
    required this.status,
    this.width = 150,
    this.greeting = MochiGreeting.sway,
    this.mood,
    this.semanticsLabel,
    this.lastExpense,
  });

  static const String asset = 'assets/animations/mochi_peek.json';

  /// Alto / ancho de la composición (340×230).
  static const double aspect = 230 / 340;

  /// Fracción del alto donde está el borde superior de la tarjeta (y≈181).
  static const double restLine = 181 / 230;

  /// Cuánto sobresale Mochi por encima de la tarjeta para un ancho dado.
  static double overhang(double width) => width * aspect * restLine;

  @override
  State<MochiPeek> createState() => _MochiPeekState();
}

/// Gesto de Mochi al aparecer y al tocarlo.
enum MochiGreeting {
  /// Parpadea y se balancea (Hero Card, simuladores).
  sway(['idle']),

  /// Saluda con la patita (login).
  wave(['wave']),

  /// Salta con confeti (ciclo cerrado con dinero sobrante).
  celebrate(['celebrate']),

  /// Suspira y luego asiente para dar ánimo (ciclo cerrado pasado).
  sigh(['sigh']);

  const MochiGreeting(this.markers);
  final List<String> markers;
}

/// Nombres de capas, grupos y marcadores del archivo Lottie que usa el código.
/// Si se renombran en Creator, hay que cambiarlos aquí (lo vigila un test).
abstract final class MochiRig {
  static const markers = [
    'peek_in',
    'idle',
    'peek_out',
    'catch_coin',
    'startle',
    'wave',
    'celebrate',
    'sigh',
  ];

  /// Marcadores que se juegan, en orden, para cada reacción. El saludo y la
  /// entrada dependen del [MochiGreeting] de cada lugar de la app.
  static List<String> markersFor(
    MochiReaction reaction, [
    MochiGreeting greeting = MochiGreeting.sway,
  ]) => switch (reaction) {
    MochiReaction.greet => greeting.markers,
    // Al balancearse, la entrada lo hace dos veces.
    MochiReaction.intro => [
      'peek_in',
      ...greeting.markers,
      if (greeting == MochiGreeting.sway) 'idle',
    ],
    MochiReaction.catchCoin => const ['catch_coin'],
    MochiReaction.startle => const ['startle'],
  };

  static const paws = [
    ['pata_der'],
    ['pata_izq'],
  ];
  /// Brazos: unen cada patita con el cuerpo (detrás de la tarjeta). Van con
  /// la cabeza, recortados en el borde, para que salgan desde atrás.
  static const arms = [
    ['brazo_der'],
    ['brazo_izq'],
  ];
  static const stars = [
    ['estrella_espiral'],
    ['estrellas_izq'],
  ];

  /// Accesorios de las reacciones: invisibles fuera de su marcador.
  static const props = [
    ['moneda'],
    ['sorpresa'],
    ['confeti'],
    ['suspiro'],
  ];
  static const happyFace = [
    ['cabeza', 'ojos'],
    ['cabeza', 'nariz_boca', 'boca_feliz'],
  ];
  static const worriedFace = [
    ['cabeza', 'cara_preocupada'],
  ];
  static const alarmedFace = [
    ['cabeza', 'cara_alarmada'],
  ];

  static List<List<String>> faceFor(MochiMood mood) => switch (mood) {
    MochiMood.happy => happyFace,
    MochiMood.worried => worriedFace,
    MochiMood.alarmed => alarmedFace,
  };

  /// Unidades de la composición que Mochi se agacha detrás de la tarjeta.
  static double sinkFor(MochiMood mood) => switch (mood) {
    MochiMood.happy => 0,
    MochiMood.worried => 4,
    MochiMood.alarmed => 10,
  };
}

class _MochiPeekState extends State<MochiPeek>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(vsync: this);
  LottieComposition? _composition;

  final _director = MochiDirector();

  /// Cada secuencia nueva invalida a la anterior.
  int _run = 0;

  /// Cara impuesta durante una reacción (el susto siempre es alarmado).
  MochiMood? _forcedMood;

  /// Copia 2: solo las patitas.
  static final _pawsOnly = LottieDelegates(
    values: [
      for (final path in [
        ['cabeza'],
        ...MochiRig.arms,
        ...MochiRig.stars,
        ...MochiRig.props,
      ])
        ValueDelegate.transformOpacity(path, value: 0),
    ],
  );

  /// Copia 1 por estado de ánimo (se cachean: cambiar la instancia obliga a
  /// Lottie a resolver las rutas otra vez).
  static final Map<MochiMood, LottieDelegates> _headFor = {
    for (final mood in MochiMood.values) mood: _headDelegates(mood),
  };

  static LottieDelegates _headDelegates(MochiMood mood) {
    final visibleFace = MochiRig.faceFor(mood);
    final faces = [
      ...MochiRig.happyFace,
      ...MochiRig.worriedFace,
      ...MochiRig.alarmedFace,
    ];
    return LottieDelegates(
      values: [
        for (final path in MochiRig.paws)
          ValueDelegate.transformOpacity(path, value: 0),
        // Las estrellitas solo acompañan a Mochi feliz.
        for (final path in MochiRig.stars)
          ValueDelegate.transformOpacity(
            path,
            value: mood == MochiMood.happy ? 100 : 0,
          ),
        for (final path in faces)
          ValueDelegate.transformOpacity(
            path,
            value: visibleFace.contains(path) ? 100 : 0,
          ),
      ],
    );
  }

  MochiMood get _mood => widget.mood ?? MochiMood.fromStatus(widget.status);

  bool get _reduceMotion => MediaQuery.of(context).disableAnimations;

  void _onLoaded(LottieComposition composition) {
    _composition = composition;
    _dispatch(const MochiAppeared());
  }

  void _dispatch(MochiEvent event) {
    // Antes de cargar no hay nada que animar; la intro llega con onLoaded.
    if (_composition == null) return;
    final play = _director.handle(event);
    if (play != null) _perform(play);
  }

  /// Juega lo que mandó el director y, al terminar, pide lo siguiente.
  Future<void> _perform(MochiPlay play) async {
    _ctrl.stop();
    if (_forcedMood != null) setState(() => _forcedMood = null);
    final run = ++_run;
    final reaction = play.reaction;

    if (_reduceMotion) {
      // Sin animación: pose de reposo y solo el aviso táctil.
      _haptic(reaction);
      _restAt('idle');
      final next = _director.finished();
      if (next != null) _perform(next);
      return;
    }

    if (play.delay > Duration.zero) {
      await Future<void>.delayed(play.delay);
      if (run != _run || !mounted) return;
    }
    _haptic(reaction);
    if (reaction == MochiReaction.startle) {
      setState(() => _forcedMood = MochiMood.alarmed);
    }

    final markers = MochiRig.markersFor(reaction, widget.greeting);
    for (final marker in markers) {
      if (!await _play(marker, run)) return; // la interrumpió otra reacción
    }
    // Todos los segmentos terminan en la pose de reposo de `idle`.
    if (markers.last != 'idle') _restAt('idle');
    if (_forcedMood != null) setState(() => _forcedMood = null);

    final next = _director.finished();
    if (next != null && mounted) _perform(next);
  }

  static void _haptic(MochiReaction reaction) {
    switch (reaction) {
      case MochiReaction.startle:
        HapticFeedback.heavyImpact();
      case MochiReaction.catchCoin:
        HapticFeedback.lightImpact();
      case MochiReaction.greet || MochiReaction.intro:
        break;
    }
  }

  void _restAt(String marker) {
    final m = _composition?.getMarker(marker);
    if (m != null) _ctrl.value = m.start;
  }

  /// Reproduce un marcador a velocidad real. false si se interrumpió.
  Future<bool> _play(String marker, int run) async {
    final composition = _composition;
    final m = composition?.getMarker(marker);
    if (composition == null || m == null || run != _run || !mounted) {
      return false;
    }

    _ctrl.value = m.start;
    final ms = (m.durationFrames / composition.frameRate * 1000).round();
    try {
      await _ctrl
          .animateTo(
            m.end,
            duration: Duration(milliseconds: ms),
            curve: Curves.linear,
          )
          .orCancel;
    } on TickerCanceled {
      return false;
    }
    return run == _run && mounted;
  }

  @override
  void didUpdateWidget(MochiPeek old) {
    super.didUpdateWidget(old);
    // Primero el gasto: así el director absorbe el cambio de semáforo que trae.
    final expense = widget.lastExpense;
    if (expense != null && expense.id != old.lastExpense?.id) {
      _dispatch(expense);
    }
    if (old.status != widget.status) {
      _dispatch(StatusChanged(old.status, widget.status));
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = widget.width;
    final height = width * MochiPeek.aspect;
    final scale = width / 340;
    final mood = _mood;
    final face = _forcedMood ?? mood;

    Widget lottie(
      LottieDelegates delegates, {
      void Function(LottieComposition)? onLoaded,
    }) => Lottie.asset(
      MochiPeek.asset,
      controller: _ctrl,
      width: width,
      height: height,
      fit: BoxFit.contain,
      delegates: delegates,
      onLoaded: onLoaded,
    );

    return Semantics(
      label:
          'Mochi: ${widget.semanticsLabel ?? mood.phrase} Tócalo para saludar.',
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          _dispatch(const MochiTapped());
        },
        child: SizedBox(
          width: width,
          height: height,
          child: Stack(
            children: [
              ClipRect(
                clipper: const _AboveLine(MochiPeek.restLine),
                // Al ponerse en Rojo se agacha detrás de la tarjeta (y vuelve a subir).
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: MochiRig.sinkFor(mood) * scale),
                  duration: Duration(milliseconds: _reduceMotion ? 0 : 380),
                  curve: Curves.easeOutBack,
                  builder: (context, dy, child) =>
                      Transform.translate(offset: Offset(0, dy), child: child),
                  child: lottie(_headFor[face]!, onLoaded: _onLoaded),
                ),
              ),
              lottie(_pawsOnly),
            ],
          ),
        ),
      ),
    );
  }
}

/// Recorta todo lo que queda por debajo del borde de la tarjeta.
class _AboveLine extends CustomClipper<Rect> {
  final double fraction;
  const _AboveLine(this.fraction);

  @override
  Rect getClip(Size size) => Rect.fromLTWH(
    -size.width,
    -size.height,
    size.width * 3,
    size.height * (1 + fraction),
  );

  @override
  bool shouldReclip(_AboveLine old) => old.fraction != fraction;
}
