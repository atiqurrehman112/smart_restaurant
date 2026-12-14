import 'package:material_ui/material_ui.dart';

import '../auth/auth_scope.dart';
import '../orders/commerce_scope.dart';
import '../orders/order_models.dart';
import 'hospitality_repository.dart';

class ReviewPage extends StatefulWidget {
  const ReviewPage({super.key, this.orderId});
  final String? orderId;
  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage> {
  final _comment = TextEditingController();
  int _rating = 0;
  final _dimensions = <String, int>{};
  bool _busy = false, _confirmed = false;
  String? _error;
  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_busy) return;
    if (_rating < 1 || _comment.text.trim().length > 1000) {
      setState(
        () => _error =
            'Choose one to five stars and use at most 1000 comment characters.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repository = HospitalityScope.of(context);
      if (repository == null) {
        throw const HospitalityFailure('Review service is unavailable.');
      }
      await repository.call('submitCustomerReview', {
        'orderId': widget.orderId,
        'overall': _rating,
        'ratings': _dimensions,
        'comment': _comment.text.trim(),
      });
      if (mounted) setState(() => _confirmed = true);
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e is HospitalityFailure
              ? e.message
              : 'Feedback could not be confirmed. Retry the same submission.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = AuthScope.of(context).account!;
    return HospitalityFrame(
      title: 'Private reviews',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Your experience matters',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 12),
          const Text(
            'Feedback is private to you and authorized restaurant management. It is not published. One immutable review per completed and confirmed paid order.',
          ),
          if (account.isAnonymous) ...[
            const SizedBox(height: 20),
            const Text(
              'Link and verify your existing guest account before reviewing. Your order ownership stays with the same UID.',
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pushNamed('/signup'),
              child: const Text('Upgrade guest account'),
            ),
          ] else if (widget.orderId == null) ...[
            const SizedBox(height: 20),
            StreamBuilder<List<RestaurantOrder>>(
              stream: CommerceScope.of(context).repository
                  ?.history(account.uid),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Text(
                    'Eligible orders unavailable or offline. Open Order history and retry.',
                  );
                }
                if (!snapshot.hasData) return const LinearProgressIndicator();
                final eligible = snapshot.data!
                    .where(
                      (o) =>
                          o.status == 'completed' && o.paymentStatus == 'paid',
                    )
                    .toList();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Eligible orders · latest 50'),
                    if (eligible.isEmpty)
                      const Text('No completed and paid orders yet.'),
                    for (final order in eligible)
                      ListTile(
                        title: Text(order.number),
                        subtitle: Text(order.restaurantName),
                        trailing: const Icon(Icons.rate_review_outlined),
                        onTap: () =>
                            Navigator.of(context)
                                .pushNamed('/review', arguments: order.id),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 24),
            const Text('Your submitted feedback'),
            HospitalityRecords(
              collection: 'reviews',
              filters: {'customerUid': account.uid},
              builder: (records) => Column(
                children: [
                  if (records.isEmpty) const Text('No reviews submitted yet.'),
                  for (final r in records) ReviewCard(record: r),
                ],
              ),
            ),
          ] else if (_confirmed) ...[
            const SizedBox(height: 24),
            const Icon(Icons.check_circle_outline, size: 56),
            const Text(
              'Private feedback received. Thank you for sharing your experience.',
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close review confirmation'),
            ),
          ] else ...[
            const SizedBox(height: 24),
            Text('Order reference: ${widget.orderId}'),
            Wrap(
              children: [
                for (var value = 1; value <= 5; value++)
                  IconButton(
                    tooltip: 'Overall $value stars',
                    onPressed: _busy
                        ? null
                        : () => setState(() => _rating = value),
                    icon: Icon(
                      value <= _rating
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      color: Theme.of(context).colorScheme.primary,
                      size: 36,
                    ),
                  ),
              ],
            ),
            Text(
              _rating == 0
                  ? 'Choose your overall rating'
                  : 'Overall: $_rating / 5',
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                for (final dimension in [
                  'food',
                  'service',
                  'cleanliness',
                  'ambience',
                ])
                  DropdownMenu<int>(
                    label: Text('$dimension (optional)'),
                    enabled: !_busy,
                    initialSelection: 0,
                    onSelected: (value) => setState(() {
                      if (value == null || value == 0) {
                        _dimensions.remove(dimension);
                      } else {
                        _dimensions[dimension] = value;
                      }
                    }),
                    dropdownMenuEntries: [
                      const DropdownMenuEntry(value: 0, label: 'Not rated'),
                      for (var i = 1; i <= 5; i++)
                        DropdownMenuEntry(value: i, label: '$i stars'),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _comment,
              enabled: !_busy,
              maxLength: 1000,
              minLines: 3,
              maxLines: 6,
              decoration: const InputDecoration(
                labelText: 'Private feedback (optional)',
              ),
            ),
            if (_error != null) Text(_error!),
            if (_busy) const LinearProgressIndicator(),
            FilledButton(
              onPressed: _busy ? null : _send,
              child: const Text('Submit private review'),
            ),
            const Text(
              'The server independently checks order ownership, completion, payment and duplicate submissions.',
            ),
          ],
        ],
      ),
    );
  }
}

class ReviewCard extends StatelessWidget {
  const ReviewCard({super.key, required this.record});
  final HospitalityRecord record;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${record['overall']} / 5 · ${record['orderNumber']}',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text(recordTime(record['createdAt'])),
          if ((record['comment'] as String).isNotEmpty)
            Text(record['comment'] as String),
          for (final entry in (record['ratings'] as Map).entries)
            Text('${entry.key}: ${entry.value} / 5'),
          const Text(
            'Private management feedback · ratings and text cannot be edited by staff.',
          ),
        ],
      ),
    ),
  );
}
