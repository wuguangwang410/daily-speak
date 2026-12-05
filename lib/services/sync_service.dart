/// 云端双向同步（#237）：登录后拉取云端合并到本地，本地变更后上报。
/// - 未登录不同步；离线先落本地，联网后补传。
/// - 合并策略：同键保留本地，云端独有补入；删除同步列入后续加固。
library;

import 'dart:async';

import 'package:dio/dio.dart';

import '../core/app_config.dart';
import '../models/deep_report.dart';
import '../models/growth_record.dart';
import 'auth_service.dart';
import 'deep_report_store.dart';
import 'favorite_service.dart';
import 'growth_record_store.dart';

class SyncService {
  SyncService._();

  static final Dio _dio = Dio(BaseOptions(
    baseUrl: AppConfig.evalBaseUrl,
    connectTimeout: AppConfig.connectTimeout,
    receiveTimeout: AppConfig.receiveTimeout,
  ));

  static Options get _auth => Options(headers: AuthService.instance.authHeaders);

  /// 拉取云端三类数据，合并到本地 Store。
  static Future<bool> pull() async {
    if (!AuthService.instance.isLoggedIn) return false;
    try {
      final r = await _dio.get('/sync/pull', options: _auth);
      final d = r.data is Map
          ? Map<String, dynamic>.from(r.data as Map)
          : <String, dynamic>{};
      final g = d['growth'] is Map
          ? Map<String, dynamic>.from(d['growth'] as Map)
          : <String, dynamic>{};
      final rpt = d['reports'] is Map
          ? Map<String, dynamic>.from(d['reports'] as Map)
          : <String, dynamic>{};
      final fav = d['favorites'] is Map
          ? Map<String, dynamic>.from(d['favorites'] as Map)
          : <String, dynamic>{};

      final gList = (g['records'] as List? ?? [])
          .map((e) => GrowthRecord.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      await GrowthRecordStore.mergeFromCloud(gList);

      final rList = (rpt['reports'] as List? ?? [])
          .map((e) => DeepReport.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      await DeepReportStore.mergeFromCloud(rList);

      final favMap = fav['fav'] is Map
          ? Map<String, dynamic>.from(fav['fav'] as Map)
          : <String, dynamic>{};
      await FavoriteService.instance.mergeFromCloud(favMap);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// 上报本地全量到云端。
  static Future<bool> push() async {
    if (!AuthService.instance.isLoggedIn) return false;
    final body = {
      'growth': {'records': GrowthRecordStore.snapshotJson()},
      'reports': {'reports': DeepReportStore.snapshotJson()},
      'favorites': {
        'fav': FavoriteService.instance.snapshotMap(),
        'removed': FavoriteService.instance.pendingRemoved,
      },
    };
    try {
      await _dio.post('/sync/push', data: body, options: _auth);
      FavoriteService.instance.clearRemoved();
      return true;
    } catch (_) {
      return false;
    }
  }

  static Timer? _pushTimer;

  /// 本地变更后防抖上报（2 秒内多次写入合并为一次）；未登录直接忽略。
  static void schedulePush() {
    if (!AuthService.instance.isLoggedIn) return;
    _pushTimer?.cancel();
    _pushTimer = Timer(const Duration(seconds: 2), () => push());
  }

  /// 登录成功后调用：先拉云端合并，再把本地记录补传到账号（游客归并）。
  static Future<void> onLogin() async {
    await pull();
    await push();
  }
}
