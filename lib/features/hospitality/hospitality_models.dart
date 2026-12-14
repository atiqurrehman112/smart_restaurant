/// Read-only server records. Missing account means a confirmed zero balance,
/// never a locally awarded stamp. All earning/redemption occurs in Functions.
class LoyaltyBalance {
  LoyaltyBalance(Map<String, dynamic> data)
    : balance = data['balance'] as int? ?? 0,
      totalEarned = data['totalEarned'] as int? ?? 0,
      totalSpent = data['totalSpent'] as int? ?? 0;
  final int balance, totalEarned, totalSpent;
}

class RewardPolicy {
  RewardPolicy(Map<String, dynamic> data)
    : enabled = data['enabled'] == true,
      requiredStamps = data['requiredStamps'] as int? ?? 5,
      minimumTotalMinor = data['minimumTotalMinor'] as int? ?? 0,
      version = data['version'] as int? ?? 0;
  final bool enabled;
  final int requiredStamps, minimumTotalMinor, version;
  int availableRewards(LoyaltyBalance account) =>
      account.balance ~/ requiredStamps;
}
