import 'package:material_ui/material_ui.dart';

import '../auth/auth_scope.dart';
import '../auth/models/auth_account.dart';
import 'hospitality_repository.dart';
import 'review_pages.dart';

class AdminReviewsPage extends StatefulWidget {
  const AdminReviewsPage({super.key});
  @override
  State<AdminReviewsPage> createState() => _AdminReviewsPageState();
}

class _AdminReviewsPageState extends State<AdminReviewsPage> {
  int _rating = 0, _days = 0;
  @override
  Widget build(BuildContext context) {
    final account = AuthScope.of(context).account!;
    if (account.role != AppRole.admin) {
      return const Text('Administrator access is required.');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Private customer feedback',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const Text(
          'Overall summaries use all verified reviews. Filters below apply only to the latest 100 review details.',
        ),
        HospitalityDocument(
          path: 'restaurantReviewStats/${account.restaurantId}',
          builder: (stats) {
            final count = stats['count'] as int? ?? 0,
                distribution = stats['distribution'] as Map? ?? {},
                dimensions = stats['dimensions'] as Map? ?? {};
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$count verified reviews · ${count == 0 ? 'No rating yet' : ((stats['sum'] as num) / count).toStringAsFixed(2)} overall',
                    ),
                    for (var i = 5; i >= 1; i--)
                      Text('$i stars: ${distribution['$i'] ?? 0}'),
                    for (final dimension in [
                      'food',
                      'service',
                      'cleanliness',
                      'ambience',
                    ])
                      Text(
                        dimensions[dimension] == null
                            ? '$dimension: not enough data'
                            : '$dimension: ${((dimensions[dimension]['sum'] as num) / (dimensions[dimension]['count'] as num)).toStringAsFixed(2)} / 5',
                      ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            DropdownMenu<int>(
              label: const Text('Overall rating'),
              initialSelection: 0,
              onSelected: (v) => setState(() => _rating = v ?? 0),
              dropdownMenuEntries: [
                const DropdownMenuEntry(value: 0, label: 'All ratings'),
                for (var i = 1; i <= 5; i++)
                  DropdownMenuEntry(value: i, label: '$i stars'),
              ],
            ),
            DropdownMenu<int>(
              label: const Text('Review date'),
              initialSelection: 0,
              onSelected: (v) => setState(() => _days = v ?? 0),
              dropdownMenuEntries: const [
                DropdownMenuEntry(value: 0, label: 'All recent dates'),
                DropdownMenuEntry(value: 7, label: 'Last 7 days'),
                DropdownMenuEntry(value: 30, label: 'Last 30 days'),
              ],
            ),
          ],
        ),
        HospitalityRecords(
          collection: 'reviews',
          limit: 100,
          filters: {'restaurantId': account.restaurantId},
          builder: (records) {
            final visible = records
                .where(
                  (r) =>
                      (_rating == 0 || r['overall'] == _rating) &&
                      (_days == 0 ||
                          DateTime.now()
                                  .difference(
                                    (r['createdAt'] as dynamic).toDate()
                                        as DateTime,
                                  )
                                  .inDays <
                              _days),
                )
                .toList();
            return Column(
              children: [
                if (visible.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('No verified reviews match these filters.'),
                  ),
                for (final r in visible) ReviewCard(record: r),
              ],
            );
          },
        ),
      ],
    );
  }
}
