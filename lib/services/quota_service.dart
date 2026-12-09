/// V3.1 额度与 AI 起草服务
/// 额度计数在后端（quota_store.json），跨天 0 点自动重置；
/// 后端不可达时回退本地计数，保证真机断网也能跑通流程。
library;

import 'package:dio/dio.dart';

import '../core/app_config.dart';
import '../models/user_entitlement.dart';
import 'auth_service.dart';
import 'profile_service.dart';

class QuotaService {
  QuotaService._();

  /// 统一身份：已登录用账号 userId，否则退回设备 deviceId（游客）。
  static String get uid => AuthService.instance.uid;

  static final Dio _dio = Dio(BaseOptions(
    baseUrl: AppConfig.evalBaseUrl,
    connectTimeout: const Duration(seconds: 6),
    receiveTimeout: const Duration(seconds: 6),
  ));

  static String get _level => AppSession.isMember ? 'member' : 'free';

  /// 后端返回体若携带会员态字段（level / memberExpireAt），同步落本地持久化。
  static void _syncProfile(Map<String, dynamic> data) {
    final level = data['level'];
    final expireAt = data['memberExpireAt'];
    if (level is String || expireAt is String) {
      ProfileService.instance.applyServerProfile(
        level: level is String ? level : null,
        expireAt: expireAt is String ? expireAt : null,
      );
    }
  }

  /// 拉取权威会员态 + 当日额度并同步到 AppSession；失败保留本地值
  static Future<bool> refresh() async {
    try {
      final r = await _dio.get<dynamic>('/me',
          queryParameters: {'deviceId': uid},
          options: Options(headers: AuthService.instance.authHeaders));
      final data = r.data;
      if (data is Map) {
        final m = Map<String, dynamic>.from(data);
        AppSession.applyQuota(m);
        _syncProfile(m);
        return true;
      }
    } catch (_) {}
    return false;
  }

  /// 消耗一次额度：type = followRead | deepDiag
  static Future<({bool ok, String? reason})> consume(String type) async {
    try {
      final r = await _dio.post<dynamic>(
        '/quota/consume',
        queryParameters: {'deviceId': uid, 'level': _level, 'type': type},
        options: Options(headers: AuthService.instance.authHeaders),
      );
      final data = r.data;
      if (data is Map) {
        final m = Map<String, dynamic>.from(data);
        AppSession.applyQuota(m);
        _syncProfile(m);
        return (ok: m['ok'] == true, reason: m['reason'] as String?);
      }
    } catch (_) {
      // 后端不可达 → 本地兜底
      final ok = type == 'deepDiag' ? AppSession.consumeDeepDiag() : AppSession.consumeFollowRead();
      return (
        ok: ok,
        reason: ok ? null : (type == 'deepDiag'
            ? '今日深度诊断额度已用完，次日 0 点自动重置'
            : '今日跟读评测次数已用完（免费版每日 3 次），开通会员解锁无限跟读练习'),
      );
    }
    return (ok: false, reason: '额度服务异常，请稍后重试');
  }

  /// AI 辅助创作；mode = ai（AI 初稿）/ outline（结构化提纲，不耗 AI 额度）
  /// 返回：成功带 draft；失败带已分类的 error 文案；needLogin=true 表示身份未识别/已过期。
  static Future<({String? draft, String? error, bool needLogin})> draft({
    required String scene,
    required String topic,
    required String mode,
    String speakerRole = '',
    String audience = '',
  }) async {
    try {
      final r = await _dio.post<dynamic>(
        '/draft',
        queryParameters: {'deviceId': uid},
        data: {
          'scene': scene,
          'topic': topic,
          'mode': mode,
          if (speakerRole.isNotEmpty) 'speaker_role': speakerRole,
          if (audience.isNotEmpty) 'audience': audience,
        },
        options: Options(
          connectTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 45),
          headers: AuthService.instance.authHeaders,
        ),
      );
      final data = r.data;
      if (data is Map && data['draft'] is String) {
        return (draft: data['draft'] as String, error: null, needLogin: false);
      }
      final msg = (data is Map && data['error'] != null)
          ? data['error'].toString()
          : 'AI 起草返回结果异常';
      return (draft: null, error: msg, needLogin: false);
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      final backendErr = e.response?.data is Map
          ? (e.response!.data as Map)['error']?.toString()
          : null;
      String msg;
      bool needLogin = false;
      if (status == 403) {
        msg = backendErr ?? '会员身份未识别，请重新登录后再试';
        needLogin = true;
      } else if (status == 401) {
        msg = '登录已过期，请重新登录';
        needLogin = true;
      } else if (e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.connectionTimeout) {
        msg = '生成时间较长，请稍后重试';
      } else if (e.type == DioExceptionType.connectionError) {
        msg = '无法连接服务器，请检查网络后重试';
      } else {
        msg = backendErr ?? 'AI 起草失败，请稍后重试';
      }
      return (draft: null, error: msg, needLogin: needLogin);
    } catch (_) {
      return (draft: null, error: 'AI 起草失败，请稍后重试', needLogin: false);
    }
  }
}
