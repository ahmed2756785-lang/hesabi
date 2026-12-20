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
    expect(r.lines.length, 1);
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
    final r = VoiceParser.parse('دين 1,500,000 ريال على محمد', customers: customers);
    expect(r.amount, 1500000);
  });

  test('no amount spoken returns null amount', () {
    final r = VoiceParser.parse('دين على محمد', customers: customers);
    expect(r.amount, isNull);
    expect(r.lines, isEmpty);
  });

  test('number words with thousands and filler words', () {
    final r = VoiceParser.parse('أقله عشرة ألف حق رز', customers: customers);
    expect(r.customerName, '');
    expect(r.amount, 10000);
    expect(r.note, 'رز');
  });

  test('compound number words', () {
    final r = VoiceParser.parse('أحمد علي دين خمسة وعشرين ألف قماش');
    expect(r.amount, 25000);
    expect(r.note, 'قماش');
  });

  test('thousands with a trailing hundred word', () {
    final r = VoiceParser.parse('محمد دين الف وخمسمية');
    expect(r.amount, 1500);
  });

  test('thousands with a digit tail', () {
    final r = VoiceParser.parse('محمد دين ثلاثة آلاف و500 قماش');
    expect(r.amount, 3500);
  });

  test('hundreds word in payment', () {
    final r = VoiceParser.parse('خالد سداد مائتين');
    expect(r.customerName, 'خالد');
    expect(r.amount, 200);
    expect(r.type, EntryType.payment);
  });

  test('two amounts with items become two lines', () {
    final r = VoiceParser.parse('200بيض و200روتي', customers: customers);
    expect(r.lines.length, 2);
    expect(r.lines[0].amount, 200);
    expect(r.lines[0].item, 'بيض');
    expect(r.lines[1].amount, 200);
    expect(r.lines[1].item, 'روتي');
  });

  test('two amounts written with spaces', () {
    final r = VoiceParser.parse('محمد دين 500 سكر 300 زيت', customers: customers);
    expect(r.matchedCustomer?.id, 2);
    expect(r.lines.map((l) => l.amount).toList(), [500, 300]);
    expect(r.lines.map((l) => l.item).toList(), ['سكر', 'زيت']);
  });
}
