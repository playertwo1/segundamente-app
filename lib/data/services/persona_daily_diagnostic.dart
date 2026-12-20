import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:memex/data/services/sqlite_busy_retry.dart';
import 'package:memex/utils/logger.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Sanitized diagnostic entry for a single daily persona message attempt.
///
/// Contains no personal IDs, character names, or message text.
class PersonaDailyDiagnosticEntry {
  const PersonaDailyDiagnosticEntry({
    required this.attemptId,
    required this.origin,
    required this.executedAt,
    required this.decision,
    required this.historySaved,
    required this.notificationAttempted,
    required this.notificationPosted,
    this.scheduledFor,
    this.errorCategory,
  });

  final String attemptId;
  final String origin;
  final DateTime? scheduledFor;
  final DateTime executedAt;
  final String decision;
  final bool historySaved;
  final bool notificationAttempted;
  final bool notificationPosted;
  final String? errorCategory;

  Map<String, dynamic> toJson() => {
        'attemptId': attemptId,
        'origin': origin,
        if (scheduledFor != null)
          'scheduledFor': scheduledFor!.toIso8601String(),
        'executedAt': executedAt.toIso8601String(),
        'decision': decision,
        'historySaved': historySaved,
        'notificationAttempted': notificationAttempted,
        'notificationPosted': notificationPosted,
        if (errorCategory != null) 'errorCategory': errorCategory,
      };

  factory PersonaDailyDiagnosticEntry.fromJson(Map<String, dynamic> json) {
    return PersonaDailyDiagnosticEntry(
      attemptId: json['attemptId'] as String? ?? '',
      origin: json['origin'] as String? ?? 'unknown',
      scheduledFor: json['scheduledFor'] is String
          ? DateTime.tryParse(json['scheduledFor'] as String)
          : null,
      executedAt: json['executedAt'] is String
          ? (DateTime.tryParse(json['executedAt'] as String) ??
              DateTime.fromMillisecondsSinceEpoch(0))
          : DateTime.fromMillisecondsSinceEpoch(0),
      decision: json['decision'] as String? ?? 'unknown',
      historySaved: json['historySaved'] == true,
      notificationAttempted: json['notificationAttempted'] == true,
      notificationPosted: json['notificationPosted'] == true,
      errorCategory: json['errorCategory'] as String?,
    );
  }
}

/// Persistence contract for sanitized daily persona diagnostics.
abstract class PersonaDailyDiagnosticStore {
  Future<void> append(String userId, PersonaDailyDiagnosticEntry entry);
  Future<List<PersonaDailyDiagnosticEntry>> loadAll(String userId);
}

/// In-memory diagnostic store for tests.
class InMemoryPersonaDailyDiagnosticStore
    implements PersonaDailyDiagnosticStore {
  final Map<String, List<PersonaDailyDiagnosticEntry>> _entries = {};

  @override
  Future<void> append(String userId, PersonaDailyDiagnosticEntry entry) async {
    final list = _entries.putIfAbsent(userId, () => []);
    list.add(entry);
    if (list.length > 20) {
      list.removeRange(0, list.length - 20);
    }
  }

  @override
  Future<List<PersonaDailyDiagnosticEntry>> loadAll(String userId) async {
    return List<PersonaDailyDiagnosticEntry>.unmodifiable(
      _entries[userId] ?? const [],
    );
  }
}

/// SharedPreferences-backed diagnostic store (reloads before read/write).
class SharedPrefsPersonaDailyDiagnosticStore
    implements PersonaDailyDiagnosticStore {
  SharedPrefsPersonaDailyDiagnosticStore({
    Future<SharedPreferences> Function()? getInstance,
  }) : _getInstance = getInstance ?? SharedPreferences.getInstance;

  final Future<SharedPreferences> Function() _getInstance;
  static const String _keyPrefix = 'persona_daily_diag_v1_';
  static const int _maxEntries = 20;

  @override
  Future<void> append(String userId, PersonaDailyDiagnosticEntry entry) async {
    final prefs = await _getInstance();
    await prefs.reload();
    final key = '$_keyPrefix$userId';
    final existing = _decodeList(prefs.getString(key));
    existing.add(entry);
    if (existing.length > _maxEntries) {
      existing.removeRange(0, existing.length - _maxEntries);
    }
    await prefs.setString(
      key,
      jsonEncode(existing.map((e) => e.toJson()).toList()),
    );
  }

  @override
  Future<List<PersonaDailyDiagnosticEntry>> loadAll(String userId) async {
    final prefs = await _getInstance();
    await prefs.reload();
    return _decodeList(prefs.getString('$_keyPrefix$userId'));
  }

  List<PersonaDailyDiagnosticEntry> _decodeList(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(PersonaDailyDiagnosticEntry.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }
}

/// Cross-isolate lease lock contract for daily persona message execution.
abstract class PersonaDailyRunLockStore {
  Future<bool> tryAcquire(
    String profileDateKey,
    String ownerId,
    DateTime now,
    Duration ttl,
  );
  Future<void> release(String profileDateKey, String ownerId);
}

/// In-memory run lock store for tests.
class InMemoryPersonaDailyRunLockStore implements PersonaDailyRunLockStore {
  final Map<String, ({String ownerId, DateTime expiresAt})> _locks = {};

  @override
  Future<bool> tryAcquire(
    String profileDateKey,
    String ownerId,
    DateTime now,
    Duration ttl,
  ) async {
    final current = _locks[profileDateKey];
    if (current != null &&
        current.ownerId != ownerId &&
        current.expiresAt.isAfter(now)) {
      return false;
    }
    _locks[profileDateKey] = (ownerId: ownerId, expiresAt: now.add(ttl));
    return true;
  }

  @override
  Future<void> release(String profileDateKey, String ownerId) async {
    final current = _locks[profileDateKey];
    if (current != null && current.ownerId == ownerId) {
      _locks.remove(profileDateKey);
    }
  }
}

/// Legacy SharedPreferences-backed run lock store.
///
/// Kept for API compatibility; [SqlitePersonaDailyRunLockStore] is used in
/// production because `SharedPreferences` reload/read/write is not atomic
/// across isolates.
@Deprecated('Use SqlitePersonaDailyRunLockStore for cross-isolate atomicity')
class SharedPrefsPersonaDailyRunLockStore implements PersonaDailyRunLockStore {
  SharedPrefsPersonaDailyRunLockStore({
    Future<SharedPreferences> Function()? getInstance,
  }) : _getInstance = getInstance ?? SharedPreferences.getInstance;

  final Future<SharedPreferences> Function() _getInstance;
  static const String _keyPrefix = 'persona_daily_lock_v1_';

  @override
  Future<bool> tryAcquire(
    String profileDateKey,
    String ownerId,
    DateTime now,
    Duration ttl,
  ) async {
    final prefs = await _getInstance();
    await prefs.reload();
    final key = '$_keyPrefix$profileDateKey';
    final raw = prefs.getString(key);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        final existingOwner = decoded['ownerId'] as String?;
        final expiresAtStr = decoded['expiresAt'] as String?;
        final expiresAt =
            expiresAtStr != null ? DateTime.tryParse(expiresAtStr) : null;
        if (existingOwner != null &&
            existingOwner != ownerId &&
            expiresAt != null &&
            expiresAt.isAfter(now)) {
          return false;
        }
      } catch (_) {
        // Corrupt lock entry can be overwritten.
      }
    }
    await prefs.setString(
      key,
      jsonEncode({
        'ownerId': ownerId,
        'expiresAt': now.add(ttl).toIso8601String(),
      }),
    );
    return true;
  }

  @override
  Future<void> release(String profileDateKey, String ownerId) async {
    final prefs = await _getInstance();
    await prefs.reload();
    final key = '$_keyPrefix$profileDateKey';
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      if (decoded['ownerId'] == ownerId) {
        await prefs.remove(key);
      }
    } catch (_) {
      await prefs.remove(key);
    }
  }
}

class _LockDbExecutorUser extends QueryExecutorUser {
  @override
  int get schemaVersion => 1;

  @override
  Future<void> beforeOpen(
    QueryExecutor executor,
    OpeningDetails details,
  ) async {}
}

/// SQLite-backed cross-isolate run lock store using a dedicated lock database.
///
/// Uses an independent SQLite file (`persona_daily_locks.sqlite`) so lock
/// transactions never contend with or block the main user database during AI
/// generation, and relies on atomic SQLite `ON CONFLICT ... DO UPDATE ... WHERE`
/// for mutual exclusion across isolates in the same process.
class SqlitePersonaDailyRunLockStore implements PersonaDailyRunLockStore {
  SqlitePersonaDailyRunLockStore({
    String? databasePath,
    Future<String> Function()? databasePathProvider,
  })  : _databasePath = databasePath,
        _databasePathProvider =
            databasePathProvider ?? _defaultDatabasePathProvider;

  static const String _lockFileName = 'persona_daily_locks.sqlite';
  static final _logger = getLogger('SqlitePersonaDailyRunLockStore');

  final String? _databasePath;
  final Future<String> Function() _databasePathProvider;

  NativeDatabase? _db;
  Future<NativeDatabase>? _opening;

  static Future<String> _defaultDatabasePathProvider() async {
    final dir = await getApplicationSupportDirectory();
    return p.join(dir.path, _lockFileName);
  }

  static void _configureConnection(dynamic rawDb) {
    rawDb.execute('PRAGMA busy_timeout=5000;');
    rawDb.execute('PRAGMA journal_mode=WAL;');
    rawDb.execute('PRAGMA synchronous=NORMAL;');
  }

  Future<NativeDatabase> _ensureOpen() {
    final existing = _db;
    if (existing != null) return Future.value(existing);
    final inFlight = _opening;
    if (inFlight != null) return inFlight;

    final future = () async {
      final path = _databasePath ?? await _databasePathProvider();
      final file = File(path);
      if (!await file.parent.exists()) {
        await file.parent.create(recursive: true);
      }
      final db = NativeDatabase(
        file,
        setup: _configureConnection,
      );
      try {
        await SqliteBusyRetry.run(
          operation: 'persona_daily_lock.open',
          logger: _logger,
          action: () async {
            await db.ensureOpen(_LockDbExecutorUser());
            await db.runCustom(
              'CREATE TABLE IF NOT EXISTS persona_daily_run_locks ('
              'profile_date_key TEXT PRIMARY KEY, '
              'owner_id TEXT NOT NULL, '
              'expires_at_ms INTEGER NOT NULL'
              ')',
            );
          },
        );
        _db = db;
        return db;
      } catch (error) {
        await db.close();
        rethrow;
      } finally {
        _opening = null;
      }
    }();
    _opening = future;
    return future;
  }

  @override
  Future<bool> tryAcquire(
    String profileDateKey,
    String ownerId,
    DateTime now,
    Duration ttl,
  ) async {
    final db = await _ensureOpen();
    final nowMs = now.millisecondsSinceEpoch;
    final expiresAtMs = now.add(ttl).millisecondsSinceEpoch;
    final affected = await SqliteBusyRetry.run(
      operation: 'persona_daily_lock.tryAcquire',
      logger: _logger,
      action: () => db.runUpdate(
        'INSERT INTO persona_daily_run_locks '
        '(profile_date_key, owner_id, expires_at_ms) '
        'VALUES (?, ?, ?) '
        'ON CONFLICT(profile_date_key) DO UPDATE SET '
        'owner_id = excluded.owner_id, '
        'expires_at_ms = excluded.expires_at_ms '
        'WHERE persona_daily_run_locks.owner_id = excluded.owner_id '
        'OR persona_daily_run_locks.expires_at_ms <= ?',
        [profileDateKey, ownerId, expiresAtMs, nowMs],
      ),
    );
    return affected > 0;
  }

  @override
  Future<void> release(String profileDateKey, String ownerId) async {
    final db = await _ensureOpen();
    await SqliteBusyRetry.run(
      operation: 'persona_daily_lock.release',
      logger: _logger,
      action: () => db.runDelete(
        'DELETE FROM persona_daily_run_locks '
        'WHERE profile_date_key = ? AND owner_id = ?',
        [profileDateKey, ownerId],
      ),
    );
  }

  Future<void> close() async {
    final opening = _opening;
    if (opening != null) {
      try {
        await opening;
      } catch (_) {}
    }
    final db = _db;
    _db = null;
    if (db != null) {
      await db.close();
    }
  }
}
