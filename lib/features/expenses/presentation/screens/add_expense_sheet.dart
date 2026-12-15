import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/expense_categories.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../core/utils/expense_text_parser.dart';
import '../../../../core/utils/geo_utils.dart';
import '../../../../core/utils/money_formatter.dart';
import '../../../traffic_engine/domain/entities/commitment.dart';
import '../../../traffic_engine/presentation/providers/traffic_engine_provider.dart';
import '../../../traffic_engine/presentation/widgets/commitment_icon.dart';
import '../../data/datasources/receipt_ocr_data_source.dart';
import '../../data/datasources/speech_data_source.dart';
import '../../domain/entities/expense.dart';
import '../../domain/entities/leak_zone.dart';
import '../../domain/usecases/add_expense.dart';
import '../providers/expenses_provider.dart';
import '../widgets/category_icon.dart';
import '../widgets/impact_preview_card.dart';
import '../widgets/leak_zone_banner.dart';

/// Abre el registro rápido de gasto o ingreso (manual, voz u OCR).
Future<void> showAddExpenseSheet(BuildContext context, {double? initialAmount}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.backgroundCanvas,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      side: BorderSide(color: AppColors.inkBorder, width: 2),
    ),
    builder: (_) => AddExpenseSheet(initialAmount: initialAmount),
  );
}

class AddExpenseSheet extends StatefulWidget {
  final double? initialAmount;

  const AddExpenseSheet({super.key, this.initialAmount});

  @override
  State<AddExpenseSheet> createState() => _AddExpenseSheetState();
}

class _AddExpenseSheetState extends State<AddExpenseSheet> {
  final _amountCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _parser = const ExpenseTextParser();
  late final SpeechDataSource _speech;

  ExpenseCategory _category = ExpenseCategory.food;
  ExpenseSource _source = ExpenseSource.manual;

  /// Gasto (−) o ingreso (+), A5.
  ExpenseKind _kind = ExpenseKind.expense;
  bool get _isIncome => _kind == ExpenseKind.income;
  GeoPoint? _point;
  bool _locating = true;
  bool _listening = false;
  bool _scanning = false;
  bool _saving = false;
  String? _hint;

  /// Lecturas posibles de un monto dictado ambiguo ("250" → $2.50 o $250).
  List<double>? _amountChoices;

  @override
  void initState() {
    super.initState();
    _speech = context.read<SpeechDataSource>();
    if (widget.initialAmount != null) {
      _amountCtrl.text = widget.initialAmount!.toStringAsFixed(2);
    }
    // Ubicación en segundo plano: si no hay permiso, se guarda sin ella.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final point = await context.read<ExpensesProvider>().locate();
      if (!mounted) return;
      setState(() {
        _point = point;
        _locating = false;
      });
    });
  }

  @override
  void dispose() {
    if (_listening) _speech.stop();
    _amountCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  double? get _amount =>
      double.tryParse(_amountCtrl.text.trim().replaceAll(',', '.'));

  // ------------------------------------------------------------- voz

  Future<void> _toggleVoice() async {
    if (_listening) {
      await _speech.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }

    final available = await _speech.init();
    if (!mounted) return;
    if (!available) {
      setState(() => _hint = 'El reconocimiento de voz no está disponible o no diste permiso de micrófono.');
      return;
    }

    setState(() {
      _listening = true;
      _hint = _isIncome
          ? 'Escuchando… di algo como "Me pagaron 20 dólares".'
          : 'Escuchando… di algo como "Café 2.75".';
    });

    await _speech.listen(
      (text, isFinal) {
        if (!mounted || text.trim().isEmpty) return;
        final parsed = _parser.parse(text);
        setState(() {
          _hint = '"$text"';
          if (parsed.hasAmount) _amountCtrl.text = parsed.amount!.toStringAsFixed(2);
          final alternative = parsed.alternativeAmount;
          _amountChoices =
              alternative == null ? null : [parsed.amount!, alternative];
          _descCtrl.text = parsed.description;
          _category = parsed.category;
          _source = ExpenseSource.voice;
        });
      },
      // Termina por resultado final, silencio o error: el botón vuelve a "Dictar".
      onDone: () {
        if (mounted) setState(() => _listening = false);
      },
    );
  }

  // ------------------------------------------------------------- OCR

  Future<void> _scanReceipt() async {
    setState(() {
      _scanning = true;
      _hint = 'Leyendo el recibo…';
    });
    try {
      final result = await context.read<ReceiptOcrDataSource>().scanReceipt();
      if (!mounted) return;
      setState(() {
        if (result == null) {
          _hint = null;
        } else if (result.total == null) {
          _hint = 'No encontré el total. Escríbelo a mano.';
        } else {
          _amountCtrl.text = result.total!.toStringAsFixed(2);
          _amountChoices = null; // el recibo manda sobre lo dictado
          if (_descCtrl.text.isEmpty) _descCtrl.text = 'Recibo';
          _source = ExpenseSource.ocr;
          _hint = 'Total detectado: ${MoneyFormatter.format(result.total!)}. Revísalo antes de guardar.';
        }
      });
    } catch (_) {
      if (mounted) setState(() => _hint = 'No se pudo usar la cámara en este dispositivo.');
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  // ---------------------------------------------------------- guardar

  Future<void> _save() async {
    final amount = _amount;
    if (amount == null || amount <= 0) {
      setState(() => _hint = 'Escribe un monto válido.');
      return;
    }

    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    final AddExpenseResult result;
    try {
      result = await context.read<ExpensesProvider>().save(
            amount: amount,
            category: _category,
            description: _descCtrl.text,
            source: _source,
            point: _point,
            kind: _kind,
          );
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _hint = e is StateError
              ? e.message
              : 'No se pudo guardar. Inténtalo de nuevo.';
        });
      }
      return;
    }

    navigator.pop();
    if (_isIncome) {
      messenger.showSnackBar(SnackBar(
        backgroundColor: AppColors.inkBorder,
        content: Text(
          'Ingreso de ${MoneyFormatter.format(amount)} registrado: tu cuota diaria subió.',
        ),
      ));
      return;
    }
    final zone = result.zone;
    if (zone != null) {
      messenger.showSnackBar(SnackBar(
        backgroundColor: AppColors.inkBorder,
        content: Text(result.zoneIsNew
            ? '⚠️ Nueva Zona de Fuga: rompiste tu margen ${zone.hitCount} veces cerca de aquí.'
            : '⚠️ Otra vez en tu Zona de Fuga (${zone.hitCount} veces).'),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final amount = _amount;
    final engine = context.watch<TrafficEngineProvider>();
    final hasAmount = amount != null && amount > 0;
    final preview = hasAmount && !_isIncome ? engine.simulate(amount!) : null;
    final summary = engine.summary;
    final zone = context.select<ExpensesProvider, LeakZone?>((p) => p.currentZone);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
            20, 12, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _isIncome ? 'Registrar ingreso' : 'Registrar gasto',
                style: AppTextStyles.title,
              ),
              const SizedBox(height: 12),
              // A5: el mismo formulario sirve para gastos (−) e ingresos (+).
              Row(
                children: [
                  NeoChip(
                    label: 'Gasto',
                    icon: Icons.remove_rounded,
                    selected: !_isIncome,
                    selectedColor: AppColors.statusRedBg,
                    onTap: () => setState(() => _kind = ExpenseKind.expense),
                  ),
                  const SizedBox(width: 8),
                  NeoChip(
                    label: 'Ingreso',
                    icon: Icons.add_rounded,
                    selected: _isIncome,
                    selectedColor: AppColors.statusGreenAccent,
                    onTap: () => setState(() => _kind = ExpenseKind.income),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (zone != null && !_isIncome) ...[
                LeakZoneBanner(zone: zone),
                const SizedBox(height: 12),
              ],
              Row(
                children: [
                  Expanded(
                    child: NeoButton(
                      label: _listening ? 'Detener' : 'Dictar',
                      icon: _listening ? Icons.stop_rounded : Icons.mic_rounded,
                      backgroundColor: _listening
                          ? AppColors.statusRedAccent
                          : AppColors.savingsPurple,
                      onPressed: _scanning ? null : _toggleVoice,
                    ),
                  ),
                  // Los recibos son siempre gastos.
                  if (!_isIncome) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: NeoButton(
                        label: _scanning ? 'Leyendo…' : 'Recibo',
                        icon: Icons.document_scanner_rounded,
                        backgroundColor: AppColors.statusYellowBg,
                        onPressed: _scanning || _listening ? null : _scanReceipt,
                      ),
                    ),
                  ],
                ],
              ),
              if (_hint != null) ...[
                const SizedBox(height: 10),
                Text(_hint!, style: AppTextStyles.label),
              ],
              const SizedBox(height: 16),
              NeoTextField(
                controller: _amountCtrl,
                label: 'Monto',
                prefixText: '\$ ',
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: AppTextStyles.amount,
                onChanged: (_) => setState(() {}),
              ),
              if (_amountChoices case final choices?) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('¿Cuánto fue?', style: AppTextStyles.label),
                    for (final choice in choices)
                      NeoChip(
                        label: MoneyFormatter.format(choice),
                        selected: _amount == choice,
                        onTap: () => setState(
                          () => _amountCtrl.text = choice.toStringAsFixed(2),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              NeoTextField(
                controller: _descCtrl,
                label: 'Descripción (opcional)',
                hint: _isIncome
                    ? 'Mesada, pago de clases, venta…'
                    : 'Almuerzo, bus, copias…',
              ),
              // Si el gasto parece un compromiso fijo, avisar que ya se apartó.
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _descCtrl,
                builder: (context, value, _) {
                  final match = _isIncome
                      ? null
                      : context
                          .read<TrafficEngineProvider>()
                          .commitmentMatching(value.text);
                  return AnimatedSize(
                    duration: NeoMotion.of(context, NeoMotion.medium),
                    curve: Curves.easeOutCubic,
                    child: match == null
                        ? const SizedBox(width: double.infinity)
                        : Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: _ReservedNotice(commitment: match),
                          ),
                  );
                },
              ),
              // Categorías y ubicación solo aplican a gastos.
              if (!_isIncome) ...[
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in ExpenseCategory.values)
                      NeoChip(
                        label: c.label,
                        icon: c.icon,
                        selected: _category == c,
                        onTap: () => setState(() => _category = c),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(
                      _point != null ? Icons.place_rounded : Icons.location_off_rounded,
                      size: 16,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _locating
                          ? 'Obteniendo ubicación…'
                          : _point != null
                              ? 'Se guardará con tu ubicación'
                              : 'Sin ubicación (no afecta el registro)',
                      style: AppTextStyles.label,
                    ),
                  ],
                ),
              ],
              if (preview != null) ...[
                const SizedBox(height: 16),
                ImpactPreviewCard(result: preview),
              ],
              if (_isIncome && hasAmount && summary != null) ...[
                const SizedBox(height: 16),
                _IncomePreview(
                  amount: amount!,
                  plannedDaily: summary.plannedDaily,
                  daysLeft: summary.daysLeft,
                ),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: NeoButton(
                  label: _saving
                      ? 'Guardando…'
                      : _isIncome
                          ? 'Guardar ingreso'
                          : 'Guardar gasto',
                  icon: Icons.check_rounded,
                  onPressed: _saving ? null : _save,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Cómo cambia la cuota diaria con el ingreso que se está escribiendo (A5).
class _IncomePreview extends StatelessWidget {
  final double amount;
  final double plannedDaily;
  final int daysLeft;

  const _IncomePreview({
    required this.amount,
    required this.plannedDaily,
    required this.daysLeft,
  });

  @override
  Widget build(BuildContext context) {
    final days = daysLeft < 1 ? 1 : daysLeft;
    final newDaily = plannedDaily + amount / days;
    return NeoCard(
      backgroundColor: AppColors.statusGreenBg,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            days == 1
                ? 'Se suma a lo que puedes gastar hoy.'
                : 'Se reparte entre hoy y los $days días que quedan.',
            style: AppTextStyles.label.copyWith(color: AppColors.inkBorder),
          ),
          const SizedBox(height: 4),
          Text(
            'Tu cuota diaria sube de ${MoneyFormatter.format(plannedDaily)} '
            'a ${MoneyFormatter.format(newDaily)}.',
            style: AppTextStyles.body.copyWith(
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// Aviso: este gasto ya está apartado como compromiso fijo del ciclo.
class _ReservedNotice extends StatelessWidget {
  final Commitment commitment;

  const _ReservedNotice({required this.commitment});

  @override
  Widget build(BuildContext context) {
    return NeoCard(
      backgroundColor: AppColors.savingsPurple,
      padding: const EdgeInsets.all(12),
      borderRadius: 16,
      shadowOffset: 2,
      child: Row(
        children: [
          CommitmentIcon(iconKey: commitment.iconKey, size: 32),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${commitment.title} ya está apartado en tus compromisos fijos. '
              'Si lo registras, se contará dos veces.',
              style: AppTextStyles.body,
            ),
          ),
        ],
      ),
    );
  }
}