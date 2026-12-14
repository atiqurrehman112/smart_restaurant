import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 48});

  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: AppTheme.gold.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(size * 0.3),
          border: Border.all(color: AppTheme.gold.withValues(alpha: 0.4)),
        ),
        child: Padding(
          padding: EdgeInsets.all(size * .08),
          child: Image.asset(
            'assets/images/restaurant-mark.png',
            fit: BoxFit.contain,
          ),
        ),
      ),
    );
  }
}
