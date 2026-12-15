import 'budget_cycle.dart';
import 'user_profile.dart';

/// Cada cuánto se paga un compromiso fijo (C9). El pasaje, por ejemplo, no
/// se paga todos los días: solo los días de clase o de trabajo.
enum CommitmentFrequency {
  /// Una sola vez en el presupuesto (suscripción, plan celular).
  once('Una vez'),

  /// Todos los días.
  daily('Todos los días'),

  /// De lunes a viernes.
  weekdays('Lunes a viernes'),

  /// Una vez por semana.
  weekly('Cada semana'),

  /// Algunos días por semana ([Commitment.timesPerWeek]).
  perWeek('Días por semana');

  final String label;
  const CommitmentFrequency(this.label);

  static CommitmentFrequency fromKey(String? key) => values.firstWhere(
        (f) => f.name == key,
        orElse: () => CommitmentFrequency.once,
      );
}

/// Compromiso fijo de un ciclo: se aparta al iniciar y no se registra como
/// gasto (docs/05_PERFILES.md).
class Commitment {
  final String id;
  final String title;

  /// Monto del ciclo si [frequency] es [CommitmentFrequency.once]; si no,
  /// lo que cuesta cada vez (cada pasaje, cada almuerzo).
  final double amount;
  final CommitmentFrequency frequency;

  /// Días por semana cuando [frequency] es [CommitmentFrequency.perWeek].
  final int timesPerWeek;

  /// Clave del ícono (ver [CommitmentPreset.key]); null = ícono genérico.
  final String? iconKey;

  const Commitment({
    required this.id,
    required this.title,
    required this.amount,
    this.frequency = CommitmentFrequency.once,
    this.timesPerWeek = 3,
    this.iconKey,
  });

  /// true si se paga más de una vez en el ciclo.
  bool get isRecurring => frequency != CommitmentFrequency.once;

  bool get isDaily => frequency == CommitmentFrequency.daily;

  /// Veces que se paga en un ciclo de [cycleDays] días que empieza en [start].
  int timesIn(int cycleDays, {DateTime? start}) => occurrences(
        frequency,
        cycleDays,
        start: start,
        timesPerWeek: timesPerWeek,
      );

  /// Lo que se aparta en un ciclo de [cycleDays] días que empieza en [start].
  double totalFor(int cycleDays, {DateTime? start}) =>
      amount * timesIn(cycleDays, start: start);

  /// Texto corto de la frecuencia: "Lun a vie", "3 días por semana"…
  String get frequencyLabel => describe(frequency, timesPerWeek);

  static String describe(CommitmentFrequency f, int timesPerWeek) =>
      switch (f) {
        CommitmentFrequency.perWeek =>
          '$timesPerWeek ${timesPerWeek == 1 ? 'día' : 'días'} por semana',
        _ => f.label,
      };

  /// Veces que se paga algo con frecuencia [f] en [cycleDays] días. Sin
  /// [start], "lunes a viernes" se estima como 5 de cada 7 días.
  static int occurrences(
    CommitmentFrequency f,
    int cycleDays, {
    DateTime? start,
    int timesPerWeek = 3,
  }) {
    if (cycleDays <= 0) return 0;
    return switch (f) {
      CommitmentFrequency.once => 1,
      CommitmentFrequency.daily => cycleDays,
      CommitmentFrequency.weekdays => start == null
          ? (cycleDays * 5 / 7).round()
          : _weekdaysFrom(start, cycleDays),
      CommitmentFrequency.weekly => (cycleDays / 7).ceil(),
      CommitmentFrequency.perWeek =>
        (cycleDays * timesPerWeek.clamp(1, 7) / 7).round().clamp(1, cycleDays),
    };
  }

  static int _weekdaysFrom(DateTime start, int days) {
    var count = 0;
    final first = BudgetCycle.dateOnly(start);
    for (var i = 0; i < days; i++) {
      final d = DateTime.utc(first.year, first.month, first.day + i);
      if (!BudgetCycle.isWeekend(d)) count++;
    }
    return count;
  }

  /// true si [text] (lo que el usuario escribió o dictó) parece este pago.
  bool matches(String text) {
    final t = _normalize(text);
    if (t.isEmpty) return false;
    return _keywords.any(t.contains);
  }

  List<String> get _keywords {
    // Los sugeridos tienen palabras afinadas; uno propio usa su título.
    final preset = CommitmentPreset.byKey(iconKey);
    final words = preset?.keywords ?? [_normalize(title).split(' ').first];
    return words.where((k) => k.length >= 3).toList();
  }

  static String _normalize(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[áà]'), 'a')
      .replaceAll(RegExp('[éè]'), 'e')
      .replaceAll(RegExp('[íì]'), 'i')
      .replaceAll(RegExp('[óò]'), 'o')
      .replaceAll(RegExp('[úù]'), 'u')
      .trim();
}

/// Compromiso sugerido por perfil. Los montos son aproximados (USD) y el
/// usuario los puede editar.
class CommitmentPreset {
  final String key;
  final String title;
  final String group;
  final double amount;
  final CommitmentFrequency frequency;

  /// Palabras que, al registrar un gasto, indican que es este compromiso.
  final List<String> keywords;

  const CommitmentPreset({
    required this.key,
    required this.title,
    required this.group,
    required this.amount,
    this.frequency = CommitmentFrequency.once,
    this.keywords = const [],
  });

  static const spotify = CommitmentPreset(
      key: 'spotify', title: 'Spotify', group: 'Suscripciones', amount: 3.5, keywords: ['spotify']);
  static const netflix = CommitmentPreset(
      key: 'netflix', title: 'Netflix', group: 'Suscripciones', amount: 8, keywords: ['netflix']);
  static const youtube = CommitmentPreset(
      key: 'youtube', title: 'YouTube Premium', group: 'Suscripciones', amount: 7, keywords: ['youtube']);
  static const ai = CommitmentPreset(
      key: 'ai', title: 'ChatGPT / IA', group: 'Suscripciones', amount: 20,
      keywords: ['chatgpt', 'openai', 'gemini', 'claude', 'copilot']);
  static const googleOne = CommitmentPreset(
      key: 'google_one', title: 'Google One', group: 'Suscripciones', amount: 2, keywords: ['google one', 'drive']);
  static const icloud = CommitmentPreset(
      key: 'icloud', title: 'iCloud', group: 'Suscripciones', amount: 3, keywords: ['icloud']);
  static const bus = CommitmentPreset(
      key: 'bus', title: 'Pasaje', group: 'Movilidad', amount: 1.25,
      frequency: CommitmentFrequency.weekdays,
      keywords: ['pasaje', 'bus', 'buseta', 'trole', 'metro', 'ecovia']);
  static const lunch = CommitmentPreset(
      key: 'lunch', title: 'Almuerzo campus', group: 'Alimentación', amount: 3,
      frequency: CommitmentFrequency.weekdays,
      keywords: ['almuerzo']);
  static const phone = CommitmentPreset(
      key: 'phone', title: 'Plan celular', group: 'Servicios', amount: 15, keywords: ['plan celular', 'recarga']);
  static const internet = CommitmentPreset(
      key: 'internet', title: 'Internet', group: 'Servicios', amount: 25, keywords: ['internet']);
  static const utilities = CommitmentPreset(
      key: 'utilities', title: 'Servicios básicos', group: 'Servicios', amount: 30,
      keywords: ['luz', 'agua potable', 'planilla']);
  static const gym = CommitmentPreset(
      key: 'gym', title: 'Gimnasio', group: 'Suscripciones', amount: 25, keywords: ['gimnasio', 'gym']);
  static const hosting = CommitmentPreset(
      key: 'hosting', title: 'Hosting / dominio', group: 'Herramientas', amount: 10, keywords: ['hosting', 'dominio']);
  static const software = CommitmentPreset(
      key: 'software', title: 'Software', group: 'Herramientas', amount: 15, keywords: ['licencia', 'software']);
  static const github = CommitmentPreset(
      key: 'github', title: 'GitHub', group: 'Herramientas', amount: 4, keywords: ['github']);
  static const notion = CommitmentPreset(
      key: 'notion', title: 'Notion', group: 'Herramientas', amount: 10, keywords: ['notion']);
  static const invoicing = CommitmentPreset(
      key: 'invoicing', title: 'Facturación', group: 'Herramientas', amount: 10, keywords: ['factura']);

  static const all = [
    spotify, netflix, youtube, ai, googleOne, icloud, bus, lunch, phone, internet,
    utilities, gym, hosting, software, github, notion, invoicing,
  ];

  static CommitmentPreset? byKey(String? key) {
    for (final p in all) {
      if (p.key == key) return p;
    }
    return null;
  }

  /// Sugerencias para cada perfil, en el orden en que se muestran.
  static List<CommitmentPreset> forProfile(UserProfile profile) => switch (profile) {
        UserProfile.student => const [spotify, netflix, ai, googleOne, bus, lunch],
        UserProfile.professional => const [phone, internet, utilities, netflix, spotify, gym, icloud],
        UserProfile.freelance => const [hosting, software, ai, github, notion, invoicing, spotify],
      };
}
