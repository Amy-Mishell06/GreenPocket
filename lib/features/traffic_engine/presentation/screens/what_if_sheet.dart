import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../core/design_system/design_system.dart';
import '../../../../core/utils/money_formatter.dart';
import '../../domain/entities/compensation_mode.dart';
import '../../domain/entities/traffic_status.dart';
import '../../domain/entities/what_if_result.dart';
import '../providers/traffic_engine_provider.dart';
import '../widgets/compensation_banner.dart';
import '../widgets/mochi_mood.dart';
import '../widgets/mochi_peek.dart';
import '../widgets/status_ui.dart';

/// Abre el simulador "¿Y si compro?" (Innovación 1).
/// [onRegister] permite pasar el monto al formulario de gasto real.
Future<void> showWhatIfSheet(
  BuildContext context, {
  void Function(double amount)? onRegister,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.backgroundCanvas,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      side: BorderSide(color: AppColors.inkBorder, width: 2),
    ),
    builder: (_) => WhatIfSheet(onRegister: onRegister),
  );
}

class WhatIfSheet extends StatefulWidget {
  final void Function(double amount)? onRegister;

  const WhatIfSheet({super.key, this.onRegister});

  @override
  State<WhatIfSheet> createState() => _WhatIfSheetState();
}

class _WhatIfSheetState extends State<WhatIfSheet> {
  double _amount = 0;
  late double _max;
  WhatIfResult? _result;
  TrafficStatus? _lastStatus;

  @override
  void initState() {
    super.initState();
    final engine = context.read<TrafficEngineProvider>();
    final s = engine.summary;
    // Rango del slider: suficiente para cruzar a Rojo con margen.
    final reference = s == null ? 20.0 : s.todayQuota * 2 + s.baseSavings;
    _max = ((reference < 20 ? 20 : reference) / 5).ceil() * 5.0;
    _result = engine.simulate(0);
    _lastStatus = _result?.after.status;
  }

  void _onChanged(double value) {
    final rounded = (value * 4).round() / 4; // pasos de $0.25
    final result = context.read<TrafficEngineProvider>().simulate(rounded);
    if (result == null) return;

    final newStatus = result.after.status;
    final previous = _lastStatus;
    if (previous != null && newStatus.severity > previous.severity) {
      // Vibra al cruzar un umbral: más fuerte si llega a Rojo.
      newStatus == TrafficStatus.red
          ? HapticFeedback.heavyImpact()
          : HapticFeedback.mediumImpact();
    }

    setState(() {
      _amount = rounded;
      _result = result;
      _lastStatus = newStatus;
    });
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final mode = context.select<TrafficEngineProvider, CompensationMode?>(
      (e) => e.cycle?.mode,
    );

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: AppColors.inkBorder,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text('¿Y si compro?', style: AppTextStyles.title),
              Text(
                'Desliza para probar un gasto antes de pagar.',
                style: AppTextStyles.label,
              ),
              const SizedBox(height: 18),
              if (result == null)
                Text('Crea un presupuesto primero.', style: AppTextStyles.body)
              else ...[
                // Mochi asomado sobre la compra: su cara cambia en vivo con el
                // slider (Verde feliz → Amarillo preocupado → Rojo alarmado).
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(
                        top: MochiPeek.overhang(_mochiWidth),
                      ),
                      child: _simulationCard(context, result),
                    ),
                    Positioned(
                      top: 0,
                      left: 12,
                      child: MochiPeek(
                        status: result.after.status,
                        width: _mochiWidth,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _MochiSays(MochiMood.fromStatus(result.after.status)),
                const SizedBox(height: 16),
                if (result.plans.isNotEmpty && mode != null)
                  CompensationBanner(
                    plans: result.plans,
                    selected: mode,
                    title: 'Si lo compras, compensarías así',
                  ),
                const SizedBox(height: 20),
                if (widget.onRegister != null)
                  SizedBox(
                    width: double.infinity,
                    child: NeoButton(
                      label: 'Registrar este gasto',
                      icon: Icons.add_rounded,
                      onPressed: _amount <= 0
                          ? null
                          : () {
                              Navigator.of(context).pop();
                              widget.onRegister!(_amount);
                            },
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static const double _mochiWidth = 120;

  Widget _simulationCard(BuildContext context, WhatIfResult result) {
    return NeoCard(
      backgroundColor: result.after.status.background,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Compra hipotética', style: AppTextStyles.label),
              Text(
                MoneyFormatter.format(_amount),
                style: AppTextStyles.heroAmount.copyWith(fontSize: 34),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: AppColors.inkBorder,
              inactiveTrackColor: AppColors.surfaceCard,
              thumbColor: AppColors.inkBorder,
              overlayColor: Colors.transparent,
              trackHeight: 6,
            ),
            child: Slider(
              value: _amount.clamp(0.0, _max),
              max: _max,
              onChanged: _onChanged,
              semanticFormatterCallback: MoneyFormatter.format,
            ),
          ),
          Row(
            children: [
              _StatusTag(result.before.status, label: 'Ahora'),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Icon(
                  Icons.arrow_forward_rounded,
                  color: AppColors.inkBorder,
                ),
              ),
              _StatusTag(result.after.status, label: 'Después'),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Disponible seguro hoy quedaría en '
            '${MoneyFormatter.format(result.after.availableToday)}',
            style: AppTextStyles.body.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// Lo que opina Mochi de la compra simulada.
class _MochiSays extends StatelessWidget {
  final MochiMood mood;

  const _MochiSays(this.mood);

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: NeoCard(
        key: ValueKey(mood),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        borderRadius: 14,
        shadowOffset: 2,
        child: Row(
          children: [
            Text('Mochi:', style: AppTextStyles.label),
            const SizedBox(width: 8),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(mood.phrase, style: AppTextStyles.body),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusTag extends StatelessWidget {
  final TrafficStatus status;
  final String label;

  const _StatusTag(this.status, {required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.label),
        const SizedBox(height: 4),
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: status.accent,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: AppColors.inkBorder, width: 2),
          ),
          child: Text(
            status.label,
            style: AppTextStyles.button.copyWith(fontSize: 13),
          ),
        ),
      ],
    );
  }
}
