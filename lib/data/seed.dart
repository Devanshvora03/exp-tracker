import '../core/config.dart';
import 'models/models.dart';

class DemoHousehold {
  static const ashaId = '11111111-1111-1111-1111-111111111111';
  static const rohanId = '22222222-2222-2222-2222-222222222222';
  static const meeraId = '33333333-3333-3333-3333-333333333333';

  static const members = [
    Profile(
      id: ashaId,
      email: 'keval@hearth.home',
      displayName: 'Keval',
      avatarColor: '#1B8A6B',
    ),
    Profile(
      id: rohanId,
      email: 'devansh@hearth.home',
      displayName: 'Devansh',
      avatarColor: '#2B6CB0',
    ),
    Profile(
      id: meeraId,
      email: 'dhruvi@hearth.home',
      displayName: 'Dhruvi',
      avatarColor: '#0E7490',
    ),
  ];

  static Profile? byEmail(String email) {
    final needle = email.trim().toLowerCase();
    for (final member in members) {
      if (member.email == needle) return member;
    }
    return null;
  }

  static Profile? byName(String name) {
    final needle = name.trim().toLowerCase();
    for (final member in members) {
      if (member.displayName.toLowerCase() == needle) return member;
    }
    return null;
  }

  static List<Category> categories() {
    const roots = [
      ('c-groceries', 'Groceries', 'shopping_basket', '#5E8A78'),
      ('c-shopping', 'Shopping', 'shopping_bag', '#C86B4E'),
      ('c-food', 'Food / Dining Out', 'restaurant', '#D4845A'),
      ('c-gifts', 'Gifts', 'card_giftcard', '#B76E79'),
      ('c-fuel', 'Petrol / Fuel', 'local_gas_station', '#6B7C85'),
      ('c-maint', 'Maintenance', 'handyman', '#8A7355'),
      ('c-car', 'Car / Vehicle', 'directions_car', '#4F6D7A'),
      ('c-vmain', 'Vehicle Maintenance', 'build', '#5C6B73'),
      ('c-util', 'Utilities', 'bolt', '#C4923A'),
      ('c-health', 'Healthcare / Medical', 'favorite', '#C4544A'),
      ('c-ent', 'Entertainment', 'movie', '#7A6A9A'),
      ('c-travel', 'Travel', 'flight', '#3F6B8A'),
      ('c-edu', 'Education', 'school', '#4F7A6A'),
      ('c-care', 'Personal Care', 'spa', '#A67C6D'),
      ('c-misc', 'Miscellaneous', 'more_horiz', '#7A746C'),
    ];
    final list = [
      for (final c in roots)
        Category(
          id: c.$1,
          groupId: AppConfig.householdGroupId,
          name: c.$2,
          icon: c.$3,
          color: c.$4,
          isSystem: true,
        ),
    ];
    const tags = [
      'OTT',
      'Phone / Calls',
      'Internet',
      'Google Drive',
      'Flat / Rent',
      'Caretakers / Help',
    ];
    for (var i = 0; i < tags.length; i++) {
      list.add(Category(
        id: 'c-maint-$i',
        groupId: AppConfig.householdGroupId,
        name: tags[i],
        icon: 'label',
        color: '#8A7355',
        parentId: 'c-maint',
        isSystem: true,
      ));
    }
    return list;
  }

  static List<Expense> sampleExpenses(DateTime now) {
    final month = DateTime(now.year, now.month, 1);
    DateTime day(int d) => DateTime(month.year, month.month, d.clamp(1, 28));
    Expense e({
      required String id,
      required double amount,
      required String category,
      required String note,
      required int date,
      required String paid,
      required String added,
      ExpenseType type = ExpenseType.oneTime,
      String? sub,
      String method = 'UPI',
      SplitType split = SplitType.equal,
    }) {
      return Expense(
        id: id,
        groupId: AppConfig.householdGroupId,
        amount: amount,
        currency: 'INR',
        categoryId: category,
        subcategory: sub,
        description: note,
        expenseDate: day(date),
        type: type,
        addedBy: added,
        paidBy: paid,
        paymentMethod: method,
        splitType: split,
        createdAt: day(date),
      );
    }

    return [
      e(id: 'e1', amount: 4280, category: 'c-groceries', note: 'Weekly market + staples', date: 3, paid: ashaId, added: ashaId),
      e(id: 'e2', amount: 18500, category: 'c-maint', note: 'Flat rent', date: 1, paid: rohanId, added: rohanId, type: ExpenseType.recurring, sub: 'Flat / Rent', method: 'Bank'),
      e(id: 'e3', amount: 1499, category: 'c-util', note: 'Electricity bill', date: 6, paid: meeraId, added: meeraId, type: ExpenseType.recurring),
      e(id: 'e4', amount: 1860, category: 'c-food', note: 'Sunday lunch', date: 8, paid: ashaId, added: meeraId, method: 'Card'),
      e(id: 'e5', amount: 2500, category: 'c-fuel', note: 'Petrol fill', date: 11, paid: rohanId, added: rohanId, method: 'UPI'),
      e(id: 'e6', amount: 999, category: 'c-maint', note: 'Fibre internet', date: 5, paid: meeraId, added: meeraId, type: ExpenseType.recurring, sub: 'Internet'),
      e(id: 'e7', amount: 649, category: 'c-ent', note: 'Two film tickets', date: 14, paid: ashaId, added: ashaId),
      e(id: 'e8', amount: 3200, category: 'c-health', note: 'Clinic visit', date: 16, paid: meeraId, added: rohanId, split: SplitType.payerOnly),
      e(id: 'e9', amount: 760, category: 'c-groceries', note: 'Milk, bread, fruit', date: 18, paid: rohanId, added: rohanId),
      e(id: 'e10', amount: 2100, category: 'c-vmain', note: 'Oil change', date: 20, paid: rohanId, added: rohanId),
    ];
  }

  static List<RecurringTemplate> sampleTemplates() {
    return [
      const RecurringTemplate(
        id: 't1',
        groupId: AppConfig.householdGroupId,
        amount: 18500,
        currency: 'INR',
        categoryId: 'c-maint',
        subcategory: 'Flat / Rent',
        description: 'Flat rent',
        paidBy: rohanId,
        paymentMethod: 'Bank',
        splitType: SplitType.equal,
        dayOfMonth: 1,
        isActive: true,
        createdBy: rohanId,
      ),
      const RecurringTemplate(
        id: 't2',
        groupId: AppConfig.householdGroupId,
        amount: 1499,
        currency: 'INR',
        categoryId: 'c-util',
        description: 'Electricity bill',
        paidBy: meeraId,
        paymentMethod: 'UPI',
        splitType: SplitType.equal,
        dayOfMonth: 6,
        isActive: true,
        createdBy: meeraId,
      ),
      const RecurringTemplate(
        id: 't3',
        groupId: AppConfig.householdGroupId,
        amount: 999,
        currency: 'INR',
        categoryId: 'c-maint',
        subcategory: 'Internet',
        description: 'Fibre internet',
        paidBy: meeraId,
        paymentMethod: 'UPI',
        splitType: SplitType.equal,
        dayOfMonth: 5,
        isActive: true,
        createdBy: meeraId,
      ),
    ];
  }
}
