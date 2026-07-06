import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../network/api_client.dart';

class OfflineSyncService {
  final RunnerUpApiClient _api;
  final Connectivity _connectivity;
  final _storage = const FlutterSecureStorage();
  static const _queueKey = 'sync_queue';
  static const _lastSyncKey = 'last_sync_at';
  static const _deviceIdKey = 'device_id';
  bool _isSyncing = false;

  OfflineSyncService(this._api, this._connectivity) {
    _connectivity.onConnectivityChanged.listen((r) { if (r != ConnectivityResult.none) processSyncQueue(); });
  }

  Future<String> saveWorkout(Map<String, dynamic> workout) async {
    final id = workout['local_id'] ?? 'local_${DateTime.now().millisecondsSinceEpoch}';
    workout['local_id'] = id;
    await _enqueue('workout', id, 'create', workout);
    if (await _isOnline()) await processSyncQueue();
    return id;
  }

  Future<SyncResult> processSyncQueue() async {
    if (_isSyncing) return SyncResult(success: true, itemsSynced: 0);
    if (!await _isOnline()) return SyncResult(success: false, error: 'Offline', itemsSynced: 0);
    _isSyncing = true;
    int synced = 0; final errors = <String>[];
    try {
      final queue = await _getQueue();
      if (queue.isEmpty) { _isSyncing = false; return SyncResult(success: true, itemsSynced: 0); }
      final deviceId = await _getDeviceId();
      final lastSync = await _storage.read(key: _lastSyncKey);
      final result = await _api.syncPush(queue, deviceId, lastSync != null ? DateTime.parse(lastSync) : null);
      synced = (result['processed'] as num?)?.toInt() ?? 0;
      final conflicts = ((result['conflict_ids'] as List<dynamic>?)?.map((e) => e.toString()).toSet()) ?? <String>{};
      await _saveQueue(queue.where((i) => conflicts.contains(i['entity_id'])).toList());
      await _storage.write(key: _lastSyncKey, value: DateTime.now().toIso8601String());
    } catch (e) { errors.add(e.toString()); } finally { _isSyncing = false; }
    return SyncResult(success: errors.isEmpty, error: errors.isEmpty ? null : errors.join(';'), itemsSynced: synced);
  }

  Future<Map<String, dynamic>> fullPull() async {
    if (!await _isOnline()) return {'error': 'offline'};
    final lastSync = await _storage.read(key: _lastSyncKey);
    return await _api.syncPull(since: lastSync != null ? DateTime.parse(lastSync) : null);
  }

  Future<void> _enqueue(String entityType, String entityId, String op, Map<String, dynamic>? payload) async {
    final q = await _getQueue();
    q.removeWhere((i) => i['entity_id'] == entityId && i['operation'] == op);
    q.add({'entity_type': entityType, 'entity_id': entityId, 'operation': op, 'payload': payload, 'client_updated_at': DateTime.now().toIso8601String()});
    await _saveQueue(q);
  }

  Future<List<Map<String, dynamic>>> _getQueue() async {
    final raw = await _storage.read(key: _queueKey);
    if (raw == null) return [];
    try { return (jsonDecode(raw) as List).cast<Map<String, dynamic>>(); } catch (_) { return []; }
  }

  Future<void> _saveQueue(List<Map<String, dynamic>> q) async { await _storage.write(key: _queueKey, value: jsonEncode(q)); }
  Future<int> getPendingCount() async => (await _getQueue()).length;
  Future<void> clearQueue() async => await _storage.delete(key: _queueKey);
  Future<bool> _isOnline() async => (await _connectivity.checkConnectivity()) != ConnectivityResult.none;
  Future<String> _getDeviceId() async {
    var id = await _storage.read(key: _deviceIdKey);
    if (id == null) { id = 'device_${DateTime.now().millisecondsSinceEpoch}'; await _storage.write(key: _deviceIdKey, value: id); }
    return id;
  }
}

class SyncResult {
  final bool success; final String? error; final int itemsSynced;
  SyncResult({required this.success, this.error, required this.itemsSynced});
}
