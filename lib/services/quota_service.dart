/// V3.1 额度与 AI 起草服务
/// 额度计数在后端（quota_store.json），跨天 0 点自动重置；
/// 后端不可达时仅对明确的连接错误 / 超时回退本地计数，保证真机断网也能跑通流程。
library;

import 'package:dio/dio.dart';

import '../core/app_config.dart';
import '../models/user_entitlement.dart';
import 'auth_service.dart';
import 'profile_service.dart';

class QuotaService {
  QuotaService._();

  /// 真实设备指纹（账号归属由 Authorization 头承担，不把账号 userId 塞进 deviceId）。
  static String get _deviceId => AuthService.instance.deviceId;

  static final Dio _dio = Dio(BaseOptions(
    baseUrl: AppConfig.evalBaseUrl,
    connectTimeout: const Duration(seconds: 6),
    receiveTimeout: const Duration(seconds: 6),
  ));

  static String get _level => AppSession.isMember ? 'member' : 'free';

  /// 后端返回体若携带会员态字段（level / memberExpireAt），同步落本地持久化。
  /// 应用前校验会话代次与账号：旧会话 / 旧账号的迟到响应直接丢弃。
  static Future<void> _syncProfile(
      Map<String, dynamic> data, int seq, String? account) async {
    if (seq != AuthService.instance.sessionSeq ||
        account != AuthService.instance.accountUserId) {
      return;
    }
    final level = data['level'];
    final expireAt = data['memberExpireAt'];
    if (level is String || expireAt is String) {
      await ProfileService.instance.applyServerProfile(
        level: level is String ? level : null,
        expireAt: expireAt is String ? expireAt : null,
      );
    }
  }

  /// 拉取权威会员态 + 当日额度并同步到 AppSession；失败保留本地缓存并记录错误类别。
  static Future<bool> refresh() async {
    final auth = AuthService.instance;
    final seq = auth.sessionSeq;
    final account = auth.accountUserId;
    try {
      final r = await _dio.get<dynamic>('/me',
          queryParameters: {'deviceId': _deviceId},
          options: Options(headers: auth.authHeaders));
      final data = r.data;
      if (data is Map) {
        final m = Map<String, dynamic>.from(data);
        AppSession.applyQuota(m);
        await _syncProfile(m, seq, account);
        AppSession.lastRefreshError = null;
        return true;
      }
      AppSession.lastRefreshError = 'parse';
      return false;
    } on DioException catch (e) {
      final kind = classifyDioError(e);
      AppSession.lastRefreshError = kind.name;
      if (kind == AuthErrorKind.unauthorized) {
        await auth.invalidateSession();
      }
      return false;
    } catch (_) {
      AppSession.lastRefreshError = 'parse';
      return false;
    }
  }

  static String _quotaExhaustedMsg(String type) => type == 'deepDiag'
      ? '今日深度诊断额度已用完，次日 0 点自动重置'
      : '今日跟读评测次数已用完（免费版每日 3 次），开通会员解锁无限跟读练习';

  /// 消耗一次额度：type = followRead | deepDiag。
  /// 仅明确的网络连接错误 / 超时走本地离线兜底；401 收敛会话；其他服务器错误返回可识别失败。
  static Future<({bool ok, String? reason})> consume(String type) async {
    final auth = AuthService.instance;
    final seq = auth.sessionSeq;
    final account = auth.accountUserId;
    try {
      final r = await _dio.post<dynamic>(
        '/quota/consume',
        queryParameters: {'deviceId': _deviceId, 'level': _level, 'type': type},
        options: Options(headers: auth.authHeaders),
      );
      final data = r.data;
      if (data is Map) {
        final m = Map<String, dynamic>.from(data);
        AppSession.applyQuota(m);
        await _syncProfile(m, seq, account);
        return (ok: m['ok'] == true, reason: m['reason'] as String?);
      }
      return (ok: false, reason: '额度服务返回结果异常');
    } on DioException catch (e) {
      final kind = classifyDioError(e);
      if (kind == AuthErrorKind.unauthorized) {
        await auth.invalidateSession();
        return (ok: false, reason: '登录已过期，请重新登录');
      }
      if (kind == AuthErrorKind.network) {
        // 离线兜底：本地扣额仍走会员权限校验（consumeDeepDiag / consumeFollowRead 内部判 isMember）。
        final ok = type == 'deepDiag'
            ? AppSession.consumeDeepDiag()
            : AppSession.consumeFollowRead();
        return (ok: ok, reason: ok ? null : _quotaExhaustedMsg(type));
      }
      return (ok: false, reason: '额度服务暂不可用，请稍后重试');
    } catch (_) {
      return (ok: false, reason: '额度服务异常，请稍后重试');
    }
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
    final auth = AuthService.instance;
    try {
      final r = await _dio.post<dynamic>(
        '/draft',
        queryParameters: {'deviceId': _deviceId},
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
          headers: auth.authHeaders,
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
      final kind = classifyDioError(e);
      String msg;
      bool needLogin = false;
      if (status == 403) {
        msg = backendErr ?? '会员身份未识别，请重新登录后再试';
        needLogin = true;
      } else if (status == 401) {
        msg = '登录已过期，请重新登录';
        needLogin = true;
        await auth.invalidateSession();
      } else if (kind == AuthErrorKind.network) {
        msg = e.type == DioExceptionType.receiveTimeout
            ? '生成时间较长，请稍后重试'
            : '无法连接服务器，请检查网络后重试';
      } else {
        msg = backendErr ?? 'AI 起草失败，请稍后重试';
      }
      return (draft: null, error: msg, needLogin: needLogin);
    } catch (_) {
      return (draft: null, error: 'AI 起草失败，请稍后重试', needLogin: false);
    }
  }
}
