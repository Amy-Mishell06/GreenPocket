import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_colors.dart';
import '../app_text_styles.dart';
import 'neo_motion.dart';

class NeoPillTab {
  final IconData icon;
  final IconData? selectedIcon;
  final String label;

  const NeoPillTab({required this.icon, required this.label, this.selectedIcon});
}

/// Barra de pestañas flotante en forma de píldora (neo-brutalista).
/// La pestaña activa se ensancha y muestra su nombre; el ícono da un
/// pequeño rebote al seleccionarse.
class NeoPillTabBar extends StatelessWidget {
  final List<NeoPillTab> tabs;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  const NeoPillTabBar({
    super.key,
    required this.tabs,
    required this.selectedIndex,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.inkBorder, width: 2.2),
        boxShadow: const [
          BoxShadow(color: AppColors.inkBorder, offset: Offset(4, 4), blurRadius: 0),
        ],
      ),
      // Las no elegidas son solo ícono; la elegida toma el espacio que sobre
      // y recorta su nombre si no cabe, así la píldora nunca se desborda.
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < tabs.length; i++)
            // flex 0 = tamaño fijo. Siempre se envuelve en Flexible para que
            // el árbol no cambie al elegir otra y la animación no se corte.
            Flexible(
              flex: i == selectedIndex ? 1 : 0,
              child: _PillItem(
                tab: tabs[i],
                selected: i == selectedIndex,
                onTap: () {
                  if (i == selectedIndex) return;
                  HapticFeedback.selectionClick();
                  onSelected(i);
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _PillItem extends StatelessWidget {
  final NeoPillTab tab;
  final bool selected;
  final VoidCallback onTap;

  const _PillItem({required this.tab, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final duration = NeoMotion.of(context, NeoMotion.medium);

    return Semantics(
      button: true,
      selected: selected,
      label: tab.label,
      excludeSemantics: true,
      child: NeoPressable(
        onTap: onTap,
        pressedScale: 0.92,
        child: AnimatedContainer(
          duration: duration,
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.symmetric(horizontal: selected ? 16 : 14, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? AppColors.statusGreenBg : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? AppColors.inkBorder : Colors.transparent,
              width: 2,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Rebote del ícono: la key reinicia la animación al seleccionarse.
              TweenAnimationBuilder<double>(
                key: ValueKey(selected),
                tween: Tween(begin: selected ? 0.7 : 1, end: 1),
                duration: NeoMotion.of(context, NeoMotion.slow),
                curve: Curves.elasticOut,
                builder: (context, s, child) => Transform.scale(scale: s, child: child),
                child: Icon(
                  selected ? (tab.selectedIcon ?? tab.icon) : tab.icon,
                  color: AppColors.inkBorder,
                  size: 24,
                ),
              ),
              Flexible(
                child: AnimatedSize(
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  child: selected
                      ? Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Text(
                            tab.label,
                            style: AppTextStyles.button.copyWith(fontSize: 14),
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
