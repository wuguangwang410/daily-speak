/// 设备标识 + 会员态持久化服务（MVP 设备绑定模式，无账号登录）。
/// - 首次启动生成稳定 deviceId（UUID v4），Hive 落盘，卸载前不变；替代写死的 local-dev。
/// - 本地持久化会员等级 level（free/member）与到期时间 memberExpireAt；启动恢复到 AppSession。
/// - 后端下发的会员态通过 applyServerProfile 覆盖本地，以后端为准；Hive 不可用时降级内存，不崩页。
library;

import 'dart:math';

import 'package:hive_flutter/hive_flutter.dart';

import '../models/user_entitlement.dart';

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
      final expire = _parse(_box!.get(_kExpireAt) as String?);
      AppSession.restoreProfile(member: member, expireAt: expire);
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
  Future<void> applyServerProfile({String? level, String? expireAt}) async {
    final member = level == 'member';
    final expire = _parse(expireAt);
    AppSession.restoreProfile(member: member, expireAt: expire);
    await _persist(member, expire);
    await _box?.put(_kSyncedAt, DateTime.now().toIso8601String());
  }

  /// 本地切换会员态（调试入口 / 后续订单回调写入）。正式环境以服务端下发为准。
  Future<void> setLocalMember(bool member, {DateTime? expireAt}) async {
    AppSession.restoreProfile(member: member, expireAt: expireAt);
    await _persist(member, expireAt);
  }

  Future<void> _persist(bool member, DateTime? expireAt) async {
    await _box?.put(_kLevel, member ? 'member' : 'free');
    await _box?.put(_kExpireAt, expireAt?.toIso8601String() ?? '');
  }

  DateTime? _parse(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  /// 生成 UUID v4（不引入 uuid 依赖，Random.secure 取随机字节）。
  String _uuidV4() {
    final r = Random.secure();
    final b = List.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40; // version 4
    b[8] = (b[8] & 0x3f) | 0x80; // variant
    String h(int i) => b[i].toRadixString(16).padLeft(2, '0');
    return '${h(0)}${h(1)}${h(2)}${h(3)}-${h(4)}${h(5)}-${h(6)}${h(7)}-'
        '${h(8)}${h(9)}-${h(10)}${h(11)}${h(12)}${h(13)}${h(14)}${h(15)}';
  }
}
