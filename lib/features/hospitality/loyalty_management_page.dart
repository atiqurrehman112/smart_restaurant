import 'package:material_ui/material_ui.dart';

import '../auth/auth_scope.dart';
import '../auth/models/auth_account.dart';
import 'hospitality_repository.dart';
import 'rewards_page.dart';
import '../catalog/widgets/money_input.dart';

class LoyaltyManagementPage extends StatefulWidget {
  const LoyaltyManagementPage({super.key, this.embedded = true});
  final bool embedded;
  @override
  State<LoyaltyManagementPage> createState() => _LoyaltyManagementPageState();
}

class _LoyaltyManagementPageState extends State<LoyaltyManagementPage> {
  final _name = TextEditingController(),
      _description = TextEditingController(),
      _stamps = TextEditingController(text: '5'),
      _minimum = TextEditingController(text: '0');
  bool _enabled = false, _loaded = false, _busy = false;
  String? _item, _error;
  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _stamps.dispose();
    _minimum.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final required = int.tryParse(_stamps.text),
        paisa = parsePaisa(_minimum.text);
    if (required == null ||
        required < 1 ||
        required > 50 ||
        paisa == null ||
        paisa < 0 ||
        _item == null) {
      setState(
        () => _error = 'Choose an item, 1–50 required stamps and a nonnegative minimum total in PKR.',
      );
      return;
    }
    if (_busy) return;
    final repository = HospitalityScope.of(context);
    if (repository == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await repository.call('saveLoyaltySettings', {
        'enabled': _enabled,
        'requiredStamps': required,
        'minimumTotalMinor': paisa,
        'rewardName': _name.text.trim(),
        'description': _description.text.trim(),
        'menuItemId': _item,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Loyalty policy saved. Existing redemptions keep their original terms.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e is HospitalityFailure
              ? e.message
              : 'Policy could not be saved.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _fulfil(HospitalityRecord record) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (!await confirmHospitality(
        context,
        'Confirm reward fulfilment?',
        'Confirm only after handing over one ${record['itemName']} at ${record['tableLabel']}.',
      )) {
        return;
      }
      if (!mounted) return;
      final repository = HospitalityScope.of(context);
      if (repository == null) {
        throw const HospitalityFailure('Reward service unavailable.');
      }
      await repository.call('fulfilLoyaltyReward', {'id': record['id']});
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e is HospitalityFailure
              ? e.message
              : 'Fulfilment unavailable. Refresh and retry.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = AuthScope.of(context).account!,
        admin = account.role == AppRole.admin;
    if (![AppRole.admin, AppRole.waiter].contains(account.role)) {
      return const Text(
        'Authorized waiter or administrator access is required.',
      );
    }
    final rid = account.restaurantId!;
    return HospitalityFrame(
      title: 'Restaurant rewards',
      embedded: widget.embedded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            admin ? 'Loyalty and Rewards' : 'Complimentary reward fulfilment',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const Text(
            'Only real completed and paid orders earn stamps. No arbitrary balance edits, online payments or automatic order discounts.',
          ),
          if (_error != null) Text(_error!),
          if (_busy) const LinearProgressIndicator(),
          if (admin)
            HospitalityDocument(
              path: 'restaurants/$rid/loyaltySettings/current',
              builder: (policy) {
                if (!_loaded) {
                  _loaded = true;
                  _name.text =
                      policy['rewardName'] as String? ?? 'A drink on us';
                  _description.text =
                      policy['description'] as String? ??
                      'One complimentary drink, fulfilled separately by staff.';
                  _enabled = policy['enabled'] == true;
                  _stamps.text = '${policy['requiredStamps'] ?? 5}';
                  _minimum.text = editMoney(
                    policy['minimumTotalMinor'] as int? ?? 0,
                  );
                  _item = policy['menuItemId'] as String?;
                }
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SwitchListTile(
                          title: const Text('Enable loyalty rewards'),
                          value: _enabled,
                          onChanged: _busy
                              ? null
                              : (v) => setState(() => _enabled = v),
                        ),
                        TextField(
                          controller: _name,
                          enabled: !_busy,
                          maxLength: 80,
                          decoration: const InputDecoration(
                            labelText: 'Reward name',
                          ),
                        ),
                        TextField(
                          controller: _description,
                          enabled: !_busy,
                          maxLength: 300,
                          decoration: const InputDecoration(
                            labelText: 'Reward description',
                          ),
                        ),
                        TextField(
                          controller: _stamps,
                          enabled: !_busy,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Stamps required (1–50)',
                          ),
                        ),
                        TextField(
                          controller: _minimum,
                          enabled: !_busy,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Minimum qualifying order total (PKR)',
                          ),
                        ),
                        const Text(
                          'Every qualifying order earns exactly one stamp. Guest earnings stay with the same UID on linking.',
                        ),
                        const SizedBox(height: 16),
                        HospitalityRecords(
                          collection: 'restaurants/$rid/menuItems',
                          limit: 100,
                          filters: {'archived': false},
                          builder: (items) {
                            final eligible = items
                                .where(
                                  (i) =>
                                      i['available'] == true &&
                                      !(i['options'] as List).any(
                                        (o) => o['kind'] == 'size',
                                      ),
                                )
                                .toList();
                            return DropdownMenu<String>(
                              label: const Text('Complimentary menu item'),
                              initialSelection:
                                  eligible.any((i) => i['id'] == _item)
                                  ? _item
                                  : null,
                              enabled: !_busy,
                              onSelected: (v) => setState(() => _item = v),
                              dropdownMenuEntries: [
                                for (final i in eligible)
                                  DropdownMenuEntry(
                                    value: i['id'] as String,
                                    label: i['name'] as String,
                                  ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: _busy ? null : _save,
                          child: const Text('Save loyalty policy'),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          const SizedBox(height: 24),
          if (admin)
            HospitalityDocument(
              path: 'restaurantLoyaltyStats/$rid',
              builder: (stats) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    'All-time loyalty: ${stats['earnedOrders'] ?? 0} qualifying orders · ${stats['earnedStamps'] ?? 0} earned stamps · ${stats['spentStamps'] ?? 0} spent stamps · ${stats['issuedRewards'] ?? 0} issued rewards · ${stats['pendingRewards'] ?? 0} pending · ${stats['fulfilledRewards'] ?? 0} fulfilled',
                  ),
                ),
              ),
            ),
          HospitalityRecords(
            collection: 'rewardRedemptions',
            limit: 100,
            filters: {'restaurantId': rid},
            builder: (records) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${records.length} issued rewards in latest 100 · ${records.where((r) => r['status'] == 'pending').length} pending · ${records.where((r) => r['status'] == 'fulfilled').length} fulfilled',
                ),
                if (records.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('No rewards issued yet.'),
                  ),
                for (final r in records)
                  RewardRecordCard(
                    record: r,
                    action: r['status'] == 'pending'
                        ? TextButton(
                            onPressed: _busy ? null : () => _fulfil(r),
                            child: const Text('Fulfil complimentary reward'),
                          )
                        : null,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
