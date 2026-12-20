import 'package:printing/printing.dart';

import '../models/models.dart';
import '../utils/format.dart';

/// Builds an Arabic account statement as PDF and opens the share sheet
/// (WhatsApp, email, files...). The page is written as HTML and converted by
/// the platform's web engine, which shapes Arabic letters correctly.
class StatementPdf {
  StatementPdf._();

  static Future<void> share({
    required String shopName,
    required CustomerSummary summary,
    required List<LedgerEntry> entries,
  }) async {
    final html = buildHtml(
      shopName: shopName,
      summary: summary,
      entries: entries,
    );
    final bytes = await Printing.convertHtml(html: html);
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'statement_${summary.customer.id ?? 0}.pdf',
    );
  }

  /// Every debt and payment, oldest first, with the running balance.
  static String buildHtml({
    required String shopName,
    required CustomerSummary summary,
    required List<LedgerEntry> entries,
  }) {
    final shop = shopName.trim();
    final customer = summary.customer;
    final chronological = [...entries]..sort((a, b) => a.date.compareTo(b.date));

    var running = 0.0;
    final rows = StringBuffer();
    for (final e in chronological) {
      final isDebt = e.type == EntryType.debt;
      running += isDebt ? e.amount : -e.amount;
      final detail = isDebt ? e.item : e.note;
      final note = e.note.isNotEmpty && isDebt ? e.note : '';
      rows.write('''
<tr>
  <td>${_esc(formatDateTime(e.date))}</td>
  <td class="${isDebt ? 'debt' : 'paid'}">${isDebt ? 'دين' : 'سداد'}</td>
  <td>${_esc(detail.isEmpty ? '-' : detail)}${note.isEmpty ? '' : '<div class="sub">${_esc(note)}</div>'}</td>
  <td class="num ${isDebt ? 'debt' : 'paid'}">${_esc(formatMoney(e.amount))}</td>
  <td class="num">${_esc(formatMoney(running))}</td>
</tr>''');
    }

    final balance = summary.balance;
    final balanceLabel = balance > 0.005
        ? 'المتبقي على العميل'
        : balance < -0.005
            ? 'رصيد دائن للعميل'
            : 'الحساب مسدد';

    return '''
<!doctype html>
<html dir="rtl" lang="ar">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<style>
  body {
    font-family: "Noto Naskh Arabic", "Droid Arabic Naskh", "Geeza Pro", "Tahoma", "Arial", sans-serif;
    color: #1f2937;
    margin: 0;
    padding: 24px;
    font-size: 13px;
  }
  .head {
    background: #4338ca;
    color: #ffffff;
    border-radius: 12px;
    padding: 18px 20px;
  }
  .head h1 { margin: 0 0 4px 0; font-size: 20px; }
  .head .shop { font-size: 15px; opacity: 0.95; }
  .meta { margin: 14px 0; color: #4b5563; line-height: 1.7; }
  .summary {
    display: flex;
    gap: 10px;
    margin-bottom: 16px;
  }
  .box {
    flex: 1;
    border: 1px solid #e5e7eb;
    border-radius: 10px;
    padding: 10px 12px;
  }
  .box .label { color: #6b7280; font-size: 12px; }
  .box .value { font-size: 15px; font-weight: bold; margin-top: 4px; }
  table {
    width: 100%;
    border-collapse: collapse;
  }
  th, td {
    border-bottom: 1px solid #e5e7eb;
    padding: 8px 6px;
    text-align: right;
    vertical-align: top;
  }
  th {
    background: #eef2ff;
    color: #312e81;
    font-weight: bold;
  }
  td.num { white-space: nowrap; }
  .debt { color: #b91c1c; }
  .paid { color: #15803d; }
  .sub { color: #6b7280; font-size: 11px; margin-top: 2px; }
  .foot {
    margin-top: 18px;
    color: #9ca3af;
    font-size: 11px;
    text-align: center;
  }
</style>
</head>
<body>
  <div class="head">
    <h1>كشف حساب</h1>
    <div class="shop">${_esc(shop.isEmpty ? 'حسابي' : shop)}</div>
  </div>

  <div class="meta">
    <div>العميل: <b>${_esc(customer.name)}</b></div>
    <div>الهاتف: ${_esc(customer.phone.isEmpty ? '-' : customer.phone)}</div>
    <div>تاريخ الكشف: ${_esc(formatDateTime(DateTime.now()))}</div>
  </div>

  <div class="summary">
    <div class="box">
      <div class="label">إجمالي الدين</div>
      <div class="value debt">${_esc(formatMoney(summary.totalDebt))}</div>
    </div>
    <div class="box">
      <div class="label">إجمالي المدفوع</div>
      <div class="value paid">${_esc(formatMoney(summary.totalPaid))}</div>
    </div>
    <div class="box">
      <div class="label">$balanceLabel</div>
      <div class="value">${_esc(formatMoney(balance.abs()))}</div>
    </div>
  </div>

  <table>
    <thead>
      <tr>
        <th>التاريخ</th>
        <th>العملية</th>
        <th>الصنف / البيان</th>
        <th>المبلغ</th>
        <th>الرصيد</th>
      </tr>
    </thead>
    <tbody>
      ${rows.isEmpty ? '<tr><td colspan="5">لا توجد عمليات</td></tr>' : rows.toString()}
    </tbody>
  </table>

  <div class="foot">تم إنشاء هذا الكشف من تطبيق حسابي</div>
</body>
</html>
''';
  }

  static String _esc(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');
}
