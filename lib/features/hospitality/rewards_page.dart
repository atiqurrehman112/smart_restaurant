import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../auth/auth_scope.dart';
import '../customer/customer_scope.dart';
import '../tables/table_scope.dart';
import 'hospitality_repository.dart';
import '../catalog/models/menu_models.dart';
import 'hospitality_models.dart';

class RewardsPage extends StatefulWidget {
  const RewardsPage({super.key, this.restaurantId});
  final String? restaurantId;
  @override
  State<RewardsPage> createState() => _RewardsPageState();
}

class _RewardsPageState extends State<RewardsPage> {
  bool _busy = false, _confirming = false;
  String? _error, _confirmedId;
  HospitalityRecord? _pending;
  Future<void> _redeem(String restaurantId, HospitalityRecord policy) async {
    if (_busy || _confirming) return;
    final repository = HospitalityScope.of(context),
        tables = TableScope.of(context);
    if (repository == null) return;
    setState(() {
      _confirming = true;
      _confirmedId = null;
      _error = null;
    });
    try {
      if (_pending == null) {
        if (!await confirmHospitality(
          context,
          'Redeem complimentary reward?',
          'Spend ${policy['requiredStamps']} stamps on ${policy['rewardName']}? Staff will fulfil one ${policy['itemName'] ?? 'configured item'} separately. Your orders and payments are unchanged.',
        )) {
          return;
        }
        if (!mounted) return;
        setState(() => _busy = true);
        if (!await tables.refresh() ||
            !tables.verified ||
            tables.session!.restaurantId != restaurantId) {
          throw const HospitalityFailure(
            'Reconnect a valid table session at this restaurant before redeeming.',
          );
        }
        _pending = {
          'restaurantId': restaurantId,
          'sessionId': tables.session!.sessionId,
          'configVersion': policy['version'],
          'key': hospitalityKey(),
        };
      }
      if (mounted) {
        setState(() {
          _busy = true;
          _error = null;
        });
      }
      final result = await repository.call('redeemLoyaltyReward', _pending!);
      _pending = null;
      if (mounted) {
        setState(() => _confirmedId = result['redemptionId'] as String);
      }
    } catch (e) {
      if (e is HospitalityFailure && e.definitive) _pending = null;
      if (mounted) {
        setState(
          () => _error = e is HospitalityFailure ? e.message : 'Reward confirmation unavailable. Retry the same request or check history.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _confirming = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = AuthScope.of(context).account!,
        customer = CustomerScope.of(context);
    final restaurantId =
        widget.restaurantId ??
        (TableScope.of(context).verified
            ? TableScope.of(context).session!.restaurantId
            : customer.catalogue?.restaurant.id);
    if (restaurantId == null) {
      return const HospitalityFrame(
        title: 'Loyalty rewards',
        child: Text('Load your restaurant menu before opening its rewards.'),
      );
    }
    return HospitalityFrame(
      title: 'Loyalty rewards',
      child: HospitalityDocument(
        path: 'restaurants/$restaurantId/loyaltySettings/current',
        builder: (policy) => HospitalityDocument(
          path: 'restaurants/$restaurantId/loyaltyAccounts/${account.uid}',
          builder: (balance) {
            final accountBalance = LoyaltyBalance(balance),
                terms = RewardPolicy(policy);
            final stamps = accountBalance.balance,
                target = terms.requiredStamps;
            final enabled = terms.enabled;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xff393127), Color(0xff23231f)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    border: Border.all(
                      color: AppTheme.gold.withValues(alpha: .4),
                    ),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.workspace_premium_outlined,
                        color: AppTheme.gold,
                        size: 30,
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Smart Restaurant rewards',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      Text(
                        customer.catalogue?.restaurant.id == restaurantId
                            ? customer.catalogue!.restaurant.name
                            : 'Restaurant rewards',
                      ),
                      const SizedBox(height: 20),
                      Text(
                        '$stamps earned stamps available',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (var i = 0; i < target; i++)
                            Semantics(
                              label:
                                  'Stamp ${i + 1}${i < stamps ? ' collected' : ' empty'}',
                              child: CircleAvatar(
                                radius: 19,
                                backgroundColor: AppTheme.charcoal,
                                child: Icon(
                                  i < stamps
                                      ? Icons.verified_rounded
                                      : Icons.circle_outlined,
                                  color: i < stamps
                                      ? AppTheme.gold
                                      : AppTheme.muted,
                                  size: 28,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        enabled
                            ? '${stamps ~/ target} rewards available · $target stamps per reward'
                            : 'Rewards are paused or not configured. Existing stamps and pending rewards are preserved.',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  policy['rewardName'] as String? ?? 'Complimentary reward',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                Text(
                  policy['description'] as String? ??
                      'Ask management about current rewards.',
                ),
                Text(
                  'One stamp per qualifying completed and confirmed paid order. Minimum order total: ${formatMoney(policy['minimumTotalMinor'] as int? ?? 0)}.',
                ),
                if (account.isAnonymous) ...[
                  const SizedBox(height: 16),
                  const Text(
                    'Link and verify this account to redeem. You keep the stamps earned as a guest.',
                  ),
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pushNamed('/signup'),
                    child: const Text('Upgrade guest account'),
                  ),
                ] else
                  FilledButton(
                    onPressed:
                        _busy ||
                            _confirming ||
                            (!enabled && _pending == null) ||
                            (stamps < target && _pending == null)
                        ? null
                        : () => _redeem(restaurantId, policy),
                    child: Text(
                      _pending == null
                          ? 'Redeem reward'
                          : 'Retry same redemption',
                    ),
                  ),
                if (_busy) const LinearProgressIndicator(),
                if (_error != null) Text(_error!),
                if (_confirmedId != null)
                  const Text(
                    'Reward redemption confirmed. See its current status in Reward history. Your order total is unchanged.',
                  ),
                const SizedBox(height: 24),
                Text(
                  'Reward history',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                HospitalityRecords(
                  collection: 'rewardRedemptions',
                  filters: {
                    'customerUid': account.uid,
                    'restaurantId': restaurantId,
                  },
                  builder: (records) => Column(
                    children: [
                      if (records.isEmpty)
                        const Text('No rewards redeemed yet.'),
                      for (final r in records) RewardRecordCard(record: r),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Stamp ledger · latest 50 events',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                HospitalityRecords(
                  collection: 'loyaltyTransactions',
                  filters: {
                    'customerUid': account.uid,
                    'restaurantId': restaurantId,
                  },
                  builder: (records) => Column(
                    children: [
                      if (records.isEmpty) const Text('No stamp activity yet.'),
                      for (final r in records)
                        ListTile(
                          title: Text(
                            '${r['type'] == 'earn' ? '+' : ''}${r['stamps']} stamps · ${r['type']}',
                          ),
                          subtitle: Text(
                            '${recordTime(r['createdAt'])} · Balance after: ${r['balanceAfter']}',
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class RewardRecordCard extends StatelessWidget {
  const RewardRecordCard({super.key, required this.record, this.action});
  final HospitalityRecord record;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${record['rewardName']} · ${record['itemName']}',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text(
            '${record['tableLabel']} · ${record['costStamps']} stamps · ${record['status']}',
          ),
          Text(recordTime(record['createdAt'])),
          if (record['fulfilledAt'] != null)
            Text('Fulfilled ${recordTime(record['fulfilledAt'])}'),
          const Text(
            'Complimentary item fulfilled separately. Original orders and payments are unchanged.',
          ),
          ?action,
        ],
      ),
    ),
  );
}
