/// 深度诊断报告本地归档（JSON 文件，最多保留 200 份）
/// 说明：临场模拟产生的六维报告进这里；跟读评测不进。
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../models/deep_report.dart';
import 'sync_service.dart';

class DeepReportStore {
  DeepReportStore._();

  static const int _maxKeep = 200;
  // 视频/录音等媒体文件体积大，只保留最近 20 条；更早的记录保留文字快照，媒体删除。
  static const int _maxMediaKeep = 20;
  static final List<DeepReport> _cache = [];
  static bool _loaded = false;
  static File? _file;

  static Future<File> _fileRef() async {
    if (_file != null) return _file!;
    final dir = await getApplicationDocumentsDirectory()
        .timeout(const Duration(milliseconds: 3000));
    _file = File('${dir.path}/deep_reports.json');
    return _file!;
  }

  /// 首次访问时加载（无文件视为空）。
  /// 仅在读取/解析成功（含文件不存在）后置 `_loaded`；异常时不置位，下次进入可重试。
  static Future<void> load() async {
    if (_loaded) return;
    try {
      final f = await _fileRef().timeout(const Duration(milliseconds: 3000));
      if (await f.exists().timeout(const Duration(milliseconds: 2500))) {
        final raw = await f.readAsString().timeout(const Duration(milliseconds: 2500));
        final list = jsonDecode(raw) as List;
        _cache
          ..clear()
          ..addAll(list.map((e) => DeepReport.fromJson(Map<String, dynamic>.from(e as Map))));
      }
      _loaded = true;
    } catch (e, st) {
      debugPrint('DeepReportStore.load 读取失败（将重试）: $e\n$st');
    }
  }

  static List<DeepReport> get all {
    final list = List<DeepReport>.from(_cache);
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt)); // 倒序，最新在最前
    return list;
  }

  static int get count => _cache.length;

  static String _key(DeepReport r) => r.id.isNotEmpty
      ? r.id
      : '${r.sceneId}|${r.createdAt.toIso8601String()}';

  /// 云端报告并入本地：同键保留本地，云端独有补入（#237）。
  static Future<void> mergeFromCloud(List<DeepReport> cloud) async {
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

  static Future<void> add(DeepReport report) async {
    await load();
    _cache.add(report);
    if (_cache.length > _maxKeep) {
      _cache.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      _cache.removeRange(_maxKeep, _cache.length);
    }
    await _persist();
    await _pruneMedia();
    SyncService.schedulePush();
  }

  /// 媒体文件（mp4/wav）只留最近 _maxMediaKeep 条；超出的旧媒体删除，文字快照保留。
  static Future<void> _pruneMedia() async {
    if (_cache.length <= _maxMediaKeep) return;
    final sorted = [..._cache]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    for (final r in sorted.skip(_maxMediaKeep)) {
      await _deleteFile(r.videoPath);
      await _deleteFile(r.audioPath);
    }
  }

  static Future<void> _deleteFile(String? path) async {
    if (path == null || path.isEmpty) return;
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  static Future<void> _persist() async {
    try {
      final f = await _fileRef().timeout(const Duration(milliseconds: 1500));
      await f.writeAsString(jsonEncode(_cache.map((e) => e.toJson()).toList()));
    } catch (_) {}
  }
}
