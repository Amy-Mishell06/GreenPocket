import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/design_system.dart';

/// "Continuar con Google" con el logo oficial a color sobre fondo blanco
/// (las guías de marca de Google no permiten recolorear la "G").
class GoogleSignInButton extends StatelessWidget {
  final VoidCallback? onPressed;

  const GoogleSignInButton({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return NeoButton(
      label: 'Continuar con Google',
      backgroundColor: AppColors.surfaceCard,
      leading: SvgPicture.asset(
        'assets/icons/google_g.svg',
        semanticsLabel: 'Google',
      ),
      onPressed: onPressed,
    );
  }
}
