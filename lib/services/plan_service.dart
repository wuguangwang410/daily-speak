/// 套餐服务：远端 CMS 配置优先；后端不可达时回退本地兜底默认套餐，保证付费页不空。
/// 价格以后台 `/plans` 配置为准；本地兜底仅为断网/后端不通时的展示默认值。
library;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/app_config.dart';
import '../models/plan.dart';

class PlanService {
  PlanService._();

  static final Dio _dio = Dio(BaseOptions(
    baseUrl: AppConfig.evalBaseUrl,
    connectTimeout: const Duration(seconds: 6),
    receiveTimeout: const Duration(seconds: 6),
  ));

  /// 测试环境可置 false，跳过远端请求
  @visibleForTesting
  static bool remoteEnabled = true;

  static List<PlanItem> _plans = _fallback;
  static bool _loaded = false;

  static const List<PlanItem> _fallback = [
    PlanItem(
      planId: 'month',
      title: '月卡会员',
      subtitle: '体验进阶',
      price: 68,
      durationText: '1 个月',
      periodMonths: 1,
      sort: 1,
      benefits: ['短期提升，适合临时发言、面试、应酬场景'],
    ),
    PlanItem(
      planId: 'quarter',
      title: '季卡会员',
      subtitle: '短期过渡',
      price: 168,
      durationText: '3 个月',
      periodMonths: 3,
      perUnit: '折合 56 元/月',
      sort: 2,
      benefits: ['短期集中练习、阶段备考'],
    ),
    PlanItem(
      planId: 'year',
      title: '年卡会员',
      subtitle: '主推推荐',
      price: 298,
      durationText: '1 年',
      periodMonths: 12,
      perUnit: '折合 24.8 元/月 · 每天不足 1 元',
      tag: '推荐',
      highlight: true,
      sort: 3,
      benefits: ['长期系统提升，职场进阶、家庭应酬高频人群'],
    ),
  ];

  static List<PlanItem> get plans => List.unmodifiable(_plans);

  /// 拉取后台套餐配置；成功覆盖缓存，失败保留兜底。本次会话加载后不重复请求。
  static Future<void> refresh() async {
    if (!remoteEnabled || _loaded) return;
    try {
      final resp = await _dio.get<dynamic>('/plans');
      final data = resp.data;
      final list = (data is Map && data['items'] is List) ? data['items'] as List : (data is List ? data : []);
      final parsed = list
          .map((e) => PlanItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .where((p) => p.enabled)
          .toList()
        ..sort((a, b) => a.sort.compareTo(b.sort));
      if (parsed.isNotEmpty) {
        _plans = parsed;
        _loaded = true;
      }
    } catch (_) {
      // 保留本地兜底套餐
    }
  }
}
