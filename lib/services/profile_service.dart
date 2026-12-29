/// 设备标识 + 会员态持久化服务（MVP 设备绑定模式，无账号登录）。
/// - 首次启动生成稳定 deviceId（UUID v4），Hive 落盘，卸载前不变；替代写死的 local-dev。
/// - 本地持久化会员等级 level（free/member）与到期时间 memberExpireAt；启动恢复到 AppSession。
/// - 后端下发的会员态通过 applyServerProfile 覆盖本地，以后端为准；Hive 不可用时降级内存，不崩页。
library;

import 'dart:math';

import 'package:hive_flutter/hive_flutter.dart';

import '../models/user_entitlement.dart';

/// 到期时间解析类别：区分未提供 / 明确为空 / 格式无效 / 类型错误 / 有效。
enum ExpireParseKind { valid, missing, empty, invalid, nonString }

class ExpireResult {
  final DateTime? time;
  final ExpireParseKind kind;
  const ExpireResult._(this.time, this.kind);

  factory ExpireResult.valid(DateTime t) => ExpireResult._(t, ExpireParseKind.valid);
  const ExpireResult._missing() : time = null, kind = ExpireParseKind.missing;
  const ExpireResult._empty() : time = null, kind = ExpireParseKind.empty;
  const ExpireResult._invalid() : time = null, kind = ExpireParseKind.invalid;
  const ExpireResult._nonString() : time = null, kind = ExpireParseKind.nonString;

  /// 后端部署杭州（业务时区 UTC+8）。API 契约为带时区 ISO-8601（优先 UTC Z）；
  /// 收到无时区串（历史数据 / 契约漂移）时按服务器业务时区显式转换，不隐式按设备本地时区解释。
  static const Duration serverZoneOffset = Duration(hours: 8);

  factory ExpireResult.parse(Object? raw) {
    if (raw == null) return const ExpireResult._missing();
    if (raw is! String) return const ExpireResult._nonString();
    final s = raw.trim();
    if (s.isEmpty) return const ExpireResult._empty();
    final dt = DateTime.tryParse(s);
    if (dt == null) return const ExpireResult._invalid();
    final hasZone =
        s.endsWith('Z') || RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(s);
    final utc = hasZone
        ? dt.toUtc()
        : DateTime.utc(dt.year, dt.month, dt.day, dt.hour, dt.minute, dt.second,
                dt.millisecond)
            .subtract(serverZoneOffset);
    return ExpireResult.valid(utc);
  }

  bool get isValid => kind == ExpireParseKind.valid;
}

class ProfileService {
  ProfileService._();
  static final ProfileService instance = ProfileService._();

  static const String _boxName = 'profile';
  static const String _kDeviceId = 'deviceId';
  static const String _kLevel = 'level';
  static const String _kExpireAt = 'memberExpireAt';
  static const String _kSyncedAt = 'syncedAt';

  Box<dynamic>? _box;
  String? _deviceId;

  bool get _ready => _box != null;

  /// App 启动时调用一次；重复调用安全。
  Future<void> init() async {
    if (_ready) return;
    try {
      await Hive.initFlutter();
      _box = await Hive.openBox<dynamic>(_boxName);
      _deviceId = _box!.get(_kDeviceId) as String?;
      if (_deviceId == null || _deviceId!.isEmpty) {
        _deviceId = _uuidV4();
        await _box!.put(_kDeviceId, _deviceId);
      }
      final member = _box!.get(_kLevel) == 'member';
      final expire = ExpireResult.parse(_box!.get(_kExpireAt)).time;
      AppSession.restoreProfile(member: member, expireAt: expire);
      // 本地缓存恢复：权益尚未被服务端确认，待 refresh / /auth/me 成功后再置确认态。
      AppSession.profileConfirmed = false;
    } catch (_) {
      // 无平台通道 / 存储不可用：降级内存，保持页面可用
      _box = null;
      _deviceId ??= _uuidV4();
    }
  }

  /// 设备稳定标识；未初始化时回退 local-dev（兜底，理论上启动已 init）。
  String get deviceId => _deviceId ?? 'local-dev';

  bool get isMember => AppSession.isMember;

  /// 后端下发会员态：覆盖本地持久化与 AppSession。
  /// [level] 仅在显式为 'member' / 'free' 时更新等级；缺省（null 或未知值）只刷新到期时间，
  /// 不把现有会员误判为免费，避免回包缺等级字段时静默降级。
  ///
  /// 周期会员必须有有效到期字段：member 但到期缺失 / 为空 / 非法 / 非字符串时，
  /// 不新增或延长权益，保留当前可信状态并标记未确认，绝不把无效到期折叠成永久会员。
  Future<void> applyServerProfile({String? level, String? expireAt}) async {
    final exp = ExpireResult.parse(expireAt);
    bool? member;
    if (level == 'member') {
      member = true;
    } else if (level == 'free') {
      member = false;
    }

    if (member == true) {
      if (!exp.isValid) {
        // 到期字段不可信：不扩大权益，保留现状并标记待确认。
        AppSession.profileConfirmed = false;
        AppSession.lastRefreshError = 'parse';
        return;
      }
      AppSession.restoreProfile(member: true, expireAt: exp.time);
      AppSession.profileConfirmed = true;
      AppSession.lastRefreshError = null;
      await _persist(true, exp.time);
    } else if (member == false) {
      AppSession.restoreProfile(
          member: false, expireAt: exp.isValid ? exp.time : null);
      AppSession.profileConfirmed = true;
      AppSession.lastRefreshError = null;
      await _persist(false, exp.time);
    } else {
      // 等级字段缺省：保持当前等级，仅刷新到期时间，不误降级。
      AppSession.memberExpireAt =
          exp.isValid ? exp.time : AppSession.memberExpireAt;
      await _box?.put(_kExpireAt, AppSession.memberExpireAt?.toIso8601String() ?? '');
    }
    await _box?.put(_kSyncedAt, DateTime.now().toIso8601String());
  }

  /// 本地切换会员态（调试入口 / 后续订单回调写入）。正式环境以服务端下发为准。
  Future<void> setLocalMember(bool member, {DateTime? expireAt}) async {
    AppSession.restoreProfile(member: member, expireAt: expireAt);
    AppSession.profileConfirmed = true;
    await _persist(member, expireAt);
  }

  Future<void> _persist(bool member, DateTime? expireAt) async {
    await _box?.put(_kLevel, member ? 'member' : 'free');
    await _box?.put(_kExpireAt, expireAt?.toIso8601String() ?? '');
  }

  /// 生成 UUID v4（不引入 uuid 依赖，Random.secure 取随机字节）。
  String _uuidV4() {
    final r = Random.secure();
    final b = List.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40; // version 4
    b[8] = (b[8] & 0x3f) | 0x80; // variant
    String h(int i) => b[i].toRadixString(16).padLeft(2, '0');
    return '${h(0)}${h(1)}${h(2)}${h(3)}-${h(4)}${h(5)}${h(6)}${h(7)}-'
        '${h(8)}${h(9)}${h(10)}${h(11)}-${h(12)}${h(13)}${h(14)}${h(15)}';
  }
}
