/// 订单与沙箱支付服务（#219）。
/// 链路：下单 POST /orders → 沙箱支付回调 POST /orders/:id/pay → 刷新权威会员态落本地。
/// 当前为沙箱模拟闭环，不接真实收款；后端回调位预留，后续接入微信/支付宝/苹果内购时替换支付环节。
library;

import 'package:dio/dio.dart';

import '../core/app_config.dart';
import '../models/plan.dart';
import 'auth_service.dart';
import 'quota_service.dart';

class OrderService {
  OrderService._();

  static final Dio _dio = Dio(BaseOptions(
    baseUrl: AppConfig.evalBaseUrl,
    connectTimeout: const Duration(seconds: 6),
    receiveTimeout: const Duration(seconds: 6),
  ));

  static String get _uid => AuthService.instance.uid;
  static Options get _auth => Options(headers: AuthService.instance.authHeaders);

  /// 下单 + 沙箱支付一体流程；成功后拉取权威会员态（/me）落本地。
  /// 返回 [ok] 是否开通成功，[orderId] 为订单号（下单成功即有），[reason] 失败原因。
  static Future<({bool ok, String? orderId, String? reason})> checkout(PlanItem plan) async {
    String? orderId;
    try {
      // 1. 下单（套餐快照在后端落表）
      final r1 = await _dio.post<dynamic>(
        '/orders',
        data: {'deviceId': _uid, 'planId': plan.planId},
        options: _auth,
      );
      final d1 = r1.data is Map ? Map<String, dynamic>.from(r1.data as Map) : <String, dynamic>{};
      final order1 = d1['order'] is Map ? Map<String, dynamic>.from(d1['order'] as Map) : <String, dynamic>{};
      orderId = order1['orderId'] as String?;
      if (orderId == null || orderId.isEmpty) {
        return (ok: false, orderId: null, reason: '下单失败，请稍后重试');
      }

      // 2. 沙箱模拟支付成功回调（真实通道接入后替换为平台支付/回调验签）
      final r2 = await _dio.post<dynamic>(
        '/orders/$orderId/pay',
        data: {'deviceId': _uid},
        options: _auth,
      );
      final d2 = r2.data is Map ? Map<String, dynamic>.from(r2.data as Map) : <String, dynamic>{};
      if (d2['ok'] != true) {
        return (ok: false, orderId: orderId, reason: (d2['error'] ?? d2['reason']) as String? ?? '支付未完成');
      }

      // 3. 拉取权威会员态，覆盖本地持久化与 AppSession
      await QuotaService.refresh();
      return (ok: true, orderId: orderId, reason: null);
    } catch (_) {
      return (ok: false, orderId: orderId, reason: '网络异常，订单未完成，请稍后重试');
    }
  }
}
