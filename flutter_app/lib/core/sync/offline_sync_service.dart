import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:drift/drift.dart';
import '../local/database.dart';
import '../network/api_client.dart';

/// OfflineSyncService — Offline-first sync engine
///
/// Strategy:
/// 1. All writes go to local SQLite first (always succeeds)
/// 2. If online, immediately try to sync to server
/// 3. If offline, queue the operation in sync_queue table
/// 4. On reconnect, process the queue in order
/// 5. Conflict resolution: server wins (last-write-wins by timestamp)

class OfflineSyncService {
  final AppDatabase _db;
  final FitFlowApiClient _api;
  final Connectivity _connectivity;

  bool _isSyncing = false;
  
  OfflineSyncService(this._db, this._api, this._connectivity) {
    // Listen for connectivity changes
    _connectivity.onConnectivityChanged.listen((result) {
      if (result != ConnectivityResult.none) {
        _processSyncQueue();
      }
    });
  }

  // ── Save Workout (offline-first) ──────────────────────────────
  Future<String> saveWorkout(Map<String, dynamic> workoutData) async {
    final localId = workoutData['local_id'] ?? 
        DateTime.now().millisecondsSinceEpoch.toString();
    workoutData['local_id'] = localId;
    workoutData['synced'] = false;

    // 1. Save to local DB immediately
    await _db.upsertWorkout(workoutData);

    // 2. Try to sync if online
    final isOnline = await _isOnline();
    if (isOnline) {
      try {
        final response = await _api.createWorkout(workoutData);
        await _db.markWorkoutSynced(localId, response['id']);
        return response['id'];
      } catch (e) {
        // Queue for later
        await _queueOperation('workout', localId, 'create', workoutData);
      }
    } else {
      await _queueOperation('workout', localId, 'create', workoutData);
    }

    return localId;
  }

  // ── Process Sync Queue ────────────────────────────────────────
  Future<void> _processSyncQueue() async {
    if (_isSyncing) return;
    _isSyncing = true;

    try {
      final pending = await _db.getPendingSyncItems();
      
      for (final item in pending) {
        try {
          await _processQueueItem(item);
          await _db.markSyncItemProcessed(item.id);
        } catch (e) {
          // Leave in queue for next retry
          await _db.incrementSyncRetry(item.id);
        }
      }
    } finally {
      _isSyncing = false;
    }
  }

  Future<void> _processQueueItem(SyncQueueItem item) async {
    switch (item.entityType) {
      case 'workout':
        if (item.operation == 'create') {
          final data = jsonDecode(item.payload ?? '{}') as Map<String, dynamic>;
          final response = await _api.createWorkout(data);
          await _db.markWorkoutSynced(item.entityId, response['id']);
        } else if (item.operation == 'update') {
          final data = jsonDecode(item.payload ?? '{}') as Map<String, dynamic>;
          await _api.updateWorkout(item.entityId, data);
        } else if (item.operation == 'delete') {
          await _api.deleteWorkout(item.entityId);
        }
        break;
      case 'profile':
        final data = jsonDecode(item.payload ?? '{}') as Map<String, dynamic>;
        await _api.updateProfile(data);
        break;
    }
  }

  // ── Pull from Server ──────────────────────────────────────────
  Future<void> pullFromServer({DateTime? since}) async {
    if (!await _isOnline()) return;

    try {
      final serverWorkouts = await _api.getWorkouts(
        fromDate: since ?? DateTime.now().subtract(const Duration(days: 30)),
      );

      for (final workout in serverWorkouts) {
        await _db.upsertWorkout({...workout, 'synced': true});
      }
    } catch (e) {
      // Silent fail — local data still available
    }
  }

  // ── Full Sync ─────────────────────────────────────────────────
  Future<SyncResult> fullSync() async {
    if (!await _isOnline()) {
      return SyncResult(
        success: false,
        error: 'No internet connection',
        itemsSynced: 0,
      );
    }

    int synced = 0;
    final errors = <String>[];

    // Push pending items
    final pending = await _db.getPendingSyncItems();
    for (final item in pending) {
      try {
        await _processQueueItem(item);
        await _db.markSyncItemProcessed(item.id);
        synced++;
      } catch (e) {
        errors.add('Failed to sync ${item.entityType}:${item.entityId}');
      }
    }

    // Pull new data from server
    await pullFromServer();

    return SyncResult(
      success: errors.isEmpty,
      error: errors.isEmpty ? null : errors.join('; '),
      itemsSynced: synced,
    );
  }

  Future<void> _queueOperation(
    String entityType,
    String entityId,
    String operation,
    Map<String, dynamic>? payload,
  ) async {
    await _db.addSyncQueueItem(
      entityType: entityType,
      entityId: entityId,
      operation: operation,
      payload: payload != null ? jsonEncode(payload) : null,
    );
  }

  Future<bool> _isOnline() async {
    final result = await _connectivity.checkConnectivity();
    return result != ConnectivityResult.none;
  }
}

class SyncResult {
  final bool success;
  final String? error;
  final int itemsSynced;

  SyncResult({
    required this.success,
    this.error,
    required this.itemsSynced,
  });
}


// ── Local Database Schema (Drift) ─────────────────────────────
// drift/database.dart (abbreviated schema)

@DriftDatabase(tables: [LocalWorkouts, LocalSyncQueue])
class AppDatabase extends _$AppDatabase {
  AppDatabase(QueryExecutor e) : super(e);

  @override
  int get schemaVersion => 1;

  Future<void> upsertWorkout(Map<String, dynamic> data) async {
    await into(localWorkouts).insertOnConflictUpdate(
      LocalWorkoutsCompanion.insert(
        localId: data['local_id'] ?? '',
        serverId: Value(data['id']),
        activityType: data['activity_type'],
        startedAt: DateTime.parse(data['started_at']),
        distanceKm: data['distance_km'] ?? 0.0,
        durationSeconds: data['duration_seconds'] ?? 0,
        calories: data['calories'] ?? 0,
        elevationGainM: data['elevation_gain_m'] ?? 0.0,
        avgPaceMinPerKm: Value(data['avg_pace_min_per_km']),
        gpsTrack: Value(jsonEncode(data['gps_track'] ?? [])),
        synced: data['synced'] ?? false,
        syncedAt: Value(data['synced'] == true ? DateTime.now() : null),
      ),
    );
  }

  Future<void> markWorkoutSynced(String localId, String serverId) async {
    await (update(localWorkouts)..where((w) => w.localId.equals(localId)))
        .write(LocalWorkoutsCompanion(
      serverId: Value(serverId),
      synced: const Value(true),
      syncedAt: Value(DateTime.now()),
    ));
  }

  Future<List<SyncQueueItem>> getPendingSyncItems() async {
    return await (select(localSyncQueue)
          ..where((s) => s.synced.equals(false))
          ..where((s) => s.retryCount.isSmallerThanValue(5))
          ..orderBy([(s) => OrderingTerm.asc(s.createdAt)]))
        .get();
  }

  Future<void> addSyncQueueItem({
    required String entityType,
    required String entityId,
    required String operation,
    String? payload,
  }) async {
    await into(localSyncQueue).insert(
      LocalSyncQueueCompanion.insert(
        entityType: entityType,
        entityId: entityId,
        operation: operation,
        payload: Value(payload),
      ),
    );
  }

  Future<void> markSyncItemProcessed(int id) async {
    await (update(localSyncQueue)..where((s) => s.id.equals(id)))
        .write(const LocalSyncQueueCompanion(synced: Value(true)));
  }

  Future<void> incrementSyncRetry(int id) async {
    await customUpdate(
      'UPDATE local_sync_queue SET retry_count = retry_count + 1 WHERE id = ?',
      variables: [Variable.withInt(id)],
    );
  }
}

// ── Drift Tables ──────────────────────────────────────────────
class LocalWorkouts extends Table {
  TextColumn get localId => text()();
  TextColumn get serverId => text().nullable()();
  TextColumn get activityType => text()();
  DateTimeColumn get startedAt => dateTime()();
  RealColumn get distanceKm => real().withDefault(const Constant(0.0))();
  IntColumn get durationSeconds => integer().withDefault(const Constant(0))();
  IntColumn get calories => integer().withDefault(const Constant(0))();
  RealColumn get elevationGainM => real().withDefault(const Constant(0.0))();
  RealColumn get avgPaceMinPerKm => real().nullable()();
  TextColumn get gpsTrack => text().nullable()();
  BoolColumn get synced => boolean().withDefault(const Constant(false))();
  DateTimeColumn get syncedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {localId};
}

class LocalSyncQueue extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  TextColumn get operation => text()();
  TextColumn get payload => text().nullable()();
  BoolColumn get synced => boolean().withDefault(const Constant(false))();
  IntColumn get retryCount => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}
