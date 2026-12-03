/// 跟读评测记录本地归档（JSON 文件，最多 500 条）
/// 只收跟读评测（声音五维 + 可选视频）；临场深度报告走 DeepReportStore。
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../models/growth_record.dart';
import 'sync_service.dart';

class GrowthRecordStore {
  GrowthRecordStore._();

  static const int _maxKeep = 500;
  static final List<GrowthRecord> _cache = [];
  static bool _loaded = false;
  static File? _file;

  static Future<File> _fileRef() async {
    if (_file != null) return _file!;
    final dir = await getApplicationDocumentsDirectory()
        .timeout(const Duration(milliseconds: 3000));
    _file = File('${dir.path}/growth_records.json');
    return _file!;
  }

  /// 仅在读取/解析成功（含文件不存在）后置 `_loaded`；异常时不置位，下次可重试。
  static Future<void> load() async {
    if (_loaded) return;
    try {
      final f = await _fileRef().timeout(const Duration(milliseconds: 3000));
      if (await f.exists().timeout(const Duration(milliseconds: 2500))) {
        final raw = await f.readAsString().timeout(const Duration(milliseconds: 2500));
        final list = jsonDecode(raw) as List;
        _cache
          ..clear()
          ..addAll(list.map((e) => GrowthRecord.fromJson(Map<String, dynamic>.from(e as Map))));
      }
      _loaded = true;
    } catch (e, st) {
      debugPrint('GrowthRecordStore.load 读取失败（将重试）: $e\n$st');
    }
  }

  /// 升序（早 → 晚），画曲线用
  static List<GrowthRecord> get all {
    final list = List<GrowthRecord>.from(_cache);
    list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return list;
  }

  static int get count => _cache.length;

  static String _key(GrowthRecord r) =>
      '${r.materialId}|${r.createdAt.toIso8601String()}';

  /// 云端记录并入本地：同键保留本地，云端独有补入（#237）。
  static Future<void> mergeFromCloud(List<GrowthRecord> cloud) async {
    await load();
    final localKeys = _cache.map(_key).toSet();
    for (final c in cloud) {
      if (!localKeys.contains(_key(c))) _cache.add(c);
    }
    await _persist();
  }

  /// 本地全量 JSON（上报云端用）。
  static List<Map<String, dynamic>> snapshotJson() =>
      _cache.map((e) => e.toJson()).toList();

  static Future<void> add(GrowthRecord r) async {
    await load();
    _cache.add(r);
    if (_cache.length > _maxKeep) {
      _cache.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      _cache.removeRange(0, _cache.length - _maxKeep);
    }
    await _persist();
    SyncService.schedulePush();
  }

  static Future<void> _persist() async {
    try {
      final f = await _fileRef().timeout(const Duration(milliseconds: 1500));
      await f.writeAsString(jsonEncode(_cache.map((e) => e.toJson()).toList()));
    } catch (_) {}
  }
}
