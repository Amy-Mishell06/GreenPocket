import 'package:material_ui/material_ui.dart';

import 'package:green_pocket/core/design_system/design_system.dart';
import 'package:green_pocket/core/design_system/design_preview_screen.dart';

void main() {
  runApp(const GreenPocketApp());
}

class GreenPocketApp extends StatelessWidget {
  const GreenPocketApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GreenPocket',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const DesignPreviewScreen(),
    );
  }
}