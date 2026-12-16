import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import 'hospitality_repository.dart';

const serviceIcons = {
  'waiter': Icons.room_service_outlined,
  'water': Icons.water_drop_outlined,
  'bill': Icons.receipt_long_outlined,
  'other': Icons.more_horiz_rounded,
};

class ServiceTiles extends StatelessWidget {
  const ServiceTiles({
    super.key,
    required this.onChoose,
    this.selected,
    this.compact = false,
  });
  final ValueChanged<String>? onChoose;
  final String? selected;
  final bool compact;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
      final columns = bounds.maxWidth >= (compact ? 310 : 490) * scale
          ? 4
          : bounds.maxWidth >= 220 * scale
          ? 2
          : 1;
      final width = (bounds.maxWidth - 8 * (columns - 1)) / columns;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final entry in serviceIcons.entries)
            SizedBox(
              width: width,
              child: Semantics(
                button: true,
                selected: selected == null ? null : selected == entry.key,
                enabled: onChoose != null,
                label: requestLabel(entry.key),
                child: Material(
                  color: selected == entry.key
                      ? AppTheme.gold.withValues(alpha: .13)
                      : AppTheme.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: selected == entry.key
                          ? AppTheme.gold
                          : Colors.transparent,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: ValueKey('service-${entry.key}'),
                    onTap: onChoose == null ? null : () => onChoose!(entry.key),
                    child: ExcludeSemantics(
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          vertical: compact ? 13 : 16,
                          horizontal: 4,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              entry.value,
                              color: selected == entry.key || compact
                                  ? AppTheme.gold
                                  : AppTheme.cream,
                              size: 25,
                            ),
                            const SizedBox(height: 7),
                            Text(
                              compact
                                  ? const {
                                      'waiter': 'Waiter',
                                      'water': 'Water',
                                      'bill': 'Bill',
                                      'other': 'Other',
                                    }[entry.key]!
                                  : requestLabel(entry.key),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 13,
                                height: 1.25,
                                color: AppTheme.cream,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}
