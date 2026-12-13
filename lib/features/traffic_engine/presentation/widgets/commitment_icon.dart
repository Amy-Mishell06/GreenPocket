import 'package:material_ui/material_ui.dart';
import 'package:simple_icons/simple_icons.dart';

import '../../../../core/design_system/design_system.dart';

/// Ícono de un compromiso fijo: logo de la marca (Spotify, Netflix…) con su
/// color, o un ícono genérico (bus, almuerzo, internet…).
///
/// Los logos vienen de Simple Icons (CC0). Se usan solo para identificar el
/// servicio que paga el usuario. OpenAI/ChatGPT no está en Simple Icons, así
/// que "IA" usa un ícono genérico.
class CommitmentIcon extends StatelessWidget {
  final String? iconKey;
  final double size;

  const CommitmentIcon({super.key, required this.iconKey, this.size = 36});

  static (IconData, Color) visualFor(String? key) => switch (key) {
        'spotify' => (SimpleIcons.spotify, SimpleIconColors.spotify),
        'netflix' => (SimpleIcons.netflix, SimpleIconColors.netflix),
        'youtube' => (SimpleIcons.youtube, SimpleIconColors.youtube),
        'google_one' => (SimpleIcons.google, const Color(0xFF4285F4)),
        'icloud' => (SimpleIcons.icloud, SimpleIconColors.icloud),
        'github' => (SimpleIcons.github, SimpleIconColors.github),
        'notion' => (SimpleIcons.notion, SimpleIconColors.notion),
        'ai' => (Icons.auto_awesome_rounded, const Color(0xFF10A37F)),
        'bus' => (Icons.directions_bus_rounded, AppColors.statusYellowAccent),
        'lunch' => (Icons.lunch_dining_rounded, AppColors.statusRedAccent),
        'phone' => (Icons.smartphone_rounded, AppColors.inkBorder),
        'internet' => (Icons.wifi_rounded, const Color(0xFF2563EB)),
        'utilities' => (Icons.lightbulb_rounded, AppColors.statusYellowAccent),
        'gym' => (Icons.fitness_center_rounded, AppColors.statusGreenAccent),
        'hosting' => (Icons.dns_rounded, const Color(0xFF7C3AED)),
        'software' => (Icons.code_rounded, AppColors.inkBorder),
        'invoicing' => (Icons.receipt_long_rounded, AppColors.statusGreenAccent),
        _ => (Icons.push_pin_rounded, AppColors.textMuted),
      };

  @override
  Widget build(BuildContext context) {
    final (icon, color) = visualFor(iconKey);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.inkBorder, width: 2),
      ),
      alignment: Alignment.center,
      child: Icon(icon, color: color, size: size * 0.55),
    );
  }
}
