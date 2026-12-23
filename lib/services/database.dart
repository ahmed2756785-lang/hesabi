import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/models.dart';

class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  static const _version = 3;

  Database? _db;

  Future<Database> get _database async {
    final existing = _db;
    if (existing != null) return existing;

    final dir = await getDatabasesPath();
    final db = await openDatabase(
      p.join(dir, 'hesabi.db'),
      version: _version,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE customers (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            phone TEXT NOT NULL DEFAULT '',
            created_at INTEGER NOT NULL
          )''');
        await db.execute('''
          CREATE TABLE entries (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            customer_id INTEGER NOT NULL REFERENCES customers(id) ON DELETE CASCADE,
            type TEXT NOT NULL CHECK (type IN ('debt', 'payment')),
            amount REAL NOT NULL CHECK (amount > 0),
            item TEXT NOT NULL DEFAULT '',
            note TEXT NOT NULL DEFAULT '',
            date INTEGER NOT NULL
          )''');
        await db.execute(
            'CREATE INDEX idx_entries_customer ON entries(customer_id)');
        await _createSmsLog(db);
      },
      onUpgrade: (db, oldVersion, _) async {
        if (oldVersion < 2) {
          await db.execute(
              "ALTER TABLE entries ADD COLUMN item TEXT NOT NULL DEFAULT ''");
        }
        if (oldVersion < 3) {
          await _createSmsLog(db);
        }
      },
    );
    _db = db;
    return db;
  }

  static Future<void> _createSmsLog(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sms_log (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_id INTEGER NOT NULL REFERENCES customers(id) ON DELETE CASCADE,
        phone TEXT NOT NULL,
        message TEXT NOT NULL,
        status TEXT NOT NULL,
        error TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL
      )''');
  }

  /// Customers with their computed totals. Filter by [query] (name or phone)
  /// or by a single [customerId].
  Future<List<CustomerSummary>> customerSummaries({
    String query = '',
    int? customerId,
  }) async {
    final db = await _database;

    final String where;
    final List<Object?> args;
    if (customerId != null) {
      where = 'c.id = ?';
      args = [customerId];
    } else {
      where = '(c.name LIKE ? OR c.phone LIKE ?)';
      args = ['%$query%', '%$query%'];
    }

    final rows = await db.rawQuery('''
      SELECT c.id, c.name, c.phone, c.created_at,
             ROUND(COALESCE(SUM(CASE WHEN e.type = 'debt' THEN e.amount END), 0), 2) AS total_debt,
             ROUND(COALESCE(SUM(CASE WHEN e.type = 'payment' THEN e.amount END), 0), 2) AS total_paid
      FROM customers c
      LEFT JOIN entries e ON e.customer_id = c.id
      WHERE $where
      GROUP BY c.id
      ORDER BY c.name COLLATE NOCASE
    ''', args);

    return rows
        .map((r) => CustomerSummary(
              customer: Customer.fromMap(r),
              totalDebt: (r['total_debt'] as num).toDouble(),
              totalPaid: (r['total_paid'] as num).toDouble(),
            ))
        .toList();
  }

  /// Most recently used item names, for quick suggestions.
  Future<List<String>> recentItems({int limit = 12}) async {
    final db = await _database;
    final rows = await db.rawQuery('''
      SELECT item FROM entries
      WHERE item <> ''
      GROUP BY item
      ORDER BY MAX(date) DESC
      LIMIT ?
    ''', [limit]);
    return rows.map((r) => r['item'] as String).toList();
  }

  /// Inserts (no id) or updates (has id). Returns the customer id.
  Future<int> saveCustomer(Customer c) async {
    final db = await _database;
    if (c.id == null) return db.insert('customers', c.toMap());
    await db.update('customers', c.toMap(), where: 'id = ?', whereArgs: [c.id]);
    return c.id!;
  }

  Future<void> deleteCustomer(int id) async {
    final db = await _database;
    await db.delete('customers', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<LedgerEntry>> entriesFor(int customerId) async {
    final db = await _database;
    final rows = await db.query(
      'entries',
      where: 'customer_id = ?',
      whereArgs: [customerId],
      orderBy: 'date DESC, id DESC',
    );
    return rows.map(LedgerEntry.fromMap).toList();
  }

  /// Inserts (no id) or updates (has id). Returns the entry id.
  Future<int> saveEntry(LedgerEntry e) async {
    final db = await _database;
    if (e.id == null) return db.insert('entries', e.toMap());
    await db.update('entries', e.toMap(), where: 'id = ?', whereArgs: [e.id]);
    return e.id!;
  }

  Future<void> deleteEntry(int id) async {
    final db = await _database;
    await db.delete('entries', where: 'id = ?', whereArgs: [id]);
  }

  /// Number of entries, optionally only debts or only payments.
  Future<int> countEntries({EntryType? type}) async {
    final db = await _database;
    final rows = type == null
        ? await db.rawQuery('SELECT COUNT(*) AS c FROM entries')
        : await db.rawQuery(
            'SELECT COUNT(*) AS c FROM entries WHERE type = ?', [type.name]);
    return (rows.first['c'] as int?) ?? 0;
  }

  // ---- Backup ----

  /// Every customer with all of their entries, one section per customer.
  Future<List<Map<String, Object?>>> backupCustomers() async {
    final db = await _database;
    final customers = await db.query('customers', orderBy: 'id');
    final entries = await db.query('entries', orderBy: 'date, id');

    final byCustomer = <int, List<Map<String, Object?>>>{};
    for (final e in entries) {
      final id = e['customer_id'] as int;
      byCustomer.putIfAbsent(id, () => <Map<String, Object?>>[]).add({
        'type': e['type'],
        'amount': e['amount'],
        'item': e['item'],
        'note': e['note'],
        'date': e['date'],
      });
    }

    return [
      for (final c in customers)
        {
          'name': c['name'],
          'phone': c['phone'],
          'created_at': c['created_at'],
          'entries': byCustomer[c['id'] as int] ?? <Map<String, Object?>>[],
        },
    ];
  }

  /// Replaces every customer and entry with the backup's content.
  /// Runs in one transaction, so a bad file changes nothing.
  Future<void> restoreCustomers(List<Map<String, Object?>> customers) async {
    final db = await _database;
    await db.transaction((txn) async {
      await txn.delete('entries');
      await txn.delete('customers');
      for (final c in customers) {
        final customerId = await txn.insert('customers', {
          'name': c['name'] as String,
          'phone': (c['phone'] as String?) ?? '',
          'created_at': c['created_at'] as int,
        });
        final entries = (c['entries'] as List?) ?? const [];
        for (final raw in entries) {
          final e = raw as Map;
          await txn.insert('entries', {
            'customer_id': customerId,
            'type': e['type'] as String,
            'amount': (e['amount'] as num).toDouble(),
            'item': (e['item'] as String?) ?? '',
            'note': (e['note'] as String?) ?? '',
            'date': e['date'] as int,
          });
        }
      }
    });
  }

  // ---- SMS log ----

  Future<int> addSmsLog({
    required int customerId,
    required String phone,
    required String message,
    required String status,
    String error = '',
  }) async {
    final db = await _database;
    return db.insert('sms_log', {
      'customer_id': customerId,
      'phone': phone,
      'message': message,
      'status': status,
      'error': error,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  /// A delivered message is never downgraded by a late "sent" report.
  Future<void> updateSmsStatus(int id, String status, {String error = ''}) async {
    final db = await _database;
    await db.rawUpdate(
      "UPDATE sms_log SET status = ?, error = ? WHERE id = ? AND status <> 'delivered'",
      [status, error, id],
    );
  }

  Future<List<SmsLogEntry>> smsLog({int? customerId}) async {
    final db = await _database;
    final rows = await db.query(
      'sms_log',
      where: customerId == null ? null : 'customer_id = ?',
      whereArgs: customerId == null ? null : [customerId],
      orderBy: 'created_at DESC, id DESC',
    );
    return rows.map(SmsLogEntry.fromMap).toList();
  }
}
