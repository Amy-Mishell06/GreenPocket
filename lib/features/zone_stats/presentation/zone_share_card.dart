import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/design_system/design_system.dart';
import '../../../core/utils/money_formatter.dart';
import '../../auth/presentation/providers/auth_provider.dart';
import 'zone_share_provider.dart';

/// Permiso para compartir el gasto por zona de forma anónima (A9.2). Antes
/// de activar se explica qué sale del teléfono y qué no.
class ZoneShareCard extends StatelessWidget {
  const ZoneShareCard({super.key});

  Future<void> _toggle(BuildContext context, bool value) async {
    final share = context.read<ZoneShareProvider>();
    if (!value) return share.setConsent(false);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => const _ConsentDialog(),
    );
    if (ok ?? false) await share.setConsent(true);
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = context.select<AuthProvider, bool>((a) => a.isSignedIn);
    final share = context.watch<ZoneShareProvider>();
    final last = share.lastSent;

    final String status;
    if (!signedIn) {
      status = 'Inicia sesión para poder compartir.';
    } else if (share.sending) {
      status = 'Enviando…';
    } else if (share.failed) {
      status = 'No se pudo enviar. Se intentará de nuevo más tarde.';
    } else if (share.consent && last != null) {
      status = 'Último envío: ${DateFormatter.relative(last).toLowerCase()}.';
    } else {
      status = 'Solo se envían totales, nunca tus gastos uno por uno.';
    }

    return NeoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.travel_explore_rounded, color: AppColors.inkBorder),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Gasto por zona, anónimo',
                  style: AppTextStyles.button,
                ),
              ),
              Semantics(
                label: 'Compartir el gasto por zona de forma anónima',
                child: Switch(
                  value: signedIn && share.consent,
                  onChanged: signedIn && !share.sending
                      ? (v) => _toggle(context, v)
                      : null,
                  activeThumbColor: AppColors.surfaceCard,
                  activeTrackColor: AppColors.statusGreenAccent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Ayuda a ver cuánto se gasta en cada sector de la ciudad, '
            'comparando con otras personas.',
            style: AppTextStyles.body,
          ),
          const SizedBox(height: 6),
          Text(status, style: AppTextStyles.label),
        ],
      ),
    );
  }
}

class _ConsentDialog extends StatelessWidget {
  const _ConsentDialog();

  @override
  Widget build(BuildContext context) {
    Widget line(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.inkBorder),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: AppTextStyles.body)),
        ],
      ),
    );

    return AlertDialog(
      backgroundColor: AppColors.backgroundCanvas,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: AppColors.inkBorder, width: 2),
      ),
      title: Text('¿Compartir de forma anónima?', style: AppTextStyles.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            line(
              Icons.check_circle_outline_rounded,
              'Se envía el total por semana y categoría de cada zona de '
              'aproximadamente 1 km donde registraste gastos con ubicación.',
            ),
            line(
              Icons.block_rounded,
              'No se envía tu cuenta, tu ubicación exacta ni tus gastos uno '
              'por uno. Los ingresos no se comparten.',
            ),
            line(
              Icons.groups_rounded,
              'Una zona solo aparece cuando la comparten 3 personas o más.',
            ),
            line(
              Icons.info_outline_rounded,
              'Puedes desactivarlo cuando quieras. Lo ya enviado no se puede '
              'borrar porque no queda ligado a tu cuenta.',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text('Ahora no', style: AppTextStyles.button),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text('Compartir', style: AppTextStyles.button),
        ),
      ],
    );
  }
}
