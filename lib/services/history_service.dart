import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../models/ride_analysis.dart';

class HistoryService {
  static const _dbName = 'corridacheck.db';
  static const _table = 'history';
  static const _maxRows = 200;

  Database? _db;

  Future<Database> _open() async {
    if (_db != null) return _db!;
    final dir = await getDatabasesPath();
    _db = await openDatabase(
      p.join(dir, _dbName),
      version: 1,
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE $_table (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            fareValue REAL,
            distanceToPassengerKm REAL,
            tripDistanceKm REAL,
            totalDistanceKm REAL,
            estimatedMinutes INTEGER,
            fuelCost REAL,
            profitAfterFuel REAL,
            grossPerKm REAL,
            profitPerKm REAL,
            profitPerHour REAL,
            rating TEXT,
            isPartial INTEGER,
            note TEXT,
            timestampMs INTEGER
          )
        ''');
      },
    );
    return _db!;
  }

  Future<void> insert(RideAnalysis a) async {
    final db = await _open();
    await db.insert(_table, a.toMap());
    // limita histórico para não acumular dados
    await db.execute('''
      DELETE FROM $_table WHERE id NOT IN (
        SELECT id FROM $_table ORDER BY id DESC LIMIT $_maxRows
      )
    ''');
  }

  Future<List<RideAnalysis>> list({int limit = 100}) async {
    final db = await _open();
    final rows = await db.query(_table, orderBy: 'id DESC', limit: limit);
    return rows.map(RideAnalysis.fromDb).toList();
  }

  Future<void> clear() async {
    final db = await _open();
    await db.delete(_table);
  }
}
