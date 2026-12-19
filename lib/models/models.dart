enum EntryType { debt, payment }

EntryType entryTypeFromDb(String value) =>
    value == 'payment' ? EntryType.payment : EntryType.debt;

extension EntryTypeLabel on EntryType {
  String get label => this == EntryType.debt ? 'دين' : 'سداد';
}

class Customer {
  final int? id;
  final String name;
  final String phone;
  final DateTime createdAt;

  const Customer({
    this.id,
    required this.name,
    this.phone = '',
    required this.createdAt,
  });

  Map<String, Object?> toMap() => {
        'name': name,
        'phone': phone,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory Customer.fromMap(Map<String, Object?> map) => Customer(
        id: map['id'] as int?,
        name: map['name'] as String,
        phone: (map['phone'] as String?) ?? '',
        createdAt:
            DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
      );
}

class LedgerEntry {
  final int? id;
  final int customerId;
  final EntryType type;
  final double amount;

  /// Item name for debts (اسم الصنف), empty for payments.
  final String item;
  final String note;
  final DateTime date;

  const LedgerEntry({
    this.id,
    required this.customerId,
    required this.type,
    required this.amount,
    this.item = '',
    this.note = '',
    required this.date,
  });

  Map<String, Object?> toMap() => {
        'customer_id': customerId,
        'type': type.name,
        'amount': amount,
        'item': item,
        'note': note,
        'date': date.millisecondsSinceEpoch,
      };

  factory LedgerEntry.fromMap(Map<String, Object?> map) => LedgerEntry(
        id: map['id'] as int?,
        customerId: map['customer_id'] as int,
        type: entryTypeFromDb(map['type'] as String),
        amount: (map['amount'] as num).toDouble(),
        item: (map['item'] as String?) ?? '',
        note: (map['note'] as String?) ?? '',
        date: DateTime.fromMillisecondsSinceEpoch(map['date'] as int),
      );
}

class CustomerSummary {
  final Customer customer;
  final double totalDebt;
  final double totalPaid;

  const CustomerSummary({
    required this.customer,
    required this.totalDebt,
    required this.totalPaid,
  });

  /// Positive: the customer owes money. Negative: credit in the customer's favour.
  double get balance =>
      double.parse((totalDebt - totalPaid).toStringAsFixed(2));
}

class SmsLogEntry {
  final int id;
  final int customerId;
  final String phone;
  final String message;
  final String status;
  final String error;
  final DateTime createdAt;

  const SmsLogEntry({
    required this.id,
    required this.customerId,
    required this.phone,
    required this.message,
    required this.status,
    required this.error,
    required this.createdAt,
  });

  factory SmsLogEntry.fromMap(Map<String, Object?> map) => SmsLogEntry(
        id: map['id'] as int,
        customerId: map['customer_id'] as int,
        phone: map['phone'] as String,
        message: map['message'] as String,
        status: map['status'] as String,
        error: (map['error'] as String?) ?? '',
        createdAt:
            DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
      );
}
