import 'package:intl/intl.dart';

const kCurrencyLabel = 'ريال';

final _money = NumberFormat('#,##0.##', 'en_US');
final _dateTime = DateFormat('yyyy/MM/dd - HH:mm', 'en_US');
final _dateOnly = DateFormat('yyyy/MM/dd', 'en_US');

String formatNumber(double value) => _money.format(value);

String formatMoney(double value) => '${_money.format(value)} $kCurrencyLabel';

String formatDateTime(DateTime d) => _dateTime.format(d);

String formatDate(DateTime d) => _dateOnly.format(d);
