/// 账号登录态服务（#236）：token / 账号信息本地持久化，启动恢复会话。
/// - 已登录：身份用账号 userId；未登录（游客）：退回设备 deviceId。
/// - 鉴权头由 [authHeaders] 提供，各请求带上；401 由调用方清会话跳登录。
library;

import 'package:dio/dio.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../core/app_config.dart';
import 'profile_service.dart';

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

  /// 统一身份：已登录用账号 userId，否则退回设备 deviceId（游客）。
  String get uid => _userId ?? ProfileService.instance.deviceId;

  /// 已登录请求携带的鉴权头；游客为空。
  Map<String, String> get authHeaders =>
      isLoggedIn ? {'Authorization': 'Bearer $_token'} : const {};

  Dio get _dio => Dio(BaseOptions(
        baseUrl: AppConfig.evalBaseUrl,
        connectTimeout: AppConfig.connectTimeout,
        receiveTimeout: AppConfig.receiveTimeout,
        headers: {'Accept': 'application/json'},
      ));

  Future<void> _persist({
    required String token,
    required String userId,
    String? account,
    String? displayName,
  }) async {
    _token = token;
    _userId = userId;
    _account = account;
    _displayName = displayName;
    await _box?.put(_kToken, token);
    await _box?.put(_kUserId, userId);
    await _box?.put(_kAccount, account ?? '');
    await _box?.put(_kDisplayName, displayName ?? '');
  }

  /// 退出登录：清除本地会话（会员态/本地记录保留，回到游客态）。
  Future<void> logout() async {
    _token = null;
    _userId = null;
    _account = null;
    _displayName = null;
    await _box?.delete(_kToken);
    await _box?.delete(_kUserId);
    await _box?.delete(_kAccount);
    await _box?.delete(_kDisplayName);
  }

  Future<({bool ok, String? error})> _call(
      String path, Map<String, dynamic> body) async {
    try {
      final r = await _dio.post(path, data: body);
      final data = r.data is Map
          ? Map<String, dynamic>.from(r.data as Map)
          : <String, dynamic>{};
      final token = data['token'] as String?;
      final user = data['user'] is Map
          ? Map<String, dynamic>.from(data['user'] as Map)
          : <String, dynamic>{};
      if (token == null || token.isEmpty) {
        return (ok: false, error: data['error']?.toString() ?? '登录失败');
      }
      await _persist(
        token: token,
        userId: (user['userId'] ?? '') as String,
        account: user['account'] as String?,
        displayName: user['displayName'] as String?,
      );
      return (ok: true, error: null);
    } on DioException catch (e) {
      return (ok: false, error: _err(e));
    } catch (_) {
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
      return (ok: false, error: _err(e), dev: false, cooldown: 60);
    } catch (_) {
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
      });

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
