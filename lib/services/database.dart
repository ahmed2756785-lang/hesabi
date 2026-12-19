import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/models.dart';

class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  static const _version = 2;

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
      },
      onUpgrade: (db, oldVersion, _) async {
        if (oldVersion < 2) {
          await db.execute(
              "ALTER TABLE entries ADD COLUMN item TEXT NOT NULL DEFAULT ''");
        }
      },
    );
    _db = db;
    return db;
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
}
