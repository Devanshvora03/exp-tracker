import 'models/models.dart';

/// Household settlement math.
///
/// Each expense is split among members. The payer is credited the full amount.
/// Recorded settlements then move money back. Remaining nets are simplified
/// into the fewest "A pays B" suggestions.
class SettlementMath {
  static Map<String, double> sharesFor(Expense expense, List<Profile> members) {
    if (members.isEmpty) return {};
    switch (expense.splitType) {
      case SplitType.payerOnly:
        return {
          for (final m in members) m.id: m.id == expense.paidBy ? expense.amount : 0,
        };
      case SplitType.custom:
        if (expense.splits.isNotEmpty) {
          return {for (final s in expense.splits) s.userId: s.amount};
        }
        continue equal;
      equal:
      case SplitType.equal:
        final share = expense.amount / members.length;
        return {for (final m in members) m.id: share};
    }
  }

  static Map<String, double> netBalances({
    required List<Profile> members,
    required List<Expense> expenses,
    required List<Settlement> settlements,
  }) {
    final net = {for (final m in members) m.id: 0.0};
    for (final expense in expenses) {
      net[expense.paidBy] = (net[expense.paidBy] ?? 0) + expense.amount;
      final shares = sharesFor(expense, members);
      shares.forEach((userId, share) {
        net[userId] = (net[userId] ?? 0) - share;
      });
    }
    for (final s in settlements) {
      net[s.fromUser] = (net[s.fromUser] ?? 0) + s.amount;
      net[s.toUser] = (net[s.toUser] ?? 0) - s.amount;
    }
    return net;
  }

  static List<SettleSuggestion> simplify(Map<String, double> net) {
    final debtors = <MapEntry<String, double>>[];
    final creditors = <MapEntry<String, double>>[];
    net.forEach((id, value) {
      if (value < -0.5) debtors.add(MapEntry(id, -value));
      if (value > 0.5) creditors.add(MapEntry(id, value));
    });
    debtors.sort((a, b) => b.value.compareTo(a.value));
    creditors.sort((a, b) => b.value.compareTo(a.value));

    final suggestions = <SettleSuggestion>[];
    var i = 0;
    var j = 0;
    while (i < debtors.length && j < creditors.length) {
      final pay = debtors[i].value < creditors[j].value
          ? debtors[i].value
          : creditors[j].value;
      if (pay > 0.5) {
        suggestions.add(SettleSuggestion(
          fromUserId: debtors[i].key,
          toUserId: creditors[j].key,
          amount: double.parse(pay.toStringAsFixed(2)),
        ));
      }
      debtors[i] = MapEntry(debtors[i].key, debtors[i].value - pay);
      creditors[j] = MapEntry(creditors[j].key, creditors[j].value - pay);
      if (debtors[i].value <= 0.5) i++;
      if (creditors[j].value <= 0.5) j++;
    }
    return suggestions;
  }
}
