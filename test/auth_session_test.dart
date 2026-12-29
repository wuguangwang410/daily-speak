// 会员态 / 认证 / 偏好解析回归测试：不初始化 Hive，走纯内存降级路径。
// 覆盖任务单第 1/2/4/5/6 项可在本地离线验证的分支；网络 401/超时/坏响应体链路待真机或集成测试。
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ai_speech_master/models/user_entitlement.dart';
import 'package:ai_speech_master/services/auth_service.dart';
import 'package:ai_speech_master/services/profile_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => AppSession.resetToFree());

  group('ExpireResult.parse 到期时间解析', () {
    test('UTC Z 串解析为有效时刻', () {
      final r = ExpireResult.parse('2030-12-03T06:38:15.000Z');
      expect(r.isValid, isTrue);
      expect(r.time!.toUtc().toIso8601String(), startsWith('2030-12-03T06:38:15'));
    });

    test('无时区串按服务器业务时区 UTC+8 解释（不按设备本地时区）', () {
      // 墙上时钟 2030-12-03 14:38:15（UTC+8）→ 真实 UTC 06:38:15
      final r = ExpireResult.parse('2030-12-03 14:38:15');
      expect(r.isValid, isTrue);
      expect(r.time!.toUtc().hour, 6);
      expect(r.time!.toUtc().minute, 38);
    });

    test('null / 空串 / 纯空白 / 非法串 / 非字符串 均判为无效', () {
      expect(ExpireResult.parse(null).kind, ExpireParseKind.missing);
      expect(ExpireResult.parse('').kind, ExpireParseKind.empty);
      expect(ExpireResult.parse('   ').kind, ExpireParseKind.empty);
      expect(ExpireResult.parse('not-a-date').kind, ExpireParseKind.invalid);
      expect(ExpireResult.parse(12345).kind, ExpireParseKind.nonString);
      expect(ExpireResult.parse({'x': 1}).kind, ExpireParseKind.nonString);
    });
  });

  group('applyServerProfile 会员权益收敛', () {
    test('member + 有效到期 → 应用会员并标记已确认', () async {
      await ProfileService.instance
          .applyServerProfile(level: 'member', expireAt: '2030-12-03T06:38:15.000Z');
      expect(AppSession.isMember, isTrue);
      expect(AppSession.profileConfirmed, isTrue);
    });

    test('member + 到期非法 → 不扩权益，保留最后可信态并标未确认', () async {
      await ProfileService.instance
          .applyServerProfile(level: 'member', expireAt: '2030-12-03T06:38:15.000Z');
      expect(AppSession.isMember, isTrue);

      await ProfileService.instance
          .applyServerProfile(level: 'member', expireAt: 'not-a-date');
      expect(AppSession.isMember, isTrue, reason: '不静默降级，保留最后可信态');
      expect(AppSession.profileConfirmed, isFalse);
      expect(AppSession.lastRefreshError, 'parse');
    });

    test('member + 空串到期 → 不当永久会员', () async {
      await ProfileService.instance.applyServerProfile(level: 'member', expireAt: '');
      expect(AppSession.isMember, isFalse);
      expect(AppSession.profileConfirmed, isFalse);
    });

    test('free 回落免费；level 缺省只刷到期、不覆盖现有等级', () async {
      await ProfileService.instance
          .applyServerProfile(level: 'member', expireAt: '2030-12-03T06:38:15.000Z');
      await ProfileService.instance.applyServerProfile(level: 'free', expireAt: null);
      expect(AppSession.isMember, isFalse);

      await ProfileService.instance
          .applyServerProfile(level: 'member', expireAt: '2030-12-03T06:38:15.000Z');
      await ProfileService.instance
          .applyServerProfile(level: null, expireAt: '2030-12-03T06:38:15.000Z');
      expect(AppSession.isMember, isTrue);
    });

    test('已过期到期 → 回落免费', () async {
      await ProfileService.instance
          .applyServerProfile(level: 'member', expireAt: '2020-01-01T00:00:00.000Z');
      expect(AppSession.isMember, isFalse);
    });
  });

  group('classifyDioError 认证 / 网络 / 服务错误分类', () {
    DioException makeEx(int? status, DioExceptionType type) => DioException(
          requestOptions: RequestOptions(),
          response: status == null
              ? null
              : Response(statusCode: status, requestOptions: RequestOptions()),
          type: type,
        );

    test('401 → unauthorized（会话失效）', () {
      expect(classifyDioError(makeEx(401, DioExceptionType.badResponse)),
          AuthErrorKind.unauthorized);
    });

    test('超时 / 连接错误 → network', () {
      expect(classifyDioError(makeEx(null, DioExceptionType.connectionTimeout)),
          AuthErrorKind.network);
      expect(classifyDioError(makeEx(null, DioExceptionType.connectionError)),
          AuthErrorKind.network);
    });

    test('5xx → server', () {
      expect(classifyDioError(makeEx(500, DioExceptionType.badResponse)),
          AuthErrorKind.server);
    });
  });
}
