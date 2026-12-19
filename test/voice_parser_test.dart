import 'package:flutter_test/flutter_test.dart';
import 'package:hesabi/models/models.dart';
import 'package:hesabi/services/voice_parser.dart';

void main() {
  final customers = [
    Customer(id: 1, name: 'أحمد علي', createdAt: DateTime(2026)),
    Customer(id: 2, name: 'محمد', createdAt: DateTime(2026)),
  ];

  test('debt for a known customer with Arabic-Indic digits', () {
    final r = VoiceParser.parse('أحمد علي دين ٥٠٠٠ قماش', customers: customers);
    expect(r.matchedCustomer?.id, 1);
    expect(r.amount, 5000);
    expect(r.type, EntryType.debt);
    expect(r.note, 'قماش');
  });

  test('payment for an unknown customer uses the spoken name', () {
    final r = VoiceParser.parse('سداد من خالد الحربي ٢٬٠٠٠', customers: customers);
    expect(r.matchedCustomer, isNull);
    expect(r.customerName, 'خالد الحربي');
    expect(r.amount, 2000);
    expect(r.type, EntryType.payment);
  });

  test('thousands word and short debt phrasing', () {
    final r = VoiceParser.parse('دين على محمد 3 الف', customers: customers);
    expect(r.matchedCustomer?.id, 2);
    expect(r.amount, 3000);
    expect(r.type, EntryType.debt);
  });

  test('comma thousands separators are removed', () {
    final r = VoiceParser.parse('دين 1,500,000 ريال على محمد');
    expect(r.amount, 1500000);
  });

  test('no amount spoken returns null amount', () {
    final r = VoiceParser.parse('دين على محمد');
    expect(r.amount, isNull);
  });
}
