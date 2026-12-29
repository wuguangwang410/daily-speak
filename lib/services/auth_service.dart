/// 账号登录态服务（#236）：token / 账号信息本地持久化，启动恢复会话。
/// - 已登录：身份用账号 userId；未登录（游客）：退回设备 deviceId。
/// - 鉴权头由 [authHeaders] 提供，各请求带上；401 统一走 [invalidateSession] 收敛会话。
library;

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../core/app_config.dart';
import '../models/user_entitlement.dart';
import 'profile_service.dart';
import 'tts_service.dart';

/// 认证 / 权益请求失败类别（不含 token、凭据或个人资料），用于上层区分会话失效、网络与服务错误。
enum AuthErrorKind { unauthorized, network, server, parse, unknown }

AuthErrorKind classifyDioError(DioException e) {
  final status = e.response?.statusCode;
  if (status == 401) return AuthErrorKind.unauthorized;
  if (status != null && status >= 500) return AuthErrorKind.server;
  if (e.type == DioExceptionType.connectionTimeout ||
      e.type == DioExceptionType.receiveTimeout ||
      e.type == DioExceptionType.connectionError) {
    return AuthErrorKind.network;
  }
  return AuthErrorKind.unknown;
}

class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  static const String _boxName = 'auth';
  static const String _kToken = 'token';
  static const String _kUserId = 'userId';
  static const String _kAccount = 'account';
  static const String _kDisplayName = 'displayName';

  Box<dynamic>? _box;
  String? _token;
  String? _userId;
  String? _account;
  String? _displayName;

  /// 会话代次：登录成功 / 登出 / 失效时 +1；用于丢弃旧会话、旧账号迟到的响应。
  int _sessionSeq = 0;
  int get sessionSeq => _sessionSeq;

  /// 会话失效广播（401 / 认证失败）；UI 订阅后跳登录或标记未确认。
  final _invalidatedCtrl = StreamController<void>.broadcast();
  Stream<void> get onInvalidated => _invalidatedCtrl.stream;

  /// 最近一次认证 / 偏好拉取失败类别（非敏感）；成功后清空。
  AuthErrorKind? _lastError;
  AuthErrorKind? get lastError => _lastError;

  bool get _ready => _box != null;

  /// App 启动时调用一次；重复调用安全。
  Future<void> init() async {
    if (_ready) return;
    try {
      await Hive.initFlutter();
      _box = await Hive.openBox<dynamic>(_boxName);
      _token = _box!.get(_kToken) as String?;
      _userId = _box!.get(_kUserId) as String?;
      _account = _box!.get(_kAccount) as String?;
      _displayName = _box!.get(_kDisplayName) as String?;
    } catch (_) {
      _box = null;
    }
  }

  String? get token => _token;
  String? get userId => _userId;
  String? get account => _account;
  String? get displayName => _displayName;
  bool get isLoggedIn => _token != null && _token!.isNotEmpty && _userId != null;

  /// 当前会话绑定的账号 userId（游客为 null）；与 [sessionSeq] 一起做响应一致性校验。
  String? get accountUserId => _userId;

  /// 真实设备指纹（游客 / 登录态一致）。账号归属由 Authorization 头承担，
  /// 不再把账号 userId 冒充 deviceId 发给游客兜底接口。
  String get deviceId => ProfileService.instance.deviceId;

  /// 兼容旧调用：身份标识一律用设备 deviceId（历史命名 uid）。
  String get uid => deviceId;

  /// 鉴权头；游客为空。
  Map<String, String> get authHeaders =>
      isLoggedIn ? {'Authorization': 'Bearer $_token'} : const {};

  Dio get _dio => Dio(BaseOptions(
        baseUrl: AppConfig.evalBaseUrl,
        connectTimeout: AppConfig.connectTimeout,
        receiveTimeout: AppConfig.receiveTimeout,
        headers: {'Accept': 'application/json'},
      ));

  /// Hive 是否落盘成功；box 不可用时仅内存成功，重启后不保留登录态。
  bool _persisted = true;
  bool get persisted => _persisted;

  Future<bool> _persist({
    required String token,
    required String userId,
    String? account,
    String? displayName,
  }) async {
    _token = token;
    _userId = userId;
    _account = account;
    _displayName = displayName;
    if (_box == null) {
      _persisted = false;
      return false;
    }
    try {
      await _box!.put(_kToken, token);
      await _box!.put(_kUserId, userId);
      await _box!.put(_kAccount, account ?? '');
      await _box!.put(_kDisplayName, displayName ?? '');
      _persisted = true;
      return true;
    } catch (_) {
      _persisted = false;
      return false;
    }
  }

  /// 置失效会话：清本地凭据并广播；不直接清零会员权益（可保留上次结果用于展示），
  /// 仅标记为未确认，需重新登录 / 服务端确认后再执行需认证操作。网络超时 / 连接错误不清会话。
  Future<void> invalidateSession() async {
    if (!isLoggedIn) return;
    _token = null;
    _userId = null;
    _account = null;
    _displayName = null;
    _sessionSeq++;
    AppSession.profileConfirmed = false;
    AppSession.lastRefreshError = 'unauthorized';
    try {
      await _box?.delete(_kToken);
      await _box?.delete(_kUserId);
      await _box?.delete(_kAccount);
      await _box?.delete(_kDisplayName);
    } catch (_) {}
    if (!_invalidatedCtrl.isClosed) _invalidatedCtrl.add(null);
  }

  /// 退出登录：清除本地会话（会员态 / 本地记录保留，回到游客态）。
  Future<void> logout() async {
    _token = null;
    _userId = null;
    _account = null;
    _displayName = null;
    _sessionSeq++;
    try {
      await _box?.delete(_kToken);
      await _box?.delete(_kUserId);
      await _box?.delete(_kAccount);
      await _box?.delete(_kDisplayName);
    } catch (_) {}
  }

  Future<({bool ok, String? error})> _call(
      String path, Map<String, dynamic> body,
      {bool expectToken = true}) async {
    try {
      final r = await _dio.post(path, data: body);
      final data = r.data is Map
          ? Map<String, dynamic>.from(r.data as Map)
          : <String, dynamic>{};
      final token = data['token'] as String?;
      final user = data['user'] is Map
          ? Map<String, dynamic>.from(data['user'] as Map)
          : <String, dynamic>{};
      final success = expectToken
          ? (token != null && token.isNotEmpty)
          : (data['ok'] == true);
      if (!success) {
        return (ok: false, error: data['error']?.toString() ?? '操作失败，请稍后重试');
      }
      if (expectToken) {
        await _persist(
          token: token!,
          userId: (user['userId'] ?? '') as String,
          account: user['account'] as String?,
          displayName: user['displayName'] as String?,
        );
        _sessionSeq++;
        await TtsService.instance.applyGender(user['voiceGender'] as String?);
        // 登录后拉取权威会员态与偏好（登录返回体不含等级字段）
        await pullPreference();
      }
      return (ok: true, error: null);
    } on DioException catch (e) {
      _lastError = classifyDioError(e);
      return (ok: false, error: _err(e));
    } catch (_) {
      _lastError = AuthErrorKind.parse;
      return (ok: false, error: '网络异常，请稍后重试');
    }
  }

  Future<({bool ok, String? error})> login(String account, String password) =>
      _call('/auth/login', {'account': account.trim(), 'password': password});

  Future<({bool ok, String? error})> register(
    String account,
    String password, {
    String? displayName,
  }) =>
      _call('/auth/register', {
        'account': account.trim(),
        'password': password,
        if (displayName != null && displayName.isNotEmpty)
          'displayName': displayName.trim(),
      });

  /// 发送短信验证码。[scene]：`reset`=找回密码场景（用重置密码模板），缺省=登录/注册。
  /// 返回 ok 与 dev（true=后端开发态，验证码走日志联调）。
  Future<({bool ok, String? error, bool dev, int cooldown})> sendSmsCode(
      String phone, {String? scene}) async {
    try {
      final r = await _dio.post('/auth/sms/send', data: {
        'phone': phone.trim(),
        if (scene != null && scene.isNotEmpty) 'scene': scene,
      });
      final data = r.data is Map ? Map<String, dynamic>.from(r.data as Map) : {};
      return (
        ok: data['ok'] == true,
        error: data['error']?.toString(),
        dev: data['dev'] == true,
        cooldown: (data['cooldown'] as num?)?.toInt() ?? 60,
      );
    } on DioException catch (e) {
      _lastError = classifyDioError(e);
      return (ok: false, error: _err(e), dev: false, cooldown: 60);
    } catch (_) {
      _lastError = AuthErrorKind.parse;
      return (ok: false, error: '网络异常，请稍后重试', dev: false, cooldown: 60);
    }
  }

  /// 手机号 + 验证码登录（未注册自动开通）。
  Future<({bool ok, String? error})> smsLogin(
    String phone,
    String code, {
    String? displayName,
  }) =>
      _call('/auth/sms/login', {
        'phone': phone.trim(),
        'code': code.trim(),
        if (displayName != null && displayName.isNotEmpty)
          'displayName': displayName.trim(),
      });

  /// 手机号 + 验证码校验后重置密码。
  Future<({bool ok, String? error})> resetPassword(
    String phone,
    String code,
    String newPassword,
  ) =>
      _call('/auth/password/reset', {
        'phone': phone.trim(),
        'code': code.trim(),
        'password': newPassword,
      }, expectToken: false);

  /// 会话恢复：拉取账号权威范读性别偏好与会员态并应用到本地。
  /// 401 / 认证失败统一收敛会话；网络超时 / 连接错误保留本地缓存，不清会话、不降级为免费。
  Future<void> pullPreference() async {
    if (!isLoggedIn) return;
    final seq = _sessionSeq;
    final account = _userId;
    try {
      final r = await _dio.get('/auth/me', options: Options(headers: authHeaders));
      final data = r.data is Map ? Map<String, dynamic>.from(r.data as Map) : <String, dynamic>{};
      // 响应回来后会话 / 账号已变：丢弃这条迟到的旧会话响应。
      if (seq != _sessionSeq || account != _userId) return;
      final user = data['user'] is Map
          ? Map<String, dynamic>.from(data['user'] as Map)
          : <String, dynamic>{};
      await TtsService.instance.applyGender(user['voiceGender'] as String?);
      // 同步权威会员态（等级 + 到期时间），覆盖本地可能残留的免费态
      final level = data['level'];
      final expireAt = data['memberExpireAt'];
      if (level is String || expireAt is String) {
        await ProfileService.instance.applyServerProfile(
          level: level is String ? level : null,
          expireAt: expireAt is String ? expireAt : null,
        );
      }
      _lastError = null;
    } on DioException catch (e) {
      final kind = classifyDioError(e);
      _lastError = kind;
      if (kind == AuthErrorKind.unauthorized) {
        await invalidateSession();
      }
      // network / server：保留本地缓存，不折叠成离线免费态。
    } catch (_) {
      _lastError = AuthErrorKind.parse;
    }
  }

  /// 偏好上报串行队列：连续切换时按发起顺序逐个发出，避免旧请求晚到服务端覆盖新值。
  static Future<void> _prefQueue = Future<void>.value();

  /// 上报范读性别偏好到账号（登录态；失败不影响本地选择）。401 收敛会话。
  Future<void> savePreference(String gender) {
    if (!isLoggedIn) return Future<void>.value();
    final task = _prefQueue.then((_) => _postPreference(gender));
    _prefQueue = task;
    return task;
  }

  Future<void> _postPreference(String gender) async {
    try {
      await _dio.post('/auth/preference',
          data: {'voiceGender': gender}, options: Options(headers: authHeaders));
      _lastError = null;
    } on DioException catch (e) {
      final kind = classifyDioError(e);
      _lastError = kind;
      if (kind == AuthErrorKind.unauthorized) {
        await invalidateSession();
      }
    } catch (_) {
      _lastError = AuthErrorKind.parse;
    }
  }

  String _err(DioException e) {
    if (e.response?.statusCode == 401) return '账号或密码错误';
    final data = e.response?.data;
    if (data is Map && data['error'] != null) return data['error'].toString();
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout) {
      return '网络超时，请稍后重试';
    }
    if (e.type == DioExceptionType.connectionError) {
      return '无法连接服务器，请检查网络';
    }
    return '请求失败，请稍后重试';
  }
}
