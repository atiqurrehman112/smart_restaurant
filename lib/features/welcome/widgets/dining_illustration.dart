import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';

// Decorative artwork only: there are no menu or ordering controls here.
class DiningIllustration extends StatelessWidget {
  const DiningIllustration({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: compact ? 190 : 380),
            child: AspectRatio(
              aspectRatio: 1,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppTheme.gold.withValues(alpha: 0.12),
                      ),
                      gradient: RadialGradient(
                        colors: [
                          AppTheme.gold.withValues(alpha: 0.13),
                          AppTheme.gold.withValues(alpha: 0.01),
                        ],
                      ),
                    ),
                  ),
                  FractionallySizedBox(
                    widthFactor: 0.86,
                    heightFactor: 0.86,
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppTheme.surface,
                        border: Border.all(
                          color: AppTheme.gold.withValues(alpha: 0.35),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.25),
                            blurRadius: 40,
                            offset: const Offset(0, 20),
                          ),
                        ],
                      ),
                    ),
                  ),
                  FractionallySizedBox(
                    widthFactor: 0.69,
                    heightFactor: 0.69,
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppTheme.gold.withValues(alpha: 0.14),
                        ),
                      ),
                    ),
                  ),
                  Icon(
                    Icons.room_service_outlined,
                    size: compact ? 80 : 136,
                    color: AppTheme.gold,
                  ),
                  Align(
                    alignment: const Alignment(0.72, -0.72),
                    child: Container(
                      padding: EdgeInsets.all(compact ? 8 : 12),
                      decoration: const BoxDecoration(
                        color: AppTheme.gold,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.auto_awesome_rounded,
                        size: compact ? 16 : 24,
                        color: AppTheme.charcoal,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (!compact) ...[
            const SizedBox(height: 36),
            Text(
              'THE TABLE IS YOURS',
              style: Theme.of(context).textTheme.labelSmall,
            ),
            const SizedBox(height: 12),
            Text(
              'Make yourself at home.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ],
        ],
      ),
    );
  }
}
