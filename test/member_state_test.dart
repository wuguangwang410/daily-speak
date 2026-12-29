// 会员态解析回归测试：用线上 /me 真实回包结构，验证后端 member 态能正确落到 AppSession。
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ai_speech_master/models/user_entitlement.dart';
import 'package:ai_speech_master/services/profile_service.dart';

void main() {
  setUp(() => AppSession.resetToFree());

  // 线上 GET /me 真实回包（2026-12-26，账号 u_mx76nwa6a0a8ce599923，年会员）
  const mePayload =
      '{"uid":"u_mx76nwa6a0a8ce599923","level":"member","planId":"year",'
      '"memberExpireAt":"2030-12-03T06:38:15.000Z","date":"2026-12-26",'
      '"followRead":{"used":0,"quota":-1,"remain":-1,"unlimited":true},'
      '"deepDiag":{"used":0,"quota":12,"remain":12,"unlimited":false}}';

  test('后端 member 回包：应用后 AppSession 判为会员', () async {
    final data = jsonDecode(mePayload) as Map<String, dynamic>;
    final level = data['level'];
    final expireAt = data['memberExpireAt'];

    // 复现 QuotaService._syncProfile → ProfileService.applyServerProfile 判定
    final member = level == 'member';
    final expire = DateTime.tryParse(expireAt as String? ?? '');
    AppSession.restoreProfile(member: member, expireAt: expire);

    expect(AppSession.isMember, isTrue, reason: 'level=member 且未过期应判为会员');
  });

  test('后端 free 回包：应用后判为免费', () async {
    AppSession.restoreProfile(member: false, expireAt: null);
    expect(AppSession.isMember, isFalse);
  });

  test('会员已过期：回落免费', () async {
    AppSession.restoreProfile(
      member: true,
      expireAt: DateTime.tryParse('2020-01-01T00:00:00.000Z'),
    );
    expect(AppSession.isMember, isFalse);
  });

  test('ProfileService.applyServerProfile 走内存降级（无 Hive）可落会员态', () async {
    final svc = ProfileService.instance;
    await svc.applyServerProfile(level: 'member', expireAt: '2030-12-03T06:38:15.000Z');
    expect(AppSession.isMember, isTrue);
  });

  test('后端 MySQL 空格格式到期时间可解析且未过期', () {
    final expire = DateTime.tryParse('2030-12-03 14:38:15');
    expect(expire, isNotNull);
    AppSession.restoreProfile(member: true, expireAt: expire);
    expect(AppSession.isMember, isTrue);
  });

  test('level 缺省（null）时只刷新到期时间，不把会员误判为免费', () async {
    AppSession.restoreProfile(member: true, expireAt: DateTime.tryParse('2030-12-03T06:38:15.000Z'));
    expect(AppSession.isMember, isTrue);

    final svc = ProfileService.instance;
    // 回包仅带到期时间、缺 level 字段：等级应保持会员
    await svc.applyServerProfile(level: null, expireAt: '2030-12-03T06:38:15.000Z');
    expect(AppSession.isMember, isTrue, reason: 'level 缺省时不应覆盖现有会员等级');
  });
}
