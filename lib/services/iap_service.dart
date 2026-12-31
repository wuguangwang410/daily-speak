/// iOS 苹果内购服务（StoreKit 2，经 in_app_purchase 封装）。
///
/// 完整闭环链路：
///   App 启动 init() 订阅交易流
///   → 会员套餐页 queryProducts() 拿商品（含苹果定价，避免价格写死）
///   → buy(plan) 拉起 StoreKit 支付
///   → purchaseStream 收到 purchased
///   → _verifyAndDeliver 把签名交易 JWS 上送后端 /orders/iap/verify
///   → 后端调 App Store Server API 验签后 applyMembership 发放会员
///   → 前端 QuotaService.refresh() 刷新权威会员态 → completePurchase 释放交易。
///
/// 平台策略：仅 iOS 走内购；Android 商户号未开通前仍走沙箱模拟支付，
/// 后续接入微信/支付宝商户号后再扩展。内购商品 ID 须与 App Store Connect 配置一致。
library;

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../core/app_config.dart';
import '../models/plan.dart';
import 'auth_service.dart';
import 'quota_service.dart';

/// 内购单次购买结果。
enum IapOutcome {
  /// 交易已交付、权益已发。
  success,

  /// 已扣款但后端验签/发权益暂未成功；交易留在 Apple 未完成队列，下次启动重投补发。
  pending,

  /// 用户取消 / 未发起成功 / 无可用商品。
  cancelled,
}

class IapService {
  IapService._();
  static final IapService instance = IapService._();

  /// 懒获取：Android 上不触碰 InAppPurchase.instance，避免无谓初始化 Google Play Billing。
  InAppPurchase get _iap => InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _sub;
  Completer<IapOutcome>? _pending;
  bool _ready = false;

  /// 内购商品 ID 前缀（与 App Store Connect 内购商品 ID 约定，勿改）。
  static const String _prefix = 'com.hefeng.dailyspeak.member.';

  /// 套餐 planId → 内购商品 ID 映射；三档月/季/年。
  static const Map<String, String> planProductIds = {
    'month': '${_prefix}month',
    'quarter': '${_prefix}quarter',
    'year': '${_prefix}year',
  };

  static String productIdFor(PlanItem plan) =>
      planProductIds[plan.planId] ?? '$_prefix${plan.planId}';

  /// 反向：商品 ID → planId（后端据此换算发放周期）。
  static String planIdFromProduct(String productId) {
    for (final e in planProductIds.entries) {
      if (e.value == productId) return e.key;
    }
    return '';
  }

  /// 仅 iOS 且 store 可用时启用；Android 不接内购。
  bool get supported => _ready && defaultTargetPlatform == TargetPlatform.iOS;

  /// App 启动即调用（main 内尽早），订阅交易流；漏掉未完成交易会在下次启动重投。
  Future<void> init() async {
    if (defaultTargetPlatform != TargetPlatform.iOS) return;
    try {
      _ready = await _iap.isAvailable();
      if (!_ready) return;
      _sub ??= _iap.purchaseStream.listen(_onPurchases);
    } catch (_) {
      _ready = false;
    }
  }

  /// 查询三档商品详情；失败返回空，套餐页据此决定是否显示内购入口。
  Future<List<ProductDetails>> queryProducts() async {
    if (!supported) return const [];
    try {
      final resp = await _iap.queryProductDetails(planProductIds.values.toSet());
      return resp.productDetails;
    } catch (_) {
      return const [];
    }
  }

  /// 发起内购（消耗型）。返回单次购买结果；实际交易经 purchaseStream 回调后结束。
  Future<IapOutcome> buy(PlanItem plan) async {
    if (!supported) return IapOutcome.cancelled;
    final products = await queryProducts();
    ProductDetails? match;
    for (final p in products) {
      if (p.id == productIdFor(plan)) {
        match = p;
        break;
      }
    }
    if (match == null) return IapOutcome.cancelled;

    final completer = Completer<IapOutcome>();
    _pending = completer;
    try {
      final sent = await _iap.buyConsumable(
        purchaseParam: PurchaseParam(productDetails: match),
      );
      if (!sent) {
        if (_pending == completer) _pending = null;
        return IapOutcome.cancelled;
      }
      return await completer.future.timeout(const Duration(minutes: 5),
          onTimeout: () {
        if (_pending == completer) _pending = null;
        return IapOutcome.pending;
      });
    } catch (_) {
      if (_pending == completer) _pending = null;
      return IapOutcome.cancelled;
    }
  }

  Future<void> _onPurchases(List<PurchaseDetails> details) async {
    for (final d in details) {
      if (d.status == PurchaseStatus.purchased) {
        final delivered = await _verifyAndDeliver(d);
        if (delivered) {
          await _iap.completePurchase(d);
          _complete(IapOutcome.success);
        } else {
          // 验证未通过时不 complete：交易留在 Apple 未完成队列，下次启动重投，
          // 避免「钱已扣、权益未发」却把交易标记完成导致无法追回。
          _complete(IapOutcome.pending);
        }
      } else if (d.status == PurchaseStatus.error) {
        if (d.pendingCompletePurchase) await _iap.completePurchase(d);
        _complete(IapOutcome.cancelled);
      } else if (d.status == PurchaseStatus.restored) {
        // 消耗型商品不做跨设备恢复，仅释放交易。
        if (d.pendingCompletePurchase) await _iap.completePurchase(d);
      }
    }
  }

  void _complete(IapOutcome outcome) {
    final c = _pending;
    if (c != null && !c.isCompleted) {
      _pending = null;
      c.complete(outcome);
    }
  }

  /// 上送后端验签 + 发放会员；返回是否验证通过（决定是否 complete）。
  Future<bool> _verifyAndDeliver(PurchaseDetails d) async {
    // StoreKit 2：verificationData.serverVerificationData 为签名交易 JWS，
    // 后端解码出 transactionId 后调 App Store Server API 二次验签。
    final jws = d.verificationData.serverVerificationData.isNotEmpty
        ? d.verificationData.serverVerificationData
        : d.verificationData.localVerificationData;
    if (jws.isEmpty) return false;

    try {
      final auth = AuthService.instance;
      final dio = Dio(BaseOptions(
        baseUrl: AppConfig.evalBaseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 15),
      ));
      final r = await dio.post<dynamic>(
        '/orders/iap/verify',
        queryParameters: {'deviceId': auth.deviceId},
        data: {
          'productId': d.productID,
          'planId': planIdFromProduct(d.productID),
          'jws': jws,
        },
        options: Options(headers: auth.authHeaders),
      );
      final data = r.data;
      if (data is Map && data['ok'] == true) {
        await QuotaService.refresh();
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  void dispose() {
    _sub?.cancel();
    _sub = null;
  }
}
